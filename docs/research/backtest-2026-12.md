# Backtest, December 2026: context, flow and direction on Mean Renko

A short test, in MT4, of how often each reading points the right way, and of the
[trend-pullback setup](../setup/trend-pullback.md) in four layers.

## Verdict

- **Context** (EMA 14/21, VFI side): no reliable information about the next 5 bricks. Every
  |t| is below 2.6, with mixed signs across symbols.
- **Flow** (delta, VZO): no edge once each reading is taken when it is really known. Read at the
  brick's own close, the delta seemed to be right 55 to 57% of the time. That was look-ahead,
  explained below.
- **Direction** (last brick continues): none. GBPCHF leans slightly the other way.
- **Setup**: 0.1 to 0.4 pips gross per trade, t = 1.5 to 1.75 pooled (not significant), about
  23% winners. Spread plus commission of 0.3 to 1.5 pips turns every layer into a loss. The
  filters remove about 45% of the trades and do not change the average per trade measurably.

The data covers about eight weeks. A clear edge would have shown. A small one could hide in this
noise, but it would not pay for the costs at 2-pip bricks.

## Data

| Item | Value |
|---|---|
| Symbols | EURUSD, GBPCHF, NZDJPY, NZDUSD (RoboForex-Prime) |
| Bricks | 2 pips, `M66`, `VOL_TICKS`, built from M1 only (`StartTimeframe` M1, `MaxBricks` 60000) |
| Periods | Mid July to 6 August and 26 October to 1 December 2026 (NZDUSD: 28 July to 6 August and 10 October to 1 December) |
| Size | 12,000 to 36,000 bricks per symbol; 2,300 to 4,100 trades per layer, all symbols |

The terminal's M1 history has a hole from 6 August to October on every symbol. The study leaves
out readings and trades across it, and readings in the 260 bricks after it, while the
indicators still carry the old segment.

## Method

The script is `mql4/Scripts/MeanRenkoStudy.mq4`. It reads each renko file with `iMA` and
`iCustom` (VolumeFlow, VolumeZone, TickDelta) at default inputs.

**When a reading is known.** A brick rebuilt from history takes its volume and delta from the
whole M1 candle it closed in, including the part after it closed. So a reading counts only from
the end of that candle, and the trade or measurement starts at the candle's close price. Bricks
built live are known at their close.

**Readings.** For each brick, a predicted side (+1 or -1) for each reading. The measure is the
move from that price to the close of the 5th brick after it, in pips, minus the average move.
The `t` value is divided by √5 because 5-brick windows overlap.

**Trades.** One position at a time, entered and exited as in the setup page. Costs are subtracted
per trade.

**Data checks.** A reading is dropped when its entry price is not inside the brick forming at
that moment. On 26 October the history jump created about 60 bricks in one minute.

## Readings (tradable, pips per signal, t)

| Reading | EURUSD | GBPCHF | NZDJPY | NZDUSD |
|---|---|---|---|---|
| Last brick continues | -0.05 (-0.8) | -0.22 (-3.3) | -0.09 (-1.9) | -0.12 (-1.5) |
| EMA 14 vs EMA 21 | 0.04 (0.7) | -0.16 (-2.5) | -0.07 (-1.5) | -0.06 (-0.7) |
| VFI side of zero | -0.02 (-0.2) | 0.17 (2.6) | 0.03 (0.5) | 0.12 (1.5) |
| EMAs and VFI agree | 0.02 (0.3) | 0.00 (0.0) | -0.04 (-0.6) | 0.05 (0.5) |
| Delta sign of the brick | -0.05 (-0.8) | -0.12 (-1.9) | -0.06 (-1.3) | -0.06 (-0.7) |
| VZO rising or falling | -0.04 (-0.6) | -0.11 (-1.6) | -0.06 (-1.2) | -0.09 (-1.1) |
| Brick against its delta | -0.04 (-0.2) | -0.06 (-0.4) | -0.02 (-0.1) | 0.13 (0.6) |
| Fade VZO beyond ±40 | -0.02 (-0.2) | 0.02 (0.3) | -0.10 (-1.4) | -0.08 (-0.6) |
| VZO back from ±40 with the EMAs | -0.09 (-0.2) | -0.81 (-1.5) | -0.43 (-1.0) | -0.20 (-0.3) |

Naive version, read at the brick's own close: the delta sign was right 55.3%, 55.0%, 57.4% and
54.6% of the time, worth +0.4 to +0.7 pips per signal. All of it came from the candle's future.

## Setup layers (gross pips per trade)

| Layer | EURUSD | GBPCHF | NZDJPY | NZDUSD | All, t |
|---|---|---|---|---|---|
| EMAs + pullback + resumption brick | 0.27 | -0.09 | 0.19 | 0.14 | 1.51 |
| + VFI on the trade side | 0.33 | 0.06 | 0.19 | 0.17 | 1.60 |
| + VZO turning, not stretched | 0.35 | 0.07 | 0.09 | 0.23 | 1.61 |
| + delta with the trade | 0.22 | 0.06 | 0.20 | 0.37 | 1.75 |

The setup breaks even when the cost per trade equals its gross figure.

## Limits

- Historical bricks follow an assumed path inside each M1 candle (O-L-H-C or O-H-L-C), and
  their delta is a candle estimate. Sub-minute effects cannot be measured from M1.
- Eight weeks, one broker, one brick size.
- PVSRA and the warnings on the setup page were not tested.

## What would settle it

1. **Live bricks.** Run the builder with a large `MaxBricks` (60000) so live bricks are kept,
   for a few weeks, then rerun the study with `LiveBricksOnly = true`. Live bricks have
   tick-rule delta and real order.
2. **Larger bricks** (4 to 6 pips), where costs weigh less against the move.
3. **Tick history** from another source, through the JS engine in `tools/`.

## Reproduce

1. Attach `MeanRenkoBuilder` to an M1 chart of each symbol with `OfflinePeriod` 66,
   `StartTimeframe` M1 and `MaxBricks` 60000.
2. Run `MeanRenkoStudy` from the Navigator.
3. Read the outputs in `MQL4\Files`:
   - `MeanRenkoStudy.txt`: the report;
   - `MeanRenkoStudy_summary.csv`: one line per reading and layer;
   - `MeanRenkoStudy_trades.csv`: every trade;
   - `MeanRenkoStudy_<symbol>_66_bricks.csv`: the inputs of each brick.

Inputs: symbols, period, EMA lengths, horizon, pullback length, stretched VZO level, cost per
trade and `LiveBricksOnly`.
