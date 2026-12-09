// Exploratory probe, not a backtest: does a GMMA regime say more about the next bricks than EMA 14/21?
// Reads every renko file of offline period 63 or 64 in MT4_HISTORY. Move = close[i+H] - close[i] in
// bricks, signed by the reading's side. No costs, entry at the brick's close (optimistic),
// overlapping windows. Usage: node tools/gmma-probe.js [H]   (default H = 5)
const fs = require("fs");
const path = require("path");
const { read, historyDir } = require("./hst.js");

const H = Number(process.argv[2] || 5);
const SHORT = [3, 5, 8, 10, 12, 15], LONG = [30, 35, 40, 45, 50, 60];
const dir = historyDir();
const emaSeries = (c, n) => { const a = 2 / (n + 1), o = [c[0]]; for (let i = 1; i < c.length; i++) o.push(a * c[i] + (1 - a) * o[i - 1]); return o; };
const READINGS = {
  A: "EMA14 vs EMA21 (current context)",
  B: "GMMA groups fully separated",
  C: "GMMA groups intertwined (side of EMA14/21)",
  D: "separated + long group widening over 3 bricks",
  E: "separated + long group narrowing",
  F: "separated + price back inside short group (pullback)",
};
const acc = {}, perFile = [];
const add = (store, k, m) => { const s = (store[k] ??= { n: 0, sum: 0, sq: 0, win: 0 }); s.n++; s.sum += m; s.sq += m * m; if (m > 0) s.win++; };

for (const f of fs.readdirSync(dir).filter((n) => /6[34]\.hst$/.test(n))) {
  const { bars } = read(path.join(dir, f));
  if (bars.length < 300) continue;
  const c = bars.map((b) => b.c);
  const brick = bars.reduce((a, b) => a + Math.abs(b.c - b.o), 0) / bars.length;
  const e14 = emaSeries(c, 14), e21 = emaSeries(c, 21);
  const S = SHORT.map((n) => emaSeries(c, n)), L = LONG.map((n) => emaSeries(c, n));
  const width = (i) => (Math.max(...L.map((e) => e[i])) - Math.min(...L.map((e) => e[i]))) / brick;
  const local = {};
  const put = (k, m) => { add(acc, k, m); add(local, k, m); };
  for (let i = 120; i + H < bars.length; i++) {
    const fwd = (c[i + H] - c[i]) / brick;
    const sMin = Math.min(...S.map((e) => e[i])), sMax = Math.max(...S.map((e) => e[i]));
    const lMin = Math.min(...L.map((e) => e[i])), lMax = Math.max(...L.map((e) => e[i]));
    const side14 = Math.sign(e14[i] - e21[i]);
    const gSide = sMin > lMax ? 1 : sMax < lMin ? -1 : 0;
    put("A", side14 * fwd);
    if (gSide) put("B", gSide * fwd);
    else put("C", side14 * fwd);
    if (gSide && width(i) > width(i - 3)) put("D", gSide * fwd);
    if (gSide && width(i) <= width(i - 3)) put("E", gSide * fwd);
    const inside = gSide === 1 ? c[i] < sMax && c[i] > lMax : gSide === -1 ? c[i] > sMin && c[i] < lMin : false;
    if (inside) put("F", gSide * fwd);
  }
  perFile.push([f, bars.length, local]);
}

console.log(`Forward move over ${H} bricks, in bricks, signed by the reading (positive = the reading was right)\n`);
console.log("reading".padEnd(56), "n".padStart(7), "mean".padStart(7), "t*".padStart(6), "right%".padStart(7));
for (const k of Object.keys(READINGS)) {
  const s = acc[k];
  if (!s) continue;
  const mean = s.sum / s.n, sd = Math.sqrt(s.sq / s.n - mean * mean);
  const t = mean / (sd / Math.sqrt(s.n)) / Math.sqrt(H);
  console.log(`${k}  ${READINGS[k]}`.padEnd(56), String(s.n).padStart(7), mean.toFixed(3).padStart(7), t.toFixed(2).padStart(6), (100 * s.win / s.n).toFixed(1).padStart(7));
}
console.log(`\n* t divided by sqrt(${H}) for overlapping windows, as in the backtest study.\n\nPer file, mean of A / B / D / F:`);
for (const [f, n, l] of perFile) {
  const m = (k) => (l[k] ? (l[k].sum / l[k].n).toFixed(2) : "-").padStart(6);
  console.log(f.padEnd(14), String(n).padStart(6), "bricks", m("A"), m("B"), m("D"), m("F"));
}
