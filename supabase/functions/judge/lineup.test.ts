// node --experimental-strip-types supabase/functions/judge/lineup.test.ts
import assert from "node:assert/strict";
import type { CategoryRow, ItemRow, Verdict } from "./judge_core.ts";
import { applyLineup, lineupScores, resolveLineup, slotRoles } from "./lineup.ts";

const crit = [
  { key: "q", label: "Kalite", weight: 0.75, desc: "" },
  { key: "balance", label: "Denge", weight: 0.25, desc: "", computed: true },
];
const pitch: CategoryRow = {
  id: "f", rule_version: 1, data_version: "1", primary_criterion: "q", criteria: crit,
  meta: { title: "", goal: "", assumptions: "", arena: "pitch" } as any,
};
const it = (id: string, role: string, q = 8): ItemRow => ({ id, name: id, description: "", role, scores: { q } });
const team = [it("gk", "GK"), it("cb", "CB"), it("w1", "W"), it("w2", "W"), it("fw", "FW")];

// Otomatik yerleşim herkesi yerine koyar: uyum tam, kimya 10.
const auto = resolveLineup(true, "1-2-1", team);
assert.deepEqual(lineupScores(pitch, true, "1-2-1", team, auto), { fit: 1, chem: 10 });
// Kaleci forvette: uyum ve kimya düşer, puan da.
const bad = [0, 2, 3, 1, 4];
const s = lineupScores(pitch, true, "1-2-1", team, bad);
assert.ok(s.fit < 0.8 && s.chem < 10);

const v: Verdict = {
  source: "ai", model: "m", summary: "", tieBrokenBy: null, corrected: false, winners: [0, 1],
  teams: [0, 1].map((t) => ({ team: t, criteria: { q: 8, balance: 8 }, total: 80, strength: "", weakness: "" })),
};
const r = applyLineup(pitch, v, [team, team], [{ lineup: null }, { lineup: bad }], []);
assert.equal(r.teams[0].total, 80);
assert.ok(r.teams[1].total < 80);
assert.deepEqual(r.winners, [0]);

// Hayvanlar: aynı tür yan yana ekosistemi düşürür.
const wild: CategoryRow = { ...pitch, meta: { ...pitch.meta, arena: "wild" } as any };
const same = [it("a", "Kara"), it("b", "Kara"), it("c", "Kara")];
const mixed = [it("a", "Kara"), it("b", "Su"), it("c", "Hava")];
const roles = ["Kara", "Kara", "Kara", "Su", "Su", "Hava"];
assert.deepEqual(slotRoles(roles), ["Kara", "Su", "Hava", "Kara", null]);
const lu = resolveLineup(false, "1-2-1", mixed, null, roles);
assert.deepEqual(lu, [0, 1, 2, -1, -1]);
const good = lineupScores(wild, false, "", mixed, lu, roles);
assert.equal(good.fit, 1);
const wrong = lineupScores(wild, false, "", mixed, [1, 2, 0, -1, -1], roles);
assert.ok(wrong.fit < good.fit && wrong.chem < good.chem);
// Aynı ülkeden yan yana oynayanlar kimyayı artırır.
const tr = (id: string, role: string): ItemRow => ({ ...it(id, role), nation: "Türkiye" });
const wrongFw = [0, 2, 3, 1, 4];
const plain = lineupScores(pitch, true, "1-2-1", team, wrongFw).chem;
const national = lineupScores(pitch, true, "1-2-1", team.map((x) => tr(x.id, x.role!)), wrongFw).chem;
assert.ok(national > plain);
console.log("lineup.ts: tamam");
