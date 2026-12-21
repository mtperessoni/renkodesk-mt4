# Portable test harness

Scripts to run tests in a throw-away copy of the terminal, never in the owner's own. The traps
they work around are listed in [../../docs/development.md](../../docs/development.md#test-harness).

| Script | What it does |
|---|---|
| `new-portable.ps1` | Copies install, config, templates, MQL4 and history into a scratch folder, then deploys and compiles |
| `make-profile.js` | Writes the `MRStudy` (four M1 charts with the builder), `MRVerify` (EURUSD M1, M15, M66 with the volume indicators), `MRTrend` (the same three charts with TrendMA, VwapVwma and TrendHisto), `MRScanner` (EURUSD H1 with the CurrencyScanner) or `MRClassic` (two EURUSD M1 builders: classic Renko M64, Mean Renko M63) profile |
| `run-portable.ps1` | Starts the terminal hidden with a config, waits for a marker in a result file, lets a script's own `TerminalClose` finish, otherwise stops it by PID |
| `ScannerShot.mq4` | Script for the `MRScanner` profile: screenshots the panel, opens the top pair, screenshots the renko chart, then drives the panel's controls (corners, minimize, timeframe change, close, move) through event 7402 and screenshots each state. Not deployed; copy it to `MQL4\Scripts` |
| `ClassicShot.mq4` | Script for the `MRClassic` profile, run around a restart: asks each builder to open its offline chart (M64 classic, M63 Mean Renko), logs the last bricks, screenshots both, and in phase 1 closes the terminal so it saves the profile. Not deployed; copy it to `MQL4\Scripts` |
| `RestartCheck.mq4` | Script for the `MRScanner` profile, run around a restart. Phase 1 opens pairs through the scanner, minimizes the panel to the bottom right, logs the charts and closes the terminal so it saves the profile. Phase 2 logs the panels and charts after the restart. Not deployed; copy it to `MQL4\Scripts` |
| `TrendShot.mq4` | Script for the `MRTrend` profile: removes VwapVwma and TrendHisto from the renko chart, logs TrendMA's label and saves a wide and a close screenshot. Not deployed; copy it to `MQL4\Scripts` |
| `SetupShot.mq4` | Script for the README screenshots: opens EURUSD M15 with a copy of `templates/RenkoDesk.tpl` in `MQL4\Files` (classic Renko M63) and a Mean Renko M64 variant, opens both renko charts through the builders, opens EURUSD H1 with the CurrencyScanner, and screenshots the four charts. Needs the template variants in `MQL4\Files` (see below). Not deployed; copy it to `MQL4\Scripts` |
| `m1-holes.js` | Lists holes in M1 history files. Run it before any backtest |
| `trade-stats.js` | Gross pips, t, net at several costs and percentiles from the study's trades file |

## Example: the backtest

```powershell
$P = "$env:TEMP\mt4p"                       # any scratch folder
$D = "<owner data folder>"; $I = "<install folder>"
powershell -File tools\harness\new-portable.ps1 -Portable $P -DataFolder $D -Install $I
node tools\harness\make-profile.js $D $P study
# MQL4\Presets\MeanRenkoStudy.set holds the inputs, one "Name=value" per line.
# study.ini:
#   [Charts]
#   Profile=MRStudy
#   [StartUp]
#   Script=MeanRenkoStudy
#   ScriptParameters=MeanRenkoStudy.set
#   Symbol=EURUSD
#   Period=M1
powershell -File tools\harness\run-portable.ps1 -Portable $P -Ini study.ini -File MeanRenkoStudy.txt -Marker END
node tools\harness\trade-stats.js "$P\MQL4\Files\MeanRenkoStudy_trades.csv"
```

The first run builds the renko files (about 50 seconds for four symbols). Later runs resume
them.

## Example: indicator check

Make the `verify` profile, start `VolumeDump` the same way, stop the terminal once the three
`Volume_EURUSD_*.csv` files are written, then:

```powershell
node tools\volume-check.js --m1 Volume_EURUSD_1.csv Volume_EURUSD_1.csv Volume_EURUSD_15.csv Volume_EURUSD_66.csv
```

## Example: the trend indicators

```powershell
node tools\harness\make-profile.js $D $P trend
# trend.ini: [Charts] Profile=MRTrend, [StartUp] Script=TrendDump, Symbol=EURUSD, Period=M1
powershell -File tools\harness\run-portable.ps1 -Portable $P -Ini trend.ini -File TrendDump.txt -Marker END
node tools\trend-check.js "$P\MQL4\Files\Trend_EURUSD_1.csv" "$P\MQL4\Files\Trend_EURUSD_15.csv" "$P\MQL4\Files\Trend_EURUSD_66.csv"
```

The first run builds the M66 renko file, and the offline chart may open before it exists. If
`Trend_EURUSD_66.csv` has no bars, run it again.

For the screenshots, copy `TrendShot.mq4` to `MQL4\Scripts`, compile it, and run a `shot.ini` with
`Script=TrendShot` the same way (`-File TrendShot.txt -Marker END`). It removes indicators from
the chart, so run it after the dump. The PNGs land in `MQL4\Files`.

## Example: the currency scanner

```powershell
node tools\harness\make-profile.js $D $P scanner
Copy-Item tools\harness\ScannerShot.mq4 "$P\MQL4\Scripts\"   # then compile it with metaeditor
# MQL4\Presets\ScannerShot.set: WaitSeconds=480, RenkoPeriod=63
# scanner.ini: [Charts] Profile=MRScanner, [StartUp] Script=ScannerShot,
#              ScriptParameters=ScannerShot.set, Symbol=EURUSD, Period=H1
powershell -File tools\harness\run-portable.ps1 -Portable $P -Ini scanner.ini -File ScannerShot.txt -Marker END
```

`ScannerShot.txt` lists the panel's rows and the steps; the PNGs land in `MQL4\Files`. To test
the full open path again, delete `history\<server>\*63.hst` and rewrite the profile: the
terminal saves the charts it opened into the profile on close.

## Example: the restart

```powershell
# After the scanner profile, with RestartCheck compiled in MQL4\Scripts and no *63.hst of the
# pairs under test. RestartCheck<N>.set: Phase=<N>, Pairs=EURJPY,GBPCHF
# restart<N>.ini: as scanner.ini, with Script=RestartCheck and ScriptParameters=RestartCheck<N>.set
powershell -File tools\harness\run-portable.ps1 -Portable $P -Ini restart1.ini -File RestartCheck1.txt -Marker END
Copy-Item "$P\history\<server>\EURJPY63.hst","$P\history\<server>\GBPCHF63.hst" <copy folder>
powershell -File tools\harness\run-portable.ps1 -Portable $P -Ini restart2.ini -File RestartCheck2.txt -Marker END
$env:MT4_HISTORY = "$P\history\<server>"; node tools\no-repaint.js <copy folder>
```

Phase 2 lists two panels: the StartUp chart's leftover copy (empty state) and the restored one.

The study's version is in
[../../docs/research/currency-study-2026-12.md](../../docs/research/currency-study-2026-12.md#reproduce).

## Example: the README screenshots

```powershell
# In the portable copy only:
#   templates\Default.tpl: a plain chart without the builder. Two builders of one symbol and
#     period refuse to run, so a Default with the builder clashes with the setup templates.
#   MQL4\Files: RenkoDesk.tpl (copy of templates\RenkoDesk.tpl from the repository);
#     RenkoDesk-mean.tpl (the same with BrickType=0, OfflinePeriod=64);
#     RenkoDesk-scanner.tpl (no builder window, TrendMA ShowLabel=false, CurrencyScanner on the main window).
#   profiles\MRShot: one plain GBPUSD H4 chart; delete any other chart file the last run saved.
Copy-Item tools\harness\SetupShot.mq4 "$P\MQL4\Scripts\"   # then compile it with metaeditor
# shot.ini: [Charts] Profile=MRShot, [StartUp] Script=SetupShot, Symbol=GBPUSD, Period=H4
powershell -File tools\harness\run-portable.ps1 -Portable $P -Ini shot.ini -File SetupShot.txt -Marker END -TimeoutSec 1500
```

The PNGs (`setup-renko.png`, `setup-source.png`, `setup-mean-renko.png`, `setup-scanner.png`) land in
`MQL4\Files`. A screenshot logged as saved on a chart left over from an earlier run can be
missing; reset the profile and run again.

Delete the scratch folder when done.
