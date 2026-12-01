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
| `mql4/Scripts/VolumeFlowDump.mq4` | Writes the bars and VFI values of each chart that carries VolumeFlow, for `tools/vfi-check.js`. |
| `tools/` | Node scripts and the deploy script. |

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
| VolumeFlow | Run `VolumeFlowDump`, then `node tools/vfi-check.js <csv>...`. |

The Node scripts read `MT4_HISTORY`, the terminal's `history\<server>` folder.

## Test harness

Tests that need a live terminal run on a portable copy, so the everyday terminal is not touched:

1. Copy the install folder, the `config` folder and the symbol's history into a scratch folder.
2. Deploy into it, write a profile with the charts under test, and a config with
   `[Charts] Profile=...` and `[StartUp] Script=...`.
3. Start `terminal.exe /portable <config>` hidden. The script logs PASS or FAIL lines to
   `MQL4\Files` and ends with `TerminalClose(0)`, which also saves the profile.

Known traps:

- A screenshot taken right before `TerminalClose` is lost. Take it earlier.
- The StartUp chart's profile slot is saved as a copy of another chart. Delete the duplicate
  before the next run.
- The journal reaches disk only on a graceful close. A script's own log file is more reliable.
- `ChartOpen` and `ChartSetSymbolPeriod` need a cast to `ENUM_TIMEFRAMES` for custom periods.
- PowerShell variable names are case-insensitive: `$p` and `$P` are the same variable.
- A StartUp script can run before the charts load their indicators. Wait for them.
- A hand-written profile without `color_N` lines draws indicator plots in black.
