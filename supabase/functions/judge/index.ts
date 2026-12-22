// Supabase Edge Function: AI hakemi.
//
// İstek (Authorization: Bearer <kullanıcı JWT>):
//   { "matchId": "<uuid>" }                          -> online maç
//   { "categoryId": "...", "teams": [["id",...],...] } -> yerel/botlu maç
// Gerekli sırlar (Supabase > Edge Functions > Secrets):
//   GEMINI_API_KEY  (ana hakem)      GEMINI_MODEL (isteğe bağlı; yoksa en yeni flash seçilir)
//   GROQ_API_KEY    (yedek hakem)    GROQ_MODEL   (isteğe bağlı; yoksa listeden seçilir)
// En az biri yoksa 503 döner; sahte sonuç ÜRETİLMEZ (uygulama yerel kurallara düşer).
// SUPABASE_URL, SUPABASE_ANON_KEY, SUPABASE_SERVICE_ROLE_KEY platformca sağlanır.
import { createClient } from "https://esm.sh/@supabase/supabase-js@2.45.4";
import {
  buildPrompt,
  cacheKey,
  type CategoryRow,
  type ItemRow,
  canonicalOrder,
  remap,
  textIssue,
  validateVerdict,
  verdictTool,
} from "./judge_core.ts";
import { applyLineup } from "./lineup.ts";

const CACHE_MODEL = "gemini+groq-v1"; // önbellek anahtarı: sağlayıcı zinciri
const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
};
const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), { status, headers: { ...cors, "Content-Type": "application/json" } });

interface Provider { name: string; url: string; models: string; key: string; preferred: RegExp[] }

function providers(): Provider[] {
  const list: Provider[] = [];
  const g = Deno.env.get("GEMINI_API_KEY");
  if (g) list.push({
    name: "gemini", key: g,
    url: "https://generativelanguage.googleapis.com/v1beta/openai/chat/completions",
    models: "https://generativelanguage.googleapis.com/v1beta/openai/models",
    preferred: [
      ...(Deno.env.get("GEMINI_MODEL") ? [new RegExp(`^(models/)?${Deno.env.get("GEMINI_MODEL")}$`)] : []),
      /^(models\/)?gemini-[\d.]+-flash-lite$/, /^(models\/)?gemini-[\d.]+-flash$/, /^(models\/)?gemini-.*flash/,
    ],
  });
  const q = Deno.env.get("GROQ_API_KEY");
  if (q) list.push({
    name: "groq", key: q,
    url: "https://api.groq.com/openai/v1/chat/completions",
    models: "https://api.groq.com/openai/v1/models",
    preferred: [
      ...(Deno.env.get("GROQ_MODEL") ? [new RegExp(`^${Deno.env.get("GROQ_MODEL")}$`)] : []),
      /gpt-oss-120b/, /llama-4.*maverick/, /llama.*70b/, /qwen/, /llama/,
    ],
  });
  return list;
}

// Sağlayıcılar model adlarını zamanla kaldırıyor: elde olan modeller
// listelenir, tercih sırasına göre en yenisi seçilir (örneğe kadar bellekte).
const modelCache = new Map<string, string[]>();
async function pickModels(p: Provider): Promise<string[]> {
  const hit = modelCache.get(p.name);
  if (hit) return hit;
  const res = await fetch(p.models, { headers: { Authorization: `Bearer ${p.key}` }, signal: AbortSignal.timeout(10000) });
  if (!res.ok) throw new Error(`${p.name} modeller ${res.status}: ${(await res.text()).slice(0, 200)}`);
  const ids: string[] = ((await res.json()).data ?? []).map((m: any) => String(m.id))
    .filter((id: string) => !/preview|exp|tts|audio|image|embed|guard|whisper|vision|live/i.test(id))
    .sort().reverse(); // yüksek sürüm önce
  // Her tercih kalıbından ilk eşleşen; en fazla iki model (yoğunsa ikincisine geçilir).
  const picked: string[] = [];
  for (const re of p.preferred) {
    const id = ids.find((x) => re.test(x));
    const model = id?.replace(/^models\//, "");
    if (model && !picked.includes(model)) picked.push(model);
    if (picked.length === 2) break;
  }
  if (picked.length) {
    modelCache.set(p.name, picked);
    return picked;
  }
  throw new Error(`${p.name}: uygun model yok (${ids.slice(0, 8).join(", ")})`);
}

// Gemini ve Groq ikisi de OpenAI uyumlu uç nokta sunar; aynı istek biçimi.
async function callProvider(p: Provider, cat: CategoryRow, teams: ItemRow[][], detailed: boolean) {
  const { system, user } = buildPrompt(cat, teams, detailed);
  const tool = verdictTool(cat, teams.length);
  let last: unknown;
  for (const model of await pickModels(p)) {
    try {
      return await callModel(p, model, system, user, tool, cat, teams, detailed);
    } catch (e) {
      last = e;
    }
  }
  throw last;
}

async function callModel(
  p: Provider, model: string, system: string, user: string,
  tool: ReturnType<typeof verdictTool>, cat: CategoryRow, teams: ItemRow[][], detailed = false,
) {
  const sizes = canonicalOrder(teams.map((t) => t.map((i) => i.id))).map((i) => teams[i].length);
  let fix = "her takım için tüm ölçütleri 0-10 arası ver.";
  let good: ReturnType<typeof validateVerdict> | null = null; // puanı geçerli, metni zayıf ilk yanıt
  for (let attempt = 0; attempt < 2; attempt++) {
    let res: Response;
    try {
      res = await fetch(p.url, {
      method: "POST",
      headers: { Authorization: `Bearer ${p.key}`, "content-type": "application/json" },
      body: JSON.stringify({
        model,
        max_tokens: 4000, // dört takımlı ayrıntılı yorum yarıda kesilmesin
        temperature: 0.2,
        reasoning_effort: "low", // hakem kararı uzun düşünme istemez; yanıt hızlı gelsin
        messages: [
          { role: "system", content: system },
          {
            role: "user",
            content: attempt === 0 ? user : `${user}

Önceki yanıt düzeltilmeli: ${fix}`,
          },
        ],
        tools: [{ type: "function", function: { name: tool.name, description: tool.description, parameters: tool.input_schema } }],
        tool_choice: { type: "function", function: { name: tool.name } },
      }),
      signal: AbortSignal.timeout(12000),
      });
    } catch (e) {
      if (good) return good; // düzeltme isteği zaman aşımına uğradı: ilk karar geçerli
      throw e;
    }
    if (res.status === 404) modelCache.delete(p.name); // model kalktıysa bir dahakinde yeniden seç
    if (!res.ok && good) return good;
    if (!res.ok) throw new Error(`${p.name} ${res.status}: ${(await res.text()).slice(0, 200)}`);
    const body = await res.json();
    const call = body.choices?.[0]?.message?.tool_calls?.[0];
    try {
      const input = typeof call?.function?.arguments === "string" ? JSON.parse(call.function.arguments) : call?.function?.arguments;
      const v = validateVerdict(cat, teams.length, input, `${p.name}:${model}`, detailed, sizes);
      const issue = textIssue(cat, teams, v);
      if (!issue || attempt === 1) return v;
      good = v;
      fix = issue;
    } catch (e) {
      if (attempt === 1 && good) return good;
      if (attempt === 1) throw e; // toplam/ölçüt çelişkisi: bir kez yeniden değerlendirme
    }
  }
  throw new Error("unreachable");
}

/** Model talimata uymayıp takım kodu (T1, T2) yazarsa oyuncuya görünmesin. */
function tidy<V extends { summary?: string; teams?: { strength?: string; weakness?: string }[] }>(v: V): V {
  const fix = (t?: string) => t?.replace(/\bT\d\b('?[a-zçğıöşü]*)?/g, "takım").replace(/\s{2,}/g, " ").trim();
  v.summary = fix(v.summary);
  for (const t of v.teams ?? []) {
    t.strength = fix(t.strength);
    t.weakness = fix(t.weakness);
  }
  return v;
}

/** Sırayla dener: Gemini, olmazsa Groq. */
async function judge(cat: CategoryRow, teams: ItemRow[][], list: Provider[], detailed = false) {
  let last: unknown;
  for (const p of list) {
    try {
      return tidy(await callProvider(p, cat, teams, detailed));
    } catch (e) {
      console.error(e);
      last = last ? new Error(`${last} || ${e}`) : e;
    }
  }
  throw last;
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
    // Liste modu: diziliş/uyum yok, yalnızca seçenekler; daha ayrıntılı yorum.
    let plain = body?.mode === "list";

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
        // Satılmayan seçenekler yüzünden takım eksik kalabilir; hepsi boşsa hakemlik yapılmaz.
        teamIds.some((t) => !Array.isArray(t) || t.length > 5) || teamIds.every((t) => !t.length)) {
        return json({ error: "Geçersiz takımlar" }, 400);
      }
    }

    const { data: cat } = await admin.from("catalog_categories").select("*").eq("id", categoryId).maybeSingle();
    if (!cat) return json({ error: "Kategori bulunamadı" }, 404);
    // Tarif kategorilerinde maç yok: şef jürisi her zaman ayrıntılı yorum yazar.
    if (String(categoryId).startsWith("recipe_")) plain = true;
    const allIds = [...new Set(teamIds.flat().map(String))];
    const { data: items } = await admin.from("catalog_items").select("id,name,description,role,scores,category_id,nation").in("id", allIds);
    const byId = new Map((items ?? []).map((i: any) => [i.id, i]));
    if (allIds.some((id) => byId.get(id)?.category_id !== categoryId)) {
      return json({ error: "Seçenekler kategoriyle uyuşmuyor" }, 400);
    }
    const teams: ItemRow[][] = teamIds.map((t) => t.map((id) => byId.get(id) as ItemRow));

    const key = await cacheKey(cat as CategoryRow, plain ? `${CACHE_MODEL}:list3` : CACHE_MODEL, teamIds);
    const { data: cached } = await admin.from("judge_cache").select("verdict").eq("key", key).maybeSingle();
    let canonical = cached?.verdict;
    if (!canonical) {
      const list = providers();
      if (!list.length) return json({ error: "AI hakemi yapılandırılmamış" }, 503);
      // Model yanıtı kanonik (T1..Tn) sırada saklanır; isim/sıra değişse de aynı sonuç.
      // buildPrompt takımları kanonik sıraya kendisi dizer.
      const v = await judge(cat as CategoryRow, teams, list, plain);
      canonical = v;
      await admin.from("judge_cache").upsert({ key, verdict: v, model: v.model });
    }
    // Diziliş, mevki uyumu ve kimya/ekosistem cihazdaki hakemle aynı çarpanlarla uygulanır.
    const { data: roleRows } = await admin.from("catalog_items").select("role").eq("category_id", categoryId);
    const catRoles = (roleRows ?? []).map((r: any) => (r.role ?? null) as string | null);
    const verdict = plain ? remap(canonical, teamIds) : applyLineup(cat as CategoryRow, remap(canonical, teamIds), teams, arrangement, catRoles);
    if (matchId) {
      // İlk yazan kazanır; eşzamanlı isteklerde de tek kesin sonuç.
      await admin.from("match_results").upsert({ match_id: matchId, verdict }, { onConflict: "match_id", ignoreDuplicates: true });
      const { data: final } = await admin.from("match_results").select("verdict").eq("match_id", matchId).single();
      return json(final?.verdict ?? verdict);
    }
    return json(verdict);
  } catch (e) {
    console.error(e);
    return json({ error: "AI değerlendirmesi şu an yapılamadı" }, 502);
  }
});
