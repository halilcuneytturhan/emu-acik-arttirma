// node --experimental-strip-types supabase/functions/judge/judge_core.test.ts
import assert from "node:assert/strict";
import { textIssue, buildPrompt, cacheKey, canonicalOrder, remap, validateVerdict, type CategoryRow } from "./judge_core.ts";
import { TOPICS, VOICES } from "./voice.ts";
import { readFileSync } from "node:fs";

const cat: CategoryRow = {
  id: "island_bag", rule_version: 1, data_version: "2025.1", primary_criterion: "water",
  criteria: [
    { key: "water", label: "Su", weight: 0.5, desc: "" },
    { key: "food", label: "Yiyecek", weight: 0.5, desc: "" },
  ],
  meta: { title: "Issız Ada", goal: "Hayatta kal", assumptions: "30 gün" },
};
const A = ["a1", "a2", "a3", "a4", "a5"], B = ["b1", "b2", "b3", "b4", "b5"];

// Sıra/isim bağımsızlığı: aynı içerik aynı anahtar.
assert.equal(await cacheKey(cat, "m", [A, B]), await cacheKey(cat, "m", [B, [...A].reverse()]));
assert.deepEqual(canonicalOrder([B, A]), [1, 0]);

// Toplam sunucuda yeniden hesaplanır; modelin yanlış toplamı/kazananı düzeltilir.
const v = validateVerdict(cat, 2, {
  teams: [
    { team: "T1", criteria: { water: 9, food: 7 }, total: 10, strength: "s", weakness: "w" },
    { team: "T2", criteria: { water: 4, food: 6 }, total: 99, strength: "s", weakness: "w" },
  ],
  winner: "T2", summary: "ok",
}, "m");
assert.equal(v.teams[0].total, 80);
assert.equal(v.teams[1].total, 50);
assert.deepEqual(v.winners, [0]);
assert.equal(v.corrected, true);

// Sınır dışı puan reddedilir.
assert.throws(() => validateVerdict(cat, 2, { teams: [
  { team: "T1", criteria: { water: 11, food: 7 }, strength: "", weakness: "" },
  { team: "T2", criteria: { water: 4, food: 6 }, strength: "", weakness: "" }], summary: "" }, "m"));

// Eşitlik: ana ölçüt, sonra beraberlik.
const tie = validateVerdict(cat, 2, { teams: [
  { team: "T1", criteria: { water: 6, food: 6 }, strength: "", weakness: "" },
  { team: "T2", criteria: { water: 6, food: 6 }, strength: "", weakness: "" }], summary: "" }, "m");
assert.deepEqual(tie.winners, [0, 1]);
assert.equal(tie.tieBrokenBy, "Su");

// Kanonik sonuç istemci sırasına doğru çevrilir.
const mapped = remap(v, [B, A]); // A kanonik T1, istemcide 1. indeks
assert.deepEqual(mapped.winners, [1]);
assert.equal(mapped.teams[1].total, 80);

// Oyuncu adı ve fiyat istemde yok; takımlar anonim.
const p = buildPrompt(cat, [B, A].map((t) => t.map((id) => ({ id, name: id, description: "d", role: null, scores: {} }))));
assert.ok(p.user.includes("T1:") && !p.user.includes("Oyuncu"));

// --- Her kategori kendi diliyle yorumlanır ---
const catalog = JSON.parse(readFileSync(new URL("../../../assets/data/catalog.json", import.meta.url), "utf8"));
for (const c of catalog.categories) {
  const row = { id: c.id, primary_criterion: c.primary, criteria: c.criteria, meta: { title: c.title, goal: c.goal, assumptions: c.assumptions, group: c.group, arena: c.arena } } as any;
  assert.ok(TOPICS[c.id], `${c.id} konusuz`);
  const its = c.items.map((i: any) => ({ id: i.id, name: i.name, description: i.desc, role: i.role ?? null, scores: i.s }));
  for (const detailed of [false, true]) {
    const q = buildPrompt(row, [its.slice(0, 5), its.slice(5, 10)], detailed);
    assert.ok(q.system.includes(VOICES[TOPICS[c.id]].guide), `${c.id} yönergesi istemde yok`);
  }
}
const food = catalog.categories.find((c: any) => c.id === "desserts");
const foodCat = { id: "desserts", primary_criterion: food.primary, criteria: food.criteria, meta: { title: food.title, group: food.group } } as any;
const mk = (i: any) => ({ id: i.id, name: i.name, description: "", role: null, scores: i.s });
const [ta, tb] = [food.items.slice(0, 5).map(mk), food.items.slice(5, 10).map(mk)];
const [t1, t2] = canonicalOrder([ta, tb].map((t: any[]) => t.map((i) => i.id))).map((i) => [ta, tb][i]);
const verdict = (s1: string, summary: string) => ({ source: "ai", winners: [0], summary, teams: [
  { team: 0, criteria: {}, total: 80, strength: s1, weakness: `${t1[1].name} biraz ağır kalıyor.` },
  { team: 1, criteria: {}, total: 70, strength: `${t2[0].name} çok hafif ve ferah.`, weakness: `${t2[1].name} sunumda geride.` }] }) as any;
const okSum = "İlk tepsi daha zengin tatlar sunuyor, ikincisi daha hafif kalıyor.";
assert.equal(textIssue(foodCat, [ta, tb], verdict(`${t1[0].name} şerbetiyle sofranın yıldızı.`, okSum)), null);
assert.match(textIssue(foodCat, [ta, tb], verdict(`${t1[0].name} şerbetiyle sofranın yıldızı.`, "Tatlılar dövüşse ilk takım nakavt ederdi, diğeri dayanamazdı."))!, /uygun değil/);
assert.match(textIssue(foodCat, [ta, tb], { ...verdict("Genel olarak dengeli ve iyi bir liste.", okSum), teams: [{ team: 0, criteria: {}, total: 80, strength: "Genel olarak dengeli ve iyi bir liste.", weakness: "Biraz daha çeşitli olabilirdi." }] } as any)!, /adıyla an/);
// Boş takım puan alamaz.
const empty = validateVerdict(cat, 2, { teams: [
  { team: "T1", criteria: { water: 9, food: 9 }, strength: "", weakness: "" },
  { team: "T2", criteria: { water: 4, food: 6 }, strength: "", weakness: "" }], summary: "" }, "m", false, [0, 5]);
assert.equal(empty.teams[0].total, 0);
assert.deepEqual(empty.winners, [1]);
console.log("judge_core: tüm testler geçti");
