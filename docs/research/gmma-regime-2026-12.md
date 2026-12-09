# GMMA regime on renko, December 2026 (exploratory)

Does the Guppy Multiple Moving Average (GMMA: EMAs 3, 5, 8, 10, 12, 15 and 30, 35, 40, 45, 50,
60) say more about the next bricks than the EMA 14/21 context? This is a probe on the owner's
renko files, not a backtest. It decided what [TrendMA](../indicators/trend-ma.md) uses the GMMA
for.

## Verdict

- **As a direction, the GMMA adds nothing.** Groups fully separated read the same as EMA 14
  above or below EMA 21.
- **As a regime, it may.** While the long group widens, the reading nearly doubles. While it
  narrows, or while the groups are intertwined, it is about zero. TrendMA uses it to say when
  not to trade.
- **Entering during the pullback is worse than nothing.** With price back inside the short group,
  the next 5 bricks went against the trend more often. Wait for the brick that resumes the trend.

The best reading is +0.185 brick over 5 bricks, about 0.4 to 1.3 pips gross with these brick
sizes, against 0.3 to 1.5 pips of costs. It is carried by a few pairs (AUDUSD, USDJPY) while
GBPNZD and GBPCHF go the other way, and six readings were looked at together, so t = 2.9 is at
the edge of chance. Treat it as a hypothesis for the study in
[backtest-2026-12.md](backtest-2026-12.md), with tradable entries and costs.

## Data

The owner's renko files on 8 December 2026: 13 files of offline period 63 (Mean Renko) and one of
64 (classic Renko), about 1,000 bricks each and 10,024 for EURUSD M63. Brick sizes 2 to 7 pips.
About 21,700 readings in all, the first 120 bricks of each file skipped while the EMAs settle.

## Method

`node tools/gmma-probe.js [H]` with `MT4_HISTORY` set. For each brick, a reading gives a side
(+1 or -1); the measure is the move from its close to the close H bricks later (H = 5), in bricks,
signed by that side. `t` is divided by √H because the windows overlap. No costs, and the entry is
the brick's close, which a live trade cannot get: the numbers compare readings, they are not
trade results.

## Results (H = 5)

| Reading | Readings | Mean (bricks) | t | Right |
|---|---|---|---|---|
| A. EMA 14 vs EMA 21 | 21,658 | +0.095 | 2.20 | 47.9% |
| B. GMMA groups fully separated | 16,453 | +0.112 | 2.25 | 47.9% |
| C. Groups intertwined (side of EMA 14/21) | 5,205 | +0.031 | 0.35 | 47.5% |
| D. Separated, long group widening over 3 bricks | 10,506 | +0.185 | 2.92 | 48.6% |
| E. Separated, long group narrowing | 5,947 | -0.015 | -0.19 | 46.8% |
| F. Separated, price back inside the short group | 5,259 | -0.114 | -1.30 | 43.9% |

Every reading is right less than half the time. The positive means come from larger moves when
right, so the result depends on the exit as much as on the entry.

Per file, the mean of D ranged from -0.52 (GBPNZD) to +1.61 (AUDUSD), positive on 8 of 14 files.
`gmma-probe.js` prints the full table.
