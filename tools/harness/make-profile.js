// Writes a test profile into a portable terminal.
// Usage: node make-profile.js <everyday data folder> <portable folder> <study|verify|scanner|classic>
//   study:  profile MRStudy, one M1 chart per symbol with the quiet builder (2 pips, M66, all M1 history).
//   verify: profile MRVerify, EURUSD M1 (builder) + M15 + offline M66, each with VolumeFlow, VolumeZone, TickDelta.
//   scanner: profile MRScanner, EURUSD H1 with the CurrencyScanner panel (it opens pairs with the quiet builder).
//   classic: profile MRClassic, two EURUSD M1 charts with the quiet builder (2 pips, M1 history): classic Renko M64, Mean Renko M63.
// The chart header (colours, grid) is copied from the everyday profile's chart01.chr.
// Every indicator gets explicit color_N lines: without them MT4 draws the plots in black.
const fs = require("fs");
const [D, P, mode] = process.argv.slice(2);
if (!D || !P || !["study", "verify", "scanner", "classic"].includes(mode)) {
  console.error("usage: node make-profile.js <dataFolder> <portableFolder> <study|verify|scanner|classic>");
  process.exit(2);
}
const src = fs.readFileSync(D + "/profiles/default/chart01.chr", "latin1").split(/\r?\n/);
const head = src.slice(src.indexOf("<chart>") + 1, src.indexOf("<window>"))
  .filter((l) => !/^(id|symbol|period|leftpos|digits|offline|graph)=/.test(l));
const ema = (period, color) => ["<indicator>", "name=Moving Average", `period=${period}`, "shift=0", "method=1", "apply=0",
  `color=${color}`, "style=0", "weight=2", "period_flags=0", "show_data=1", "</indicator>"];
const main = ["<window>", "height=100", "fixed_height=0", "<indicator>", "name=main", "</indicator>",
  ...ema(14, 15794160), ...ema(21, 16777184), "</window>"];
const custom = (win, name, height, inputs, colors, extra = []) => ["<window>", `height=${height}`, "fixed_height=0", "<indicator>",
  "name=Custom Indicator", "<expert>", `name=${name}`, "flags=339", `window_num=${win}`, "<inputs>", ...inputs, "</inputs>", "</expert>",
  ...colors.flatMap((c, i) => [`style_${i}=0`, `weight_${i}=2`, `color_${i}=${c}`]), ...extra, "period_flags=0", "show_data=1", "</indicator>", "</window>"];
const builder = (win, { period = 66, max = 60000, type = 0 } = {}) => ["<window>", "height=12", "fixed_height=28", "<indicator>", "name=Custom Indicator", "<expert>",
  "name=MeanRenkoBuilderQuiet", "flags=275", `window_num=${win}`, "<inputs>", "BrickSize=2", "BrickUnit=0", `BrickType=${type}`,
  `OfflinePeriod=${period}`, `MaxBricks=${max}`, "StartTimeframe=1", "VolumeMode=0", "CandleMode=true", "RefreshMs=1000",
  "</inputs>", "</expert>", "min=0.00000000", "max=1.00000000", "period_flags=0", "show_data=1", "</indicator>", "</window>"];
const volume = (first) => [
  ...custom(first, "VolumeFlow", 30, ["VfiLength=130", "Coef=0.2", "VolumeCutoff=2.5", "VolatilityLength=30", "SignalLength=5", "Smooth=false", "ShowHistogram=true"],
    [16748574, 42495, 5737262, 2237106]),
  ...custom(first + 1, "VolumeZone", 30, ["VzoLength=14"], [55295], ["min=-100.00000000", "max=100.00000000"]),
  ...custom(first + 2, "TickDelta", 30, ["Display=0"], [3329330, 255, 2644520, 2302830, 12632256]),
];
const scanner = ["<window>", "height=100", "fixed_height=0", "<indicator>", "name=main", "</indicator>", "<indicator>",
  "name=Custom Indicator", "<expert>", "name=CurrencyScanner", "flags=339", "window_num=0", "<inputs>", "BuilderName=MeanRenkoBuilderQuiet",
  "</inputs>", "</expert>", "period_flags=0", "show_data=1", "</indicator>", "</window>"];
const chart = (i, sym, tf, digits, offline, windows) => ["<chart>", `id=${134261831431300000 + i}`, `symbol=${sym}`,
  `period=${tf}`, "leftpos=0", ...(offline ? ["offline=1"] : []), `digits=${digits}`, `graph=${offline ? 1 : 0}`,
  ...head, ...windows, "</chart>", ""].join("\r\n");
const name = { study: "MRStudy", verify: "MRVerify", scanner: "MRScanner", classic: "MRClassic" }[mode];
const dir = P + "/profiles/" + name;
fs.rmSync(dir, { recursive: true, force: true });
fs.mkdirSync(dir, { recursive: true });
const charts = mode === "scanner"
  ? [chart(1, "EURUSD", 60, 5, false, scanner)]
  : mode === "classic"
  ? [chart(1, "EURUSD", 1, 5, false, [...main, ...builder(1, { period: 64, max: 1000, type: 1 })]),
     chart(2, "EURUSD", 1, 5, false, [...main, ...builder(1, { period: 63, max: 1000 })])]
  : mode === "verify"
  ? [chart(1, "EURUSD", 1, 5, false, [...main, ...builder(1), ...volume(2)]),
     chart(2, "EURUSD", 15, 5, false, [...main, ...volume(1)]),
     chart(3, "EURUSD", 66, 5, true, [...main, ...volume(1)])]
  : [["EURUSD", 5], ["GBPCHF", 5], ["NZDJPY", 3], ["NZDUSD", 5]].map(([s, d], i) => chart(i + 1, s, 1, d, false, [...main, ...builder(1)]));
charts.forEach((c, i) => fs.writeFileSync(`${dir}/chart${String(i + 1).padStart(2, "0")}.chr`, c, "latin1"));
console.log("wrote", dir, charts.length, "charts");
