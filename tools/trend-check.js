// Recomputes TrendMA, VwapVwma and TrendHisto from the bars in TrendDump CSVs and compares them
// with the values the indicators produced in the terminal. Default inputs only.
// Usage: node trend-check.js <Trend_SYMBOL_PERIOD.csv>...
const fs = require("fs");
const path = require("path");

const TOLERANCE = 1e-7;
const sign = (a, b) => (a > b ? 1 : a < b ? -1 : 0);

function load(file) {
  const lines = fs.readFileSync(file, "utf8").trim().split(/\r?\n/);
  const head = lines[0].split(",");
  const num = (x) => (x === "" || x === undefined ? null : Number(x));
  return lines.slice(1).map((line) => {
    const cell = line.split(",");
    const r = Object.fromEntries(head.map((h, i) => [h, cell[i]]));
    return {
      t: Number(r.time), o: +r.open, h: +r.high, l: +r.low, c: +r.close, v: +r.volume, point: +r.point,
      got: Object.fromEntries(head.slice(7).map((h) => [h, num(r[h])])),
    };
  });
}

const ema = (bars, len) => {
  const a = 2 / (len + 1);
  const out = [];
  bars.forEach((b, i) => out.push(i === 0 ? b.c : a * b.c + (1 - a) * out[i - 1]));
  return out;
};

const price = { typical: (b) => (b.h + b.l + b.c) / 3, close: (b) => b.c };

function vwmaRef(bars, len, src) {
  return bars.map((_, i) => {
    if (i < len - 1) return null;
    let sv = 0, spv = 0;
    for (let k = i - len + 1; k <= i; k++) { sv += bars[k].v; spv += src(bars[k]) * bars[k].v; }
    return sv > 0 ? spv / sv : null;
  });
}

// Daily VWAP restarting at hour 0 of the server day; the first bar of a day is left empty.
function vwapRef(bars) {
  let sv = 0, spv = 0, spp = 0, prevDay = null;
  return bars.map((b, i) => {
    const day = Math.floor(b.t / 86400);
    const restart = i === 0 || day !== prevDay;
    prevDay = day;
    const p = price.typical(b);
    if (restart) { sv = 0; spv = 0; spp = 0; }
    sv += b.v; spv += p * b.v; spp += p * p * b.v;
    if (restart || sv <= 0) return null;
    const vwap = spv / sv;
    return { vwap, sd: Math.sqrt(Math.max(spp / sv - vwap * vwap, 0)) };
  });
}

const GMMA = [3, 5, 8, 10, 12, 15, 30, 35, 40, 45, 50, 60];

const bodyUnit = (bars, i, n) => {
  const from = Math.max(0, i - n + 1);
  let s = 0;
  for (let k = from; k <= i; k++) s += Math.abs(bars[k].c - bars[k].o);
  const u = s / (i - from + 1);
  return u > 0 ? u : bars[i].point;
};

// TrendDump reads TrendMA with ArrowMode = ARROW_PULLBACK and the other inputs at their defaults:
// 6 bricks back, widening over 3 bars required, VWAP not required.
function trendMaRef(bars) {
  const e14 = ema(bars, 14), e21 = ema(bars, 21), e100 = ema(bars, 100), e200 = ema(bars, 200);
  const g = GMMA.map((len) => ema(bars, len));
  const vwap = vwapRef(bars).map((x) => (x ? x.vwap : null));
  const vwma = vwmaRef(bars, 21, price.close);
  const longWidth = (i) => {
    const v = g.slice(6).map((e) => e[i]);
    return Math.max(...v) - Math.min(...v);
  };
  const up = (b) => b.c > b.o, down = (b) => b.c < b.o;
  const pulled = (i, buy) => {
    for (let k = i - 6; k < i; k++) {
      if (k < 0) continue;
      if (buy && down(bars[k]) && bars[k].c <= e14[k]) return true;
      if (!buy && up(bars[k]) && bars[k].c >= e14[k]) return true;
    }
    return false;
  };
  return bars.map((b, i) => {
    const s = g.slice(0, 6).map((e) => e[i]), l = g.slice(6).map((e) => e[i]);
    const side = Math.min(...s) > Math.max(...l) ? 1 : Math.max(...s) < Math.min(...l) ? -1 : 0;
    const widening = i >= 3 && Math.max(...l) - Math.min(...l) > longWidth(i - 3);
    const regime = side * (widening ? 2 : 1);
    const row = Object.fromEntries(GMMA.map((len, k) => [`g${len}`, g[k][i]]));
    Object.assign(row, {
      border: vwma[i], ema200: e200[i], ema100: e100[i], vwap: vwap[i], ema21: e21[i], ema14: e14[i], vwma: vwma[i],
      buy: null, sell: null,
    });
    if (i >= 200) {
      const gap = 0.5 * bodyUnit(bars, i, 100);
      if (up(b) && down(bars[i - 1]) && e14[i] > e21[i] && b.c > e21[i] && pulled(i, true) && regime === 2) row.buy = b.l - gap;
      if (down(b) && up(bars[i - 1]) && e14[i] < e21[i] && b.c < e21[i] && pulled(i, false) && regime === -2) row.sell = b.h + gap;
    }
    return row;
  });
}

function vwapVwmaRef(bars) {
  const v = vwapRef(bars), w1 = vwmaRef(bars, 21, price.close), w2 = vwmaRef(bars, 50, price.close);
  return bars.map((_, i) => ({
    vv_vwap: v[i] ? v[i].vwap : null, vv_up: v[i] ? v[i].vwap + v[i].sd : null, vv_dn: v[i] ? v[i].vwap - v[i].sd : null,
    vv_vwma1: w1[i], vv_vwma2: w2[i],
  }));
}

function trendHistoRef(bars) {
  const e14 = ema(bars, 14), e21 = ema(bars, 21), e100 = ema(bars, 100), e200 = ema(bars, 200);
  const unit = (i) => bodyUnit(bars, i, 100);
  const raw = [], out = [];
  bars.forEach((b, i) => {
    const u = unit(i), h = (e14[i] - e21[i]) / u;
    raw[i] = h;
    const row = { hist: h, macro: (e21[i] - e100[i]) / u, hbuy: null, hsell: null };
    if (i >= 203) {
      const h1 = raw[i - 1], h2 = raw[i - 2], ext = (b.c - e21[i]) / u;
      const upTrend = e21[i] > e100[i] && e100[i] > e200[i];
      const dnTrend = e21[i] < e100[i] && e100[i] < e200[i];
      const buy = (h > 0 && h1 <= 0) || (h > 0.2 && h1 > 0 && h1 < h && h2 > h1);
      const sell = (h < 0 && h1 >= 0) || (h < -0.2 && h1 < 0 && h1 > h && h2 < h1);
      if (upTrend && buy && ext <= 6) row.hbuy = h;
      if (dnTrend && sell && -ext <= 6) row.hsell = h;
    }
    out.push(row);
  });
  return out;
}

let failed = false;
for (const file of process.argv.slice(2)) {
  const bars = load(file);
  const [ma, vv, hist] = [trendMaRef(bars), vwapVwmaRef(bars), trendHistoRef(bars)];
  const ref = ma.map((r, i) => ({ ...r, ...vv[i], ...hist[i] }));
  const stats = {};
  bars.forEach((b, i) => {
    for (const [col, want] of Object.entries(ref[i])) {
      const got = b.got[col];
      const s = (stats[col] ??= { n: 0, empty: 0, bad: 0, max: 0, first: null });
      const gotNull = got === null || got === undefined, wantNull = want === null;
      if (gotNull && wantNull) { s.empty++; continue; }
      let d = Infinity;
      if (!gotNull && !wantNull) d = Math.abs(got - want);
      if (d <= TOLERANCE) { s.n++; s.max = Math.max(s.max, d); } else { s.bad++; s.first ??= `bar ${i} (${b.t}): got ${got}, want ${want}`; }
    }
  });
  console.log(`\n${path.basename(file)}: ${bars.length} closed bars`);
  console.log("column".padEnd(10), "compared".padStart(9), "empty".padStart(7), "bad".padStart(5), "max |diff|".padStart(12));
  for (const [col, s] of Object.entries(stats)) {
    console.log(col.padEnd(10), String(s.n).padStart(9), String(s.empty).padStart(7), String(s.bad).padStart(5), s.max.toExponential(2).padStart(12), s.first ? "  FIRST " + s.first : "");
    if (s.bad > 0) failed = true;
  }
}
console.log(failed ? "\nFAIL" : "\nOK: every column matches within " + TOLERANCE);
process.exit(failed ? 1 : 0);
