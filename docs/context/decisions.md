# Decisions

Each line: the decision, then why. Reopen one only with a new reason.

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
- **The verdict given to the owner:** none of the indicators is an entry signal. Keep EMA 14/21
  for the trend side, and at most one volume reading (live TickDelta). Do not stack confirmations
  that measure the same thing.
