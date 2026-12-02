# Environment

## Terminal

| Item | Value |
|---|---|
| Terminal | RoboForex MT4, installed in `C:\Program Files (x86)\RoboForex MT4 Terminal` |
| Server | `RoboForex-Prime` (raw spread plus commission) |
| Data folder | `%APPDATA%\MetaQuotes\Terminal\<id>`; File > Open Data Folder shows it, and its `origin.txt` names the install folder |
| Deploy | `tools/deploy.ps1 -DataFolder <data folder> -MetaEditor <install>\metaeditor.exe` |

The owner keeps the terminal open while trading. Close nothing; files can be deployed while it
runs, and the terminal reloads compiled programs.

## The owner's charts

- Renko EURUSD, 2-pip bricks, offline period `M63`, from `MeanRenkoBuilder` on an M1 chart.
- On the renko chart: EMA 14 and EMA 21 (exponential, close), PVSRA v2.4 Trade Levels, and
  Sessions (auto) v1.7. These are third-party indicators, not in this repository.
- Renko files also exist for GBPCHF, NZDJPY, NZDUSD and USDJPY (`M63`), plus older `M61` files.
- Offline periods `M65` and `M66` are used only by tests and the study.

## Data

- MT4 keeps at most about 65,000 M1 bars per chart, about two months.
- In December 2026, M1 history had a hole from 6 August to 26 October (NZDUSD: to 10 October).
  Longer tests need another data source ([../research/volume-on-renko.md](../research/volume-on-renko.md#backtest-plan)).
- Time charts H1 and above go back much further than M1 in the owner's terminal, but a request
  for missing history returns 2048 bars, so a fresh H1 history covers about four months.
- Server time is New York + 7 (no Sunday daily bars): 10:00 server is the London open and
  15:00 the New York open.
- The 28 major pairs exist without a suffix.

## Tests

The portable terminal is built under the session's scratch folder with
`tools/harness/new-portable.ps1` and deleted after the run. Processes are started hidden and
stopped by PID.
