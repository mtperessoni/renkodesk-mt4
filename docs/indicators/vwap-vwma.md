# VwapVwma indicator

`VwapVwma` draws a VWAP and two VWMAs on the price chart. Every colour, width, length and anchor
is an input. It works on time bars and renko offline charts.

## Reading it

| Line | Meaning |
|---|---|
| VWAP | The average price weighted by volume since the anchor (day, week, month) or over the last N bars. Price above it means the volume-weighted buyers of the period are in profit |
| VWAP bands | The VWAP plus and minus a volume-weighted standard deviation (off by default) |
| VWMA 1 and 2 | Moving averages that count a bar by its volume: busy bars pull them harder than quiet ones. Defaults 21 and 50 |

The volume is the chart's tick volume, so on renko it follows the builder's `VolumeMode`
([../settings.md](../settings.md)). Tick volume is activity, not traded size, so read the VWAP as a
volume-weighted reference price, not as the cost basis of institutions.

On a renko chart the anchors follow the clock, because a brick's time is its open time
([../file-format.md](../file-format.md)). A daily VWAP therefore restarts at the first brick of
the server day (or of `ResetHour`). Slow days give few bricks, so the line is built from fewer
points. The first bar of each period is left empty so the line breaks between periods.

## Inputs

| Input | Default | Meaning |
|---|---|---|
| `ShowVwap` | true | Draw the VWAP |
| `VwapAnchorBy` | `ANCHOR_DAILY` | Daily, weekly (restarts Monday), monthly or rolling |
| `ResetHour` | 0 | Server hour a daily, weekly or monthly VWAP restarts |
| `VwapBars` | 100 | Bars of the rolling VWAP |
| `VwapPrice` | typical | Price averaged: close, open, high, low, median, typical or weighted |
| `VwapColor`, `VwapWidth`, `VwapStyle` | blue, 3, solid | Look of the VWAP. MT4 draws any style but solid at width 1 |
| `ShowBands` | false | Draw the bands |
| `BandMultiplier` | 1.0 | Standard deviations of the bands |
| `BandColor` | steel blue | Band colour |
| `ShowVwma1`, `Vwma1Length`, `Vwma1Color`, `Vwma1Width` | true, 21, silver, 2 | First VWMA |
| `ShowVwma2`, `Vwma2Length`, `Vwma2Color`, `Vwma2Width` | true, 50, khaki, 2 | Second VWMA |
| `VwmaPrice` | close | Price the VWMAs average |

## Formula

```
VWAP  = sum(price x volume) / sum(volume)          over the period or the last N bars
sd    = sqrt(sum(price^2 x volume) / sum(volume) - VWAP^2)
VWMA  = sum(price x volume) / sum(volume)          over the last len bars
```

The code is shared with [TrendMA](trend-ma.md) in `mql4/Include/Trend/Common.mqh`.

## Check

`TrendDump` plus `tools/trend-check.js` recompute it outside the terminal
([../development.md](../development.md#checks)).
