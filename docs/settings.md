# Settings

| Input | Default | What it does |
|---|---|---|
| `BrickSize` | `2.0` | Brick size, from open to close. See [brick-size.md](brick-size.md). |
| `BrickUnit` | `UNIT_PIPS` | Unit of `BrickSize`: pips or points. On 3- and 5-digit symbols one pip is ten points. |
| `BrickType` | `BRICK_MEAN` | Mean Renko, or classic Renko with a two-brick reversal ([rules.md](rules.md#classic-renko)). |
| `OfflinePeriod` | `63` | The `M` number of the offline chart and file name (`EURUSD63.hst`). |
| `MaxBricks` | `1000` | Closed bricks kept in the file. At least 10. |
| `StartTimeframe` | `PERIOD_W1` | Coarsest timeframe used to reach old history. |
| `VolumeMode` | `VOL_TICKS` | Volume written per brick: ticks, or ticks per minute. See below. |
| `CandleMode` | `true` | Switches the offline chart to candlesticks so the wicks show. |
| `RefreshMs` | `1000` | How often the forming brick is redrawn, in milliseconds. At least 100. |

## OfflinePeriod

Use a number that is not a standard timeframe (1, 5, 15, 30, 60, 240, 1440, 10080, 43200) and
that no other tool writes to. The builder refuses a file it did not create.

## VolumeMode

- `VOL_TICKS`: the number of ticks while the brick formed. A slow brick collects more ticks than
  a fast one, so this mixes activity with duration.
- `VOL_PER_MINUTE`: ticks per minute of the brick's life, rounded. It measures intensity and
  suits volume readings on renko better. The raw tick count stays in `real_volume`
  ([file-format.md](file-format.md)).

## What a change does

A change of `BrickSize`, `BrickUnit`, `BrickType` or `VolumeMode` rebuilds the file. The other
inputs keep it. To see both types of the same symbol, run two builders with different
`OfflinePeriod` values (for example M63 Mean Renko and M64 classic): one period has one builder.
The brick size can also change from the bar without opening the inputs ([control-bar.md](control-bar.md)).
