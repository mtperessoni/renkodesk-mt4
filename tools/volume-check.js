// Recomputes VolumeFlow (VFI), VolumeZone (VZO) and TickDelta from the bars in VolumeDump CSVs
// and compares them with the values the indicators produced in the terminal. Default inputs only.
// Usage: node volume-check.js [--m1 <Volume_SYMBOL_1.csv>] <Volume_SYMBOL_PERIOD.csv>...
// A time chart other than M1 needs the M1 dump of the same symbol for TickDelta.
const fs = require("fs");
const path = require("path");

const TOLERANCE = 1e-6;
const MASK32 = 0xffffffffn;

function load(file) {
  const lines = fs.readFileSync(file, "utf8").trim().split(/\r?\n/);
  const head = lines[0].split(",");
  const num = (x) => (x === "" ? null : Number(x));
  return lines.slice(1).map((line) => {
    const cell = line.split(",");
    const row = Object.fromEntries(head.map((h, i) => [h, cell[i]]));
    return {
      t: Number(row.time), o: +row.open, h: +row.high, l: +row.low, c: +row.close, v: +row.volume,
      rv: BigInt(row.realvol), flags: Number(row.flags),
      vfi: num(row.vfi), sig: num(row.signal), d: num(row.histup) ?? num(row.histdn),
      vzo: num(row.vzo), delta: num(row.delta), cum: num(row.cumdelta),
    };
  });
}

function vfiReference(bars) {
  const LENGTH = 130, COEF = 0.2, VCOEF = 2.5, VOL_LEN = 30, SIGNAL = 5;
  const n = bars.length;
  const tp = bars.map((b) => (b.h + b.l + b.c) / 3);
  const inter = tp.map((x, i) => (i > 0 ? Math.log(x) - Math.log(tp[i - 1]) : null));
  const flow = new Array(n).fill(null), vfi = new Array(n).fill(null), sig = new Array(n).fill(null);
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
    sig[i] = sig[i - 1] === null ? vfi[i] : a * vfi[i] + (1 - a) * sig[i - 1];
  }
  return bars.map((_, i) => (vfi[i] === null ? null : [vfi[i], sig[i], vfi[i] - sig[i]]));
}

function vzoReference(bars) {
  const LENGTH = 14, a = 2 / (LENGTH + 1);
  let se = null, ve = null;
  return bars.map((b, i) => {
    if (i < 1) return null;
    const p = bars[i - 1].c;
    const signed = b.c > p ? b.v : b.c < p ? -b.v : 0;
    se = se === null ? signed : a * signed + (1 - a) * se;
    ve = ve === null ? b.v : a * b.v + (1 - a) * ve;
    return i >= LENGTH && ve > 0 ? [(100 * se) / ve] : null;
  });
}

const candleBuy = (h, l, c, v) => (h > l ? Math.round((v * (c - l)) / (h - l)) : Math.floor(v / 2));

// Per bar [delta %, cumulative] from the builder's packed real_volume, the bar itself (M1),
// or the M1 candles inside each bar.
function deltaReference(bars, period, m1) {
  let raw;
  if (bars.some((b) => b.rv > 0n)) {
    if (!bars.some((b) => b.rv >> 32n > 0n)) return bars.map(() => null);
    raw = bars.map((b) => {
      const ticks = Number(b.rv & MASK32), buy = Number((b.rv >> 32n) & MASK32);
      return [2 * buy - ticks, ticks];
    });
  } else if (period === 1) {
    raw = bars.map((b) => [2 * candleBuy(b.h, b.l, b.c, b.v) - b.v, b.v]);
  } else {
    if (!m1) return undefined;
    let k = 0;
    raw = bars.map((b, i) => {
      const to = i + 1 < bars.length ? bars[i + 1].t : b.t + period * 60;
      if (b.t < m1[0].t || to > m1[m1.length - 1].t + 60) return undefined;
      while (k < m1.length && m1[k].t < b.t) k++;
      let buy = 0, vol = 0, n = 0;
      for (let j = k; j < m1.length && m1[j].t < to; j++, n++) {
        buy += candleBuy(m1[j].h, m1[j].l, m1[j].c, m1[j].v);
        vol += m1[j].v;
      }
      return n ? [2 * buy - vol, vol] : null;
    });
  }
  // The running total depends on where M1 history starts, so each bar's step is compared.
  return raw.map((x) => (x === undefined || x === null ? x : [x[1] > 0 ? (100 * x[0]) / x[1] : 0, x[0]]));
}

function compare(name, bars, ref, pick) {
  if (ref === undefined) return `${name} skipped (needs --m1)`;
  let compared = 0, emptyMismatch = 0, worst = 0, skipped = 0;
  bars.forEach((b, i) => {
    const want = ref[i];
    if (want === undefined) { skipped++; return; }
    const got = pick(b, i);
    if ((got[0] === null) !== (want === null)) { emptyMismatch++; return; }
    if (want === null) return;
    compared++;
    want.forEach((w, k) => (worst = Math.max(worst, Math.abs(got[k] - w))));
  });
  const ok = compared > 0 && emptyMismatch === 0 && worst <= TOLERANCE;
  if (!ok) failed = true;
  return `${name} ${compared} compared, empty mismatches ${emptyMismatch}, max diff ${worst.toExponential(2)}${skipped ? `, ${skipped} outside M1` : ""} ${ok ? "OK" : "FAIL"}`;
}

let failed = false;
const args = process.argv.slice(2);
const m1Index = args.indexOf("--m1");
const m1 = m1Index >= 0 ? load(args.splice(m1Index, 2)[1]) : null;
for (const file of args) {
  const bars = load(file);
  const period = Number(path.basename(file).match(/_(\d+)\.csv$/)[1]);
  const results = [
    compare("VFI", bars, vfiReference(bars), (b) => [b.vfi, b.sig, b.d]),
    compare("VZO", bars, vzoReference(bars), (b) => [b.vzo]),
    compare("delta", bars, deltaReference(bars, period, m1), (b, i) => [b.delta, b.cum === null ? null : b.cum - (i > 0 && bars[i - 1].cum !== null ? bars[i - 1].cum : 0)]),
  ];
  console.log(`${path.basename(file)} (${bars.length} bars)\n   ${results.join("\n   ")}`);
}
process.exit(failed ? 1 : 0);
