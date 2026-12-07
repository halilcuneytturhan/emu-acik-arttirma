// Supabase Edge Function: AI hakemi.
//
// İstek (Authorization: Bearer <kullanıcı JWT>):
//   { "matchId": "<uuid>" }                          -> online maç
//   { "categoryId": "...", "teams": [["id",...],...] } -> yerel/botlu maç
// Gerekli sırlar (supabase secrets set ...):
//   ANTHROPIC_API_KEY   (zorunlu; yoksa 503 döner, sahte sonuç ÜRETİLMEZ)
//   ANTHROPIC_MODEL     (isteğe bağlı, varsayılan aşağıda)
// SUPABASE_URL, SUPABASE_ANON_KEY, SUPABASE_SERVICE_ROLE_KEY platformca sağlanır.
import { createClient } from "https://esm.sh/@supabase/supabase-js@2.45.4";
import {
  buildPrompt,
  cacheKey,
  type CategoryRow,
  type ItemRow,
  remap,
  validateVerdict,
  verdictTool,
} from "./judge_core.ts";
import { applyLineup } from "./lineup.ts";

const MODEL = Deno.env.get("ANTHROPIC_MODEL") ?? "claude-sonnet-5-5";
const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
};
const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), { status, headers: { ...cors, "Content-Type": "application/json" } });

async function callClaude(cat: CategoryRow, teams: ItemRow[][], apiKey: string) {
  const { system, user } = buildPrompt(cat, teams);
  const tool = verdictTool(cat, teams.length);
  for (let attempt = 0; attempt < 2; attempt++) {
    const res = await fetch("https://api.anthropic.com/v1/messages", {
      method: "POST",
      headers: {
        "x-api-key": apiKey,
        "anthropic-version": "2023-06-01",
        "content-type": "application/json",
      },
      body: JSON.stringify({
        model: MODEL,
        max_tokens: 1500,
        system,
        tools: [tool],
        tool_choice: { type: "tool", name: tool.name },
        messages: [{
          role: "user",
          content: attempt === 0 ? user : `${user}\n\nÖnceki yanıt geçersizdi: her takım için tüm ölçütleri 0-10 arası ver.`,
        }],
      }),
    });
    if (!res.ok) throw new Error(`Anthropic ${res.status}: ${(await res.text()).slice(0, 200)}`);
    const body = await res.json();
    const block = (body.content ?? []).find((b: any) => b.type === "tool_use");
    try {
      return validateVerdict(cat, teams.length, block?.input, body.model ?? MODEL);
    } catch (e) {
      if (attempt === 1) throw e; // toplam/ölçüt çelişkisi: bir kez yeniden değerlendirme
    }
  }
  throw new Error("unreachable");
}

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  try {
    const url = Deno.env.get("SUPABASE_URL")!;
    const admin = createClient(url, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!, {
      db: { schema: "emu_aa" },
    });
    const userClient = createClient(url, Deno.env.get("SUPABASE_ANON_KEY")!, {
      global: { headers: { Authorization: req.headers.get("Authorization") ?? "" } },
      db: { schema: "emu_aa" },
    });
    const { data: auth } = await userClient.auth.getUser();
    if (!auth?.user) return json({ error: "Oturum gerekli" }, 401);

    const body = await req.json();
    let categoryId: string;
    let teamIds: string[][];
    let matchId: string | null = null;
    let arrangement: { lineup?: number[] | null; formation?: string | null }[] = [];

    if (body.matchId) {
      matchId = String(body.matchId);
      // Üyelik RLS ile kontrol edilir: üye değilse satır gelmez.
      const { data: m } = await userClient.from("matches").select("id,status,category_id,players").eq("id", matchId).maybeSingle();
      if (!m) return json({ error: "Maç bulunamadı" }, 404);
      if (m.status !== "finished") return json({ error: "Maç henüz bitmedi" }, 409);
      const { data: done } = await admin.from("match_results").select("verdict").eq("match_id", matchId).maybeSingle();
      if (done) return json(done.verdict); // tüm cihazlara aynı kesin sonuç
      categoryId = m.category_id;
      const seats = (m.players as any[]).sort((a, b) => a.seat - b.seat);
      teamIds = seats.map((p) => p.picks as string[]);
      arrangement = seats.map((p) => ({ lineup: p.lineup ?? null, formation: p.formation ?? null }));
    } else {
      categoryId = String(body.categoryId ?? "");
      teamIds = (body.teams ?? []) as string[][];
      const lus = Array.isArray(body.lineups) ? body.lineups : [];
      const fs = Array.isArray(body.formations) ? body.formations : [];
      arrangement = teamIds.map((_, i) => ({
        lineup: Array.isArray(lus[i]) ? (lus[i] as unknown[]).map(Number) : null,
        formation: typeof fs[i] === "string" ? fs[i] : null,
      }));
      if (!Array.isArray(teamIds) || teamIds.length < 2 || teamIds.length > 4 ||
        teamIds.some((t) => !Array.isArray(t) || t.length !== 5)) {
        return json({ error: "Geçersiz takımlar" }, 400);
      }
    }

    const { data: cat } = await admin.from("catalog_categories").select("*").eq("id", categoryId).maybeSingle();
    if (!cat) return json({ error: "Kategori bulunamadı" }, 404);
    const allIds = [...new Set(teamIds.flat().map(String))];
    const { data: items } = await admin.from("catalog_items").select("id,name,description,role,scores,category_id,nation").in("id", allIds);
    const byId = new Map((items ?? []).map((i: any) => [i.id, i]));
    if (allIds.some((id) => byId.get(id)?.category_id !== categoryId)) {
      return json({ error: "Seçenekler kategoriyle uyuşmuyor" }, 400);
    }
    const teams: ItemRow[][] = teamIds.map((t) => t.map((id) => byId.get(id) as ItemRow));

    const key = await cacheKey(cat as CategoryRow, MODEL, teamIds);
    const { data: cached } = await admin.from("judge_cache").select("verdict").eq("key", key).maybeSingle();
    let canonical = cached?.verdict;
    if (!canonical) {
      const apiKey = Deno.env.get("ANTHROPIC_API_KEY");
      if (!apiKey) return json({ error: "AI hakemi yapılandırılmamış" }, 503);
      // Model yanıtı kanonik (T1..Tn) sırada saklanır; isim/sıra değişse de aynı sonuç.
      // buildPrompt takımları kanonik sıraya kendisi dizer.
      const v = await callClaude(cat as CategoryRow, teams, apiKey);
      canonical = v;
      await admin.from("judge_cache").upsert({ key, verdict: v, model: v.model });
    }
    // Diziliş, mevki uyumu ve kimya/ekosistem cihazdaki hakemle aynı çarpanlarla uygulanır.
    const { data: roleRows } = await admin.from("catalog_items").select("role").eq("category_id", categoryId);
    const catRoles = (roleRows ?? []).map((r: any) => (r.role ?? null) as string | null);
    const verdict = applyLineup(cat as CategoryRow, remap(canonical, teamIds), teams, arrangement, catRoles);
    if (matchId) {
      // İlk yazan kazanır; eşzamanlı isteklerde de tek kesin sonuç.
      await admin.from("match_results").upsert({ match_id: matchId, verdict }, { onConflict: "match_id", ignoreDuplicates: true });
      const { data: final } = await admin.from("match_results").select("verdict").eq("match_id", matchId).single();
      return json(final.verdict);
    }
    return json(verdict);
  } catch (e) {
    console.error(e);
    return json({ error: "AI değerlendirmesi şu an yapılamadı" }, 502);
  }
});
