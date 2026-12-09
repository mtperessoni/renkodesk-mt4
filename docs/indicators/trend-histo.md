# TrendHisto indicator

`TrendHisto` is the sub-window companion of [TrendMA](trend-ma.md): a MACD-style histogram of the
distance between the EMAs, measured in bricks. It works on time bars and renko offline charts.

## Reading it

| Element | Meaning |
|---|---|
| Histogram | EMA 14 minus EMA 21, divided by the brick size |
| Light green / light red | Histogram above / below zero and growing |
| Dark green / dark red | Above / below zero and shrinking: the move is losing speed |
| Blue line | EMA 21 minus EMA 100, in bricks: the background trend |
| Aqua / orange dot | A buy / sell signal on a closed bar |
| Label | `COMPRA FORTE`, `COMPRA`, `NEUTRO`, `VENDA`, `VENDA FORTE` for the last closed bar. Strong means EMA 14 > 21 > 100 > 200 (or the reverse) |

Measuring in bricks makes the height mean the same on every symbol: a histogram of 1.0 is a
fast EMA one brick away from the slow one.

## Signals

A buy needs the EMA 21 above the EMA 100 (and the EMA 100 above the EMA 200 when `Require200` is
on), and one of:

- **Cross:** the histogram crosses above zero.
- **Pullback:** the histogram, above `MinHist`, grows again after shrinking for a bar.

The close must be at most `MaxExtension` bricks from the EMA 21, so a stretched move is not
chased. `UseVolume` also asks the bar's volume to exceed its average. A sell mirrors a buy. Dots
and the label use closed bars only.

**Status: a reading aid, not a validated system**
([../research/backtest-2026-12.md](../research/backtest-2026-12.md)).

## Inputs

| Input | Default | Meaning |
|---|---|---|
| `FastLength`, `SlowLength`, `MidLength`, `LongLength` | 14, 21, 100, 200 | EMA lengths |
| `BrickPoints` | 0 | Brick size in points. 0 uses the mean body of the last `UnitBars` bars |
| `UnitBars` | 100 | Bars of that mean |
| `MinHist` | 0.2 | Smallest histogram height (bricks) for a pullback signal |
| `MaxExtension` | 6.0 | Largest distance (bricks) from the EMA 21 for a signal |
| `Require200` | true | The EMA 100 must be on the trend side of the EMA 200 |
| `UseVolume`, `VolumeBars` | false, 20 | Volume filter on the signal bar |
| `AlertPopup`, `AlertPush` | on, off | Alert on a new signal |

On a Mean Renko chart a brick is exactly one body, so the automatic size is the brick size. On
a time chart it is the average body, a volatility unit. The size is taken bar by bar, so old
values do not change when it moves.

## Check

`TrendDump` plus `tools/trend-check.js` recompute the histogram, the line and the dots outside
the terminal ([../development.md](../development.md#checks)).
