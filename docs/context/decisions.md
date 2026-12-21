# Decisions

Each line: the decision, then why. Reopen one only with a new reason.

## Project

- **The project is called RenkoDesk, under the MIT license.** It grew from one renko builder into
  a full MT4 chart setup (builder, trend and volume indicators, currency scanner), and the
  repository is public. The logo sources are SVG in `docs/images/`; `social-preview.png` is
  rendered from `social-preview.svg` with headless Edge at 1280x640.

- **The public template is the owner's Default minus third-party indicators and drawings.**
  Third-party indicators cannot be shipped, and a reader should see in the screenshots exactly what
  the repository gives. It is named `RenkoDesk.tpl`, not `Default.tpl`, and the deploy does not
  copy it, so the owner's templates are never overwritten.

## Builder

- **A duplicate builder on the same offline chart alerts; it does not force-close the other.**
  The owner asked for a force-close, but the real cause was a builder copied in by their
  template. Fixing that removed the false alerts, and a genuine duplicate still deserves a
  warning.
- **A builder on an offline chart exits silently, and the real builder removes stray copies**
  (`RemoveStrayBuilders`). Templates copy indicators onto every chart they open.
- **Bricks keep the half-brick grid, and closes are capped at open ± brick.** These are the Mean
  Renko rules ([../rules.md](../rules.md)); a capped close keeps bricks identical after a
  restart.
- **Buying volume goes into `real_volume`, packed with the tick count** (format 2), not into a
  separate file. One file keeps the brick and its volume together, and `real_volume` is free
  on offline charts.
- **Live buying volume uses the tick rule; history uses the candle-close estimate with flag 4.**
  These are the only data available in each case. The flag keeps the two apart for readers and
  for the study. A catch-up after a restart counts as history.

## Indicators

- **VFI with the LazyBear defaults (130, 0.2, 2.5, 30, signal 5).** These are the values the
  owner knew from TradingView, so the two can be compared.
- **Plot colours come from `#property`, not from code.** Colours set in code override the
  owner's Colors tab.
- **No relative-volume indicator and no MFI.** PVSRA already marks relative volume, and MFI
  overlaps with VZO on renko.
- **CMF, Accumulation/Distribution and Klinger were left out.** On Mean Renko they collapse into
  OBV ([../research/volume-on-renko.md](../research/volume-on-renko.md)).

## Study and setup

- **A historical brick is known at the end of the M1 candle that closed it.** Its delta and
  volume come from the whole candle ([lessons.md](lessons.md#backtests)).
- **Readings across a history hole, and for 260 bricks after it, are left out.** The indicators
  need that long to forget the old segment.
- **The setup page says "hypothesis, not validated".** No layer beat the costs in December 2026.
- **The currency scanner is a filter, not a signal.** Its activity ranking has a small, real
  effect; its direction did not survive the robustness checks
  ([../research/currency-study-2026-12.md](../research/currency-study-2026-12.md)).
- **Strength is measured in each pair's daily ATR**, and a currency's score is the mean over its
  pairs with data. Pips would let volatile crosses dominate the ranking.
- **Decision hours are in server time** (10 and 15 = London and New York opens), because the
  server runs at New York + 7 and has no Sunday bars.
- **Suggested bricks are rounded to 0.2 pip**, which is 2 points on a 5-digit quote, so the
  builder accepts them without rounding up and showing a popup.
- **Opening a pair goes through the builder's own event (7302)**, not a copy of its logic. The
  panel writes `MQL4\Files\CurrencyScanner.tpl` for the M1 chart and never touches the owner's
  templates.
- **The scanner panel's place and mode are saved in a hidden label on the chart**, so they
  survive timeframe changes and restarts, and are forgotten only when the indicator is removed.
  On the right it anchors to the right edge, because the price scale's width cannot be read.
- **The scanner's ATR ratio stays against the last 120 H1 bars.** Against the same clock hours
  of 10 or 20 earlier days, the top 5 moved no more at 1, 2 or 4 hours, and less in New York
  ([../research/atr-by-hour-2026-12.md](../research/atr-by-hour-2026-12.md)). Read its order,
  not a threshold: its level follows the clock.
- **Classic Renko is a brick type of the same builder**, not a second indicator, so it keeps the
  file, volume, restart and no-repaint rules. Its type is header field 8, which old files hold
  as 0 (Mean Renko), so existing charts are not rebuilt. Reversal takes two bricks, and wicks show
  the real extreme even when it crosses the brick before.
- **The verdict given to the owner:** none of the indicators is an entry signal. Keep EMA 14/21
  for the trend side, and at most one volume reading (live TickDelta). Do not stack confirmations
  that measure the same thing.
