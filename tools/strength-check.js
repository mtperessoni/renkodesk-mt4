// Recomputes the CurrencyStudy from its rows file and compares every number with the summary the
// script wrote: moves, scores, breadth, bias, filters, rank, shortlist, activity and direction.
// Usage: node tools/strength-check.js <CurrencyStudy_rows.csv> <CurrencyStudy_summary.csv>
'use strict';
const fs = require('fs');

const [rowsPath, sumPath] = process.argv.slice(2);
if (!rowsPath || !sumPath) {
  console.error('usage: node tools/strength-check.js <rows.csv> <summary.csv>');
  process.exit(2);
}

const CCY = ['USD', 'EUR', 'GBP', 'JPY', 'CHF', 'AUD', 'NZD', 'CAD'];
const PEERS = 7;
const EMPTY = 2147483647;
const NAMES = [
  'range in recent H1 ATRs (14 bars)',
  "range in the pair's normal H1 ATR (120 bars)",
  'range per unit of cost',
  'efficiency (net move / path)',
];
const VARIANTS = [
  "5-day strength gap",
  "today's strength gap",
  'both agree + breadth (bias)',
  'shortlist: bias + filters + top by activity',
];

const lines = fs.readFileSync(rowsPath, 'utf8').split(/\r?\n/).filter(Boolean);
const settings = Object.fromEntries(
  lines[0].replace(/^#\s*/, '').split(/\s+/).map((kv) => kv.split('=')).map(([k, v]) => [k, Number(v)]),
);
const cols = lines[1].split(',');
const num = (v) => (v === '' ? null : Number(v));
const byDecision = new Map();
for (const line of lines.slice(2)) {
  const cells = line.split(',');
  const row = Object.fromEntries(cols.map((c, i) => [c, c === 'pair' ? cells[i] : num(cells[i])]));
  if (!byDecision.has(row.decision)) byDecision.set(row.decision, []);
  byDecision.get(row.decision).push(row);
}

let failures = 0;
const near = (name, got, want, tol) => {
  if (Math.abs(got - want) <= tol) return;
  failures++;
  if (failures <= 20) console.log(`FAIL ${name}: got ${got}, want ${want}`);
};

function scores(rows, key) {
  const score = Array(8).fill(0);
  const used = Array(8).fill(0);
  const breadth = Array(8).fill(0);
  for (const r of rows) {
    const b = CCY.indexOf(r.pair.slice(0, 3));
    const q = CCY.indexOf(r.pair.slice(3, 6));
    score[b] += r[key];
    score[q] -= r[key];
    used[b]++;
    used[q]++;
    if (r[key] > 0) breadth[b]++;
    if (r[key] < 0) breadth[q]++;
  }
  return { score: score.map((s, c) => (used[c] ? s / used[c] : null)), breadth };
}

function bias(r, s5, st, minBreadth) {
  const b = CCY.indexOf(r.pair.slice(0, 3));
  const q = CCY.indexOf(r.pair.slice(3, 6));
  if ([s5.score[b], s5.score[q], st.score[b], st.score[q]].includes(null)) return 0;
  const gap5 = s5.score[b] - s5.score[q];
  const gapToday = st.score[b] - st.score[q];
  if (gap5 > 0 && gapToday > 0 && st.breadth[b] >= minBreadth && st.breadth[q] <= PEERS - minBreadth) return 1;
  if (gap5 < 0 && gapToday < 0 && st.breadth[q] >= minBreadth && st.breadth[b] <= PEERS - minBreadth) return -1;
  return 0;
}

const RANKINGS = ['ATR ratio vs 120 bars', 'ATR ratio vs same hours 10 days', 'ATR ratio vs same hours 20 days'];
const SESSION_KEY = [null, 'atrSession10', 'atrSession20'];
const GROUPS = ['all decisions', 'Asia (before 09)', 'London (09-14)', 'New York (15 on)'];
const MEASURE_KEYS = ['fwdRange', 'fwdRangeLong', 'fwdRangeCost', 'fwdEfficiency'];
const newLift = () => ({ decisions: 0, wins: 0, top: 0, all: 0, diff: 0, diffSq: 0 });
const addLift = (l, top, all) => {
  l.decisions++;
  l.top += top;
  l.all += all;
  l.diff += top - all;
  l.diffSq += (top - all) ** 2;
  if (top > all + 1e-9) l.wins++;
};
const rl = RANKINGS.map(() => GROUPS.map(() => NAMES.map(newLift)));
const vs = RANKINGS.map(() => GROUPS.map(() => NAMES.map(newLift)));
const group = (decision) => {
  const h = new Date(decision * 1000).getUTCHours();
  return h < 9 ? 1 : h < 15 ? 2 : 3;
};

const sign = (v) => (v > 0 ? 1 : v < 0 ? -1 : 0);
const lift = NAMES.map(() => ({ decisions: 0, wins: 0, top: 0, all: 0, diff: 0, diffSq: 0 }));
const series = VARIANTS.map(() => ({ decisions: 0, trades: 0, hits: 0, atr: 0, gross: 0, net: 0, mean: 0, meanSq: 0 }));
const K = settings.shortlist;
let decisions = 0;

for (const [decision, rows] of byDecision) {
  if (rows.length < 24) continue;
  for (const r of rows) {
    near(`${decision} ${r.pair} move5`, (r.price - r.c5) / r.atrD1, r.move5, 1e-4);
    near(`${decision} ${r.pair} moveToday`, (r.price - r.dayOpen) / r.atrD1, r.moveToday, 1e-4);
  }
  const s5 = scores(rows, 'move5');
  const st = scores(rows, 'moveToday');
  for (const r of rows) {
    const want = bias(r, s5, st, settings.breadth);
    near(`${decision} ${r.pair} bias`, r.bias, want, 0);
    const rank = r.efficiency === EMPTY || r.atrRatio === EMPTY ? 0 : r.efficiency * r.atrRatio;
    near(`${decision} ${r.pair} rank`, r.rank, rank, 1e-6);
    const pass = want !== 0 && r.adrUsed !== EMPTY && r.adrUsed <= settings.maxAdrUsed + 1e-12 &&
      r.brickPips > 0 && r.costPips / r.brickPips <= settings.maxCostBrick + 1e-12;
    near(`${decision} ${r.pair} pass`, r.pass, pass ? 1 : 0, 0);
  }
  const live = rows.filter((r) => r.fwdPips !== null);
  if (live.length < K * 2) continue;
  if (live.some((r) => r.atrSession10 === EMPTY || r.atrSession20 === EMPTY)) continue;
  decisions++;

  const tops = RANKINGS.map((_, ri) => {
    const key = (r) => (ri === 0 ? r.rank : r.efficiency === EMPTY || r[SESSION_KEY[ri]] === EMPTY ? 0 : r.efficiency * r[SESSION_KEY[ri]]);
    const ord = [...live].sort((a, b) => key(b) - key(a));
    return MEASURE_KEYS.map((m) => ({
      top: ord.slice(0, K).reduce((s, r) => s + r[m], 0) / K,
      all: ord.reduce((s, r) => s + r[m], 0) / ord.length,
    }));
  });
  for (const gi of [0, group(decision)]) {
    RANKINGS.forEach((_, ri) => MEASURE_KEYS.forEach((_, mi) => {
      addLift(rl[ri][gi][mi], tops[ri][mi].top, tops[ri][mi].all);
      if (ri > 0) addLift(vs[ri][gi][mi], tops[ri][mi].top, tops[0][mi].top);
    }));
  }

  live.sort((a, b) => b.rank - a.rank);

  const measures = ['fwdRange', 'fwdRangeLong', 'fwdRangeCost', 'fwdEfficiency'];
  measures.forEach((m, i) => {
    const all = live.reduce((s, r) => s + r[m], 0) / live.length;
    const top = live.slice(0, K).reduce((s, r) => s + r[m], 0) / K;
    const l = lift[i];
    l.decisions++;
    l.top += top;
    l.all += all;
    l.diff += top - all;
    l.diffSq += (top - all) ** 2;
    if (top > all + 1e-9) l.wins++;
  });

  VARIANTS.forEach((_, v) => {
    const trades = [];
    for (const r of live) {
      const b = CCY.indexOf(r.pair.slice(0, 3));
      const q = CCY.indexOf(r.pair.slice(3, 6));
      let d = 0;
      if (v === 0) d = sign(s5.score[b] - s5.score[q]);
      if (v === 1) d = sign(st.score[b] - st.score[q]);
      if (v === 2) d = r.bias;
      if (v === 3) d = r.pass && trades.length < K ? r.bias : 0;
      if (d === 0) continue;
      const gross = d * r.fwdPips;
      trades.push({ atr: (d * r.fwdPips) / r.atrH1, gross, net: gross - r.costPips });
    }
    if (!trades.length) return;
    const s = series[v];
    const mean = trades.reduce((a, t) => a + t.atr, 0) / trades.length;
    s.decisions++;
    s.trades += trades.length;
    s.hits += trades.filter((t) => t.gross > 0).length;
    s.atr += trades.reduce((a, t) => a + t.atr, 0);
    s.gross += trades.reduce((a, t) => a + t.gross, 0);
    s.net += trades.reduce((a, t) => a + t.net, 0);
    s.mean += mean;
    s.meanSq += mean * mean;
  });
}

const tStat = (n, sum, sumSq) => {
  if (n < 2) return 0;
  const m = sum / n;
  const sd = Math.sqrt(Math.max(0, (sumSq - n * m * m) / (n - 1)));
  return sd > 0 ? (m / sd) * Math.sqrt(n) : 0;
};

const summary = new Map(
  fs.readFileSync(sumPath, 'utf8').split(/\r?\n/).filter(Boolean).slice(1).map((l) => {
    const c = l.split(',');
    return [c[0], c.slice(1).map(Number)];
  }),
);
const want = (name) => {
  if (!summary.has(name)) {
    failures++;
    console.log(`FAIL summary row missing: ${name}`);
    return null;
  }
  return summary.get(name);
};

NAMES.forEach((name, i) => {
  const w = want(name);
  if (!w) return;
  const l = lift[i];
  near(`${name} decisions`, l.decisions, w[0], 0);
  near(`${name} wins`, l.wins, w[1], 0);
  near(`${name} top`, l.top / l.decisions, w[3], 1e-4);
  near(`${name} all`, l.all / l.decisions, w[4], 1e-4);
  near(`${name} t`, tStat(l.decisions, l.diff, l.diffSq), w[6], 1e-3);
});
VARIANTS.forEach((name, v) => {
  const w = want(name);
  if (!w) return;
  const s = series[v];
  const tr = Math.max(s.trades, 1);
  near(`${name} decisions`, s.decisions, w[0], 0);
  near(`${name} trades`, s.trades, w[1], 0);
  near(`${name} hits`, s.hits, w[2], 0);
  near(`${name} ATRs/trade`, s.atr / tr, w[3], 1e-4);
  near(`${name} gross/trade`, s.gross / tr, w[4], 1e-3);
  near(`${name} net/trade`, s.net / tr, w[5], 1e-3);
  near(`${name} t`, tStat(s.decisions, s.mean, s.meanSq), w[6], 1e-3);
});

RANKINGS.forEach((rname, ri) => GROUPS.forEach((gname, gi) => NAMES.forEach((mname, mi) => {
  const check = (key, l) => {
    if (l.decisions < 2) return;
    const w = want(key);
    if (!w) return;
    near(`${key} decisions`, l.decisions, w[0], 0);
    near(`${key} wins`, l.wins, w[1], 0);
    near(`${key} top`, l.top / l.decisions, w[3], 1e-4);
    near(`${key} all`, l.all / l.decisions, w[4], 1e-4);
    near(`${key} t`, tStat(l.decisions, l.diff, l.diffSq), w[6], 1e-3);
  };
  const key = `${rname} | ${gname} | ${mname}`;
  check(key, rl[ri][gi][mi]);
  if (ri > 0) check(`vs panel | ${key}`, vs[ri][gi][mi]);
})));

console.log(`decisions ${decisions}, rows ${lines.length - 2}`);
for (const [i, name] of NAMES.entries()) {
  const l = lift[i];
  console.log(`  ${name}: top ${(l.top / l.decisions).toFixed(3)} all ${(l.all / l.decisions).toFixed(3)}`);
}
for (const [v, name] of VARIANTS.entries()) {
  const s = series[v];
  console.log(`  ${name}: ${s.trades} trades, net/tr ${(s.net / Math.max(s.trades, 1)).toFixed(2)}, t ${tStat(s.decisions, s.mean, s.meanSq).toFixed(2)}`);
}
console.log(failures ? `strength-check: ${failures} mismatches` : 'strength-check: all numbers match');
process.exit(failures ? 1 : 0);
