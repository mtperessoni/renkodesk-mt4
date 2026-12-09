# TrendMA indicator

`TrendMA` puts four EMAs, a VWAP and a bordered VWMA on the price chart. It reads the trend
regime from a GMMA it computes but does not draw, and can mark the brick that resumes the trend
after a pullback (off by default). A label says the regime and the score, and with arrows on,
the last arrow and its reason. It works
on time bars and renko offline charts. The VWAP and VWMA alone are in [VwapVwma](vwap-vwma.md).

![TrendMA alone on a EURUSD Mean Renko chart, default inputs](../images/trendma-renko.png)

**Status: a reading aid, not a validated system.** The December 2026 backtest found no edge in
the EMA 14/21 context or the pullback setup after costs
([../research/backtest-2026-12.md](../research/backtest-2026-12.md)). The GMMA regime filter comes
from an exploratory probe ([../research/gmma-regime-2026-12.md](../research/gmma-regime-2026-12.md)).

## What is drawn

| Line | Default look | Role |
|---|---|---|
| EMA 14 | aqua, dotted, width 1 | Fast trend; a pullback is a brick back to it |
| EMA 21 | yellow, dotted, width 1 | Slow trend; the close must stay beyond it |
| EMA 100 | orange, solid, width 2 | Medium trend |
| EMA 200 | magenta, solid, width 3 | Long trend |
| VWAP | blue, solid, width 2 | Volume-weighted price of the day ([vwap-vwma.md](vwap-vwma.md)) |
| VWMA 21 | white dotted line on a grey border of width 5 | Volume-weighted average, drawn to stand out |
| GMMA | off; green short group, red long group, width 1 | The 12 lines behind the regime, for when you want to see them |
| Arrows | off; green up, red down | The signal, when `ArrowMode` turns it on |

MT4 draws a dotted or dashed line only at width 1; a wider one comes out solid. The VWMA's border
is the same line drawn again underneath, wider and in the border colour.

## The regime (from the GMMA)

| Label | Condition |
|---|---|
| `ALTA - TENDENCIA ABRINDO` | Every short GMMA EMA above every long one, and the long group wider than 3 bricks ago |
| `ALTA - TENDENCIA FECHANDO` | Groups separated upwards, long group not widening |
| `SEM TENDENCIA - GMMA ENTRELACADO` | The groups overlap: no trend to follow |
| `BAIXA - ...` | The mirror |

## The signal

Arrows are off by default (`ArrowMode = ARROW_NONE`, the first input). With `ARROW_PULLBACK`, a
buy arrow marks a closed brick where:

1. the regime is `ALTA - TENDENCIA ABRINDO` (`RequireWidening`; off, any upward regime counts);
2. EMA 14 is above EMA 21 and the brick closes above EMA 21;
3. within the previous `PullbackBars` (6) bricks, a down brick closed at or below EMA 14;
4. the brick is up and the one before it is down: the resumption brick;
5. with `RequireVwap` (off by default), the close is above the VWAP.

A sell mirrors it. These are the rules of [../setup/trend-pullback.md](../setup/trend-pullback.md)
plus the regime. The arrow comes on the resumption brick because entering during the pullback did
worse in the probe. With arrows on, the third label line names the last signal and how many
bricks ago it was, the fourth its reason (for example `motivo: retomada, tendencia abrindo, VWAP
a favor`). MT4 cuts a label at 63 characters, hence two lines. With arrows off, the label has
only the first two lines.

`ARROW_SCORE` draws an arrow where the score reaches `SignalScore` instead. The score adds one
point for each of EMA 14 above 21, 21 above 100, 100 above 200, close above VWAP and close above
VWMA, and takes one for each opposite, from -5 to +5. All five agreeing comes late in a move.
`ARROW_NONE` draws no arrows.

Arrows and the label use closed bars only, so they do not repaint.

## Inputs

| Input | Default | Meaning |
|---|---|---|
| `ArrowMode` | `ARROW_NONE` | Arrows off, pullback resumption or score. Charts saved with the earlier default open with arrows off |
| `FastLength`, `SlowLength`, `MidLength`, `LongLength` | 14, 21, 100, 200 | EMA lengths |
| `...Color`, `...Style`, `...Width` for each EMA | see above | Look of each EMA |
| `ShowVwap`, `VwapAnchorBy`, `ResetHour`, `VwapBars`, `VwapPrice`, `VwapColor`, `VwapWidth` | on, daily, 0, 100, typical, blue, 2 | VWAP, as in [vwap-vwma.md](vwap-vwma.md) |
| `ShowVwma`, `VwmaLength`, `VwmaPrice`, `VwmaColor`, `VwmaStyle` | on, 21, close, white, dotted | VWMA |
| `VwmaBorderColor`, `VwmaBorderWidth` | dim grey, 5 | Border under the VWMA; 0 removes it |
| `ShowGmma`, `GmmaShortColor`, `GmmaLongColor` | off, green, red | Draw the 12 GMMA lines |
| `WideningBars` | 3 | Bars back the long group's width is compared with |
| `PullbackBars` | 6 | Bricks back a pullback to EMA 14 counts |
| `RequireWidening` | true | Pullback arrows only while the long group widens |
| `RequireVwap` | false | Pullback arrows only on the trend side of the VWAP |
| `SignalScore` | 5 | Score that fires an arrow in `ARROW_SCORE` mode |
| `ShowLabel` | on | Label in the corner: two lines, four with arrows on |
| `AlertPopup`, `AlertPush` | on, off | Alert on a new arrow, with its reason |

The lines the regime, the score and the arrows use are computed even when hidden.

## Formula

```
EMA[i]   = a x close[i] + (1 - a) x EMA[i-1],  a = 2 / (len + 1),  EMA[0] = close[0]
regime   = +-1 when min(short group) > max(long group) (or the reverse), else 0
           +-2 when, in addition, max(long) - min(long) > the same width WideningBars bars ago
arrow    at low - half a brick (buy) or high + half a brick (sell); the brick is the mean body
           of the last 100 bars
```

The EMAs start from the first bar like the terminal's own moving average, so the first
`LongLength` bars are still settling and carry no arrows.

## Check

`TrendDump` plus `tools/trend-check.js` recompute the EMAs, the GMMA, the VWAP, the VWMA and the
pullback arrows outside the terminal ([../development.md](../development.md#checks)).
`tools/harness/TrendShot.mq4` screenshots the renko chart with TrendMA alone.
