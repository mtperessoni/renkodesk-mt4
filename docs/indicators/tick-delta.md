# TickDelta indicator

`TickDelta` shows buying minus selling volume per bar (the delta), or its running total. It works
on renko offline charts and on time charts.

## Where the numbers come from

Spot forex has no trade sides, so both are approximations of who pushed price:

| Chart | Source | Colour |
|---|---|---|
| Renko, bricks built live | Tick rule in the builder: an update's ticks count as buying when price rose since the previous update, selling when it fell | Strong green / red |
| Renko, bricks rebuilt from history | Estimated from each M1 candle: the share of the range below the close counts as buying (a close at the high is all buying) | Dim green / red |
| M1 | The same candle estimate, on each bar | Strong |
| Other time charts | The candle estimate summed over the M1 bars inside each bar | Strong; empty where M1 history does not reach |

The dim bricks carry flag `4` in the file ([../file-format.md](../file-format.md)). On them the
delta is a guess spread across every brick the candle touched, so it says little about one brick.
It also uses the candle's close, which comes after a brick that closed inside that candle.
A backtest that reads it at the brick's close sees the future
([../research/backtest-2026-12.md](../research/backtest-2026-12.md)).

A renko file written before format 2 has no buying volume. The indicator stays empty and prints
a message once. Let the builder rebuild the file (it does this by itself on its first run).

## Inputs

| Input | Default | Shows |
|---|---|---|
| `Display` | `DELTA_PERCENT` | Delta as a percentage of the bar's ticks, -100 to +100 |
| | `DELTA_TICKS` | Delta in ticks |
| | `DELTA_CUMULATIVE` | Running total of the delta, as a line |

The running total starts at the first bar on the chart, so only its shape means something, not
its level.

## Reading it

- A brick whose delta agrees with its direction: the move had initiative behind it.
- A brick against its delta (up brick, selling delta): absorption, someone filled the other side.
- The running total making a lower high while price makes a higher high: a delta divergence.

None of these showed an edge in the December 2026 backtest on historical bricks. Live bricks
have exact tick-rule data and are still untested.

## Check

`VolumeDump` plus `tools/volume-check.js` recompute the delta from the file and from M1
([../development.md](../development.md#checks)).
