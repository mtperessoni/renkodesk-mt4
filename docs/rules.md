# Brick rules

With brick size H, in points:

1. **Open.** A brick opens at the middle of the previous brick: `(open + close) / 2`.
2. **Close.** It closes when price moves **strictly** beyond `open + H` or `open - H`. Touching
   the level is not enough.
3. **Close is capped.** The close is exactly `open ± H`, even when price jumped further. The rest
   of the move opens the next bricks at once.
4. **Wicks.** High and low keep the real extremes, but only on the side opposite the close. An up
   brick can have a lower wick, never an upper one.
5. **Grid.** Every open and close sits on a fixed grid of H/2 counted from zero, in whole points.
   The same price history always gives the same bricks.

## Example, H = 20 points

```
open at 100. Price goes 105, 92, 121.
  92  -> still inside 80..120, low = 92
  121 -> beyond 120: brick closes at 120 (up), low 92 is its lower wick
next brick opens at 110 (middle of 100..120) and needs > 130 or < 90
```

## From candles to bricks

The builder rebuilds the price path inside each source candle:

- a bullish or doji candle goes Open, Low, High, Close;
- a bearish candle goes Open, High, Low, Close.

History uses the finest timeframe available for each period: M1 where it exists, then M5, M15
and so on up to `StartTimeframe`. A coarse candle is used only when it ends before the finer
data starts.

## Times and volume

- A brick's time is the time of the price that opened it. Several bricks completed by one price
  get one second each, so times always increase.
- The volume of each update is shared equally by all the bricks it touched. The remainder goes
  to the brick that stays open.

How the bricks are stored: [file-format.md](file-format.md).
