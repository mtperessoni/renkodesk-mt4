// Per symbol and setup layer from MeanRenkoStudy_trades.csv: trades, mean gross pips, standard
// deviation, t, net result at several costs, median and 90th percentile; then all symbols pooled.
// Usage: node trade-stats.js <MQL4\Files\MeanRenkoStudy_trades.csv>
// A few huge trades with a wide standard deviation usually mean a history hole: check m1-holes.js.
const fs = require("fs");
const rows = fs.readFileSync(process.argv[2], "utf8").trim().split(/\r?\n/).slice(1).map((l) => l.split(","));
const COSTS = [0.3, 0.6, 1.0, 1.5];
const stats = (x) => {
  const n = x.length, mean = x.reduce((a, b) => a + b, 0) / n;
  const sd = Math.sqrt(x.reduce((a, b) => a + (b - mean) ** 2, 0) / (n - 1));
  return { n, mean, sd, t: (mean / sd) * Math.sqrt(n) };
};
const groups = {}, pooled = {};
for (const c of rows) (groups[`${c[0]} L${c[2]}`] ||= []).push(Number(c[8]));
console.log("symbol layer      n   gross    sd     t " + COSTS.map((c) => `net@${c}`.padStart(8)).join("") + "   med   p90");
for (const [key, x] of Object.entries(groups)) {
  const s = stats(x), sorted = [...x].sort((a, b) => a - b);
  console.log(key.padEnd(12), String(s.n).padStart(6), s.mean.toFixed(2).padStart(7), s.sd.toFixed(2).padStart(5), s.t.toFixed(2).padStart(5),
    COSTS.map((c) => ((s.mean - c) * s.n).toFixed(0).padStart(8)).join(""),
    sorted[s.n >> 1].toFixed(1).padStart(5), sorted[Math.floor(s.n * 0.9)].toFixed(1).padStart(5));
  (pooled[key.split(" ")[1]] ||= []).push(...x);
}
for (const [layer, x] of Object.entries(pooled)) {
  const s = stats(x);
  console.log(`all ${layer}: ${s.n} trades, gross ${s.mean.toFixed(2)} pips, t ${s.t.toFixed(2)}`);
}
