// Lists holes in M1 history files: gaps over 4 hours that are not a weekend.
// Usage: node m1-holes.js <history folder>/EURUSD1.hst ...
// Run it before any backtest: a hole makes the builder bridge weeks with one price jump.
const fs = require("fs");
for (const file of process.argv.slice(2)) {
  const buf = fs.readFileSync(file);
  const count = (buf.length - 148) / 60;
  const at = (i) => Number(buf.readBigInt64LE(148 + i * 60));
  const iso = (t) => new Date(t * 1000).toISOString().slice(0, 16);
  console.log(`${file.split(/[\\/]/).pop()}: ${count} bars, ${iso(at(0))} .. ${iso(at(count - 1))}`);
  for (let i = 1; i < count; i++) {
    const prev = at(i - 1), t = at(i), span = t - prev;
    const weekend = new Date(prev * 1000).getUTCDay() === 5 && span < 3 * 86400;
    if (span > 4 * 3600 && !weekend) console.log(`   hole ${iso(prev)} -> ${iso(t)} (${(span / 86400).toFixed(1)} days)`);
  }
}
