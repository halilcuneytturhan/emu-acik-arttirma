// node --experimental-strip-types supabase/functions/judge/judge_core.test.ts
import assert from "node:assert/strict";
import { buildPrompt, cacheKey, canonicalOrder, remap, validateVerdict, type CategoryRow } from "./judge_core.ts";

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
console.log("judge_core: tüm testler geçti");
