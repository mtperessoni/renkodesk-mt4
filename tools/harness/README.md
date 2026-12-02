# Portable test harness

Scripts to run tests in a throw-away copy of the terminal, never in the owner's own. The traps
they work around are listed in [../../docs/development.md](../../docs/development.md#test-harness).

| Script | What it does |
|---|---|
| `new-portable.ps1` | Copies install, config, MQL4 and history into a scratch folder, then deploys and compiles |
| `make-profile.js` | Writes the `MRStudy` (four M1 charts with the builder) or `MRVerify` (EURUSD M1, M15, M66 with the volume indicators) profile |
| `run-portable.ps1` | Starts the terminal hidden with a config, waits for a marker in a result file, stops it by PID |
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

Delete the scratch folder when done.
