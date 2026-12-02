# ATR ratio by hour of day, December 2026

The panel's **ATR x** compares the last 6 H1 bars with the last 120. The 120 bars mix every
session, so the ratio rises and falls with the clock. Would comparing with the same clock hours
on earlier days rank the pairs better? Short answer: no. The panel keeps its ratio. What the
clock changes is how to read the number, not the ranking.

## Method

- **Rankings compared on the same decisions:** efficiency × ATR ratio, with the ratio against
  - the last 120 H1 bars (the panel);
  - the same 6 clock hours on the 10 earlier days with data;
  - the same 6 clock hours on the 20 earlier days with data.
  Days without bars (weekends, holidays) are skipped, and a day counts when it has at least
  half of the hours (`CsSessionRatio` in `Strength.mqh`, tested in `CurrencyStrengthTest`).
- **Decisions:** every hour from 09:00 to 18:00 server time, 2 September to 2 December 2026,
  about 650 decisions. A separate run covers 03:00 to 08:00 (Asia), 393 decisions.
- **Outcome:** the next 1, 2 and 4 hours. Top 5 of each ranking against the mean of all pairs,
  and each same-hours top 5 against the panel's top 5 (`vs panel`).
- **Overlap:** with hourly decisions, windows of 2 and 4 hours overlap, so the t values below are
  divided by √2 and √4 (see [../context/lessons.md](../context/lessons.md#backtests)).
- **Decision rule, set before the runs:** switch the panel if a same-hours ranking moves at least
  as much as the panel's, with t ≥ 2, at 2 of the 3 horizons, on the range measured in the pair's
  normal H1 ATR.
- **Check:** `tools/strength-check.js` recomputes every ranking, lift and comparison from the
  rows file and finds no difference, on all four runs.

## Results

Range in the pair's normal H1 ATR, all decisions (09 to 18):

| Horizon | Panel: top / all | t | Same hours 10 d: top | vs panel t | Same hours 20 d: top | vs panel t |
|---|---|---|---|---|---|---|
| 1 h | 1.387 / 1.243 (×1.12) | 9.9 | 1.383 | −0.6 | 1.375 | −1.8 |
| 2 h | 1.925 / 1.749 (×1.10) | 6.4 | 1.918 | −0.5 | 1.910 | −1.0 |
| 4 h | 2.617 / 2.406 (×1.09) | 4.1 | 2.614 | −0.1 | 2.603 | −0.6 |

Neither same-hours ranking moves as much as the panel's at any horizon, so the rule keeps the
panel. The other measures agree:

- **Range per unit of cost**, whose denominator does not depend on any ATR: the panel's top is
  ahead of both same-hours rankings (vs panel t −2.0, −1.4 and −1.1 at 1, 2 and 4 h).
- **Range in recent H1 ATRs:** the 10-day ranking is slightly ahead (t 0.8, 0.6, 0.8), not
  significant.

By session, 10-day ranking against the panel, range in normal ATR:

| Session | 1 h | 2 h | 4 h |
|---|---|---|---|
| Asia (03 to 08) | | −1.9 | |
| London (09 to 14) | +1.7 | +1.5 | +1.3 |
| New York (15 to 18) | −2.3 | −2.4 | −2.0 |

The same-hours ratio helps a little in London and hurts in New York and Asia. The time-of-day
"bias" is partly a signal: a pair that is lively in its own session now stays lively for the
next hours, and the 120-bar ratio rewards exactly that.

## What the clock changes: the absolute value

Mean ATR x over the 28 pairs by decision hour (server time; Brasília is 5 hours behind):

| Server hour | 03 | 06 | 09 | 10 | 12 | 14 | 16 | 18 |
|---|---|---|---|---|---|---|---|---|
| ATR x, 120 bars | 0.84 | 1.00 | 0.86 | 0.88 | 0.99 | 1.08 | 1.18 | 1.26 |
| Pairs above 1 | 23% | 41% | 24% | 24% | 40% | 53% | 69% | 76% |
| Same hours, 20 days | 0.99 | 1.04 | 1.05 | 1.05 | 1.06 | 1.06 | 1.05 | 1.05 |

So "ATR x above 1 means livelier than usual" holds only in the afternoon. In the morning most
pairs sit below 1 while being normal for the hour. Read the panel's order, not a threshold on
ATR x.

## Reproduce

Portable terminal and `cstudy.ini` as in
[currency-study-2026-12.md](currency-study-2026-12.md#reproduce), with
`DecisionHours=9,10,11,12,13,14,15,16,17,18` and `HorizonHours` 1, 2 and 4 (one run each), plus
`DecisionHours=3,4,5,6,7,8` with `HorizonHours=2`. Each report lists the three rankings by
session; `strength-check.js` verifies each run.
