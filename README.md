<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/images/logo-dark.svg">
    <img src="docs/images/logo-light.svg" alt="RenkoDesk" width="520">
  </picture>
</p>

<p align="center">
  <b>Mean Renko bricks, volume and trend indicators, and a currency scanner for MetaTrader 4.</b><br>
  A complete chart setup written in MQL4: one builder writes the renko chart, the indicators read it.
</p>

<p align="center">
  <img src="https://img.shields.io/badge/platform-MetaTrader%204-1f6feb" alt="Platform: MetaTrader 4">
  <img src="https://img.shields.io/badge/language-MQL4-10b981" alt="Language: MQL4">
  <img src="https://img.shields.io/badge/build-0%20errors%20%C2%B7%200%20warnings-22c55e" alt="Build: 0 errors, 0 warnings">
  <img src="https://img.shields.io/badge/bricks-no%20repaint-f59e0b" alt="Bricks: no repaint">
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-8b5cf6" alt="License: MIT"></a>
</p>

<p align="center">
  <a href="#quick-start">Quick start</a> ·
  <a href="#whats-inside">What's inside</a> ·
  <a href="#screenshots">Screenshots</a> ·
  <a href="#how-it-works">How it works</a> ·
  <a href="#research">Research</a> ·
  <a href="docs/INDEX.md">Documentation</a>
</p>

<p align="center">
  <img src="docs/images/setup-renko.png" alt="EURUSD 2-pip renko chart with the RenkoDesk template: TrendMA and RSI 14" width="900"><br>
  <sub>EURUSD, 2-pip classic Renko, with the <a href="#the-template">RenkoDesk template</a>: TrendMA (EMAs, VWAP, VWMA and the trend label) and RSI 14</sub>
</p>

## Why RenkoDesk

Renko charts drop time and draw a brick only when price moves a fixed distance, so noise and
quiet hours disappear. MetaTrader 4 has no renko chart of its own. RenkoDesk builds one, keeps it
reliable, and adds the indicators needed to trade from it:

- **A builder you can trust.** Closed bricks never change, a terminal restart continues the chart
  instead of rebuilding it, and every brick carries its tick volume and an estimate of its
  buying volume.
- **Indicators made for bricks.** Trend, VWAP and volume readings that work on renko and on
  regular time charts, each checked by a script that recomputes it from the terminal's data.
- **A scanner before the chart.** A panel ranks the eight major currencies and opens the renko
  chart of a pair in one click.
- **Honest research.** The readings and the setup were tested on the terminal's own history, and
  the results, negative ones included, are published in [`docs/research`](docs/research/).

## What's inside

| | Program | What it does |
|---|---|---|
| 🧱 | [**MeanRenkoBuilder**](docs/overview.md) | Builds Mean Renko or classic Renko bricks into an offline chart, live on every tick. A control bar under the source chart changes the brick size and opens the renko chart. |
| 📈 | [**TrendMA**](docs/indicators/trend-ma.md) | Four EMAs, a VWAP and a bordered VWMA on the price chart, a GMMA trend regime label, and optional arrows on the brick that resumes the trend. |
| 📊 | [**TrendHisto**](docs/indicators/trend-histo.md) | A MACD-style histogram of the EMA distance, measured in bricks, with signal dots. |
| 〰️ | [**VwapVwma**](docs/indicators/vwap-vwma.md) | A configurable VWAP (daily, weekly, monthly, rolling, with bands) and two VWMAs. |
| 🌊 | [**VolumeFlow**](docs/indicators/volume-flow.md) | The Volume Flow Indicator (VFI): is volume flowing into rising or falling bars? |
| 🎯 | [**VolumeZone**](docs/indicators/volume-zone.md) | The Volume Zone Oscillator (VZO), with overbought and oversold zones. |
| ⚖️ | [**TickDelta**](docs/indicators/tick-delta.md) | Buying minus selling volume per bar or brick, or its running total. |
| 🧭 | [**CurrencyScanner**](docs/indicators/currency-scanner.md) | A panel with the strongest and weakest currencies, the pairs worth opening now, and one-click renko charts. |

Every program compiles with 0 errors and 0 warnings. The six chart indicators work on both renko
offline charts and regular time charts.

## Screenshots

<table>
  <tr>
    <td width="50%"><img src="docs/images/setup-source.png" alt="EURUSD M15 source chart with TrendMA, RSI and the builder's control bar"></td>
    <td width="50%"><img src="docs/images/setup-mean-renko.png" alt="EURUSD Mean Renko chart with TrendMA and RSI"></td>
  </tr>
  <tr>
    <td align="center"><sub>The <b>source chart</b> (EURUSD M15) with the template: the builder's control bar sits at the bottom</sub></td>
    <td align="center"><sub>The same template on a <b>Mean Renko</b> chart (2 pips, M64)</sub></td>
  </tr>
  <tr>
    <td colspan="2" align="center"><img src="docs/images/setup-scanner.png" alt="The CurrencyScanner panel" width="80%"></td>
  </tr>
  <tr>
    <td colspan="2" align="center"><sub><b>CurrencyScanner</b>: currency strength, shortlist with filters, one click to open a pair</sub></td>
  </tr>
</table>

## Quick start

**You need** MetaTrader 4 on Windows, and MetaEditor (installed with the terminal).

1. **Install.** Copy the `mql4` folder into the terminal's `MQL4` folder and compile everything
   with the deploy script. The data folder is the one `File > Open Data Folder` opens.

   ```powershell
   powershell -File tools\deploy.ps1 `
     -DataFolder "<terminal data folder>" `
     -MetaEditor "<terminal install folder>\metaeditor.exe"
   ```

   The script stops with an error unless every program compiles with 0 errors and 0 warnings.
   You can also open each `.mq4` file in MetaEditor and compile it by hand.

2. **Add the template.** Copy [`templates/RenkoDesk.tpl`](templates/RenkoDesk.tpl) into the
   terminal's `templates` folder, next to the `MQL4` folder.

3. **Build the bricks.** Open a chart of the symbol (EURUSD M15, for example), right-click it and
   pick `Template > RenkoDesk`. It adds the builder, TrendMA and RSI 14. When the bar under the
   chart shows `live`, the bricks are ready.

4. **Open the renko chart.** Click `Open chart` on the bar. It opens `EURUSD,M63`, a normal MT4
   chart. Apply `Template > RenkoDesk` to it as well: the builder's copy removes itself on renko
   charts, and TrendMA and RSI stay.

Prefer to pick your own indicators? Skip the template, drag `MeanRenkoBuilder` onto the chart from
`Navigator > Indicators`, and add `TrendMA`, `TrendHisto`, `VolumeFlow`, `VolumeZone`,
`TickDelta` or `VwapVwma` to the renko chart. Attach `CurrencyScanner` to any chart to see which
pairs are worth opening.

Keep the source chart open while you trade from the renko chart; it can be minimized. The full
walk-through is in [docs/getting-started.md](docs/getting-started.md), and every input is in
[docs/settings.md](docs/settings.md).

### The template

`templates/RenkoDesk.tpl` is the chart setup the author trades with, minus third-party
indicators and drawings:

| Part | Settings |
|---|---|
| `MeanRenkoBuilder` | Classic Renko, 2-pip bricks, offline chart `M63`, 1000 bricks, candles |
| `TrendMA` | EMA 14 and 21 (dotted), EMA 100 and 200, daily VWAP, VWMA 21 with a border, trend label; arrows off |
| RSI 14 | MetaTrader's built-in RSI, levels 30 and 70 |

Change the brick in the builder's inputs (`BrickType` `BRICK_MEAN` for Mean Renko, `BrickSize`,
`OfflinePeriod`) or with the `-` and `+` buttons on its bar. Apply the template to one source chart
per symbol: a second chart building the same symbol and offline period raises an alert and stops.

## How it works

```mermaid
flowchart LR
    A["Source chart<br/>(any timeframe)<br/>MeanRenkoBuilder"] -- "writes bricks<br/>on every tick" --> B[("EURUSD63.hst<br/>one record per brick")]
    B -- "shows" --> C["Offline chart<br/>EURUSD,M63"]
    C --> D["TrendMA · TrendHisto · VwapVwma<br/>VolumeFlow · VolumeZone · TickDelta"]
    E["CurrencyScanner"] -- "opens a pair<br/>in one click" --> A
```

**Mean Renko rules.** With a brick size H, a brick opens at the middle of the previous brick and
closes when price moves strictly beyond open ± H. The close is capped at exactly open ± H, and
the wicks keep the real extremes on the side opposite the close. Every open and close sits on a
fixed H/2 grid, so the same history always gives the same bricks. Classic Renko, with a two-brick
reversal, is available from the same builder. Details and examples: [docs/rules.md](docs/rules.md).

**Reliability.** A closed brick is never rewritten. After a restart or a recompile, the builder
reads its own file and continues from the forming brick. It catches up after connection gaps,
a copy of the builder that a template puts on an offline chart removes itself, and a second
builder writing the same renko chart raises an alert ([docs/reliability.md](docs/reliability.md)).

**Volume per brick.** Each brick stores its tick count and an estimate of its buying volume in
the history file ([docs/file-format.md](docs/file-format.md)), which is what `TickDelta` and the
volume indicators read on renko charts.

## The setup

The indicators were built around one discretionary setup on Mean Renko: **trend pullback**.
EMA 14 above EMA 21 sets the side, a pullback touches EMA 14, and the brick that resumes the
trend is the trigger, with optional volume filters.

> [!IMPORTANT]
> The setup is a **hypothesis, not a validated system**. In the December 2026 backtest it made
> 0.1 to 0.4 pips gross per trade on 2-pip bricks, less than typical spread plus commission.
> Use it as a checklist for reading the chart and for paper trading.
> See [docs/setup/trend-pullback.md](docs/setup/trend-pullback.md).

## Research

The main backtest replayed the readings and the setup on Mean Renko bricks built from M1
history, counted spread and commission, and took each reading only when it was really known.
The other pages are smaller studies and probes, and each one says how far its result goes. A
result that looks too good is treated as a bug until the data and the timing are checked.

| Study | Question | Answer |
|---|---|---|
| [Backtest](docs/research/backtest-2026-12.md) | Do the trend and volume readings predict the next bricks? Does the setup pay after costs? | No reliable edge after costs on 2-pip bricks |
| [Currency strength](docs/research/currency-study-2026-12.md) | Does the scanner find the pairs that move, and their direction? | Its activity ranking helps a little; its direction did not hold up |
| [ATR by hour](docs/research/atr-by-hour-2026-12.md) | Does an ATR ratio by hour of day rank pairs better? | No |
| [GMMA regime](docs/research/gmma-regime-2026-12.md) | Does a GMMA tell more than EMA 14/21 on renko? | Not as a direction; maybe as a regime (exploratory) |
| [Volume on renko](docs/research/volume-on-renko.md) | Which volume indicators make sense on Mean Renko? | VFI is the best of the flow family; CMF, A/D and Klinger collapse into OBV |

## Testing

The brick engine has hand-computed test cases, and Node scripts recompute every indicator from
the terminal's data and fail on any difference (VFI, VZO, delta, EMAs, VWAP, VWMA, GMMA and the
arrows match to 5e-11). Other checks cover no repaint across restarts, the brick rules on
whole history files, and end-to-end runs in a portable copy of the terminal that never touches
the everyday one. See [docs/development.md](docs/development.md).

## Repository layout

```text
mql4/
├── Indicators/   MeanRenkoBuilder, TrendMA, TrendHisto, VwapVwma,
│                 VolumeFlow, VolumeZone, TickDelta, CurrencyScanner
├── Include/      brick engine, trend helpers, currency strength
└── Scripts/      engine and strength tests, studies, data dumps
templates/        RenkoDesk.tpl, the chart setup (builder, TrendMA, RSI)
tools/            deploy script, Node checks, portable-terminal harness
docs/             user guide, indicator pages, setup, research, development notes
```

## Documentation

The documentation is short pages, one per question. Start at [docs/INDEX.md](docs/INDEX.md):

- **Use it:** [overview](docs/overview.md) · [getting started](docs/getting-started.md) ·
  [settings](docs/settings.md) · [brick size](docs/brick-size.md) ·
  [control bar](docs/control-bar.md) · [troubleshooting](docs/troubleshooting.md)
- **Read the market:** [reading volume](docs/guides/reading-volume.md) ·
  [trend-pullback setup](docs/setup/trend-pullback.md)
- **Understand it:** [brick rules](docs/rules.md) · [reliability](docs/reliability.md) ·
  [file format](docs/file-format.md) · [development](docs/development.md)

## Disclaimer

RenkoDesk is a set of charting and analysis tools, not financial advice and not a trading
system. Trading foreign exchange and CFDs on margin carries a high level of risk and can lose
more than your deposit. The research covers a few weeks to a few months of history, and past
results do not predict future ones.

## License

[MIT](LICENSE) © 2026 Matheus Peressoni
