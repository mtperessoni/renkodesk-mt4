# TrendMA indicator

`TrendMA` puts four EMAs, a VWAP, a VWMA and an ATR trailing line on the price chart, adds up
their direction into a score from -6 to +6 and marks the bars where the score becomes one-sided.
It works on time bars and renko offline charts. Its histogram companion is
[TrendHisto](trend-histo.md); the VWAP and VWMA alone are in [VwapVwma](vwap-vwma.md).

**Status: a reading aid, not a validated system.** The December 2026 backtest found no edge in
the EMA 14/21 context and none in the volume readings
([../research/backtest-2026-12.md](../research/backtest-2026-12.md)). Whether the score does better
is not tested.

## What is drawn

| Line | Default look | Role |
|---|---|---|
| EMA 14 | aqua, width 2 | Fast trend |
| EMA 21 | yellow, width 2 | Slow trend and the middle of the trailing line |
| EMA 100 | orange, width 3 | Medium trend |
| EMA 200 | magenta, width 4 | Long trend |
| VWAP | blue, width 3 | Volume-weighted price of the day ([vwap-vwma.md](vwap-vwma.md)) |
| VWMA 21 | silver, dotted | Volume-weighted average |
| Trailing line | green under price, red over it | The EMA 21 less or plus twice the ATR, ratcheting with the trend, in the style of a supertrend. It flips when a close crosses it |
| Arrows | green up, red down | The bar where the score reaches the threshold |

On a Mean Renko chart every brick has the same size, so the ATR is close to constant and the
trailing line is a stop of fixed width that follows the EMA 21. It tells that the trend turned,
and adds nothing beyond the brick size.

## The score

One point for each of these, minus one for the opposite:

1. EMA 14 above EMA 21
2. EMA 21 above EMA 100
3. EMA 100 above EMA 200
4. Close above the VWAP
5. Close above the VWMA
6. Trailing line in an uptrend

The label in the corner shows the score of the last closed bar and the sign of each part:
`COMPRA FORTE` from +5, `COMPRA` from +3, `NEUTRO`, `VENDA`, `VENDA FORTE` from -5. An arrow
is drawn on the bar where the score reaches `SignalScore` (default 5) from below, or its negative
from above. Arrows and the label use closed bars only, so they do not repaint. The first bar
of a VWAP period has no VWAP, so it scores five at most.

## Inputs

| Input | Default | Meaning |
|---|---|---|
| `FastLength`, `SlowLength`, `MidLength`, `LongLength` | 14, 21, 100, 200 | EMA lengths |
| `FastColor` ... `LongColor`, `FastWidth` ... `LongWidth` | see above | Look of each EMA |
| `ShowVwap`, `VwapAnchorBy`, `ResetHour`, `VwapBars`, `VwapPrice`, `VwapColor` | on, daily, 0, 100, typical, blue | VWAP, as in [vwap-vwma.md](vwap-vwma.md) |
| `ShowVwma`, `VwmaLength`, `VwmaPrice`, `VwmaColor` | on, 21, close, silver | VWMA |
| `ShowTrail`, `TrailBase`, `AtrLength`, `AtrMultiplier` | on, EMA 21, 10, 2.0 | Trailing line. The middle can be EMA 14, EMA 21, the VWMA or the bar's median |
| `SignalScore` | 5 | Score (1 to 6) that fires an arrow |
| `ShowArrows`, `ShowLabel` | on | Arrows and corner label |
| `AlertPopup`, `AlertPush` | on, off | Alert on a new arrow |

The lines the score uses are computed even when their `Show...` input is off.

## Formula

```
EMA[i]   = a x close[i] + (1 - a) x EMA[i-1],  a = 2 / (len + 1),  EMA[0] = close[0]
ATR[i]   = (ATR[i-1] x (n - 1) + TR[i]) / n,   ATR[0] = high[0] - low[0]
up, dn   = mid -/+ AtrMultiplier x ATR
final up = max(up, previous final up) while the previous close was above it, else up
final dn = min(dn, previous final dn) while the previous close was below it, else dn
trend    flips down when close < previous final up, up when close > previous final dn
```

The EMAs start from the first bar like the terminal's own moving average, so the first
`LongLength` bars are still settling. The score's arrows start after them.

## Check

`TrendDump` plus `tools/trend-check.js` recompute the lines, the trailing line, the score
arrows and the VWAP outside the terminal ([../development.md](../development.md#checks)).
