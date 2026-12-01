# VolumeZone indicator

`VolumeZone` is the Volume Zone Oscillator (VZO) by Walid Khalil (2009): the share of recent
volume that came on rising bars, from -100 to +100. It is the volume indicator with
overbought and oversold zones. It works on time bars and renko offline charts.

## Reading it

| Level | Meaning |
|---|---|
| Above +40 / below -40 | Most recent volume came with rising / falling bars |
| Above +60 / below -60 | Stretched: volume has been one-sided for a while |
| Between -5 and +5 | No side |

Khalil's own use is with the trend, not against it: in an uptrend, a dip toward 0 or below -40
that turns back up is a pullback ending. A reading above +60 in a range is overbought. On renko
every brick moves the same distance, so the VZO counts volume on up bricks against volume on
down bricks.

The December 2026 backtest found no edge in fading the zones or in their turns
([../research/backtest-2026-12.md](../research/backtest-2026-12.md)).

## Inputs

| Input | Default | Meaning |
|---|---|---|
| `VzoLength` | 14 | Length of both EMAs |

## Formula

```
signed = +volume if close > close[1], −volume if close < close[1], 0 otherwise
VZO    = 100 × EMA(signed, VzoLength) / EMA(volume, VzoLength)
```

Both EMAs start from the second bar. The first value is shown after `VzoLength` bars and swings
widely until the EMAs settle. The volume is the chart's tick volume, so on renko it follows the
builder's `VolumeMode` ([../settings.md](../settings.md)).

## Check

`VolumeDump` plus `tools/volume-check.js` recompute it outside the terminal
([../development.md](../development.md#checks)).
