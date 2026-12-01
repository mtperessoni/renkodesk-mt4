// Recomputes the Volume Flow Indicator from the bars in a VolumeFlowDump CSV and compares it
// with the values VolumeFlow.mq4 produced in the terminal. Default inputs only.
// Usage: node vfi-check.js <VolumeFlow_SYMBOL_PERIOD.csv>...
const fs = require("fs");

const LENGTH = 130, COEF = 0.2, VCOEF = 2.5, VOL_LEN = 30, SIGNAL = 5, TOLERANCE = 1e-6;

function reference(bars) {
  const n = bars.length;
  const tp = bars.map((b) => (b.h + b.l + b.c) / 3);
  const inter = tp.map((x, i) => (i > 0 ? Math.log(x) - Math.log(tp[i - 1]) : null));
  const flow = new Array(n).fill(null);
  const vfi = new Array(n).fill(null);
  const signal = new Array(n).fill(null);
  const firstFlow = Math.max(VOL_LEN, LENGTH);
  for (let i = firstFlow; i < n; i++) {
    let vave = 0;
    for (let k = i - LENGTH; k < i; k++) vave += bars[k].v;
    vave /= LENGTH;
    const win = inter.slice(i - VOL_LEN + 1, i + 1);
    const mean = win.reduce((a, x) => a + x, 0) / VOL_LEN;
    const sd = Math.sqrt(win.reduce((a, x) => a + (x - mean) ** 2, 0) / VOL_LEN);
    const cutoff = COEF * sd * bars[i].c;
    const vc = Math.min(bars[i].v, vave * VCOEF);
    const mf = tp[i] - tp[i - 1];
    flow[i] = mf > cutoff ? vc : mf < -cutoff ? -vc : 0;
    if (i < firstFlow + LENGTH - 1 || vave <= 0) continue;
    let sum = 0;
    for (let k = i - LENGTH + 1; k <= i; k++) sum += flow[k];
    vfi[i] = sum / vave;
    const a = 2 / (SIGNAL + 1);
    signal[i] = signal[i - 1] === null ? vfi[i] : a * vfi[i] + (1 - a) * signal[i - 1];
  }
  return { vfi, signal };
}

let failed = false;
for (const file of process.argv.slice(2)) {
  const rows = fs.readFileSync(file, "utf8").trim().split(/\r?\n/).slice(1).map((l) => l.split(","));
  const num = (x) => (x === "" ? null : Number(x));
  const bars = rows.map((r) => ({ o: +r[1], h: +r[2], l: +r[3], c: +r[4], v: +r[5], vfi: num(r[6]), sig: num(r[7]), d: num(r[8]) ?? num(r[9]) }));
  const ref = reference(bars);
  let compared = 0, emptyMismatch = 0, worst = 0;
  bars.forEach((b, i) => {
    if ((b.vfi === null) !== (ref.vfi[i] === null)) { emptyMismatch++; return; }
    if (b.vfi === null) return;
    compared++;
    const d = ref.vfi[i] - ref.signal[i];
    worst = Math.max(worst, Math.abs(b.vfi - ref.vfi[i]), Math.abs(b.sig - ref.signal[i]), Math.abs(b.d - d));
  });
  const ok = compared > 0 && emptyMismatch === 0 && worst <= TOLERANCE;
  if (!ok) failed = true;
  const last = bars[bars.length - 1];
  console.log(`${file}: ${bars.length} bars, ${compared} values compared, warm-up mismatches ${emptyMismatch}, max difference ${worst.toExponential(2)} -> ${ok ? "OK" : "FAIL"}; last VFI ${last.vfi}`);
}
process.exit(failed ? 1 : 0);
