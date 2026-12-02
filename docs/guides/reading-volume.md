# Reading VolumeFlow and VolumeZone

How to use the two volume indicators, with what the December 2026 backtest says about each.
The formulas are in [../indicators/volume-flow.md](../indicators/volume-flow.md) and
[../indicators/volume-zone.md](../indicators/volume-zone.md).

## Two different questions

| Indicator | Question | Speed |
|---|---|---|
| VolumeFlow (VFI) | Who has been in control over the last 130 bars? Context. | Slow |
| VolumeZone (VZO) | Is the recent move running out of volume? Timing. | Fast (14) |

## VolumeFlow

**What moves it.** Volume on one side, measured against normal volume.

- Heavy volume on rising bars pushes it up, and heavy volume on falling bars pushes it down.
- Heavy volume on both sides cancels out.
- If all volume doubles at once, the VFI barely moves: the window sum doubles, and so does the
  average it is divided by.
- It also moves when an old bar leaves the 130-bar window, with nothing new happening.

**Reading it**

- **Above zero**: more capped volume on rising bars, so the bias is long. **Below zero**: the
  reverse.
- **Slope**: rising steeply means the trend has fuel; flattening means it is tiring.
- **Divergence**: price makes a new high while the VFI makes a lower one. This is its most
  useful signal.
- **Crossing its signal line**: noise. Do not use it as a trigger.

**The zero line is a boundary, not a support.** Nothing pulls the VFI back to zero. In a healthy
uptrend, a pullback that keeps the VFI above zero shows the trend intact. A cross that stays on
the other side for several bars shows that control has changed. Around a range it crosses back
and forth and says nothing. In the backtest, the side of zero alone was right 49.8 to 52.2% of
the time about the next 5 bricks.

**Lines on the VFI**

- **Trend lines** through its rising lows or falling highs can be drawn. A break while price
  still holds warns that the flow is fading: protect the position and open no new one. It is
  not a reversal signal.
- **Divergence lines** join two price highs and the two matching VFI highs.
- **Horizontal levels** mean little. The value is relative to the window and the average
  volume, so the same number weeks apart is not the same flow.
- **Short lines work better.** Bars leave the window, so a line longer than 130 bars compares
  values on different bases.

**Where to use it.** On a time chart (M15 or H1) as a regime filter. On renko it mostly repeats
the moving averages: every brick passes its price filter, so it becomes OBV over a window, and
it added nothing in the backtest.

## VolumeZone

**Reading it**

| Level | Meaning |
|---|---|
| Above +40 / below -40 | Most recent volume came with rising / falling bars |
| Above +60 / below -60 | Stretched |
| Between -5 and +5 | No side |

- **In a trend, trade with it.** In an uptrend, wait for the VZO to drop toward 0 or -40 and turn
  up: the pullback has lost volume. Mirror this in a downtrend.
- **In a clear range only**, above +60 is overbought and below -60 is oversold.
- **Do not sell just because it is above +40.** In a trend it stays there. Fading ±40 was right
  48% of the time in the backtest.

## Using them together

1. **Context**: VFI on M15 or H1. Trade only on its side.
2. **Timing**: VZO on the renko chart. Wait for the pullback to cool and turn with the context.
3. **Trigger**: price. A resumption brick at a level that matters (session, previous high or
   low, PVSRA).
4. **Do not stack confirmations of the same kind.** The VFI next to EMAs on one chart is the
   same information twice.

## Settings that matter on renko

- **`VolumeMode = VOL_PER_MINUTE`.** With `VOL_TICKS`, slow bricks collect more volume just by
  taking longer, which distorts both indicators ([../settings.md](../settings.md#volumemode)).
- **`MaxBricks` of at least 3000** for the VFI, which needs 259 bricks before its first value.

## What is tested

Only the readings in [../research/backtest-2026-12.md](../research/backtest-2026-12.md), on
2-pip bricks with `VOL_TICKS`. None of them had an edge there. The combination above,
`VOL_PER_MINUTE` and lines drawn on the VFI are untested.
