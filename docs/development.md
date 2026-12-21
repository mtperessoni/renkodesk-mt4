# Development

## Layout

| Path | Content |
|---|---|
| `mql4/` | Mirror of the terminal's `MQL4` folder. The repository is the source of truth. |
| `mql4/Include/MeanRenko/Engine.mqh` | The brick engine, shared by the indicator and the test script. |
| `mql4/Indicators/MeanRenkoBuilder.mq4` | The builder, its file handling and the control bar. |
| `mql4/Indicators/MeanRenkoBuilderQuiet.mq4` | The same builder with messages in the journal and `MQL4\Files\MeanRenkoBuilderNotify.txt` instead of popups. For unattended tests only. |
| `mql4/Scripts/MeanRenkoEngineTest.mq4` | Hand-computed engine cases. |
| `mql4/Scripts/MeanRenkoDiag.mq4` | M1 and tick diagnostics. |
| `mql4/Indicators/VolumeFlow.mq4` | The VFI indicator ([indicators/volume-flow.md](indicators/volume-flow.md)). |
| `mql4/Indicators/VolumeZone.mq4` | The VZO indicator ([indicators/volume-zone.md](indicators/volume-zone.md)). |
| `mql4/Indicators/TickDelta.mq4` | The delta indicator ([indicators/tick-delta.md](indicators/tick-delta.md)). |
| `mql4/Indicators/TrendMA.mq4` | EMAs, VWAP, bordered VWMA, GMMA regime and pullback arrows on the price chart ([indicators/trend-ma.md](indicators/trend-ma.md)). |
| `mql4/Indicators/TrendHisto.mq4` | The EMA histogram in bricks, in a sub-window ([indicators/trend-histo.md](indicators/trend-histo.md)). |
| `mql4/Indicators/VwapVwma.mq4` | A configurable VWAP and two VWMAs ([indicators/vwap-vwma.md](indicators/vwap-vwma.md)). |
| `mql4/Include/Trend/Common.mqh` | Price sources, the VWAP anchors, the VWMA and the brick-size estimate, shared by the three trend indicators. |
| `mql4/Scripts/TrendDump.mq4` | Writes the bars and the values of the three trend indicators of each chart that carries one, for `tools/trend-check.js`. |
| `mql4/Scripts/VolumeDump.mq4` | Writes the bars and the VolumeFlow, VolumeZone and TickDelta values of each chart that carries one of them, for `tools/volume-check.js`. |
| `mql4/Scripts/MeanRenkoStudy.mq4` | The backtest of readings and setup ([research/backtest-2026-12.md](research/backtest-2026-12.md)). |
| `mql4/Include/CurrencyStrength/` | `Strength.mqh` (scores, bias, filters, brick) and `Market.mqh` (reads a pair), shared by the panel and the study. |
| `mql4/Indicators/CurrencyScanner.mq4` | The currency panel and its open-renko logic ([indicators/currency-scanner.md](indicators/currency-scanner.md)). |
| `mql4/Scripts/CurrencyStrengthTest.mq4` | Hand-computed cases for `Strength.mqh`. |
| `mql4/Scripts/CurrencyStudy.mq4` | The replay of the panel on history ([research/currency-study-2026-12.md](research/currency-study-2026-12.md)). |
| `templates/RenkoDesk.tpl` | The setup template: builder, TrendMA and RSI 14. Not copied by the deploy, so the owner's templates stay untouched. |
| `tools/` | Node scripts, the deploy script and `doc-check.js` (links, anchors, index coverage). |
| `tools/harness/` | Portable-terminal scripts for unattended tests ([README](../tools/harness/README.md)). |

Never edit the copies inside the terminal folder. Edit here, then deploy:

```powershell
powershell -File tools\deploy.ps1 -DataFolder "<terminal data folder>" -MetaEditor "<path>\metaeditor.exe"
```

It copies `mql4\` and compiles every program. It fails unless all of them have 0 errors and
0 warnings. `#property` lines in an included file are ignored, so the Quiet wrapper repeats them.

## Checks

| Check | How |
|---|---|
| Engine cases | Run `MeanRenkoEngineTest` from the Navigator, then read `MQL4\Files\MeanRenkoEngineTest.txt`. |
| Engine against reference files | `node tools/reference-check.js <period>...` compares a JS port of the engine with other Mean Renko files of the same symbols. Keep the port in step with `Engine.mqh`. |
| Live file against a reference | `node tools/compare.js EURUSD <refPeriod> <ourPeriod> [sinceIso]`, with time and volume. |
| No repaint | Copy the `.hst` files, restart, then `node tools/no-repaint.js <copy folder>`. |
| Brick rules on a file | `node tools/brick-check.js EURUSD64.hst ...` checks every closed brick against the rules of its `BrickType`. |
| Classic Renko end to end | Profile `classic` plus `tools/harness/ClassicShot.mq4`, phase 1, copy the `.hst` files, phase 2, then `no-repaint.js` and `brick-check.js` ([README](../tools/harness/README.md)). |
| Trend indicators | Profile `trend` plus `TrendDump` ([README](../tools/harness/README.md)), then `node tools/trend-check.js Trend_<SYM>_<PERIOD>.csv...`. It recomputes the EMAs, GMMA, VWAP, VWMA, arrows and histogram, and fails on any difference above 1e-7. `TrendShot` screenshots the renko chart with TrendMA alone. |
| GMMA probe | `node tools/gmma-probe.js [H]` with `MT4_HISTORY` set ([research/gmma-regime-2026-12.md](research/gmma-regime-2026-12.md)). |
| Strength cases | Run `CurrencyStrengthTest`, then read `MQL4\Files\CurrencyStrengthTest.txt`. |
| Currency study | `node tools/strength-check.js <rows.csv> <summary.csv>` recomputes every number of a `CurrencyStudy` run. |
| Scanner end to end | Profile `scanner` plus `tools/harness/ScannerShot.mq4` ([README](../tools/harness/README.md)). |
| Terminal restart | Profile `scanner` plus `tools/harness/RestartCheck.mq4`, phase 1, copy the `.hst` files, phase 2, then `no-repaint.js` ([README](../tools/harness/README.md)). |
| Volume indicators | Attach them to the charts to check (M1 among them for TickDelta on time charts), run `VolumeDump`, then `node tools/volume-check.js --m1 Volume_<SYM>_1.csv <csv>...`. It recomputes VFI, VZO and delta, and fails on any difference above 1e-6. |

The Node scripts read `MT4_HISTORY`, the terminal's `history\<server>` folder.

## Test harness

Tests that need a live terminal run on a portable copy, so the everyday terminal is not touched.
`tools/harness/` does each step ([README](../tools/harness/README.md)):

1. Copy the install folder, the `config` folder and the symbol's history into a scratch folder.
2. Deploy into it, write a profile with the charts under test, and a config with
   `[Charts] Profile=...` and `[StartUp] Script=...`.
3. Start `terminal.exe /portable <config>` hidden. The script writes its result to
   `MQL4\Files`; the harness waits for it and stops the terminal by PID.

Known traps:

- A screenshot taken right before `TerminalClose` is lost. Take it earlier.
- The StartUp chart's profile slot is saved as a copy of another chart. Delete the duplicate
  before the next run.
- The journal reaches disk only on a graceful close. A script's own log file is more reliable.
- `ChartOpen` and `ChartSetSymbolPeriod` need a cast to `ENUM_TIMEFRAMES` for custom periods.
- PowerShell variable names are case-insensitive: `$p` and `$P` are the same variable.
- A StartUp script can run before the charts load their indicators. Wait for them.
- A hand-written profile without `color_N` lines draws indicator plots in black.
- A StartUp script with `script_show_inputs` waits on its hidden input dialog. Add
  `ScriptParameters=<name>.set` (a file in `MQL4\Presets`) to the config.
- Through `iCustom`, `OnCalculate` gets empty `volume[]` and `spread[]` arrays. Read them with
  `CopyRates`.
- A symbol with no local history downloads only when something asks for it: `ArrayCopyRates`,
  or a chart (`ChartOpen`). Wait for `IsConnected` first. The server sends 2048 bars per request.
- History downloaded during a run is saved only on a graceful close. A script that downloads
  should end with `TerminalClose`; `run-portable.ps1` then waits for the terminal to exit
  instead of stopping it.
