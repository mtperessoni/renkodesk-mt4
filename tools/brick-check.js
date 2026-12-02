// Checks every closed brick of our .hst files against the rules of their brick type (header
// field 8: 0 Mean Renko, 1 classic Renko): body of one brick, open on the grid, open where the
// rules put it after the previous brick, and wicks only on the side opposite the close.
// Usage: node brick-check.js <file.hst>...   (names are read from MT4_HISTORY)
const { history } = require("./hst");

let failed = false;
for (const name of process.argv.slice(2)) {
  const f = history(name);
  const brick = f.unused[1];
  const type = f.unused[8];
  const pts = 10 ** f.digits;
  const bars = f.bars.slice(0, -1).map((x) => ({
    o: Math.round(x.o * pts), h: Math.round(x.h * pts), l: Math.round(x.l * pts), c: Math.round(x.c * pts),
  }));
  const errors = [];
  let ups = 0;
  let reversals = 0;
  bars.forEach((b, i) => {
    const up = b.c > b.o;
    if (up) ups++;
    if (Math.abs(b.c - b.o) !== brick) errors.push(`${i}: body ${b.c - b.o}`);
    if (b.o % (type === 1 ? brick : brick / 2) !== 0) errors.push(`${i}: open ${b.o} off the grid`);
    if (up ? b.h !== b.c || b.l > b.o : b.l !== b.c || b.h < b.o) errors.push(`${i}: wick on the close side`);
    if (i === 0) return;
    const p = bars[i - 1];
    const pUp = p.c > p.o;
    if (pUp !== up) reversals++;
    const want = type === 1 ? (pUp === up ? p.c : p.o) : (p.o + p.c) / 2;
    if (b.o !== want) errors.push(`${i}: open ${b.o}, rules give ${want}`);
  });
  if (errors.length) failed = true;
  console.log(`${name}: type ${type === 1 ? "classic" : "mean"}, brick ${brick} points, ${bars.length} closed, ${ups} up, ${reversals} reversals, ${errors.length} errors`);
  for (const e of errors.slice(0, 5)) console.log("  ", e);
}
process.exit(failed ? 1 : 0);
