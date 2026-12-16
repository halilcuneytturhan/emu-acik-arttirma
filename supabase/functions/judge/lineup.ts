// Kadro dizilişi, mevki uyumu ve kimya/ekosistem: lib/game/lineup.dart ile
// birebir aynı. Hakem (yapay zekâ) eşyaları puanlar; dizilişin etkisi bu
// deterministik çarpanlarla sunucuda uygulanır (cihazdaki yerel hakemle aynı).

import type { CategoryRow, ItemRow, Verdict } from "./judge_core.ts";

const SLOTS = 5;
const FOOTBALL = new Set(["GK", "CB", "FB", "DM", "CM", "AM", "W", "FW"]);
type Fit = Record<string, number>;
const fwFit: Fit = { FW: 1, W: .75, AM: .7, CM: .45, DM: .3, FB: .25, CB: .2, GK: 0 };
const wFit: Fit = { W: 1, AM: .9, FB: .85, CM: .8, FW: .7, DM: .6, CB: .4, GK: 0 };
const cmFit: Fit = { CM: 1, AM: .9, DM: .9, W: .7, FB: .6, FW: .55, CB: .5, GK: 0 };
const cbFit: Fit = { CB: 1, FB: .9, DM: .9, CM: .6, AM: .35, W: .35, FW: .2, GK: .1 };
const gkFit: Fit = { GK: 1, CB: .1, FB: .1, DM: .1, CM: .1, AM: .1, W: .1, FW: .1 };
type Pair = [number, number];
const FORMATIONS: Record<string, { fits: Fit[]; links: Pair[] }> = {
  "1-2-1": { fits: [fwFit, wFit, wFit, cbFit, gkFit], links: [[0, 1], [0, 2], [1, 3], [2, 3], [3, 4], [1, 2]] },
  "2-1-1": { fits: [fwFit, cmFit, cbFit, cbFit, gkFit], links: [[0, 1], [1, 2], [1, 3], [2, 3], [2, 4], [3, 4]] },
  "1-1-2": { fits: [fwFit, fwFit, cmFit, cbFit, gkFit], links: [[0, 1], [0, 2], [1, 2], [2, 3], [3, 4]] },
  "2-2": { fits: [fwFit, fwFit, cbFit, cbFit, gkFit], links: [[0, 1], [0, 2], [1, 3], [2, 3], [2, 4], [3, 4]] },
  "3-1": { fits: [fwFit, cbFit, cbFit, cbFit, gkFit], links: [[0, 1], [0, 3], [0, 2], [1, 2], [2, 3], [2, 4]] },
  "1-3": { fits: [wFit, cmFit, wFit, cbFit, gkFit], links: [[0, 1], [1, 2], [0, 3], [1, 3], [2, 3], [3, 4]] },
};
const ring: Pair[] = [[0, 1], [0, 2], [1, 3], [2, 4], [3, 4]];
const chain: Pair[] = [[0, 1], [1, 2], [2, 3], [3, 4]];
const LAYOUT_PAIRS: Record<string, Pair[]> = {
  ocean: chain,
  sky: [[0, 1], [0, 2], [1, 3], [2, 4], [1, 2]],
  space: [[0, 1], [0, 2], [0, 3], [0, 4]],
  stage: ring,
  garage: [[0, 2], [1, 2], [2, 3], [2, 4], [0, 1], [3, 4]],
  map: chain,
  kingdom: [[0, 1], [0, 2], [0, 3], [0, 4], [3, 4]],
};
for (const a of ["city", "house", "gameroom"]) LAYOUT_PAIRS[a] = LAYOUT_PAIRS.garage;
for (const a of ["realm", "haunted"]) LAYOUT_PAIRS[a] = LAYOUT_PAIRS.kingdom;

const arenaOf = (c: CategoryRow) => String((c.meta as any)?.arena ?? "");

export function isPositional(c: CategoryRow, items: ItemRow[]): boolean {
  return arenaOf(c) === "pitch" && items.length > 0 && items.every((i) => FOOTBALL.has(i.role ?? ""));
}
const SPORT_KEYS = ["basket", "volley", "tennis", "boxing", "mma", "combat", "wrestl", "judo", "taekwondo", "athlet", "olympic", "motor", "swim"];
/** Uyum yalnız spor kategorilerinde aranır (lineup.dart hasChemistry ile aynı). */
export function hasChemistry(c: CategoryRow): boolean {
  const a = arenaOf(c);
  return a === "pitch" || a === "tournament" || (a === "team" && SPORT_KEYS.some((k) => c.id.includes(k)));
}
export const isPack = (c: CategoryRow, pos: boolean) => !pos && ["wild", "ocean", "sky"].includes(arenaOf(c));

export const NATION_BONUS = 0.15;
export const JOKER_FIT = 0.85, OFF_ROLE_FIT = 0.45;

/** Futbol dışı yuva türleri (lineup.dart slotRoles ile aynı): en sık 4 tür,
 *  eşitlikte ada göre; az türlüde en sık olan tekrar eder; sonda Joker. */
export function slotRoles(catRoles: (string | null)[]): (string | null)[] {
  const count = new Map<string, number>();
  for (const r of catRoles) if (r != null) count.set(r, (count.get(r) ?? 0) + 1);
  const roles = [...count.keys()].sort((a, b) => {
    const d = count.get(b)! - count.get(a)!;
    return d !== 0 ? d : a < b ? -1 : a > b ? 1 : 0;
  });
  if (!roles.length) return new Array(SLOTS).fill(null);
  const out: (string | null)[] = roles.slice(0, SLOTS - 1);
  for (let k = 0; out.length < SLOTS - 1; k++) out.push(roles[k % roles.length]);
  return [...out, null];
}

let currentSlots: (string | null)[] = new Array(SLOTS).fill(null);

function slotFit(pos: boolean, f: string, item: ItemRow, slot: number): number {
  if (!pos) {
    const want = currentSlots[slot];
    if (want == null) return JOKER_FIT;
    return item.role === want ? 1 : OFF_ROLE_FIT;
  }
  return (FORMATIONS[f] ?? FORMATIONS["1-2-1"]).fits[slot][item.role ?? ""] ?? .5;
}

export function resolveLineup(pos: boolean, f: string, picks: ItemRow[], manual?: number[] | null, catRoles?: (string | null)[]): number[] {
  if (catRoles) currentSlots = slotRoles(catRoles);
  const out = new Array(SLOTS).fill(-1);
  const used = new Set<number>();
  if (manual && manual.length === SLOTS) {
    for (let s = 0; s < SLOTS; s++) {
      const p = manual[s];
      if (Number.isInteger(p) && p >= 0 && p < picks.length && !used.has(p)) {
        out[s] = p;
        used.add(p);
      }
    }
  }
  for (let p = 0; p < picks.length; p++) {
    if (used.has(p)) continue;
    let best = -1, bestFit = -1;
    for (let s = 0; s < SLOTS; s++) {
      if (out[s] !== -1) continue;
      const v = slotFit(pos, f, picks[p], s);
      if (v > bestFit + 1e-9) { best = s; bestFit = v; }
    }
    if (best === -1) break;
    out[best] = p;
    used.add(p);
  }
  return out;
}

function bestStat(c: CategoryRow, i: ItemRow): string | null {
  let best: string | null = null, v = -1;
  for (const cr of c.criteria) {
    if (cr.computed) continue;
    const s = i.scores?.[cr.key] ?? 5;
    if (s > v) { v = s; best = cr.key; }
  }
  return best;
}
const role = (i: ItemRow) => i.role ?? i.id;
function packBond(c: CategoryRow, a: ItemRow, b: ItemRow): number {
  return 0.6 * (role(a) !== role(b) ? 1 : 0.35) + 0.4 * (bestStat(c, a) !== bestStat(c, b) ? 1 : 0.4);
}

/** Mevki uyumu (0..1) ve kimya/uyum (0..10). */
export function lineupScores(c: CategoryRow, pos: boolean, f: string, picks: ItemRow[], lineup: number[], catRoles?: (string | null)[]) {
  if (catRoles) currentSlots = slotRoles(catRoles);
  const at = lineup.map((p) => (p >= 0 && p < picks.length ? picks[p] : null));
  let fit = 1;
  if (picks.length) {
    let sum = 0, n = 0;
    at.forEach((it, s) => { if (it) { sum += slotFit(pos, f, it, s); n++; } });
    fit = n ? sum / n : 1;
  }
  const pairs = pos ? (FORMATIONS[f] ?? FORMATIONS["1-2-1"]).links : (LAYOUT_PAIRS[arenaOf(c)] ?? ring);
  const links: number[] = [];
  for (const [a, b] of pairs) {
    const x = at[a], y = at[b];
    if (!x || !y) continue;
    if (pos) {
      const fa = slotFit(pos, f, x, a), fb = slotFit(pos, f, y, b);
      const nation = x.nation != null && x.nation === y.nation ? NATION_BONUS : 0;
      links.push(Math.min(1, Math.max(0, 0.65 * Math.min(fa, fb) + 0.35 * (fa + fb) / 2 + nation)));
    } else {
      const fa = slotFit(pos, f, x, a), fb = slotFit(pos, f, y, b);
      const place = 0.65 * Math.min(fa, fb) + 0.35 * (fa + fb) / 2;
      links.push(Math.min(1, Math.max(0, 0.5 * place + 0.5 * packBond(c, x, y))));
    }
  }
  const chem = links.length ? Math.min(10, Math.max(0, links.reduce((s, v) => s + v, 0) / links.length * 10)) : 10;
  return { fit, chem };
}

const r1 = (v: number) => Math.round(v * 10) / 10;

/** Yapay zekâ puanlarına diziliş çarpanlarını uygular, toplamı ve kazananı
 *  yeniden hesaplar (evaluator.dart ile aynı formüller). */
export function applyLineup(
  c: CategoryRow,
  v: Verdict,
  teams: ItemRow[][],
  arrangement: { lineup?: number[] | null; formation?: string | null }[],
  catRoles: (string | null)[],
): Verdict {
  const all = teams.flat();
  const pos = isPositional(c, all);
  const pack = isPack(c, pos);
  if (!hasChemistry(c)) return v;
  const out = v.teams.map((t) => {
    const picks = teams[t.team] ?? [];
    const f = pos ? (arrangement[t.team]?.formation ?? "1-2-1") : "1-2-1";
    const lu = resolveLineup(pos, f, picks, arrangement[t.team]?.lineup, catRoles);
    const { fit, chem } = lineupScores(c, pos, f, picks, lu, catRoles);
    const crit: Record<string, number> = {};
    let total = 0;
    for (const cr of c.criteria) {
      let x = t.criteria[cr.key] ?? 0;
      if (fit < 1) x = r1(x * (cr.computed ? 0.4 + 0.6 * fit : 0.7 + 0.3 * fit));
      if (chem < 10) x = r1(x * (0.88 + 0.012 * chem));
      crit[cr.key] = x;
      total += Math.min(10, Math.max(0, x)) * cr.weight * 10;
    }
    const weakness = fit < 0.8
      ? (pos ? "Bazı oyuncular mevkisi dışında oynuyor." : "Bazı seçimler kendi yuvasında değil.")
      : chem < 7
      ? (pos
        ? "Takım kimyası zayıf: yan yana oynayanlar uyumsuz."
        : pack
        ? "Ekosistem dengesiz: yan yana aynı türden ya da aynı güçte hayvanlar var."
        : "Uyum zayıf: yan yana duranlar birbirini tamamlamıyor.")
      : t.weakness;
    return { ...t, criteria: crit, total: r1(total), weakness };
  });
  const best = Math.max(...out.map((s) => s.total));
  let top = out.filter((s) => Math.abs(s.total - best) < 0.05);
  let tieBrokenBy: string | null = null;
  if (top.length > 1) {
    const p = c.primary_criterion;
    const bp = Math.max(...top.map((s) => s.criteria[p] ?? 0));
    top = top.filter((s) => Math.abs((s.criteria[p] ?? 0) - bp) < 0.05);
    tieBrokenBy = c.criteria.find((x) => x.key === p)?.label ?? p;
  }
  return { ...v, teams: out, winners: top.map((s) => s.team).sort((a, b) => a - b), tieBrokenBy };
}
