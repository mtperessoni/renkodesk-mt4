# Brick size

## What it measures

`BrickSize` is the distance from a brick's open to its close: the body, called H here.

Each brick opens at the middle of the previous one, so in a trend each close is only **H/2**
beyond the previous close. Some Mean Renko tools take that H/2 distance, in points, as their
setting and call it the "step".

```
up trend, H = 30 points
brick 1: open   0   close +30
brick 2: open +15   close +45     each close advances 15 points = the step
brick 3: open +30   close +60
```

## Converting from a step setting

On a 5-digit symbol: **BrickSize in pips = step in points / 5**.

| Step (points) | BrickSize (pips) | Brick (points) |
|---|---|---|
| 10 | 2.0 | 20 |
| 12 | 2.4 | 24 |
| 15 | 3.0 | 30 |
| 100 | 20 | 200 |

With `BrickUnit = UNIT_POINTS`, enter twice the step: a step of 15 is `BrickSize = 30`.

## Rounding

The brick must be an even number of points, so that its middle sits on a whole point. An odd
size is rounded up (25 points becomes 26), with a message when it comes from the inputs.

## Choosing a size

A smaller brick shows more detail and more noise. A larger one filters more noise and reacts
later. The size is a property of the symbol's volatility: what suits EURUSD is usually too small
for a JPY cross. Compare sizes side by side with two builders on two offline periods.
