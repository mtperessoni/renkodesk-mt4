# Documentation index

Each page answers one question. Start with the line that matches what you need.

## Using the indicator

- [overview.md](overview.md): what the builder does and how the pieces fit together.
- [getting-started.md](getting-started.md): install it, attach it and open the renko chart.
- [settings.md](settings.md): every input, with its default and when to change it.
- [brick-size.md](brick-size.md): what the brick size measures and how it converts from a "step" setting.
- [control-bar.md](control-bar.md): the bar below the source chart (size, open chart, status).
- [troubleshooting.md](troubleshooting.md): each message or symptom, its cause and the fix.

## Other indicators

- [indicators/volume-flow.md](indicators/volume-flow.md): the VolumeFlow (VFI) indicator for time and renko charts.
- [indicators/volume-zone.md](indicators/volume-zone.md): the VolumeZone (VZO) oscillator, with overbought and oversold zones.
- [indicators/tick-delta.md](indicators/tick-delta.md): TickDelta, buying minus selling volume per bar or brick.
- [indicators/trend-ma.md](indicators/trend-ma.md): TrendMA, four EMAs, VWAP and a bordered VWMA on the price chart, a GMMA trend regime and optional arrows (off by default) on the brick that resumes the trend.
- [indicators/trend-histo.md](indicators/trend-histo.md): TrendHisto, the MACD-style histogram of the EMAs in bricks, with signal dots.
- [indicators/vwap-vwma.md](indicators/vwap-vwma.md): VwapVwma, a configurable VWAP (daily, weekly, monthly, rolling, bands) and two VWMAs.
- [indicators/currency-scanner.md](indicators/currency-scanner.md): the CurrencyScanner panel: strongest and weakest currencies, the pairs worth opening, one-click renko.

## Trading

- [guides/reading-volume.md](guides/reading-volume.md): how to read VolumeFlow and VolumeZone, and how to combine them.
- [setup/trend-pullback.md](setup/trend-pullback.md): the EMA pullback setup with volume filters, and its checklist (not validated).

## How it works

- [rules.md](rules.md): how a Mean Renko or classic Renko brick opens, closes and gets its wicks, with examples.
- [reliability.md](reliability.md): no repaint, restarts, connection gaps and duplicate builders.
- [file-format.md](file-format.md): what the builder writes into the `.hst` file (header, flags, volume).

## Working on it

- [development.md](development.md): repository layout, deploy, tests and the test harness.
- [context/INDEX.md](context/INDEX.md): status, decisions, lessons and environment, for resuming work.

## Research

- [research/volume-on-renko.md](research/volume-on-renko.md): which volume indicators make sense on Mean Renko.
- [research/backtest-2026-12.md](research/backtest-2026-12.md): how often context, flow and direction readings were right, and the setup's result after costs.
- [research/currency-study-2026-12.md](research/currency-study-2026-12.md): whether the currency-strength filter finds the pairs that move and calls their direction.
- [research/gmma-regime-2026-12.md](research/gmma-regime-2026-12.md): whether the GMMA tells more than EMA 14/21 on renko (as a direction no; as a regime, maybe), exploratory.
- [research/atr-by-hour-2026-12.md](research/atr-by-hour-2026-12.md): whether an ATR ratio against the same hours of earlier days ranks the pairs better (no), and how to read ATR x by hour.
