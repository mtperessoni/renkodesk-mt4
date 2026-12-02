# CurrencyScanner

A panel on any chart that answers one question before you open a chart: which pairs are worth
looking at now? It ranks the eight major currencies, lists the pairs where a strong currency
meets a weak one with room left to move at an acceptable cost, and opens a pair's Mean Renko
chart with one click.

It is a filter for attention, not an entry signal. The study behind it found no proven edge in
the direction it suggests; see [What the test showed](#what-the-test-showed).

![The panel](../images/currency-scanner.png)

## Install

1. Deploy (`tools/deploy.ps1`) or copy `CurrencyScanner.mq4` and the
   `Include\CurrencyStrength` folder, then compile.
2. Attach `CurrencyScanner` to any chart, H1 is a good host. The panel draws in the top-left
   corner.
3. The first time, the terminal downloads H1 and D1 history for the 28 pairs. The panel shows
   "Loading history" until 24 of them are ready.

The 28 pairs must exist in Market Watch under their plain names (`EURUSD`), or with the suffix
set in `SymbolSuffix`.

## Reading the panel

**Strength (left).** The eight currencies, strongest over five days first.

| Column | Meaning |
|---|---|
| 5 days | Mean move of the currency against the other seven since the close five days ago, in daily ATRs. |
| Today | The same since today's open (server day). |
| Up in | In how many of its seven pairs the currency gained today. Green at 5 or more, red at 2 or less. |

A pair's move counts for its base currency and against its quote currency, measured in that
pair's 14-day ATR so that every pair weighs the same.

**Shortlist (right).** A pair has a **bias** when the same currency is the stronger one over five
days and today, the strong side gained in at least 5 of its 7 pairs today and the weak side in at
most 2. BUY means the base currency is the strong one.

A pair with a bias then has to pass two filters:

| Column | Filter | Why |
|---|---|---|
| Range | Today's range is at most 70% of the 20-day average daily range. | Late in a day's range there is less left to catch. |
| Cost | Spread plus commission is at most 35% of the suggested brick. | On small bricks costs eat the move. |

Passing pairs are ranked by **Effic. × ATR x**:

| Column | Meaning |
|---|---|
| Effic. | Efficiency of the last 12 H1 bars: net move divided by the path travelled, 0 to 1. |
| ATR x | Recent H1 ATR (6 bars) over the long H1 ATR (120 bars). Compare pairs with each other, not with 1: the value follows the clock (mean 0.88 at 10:00 server, 1.26 at 18:00), and the ranking works better this way than against the same hours of earlier days ([../research/atr-by-hour-2026-12.md](../research/atr-by-hour-2026-12.md)). |
| Brick | Suggested brick: 0.25 × the 24-bar H1 ATR, rounded to 0.2 pip, at least 1 pip. |

Below the shortlist, "Bias, but filtered out" lists the pairs with a bias that failed a filter,
with the filter's name. The panel recomputes every 30 seconds.

## Moving and hiding the panel

Four controls sit at the top right of the panel:

| Control | What it does |
|---|---|
| `:::` grip | Drag it to move the panel anywhere. It is a selected object, so drag its centre point. |
| Line button | Minimizes the panel to one line with the best pairs (up to four). Click a pair to open it, as in the full panel. The box button expands it again. |
| Corner button | Sends the panel to the next corner: top left, top right, bottom right, bottom left. The filled square shows where it goes next. On the right the panel is anchored to the right edge, so it stays beside the price scale when the window is resized. |
| `x` button | Closes the panel to a small `Scanner` tab, with the number of pairs that pass. Click the tab to reopen it. |

Minimized, in the top right corner:

![The minimized panel](../images/currency-scanner-min.png)

Closed:

![The closed panel](../images/currency-scanner-closed.png)

The panel remembers its state and place on the chart, through timeframe changes and restarts of
the terminal. Removing the indicator forgets them.

## Opening a pair

Click the **Open** button or the pair's name. The panel:

1. brings the pair's renko chart (offline period `RenkoPeriod`, default `M63`) to the front if it
   is already open;
2. otherwise asks a chart of the pair that already runs a builder for that period to open it,
   keeping that builder's brick;
3. otherwise opens an M1 chart of the pair with `MeanRenkoBuilder` at the suggested brick, waits
   for the builder to load its history, then opens the renko chart. The status line shows
   "building ... renko" meanwhile.

The M1 chart uses the panel chart's colours and the template file `MQL4\Files\CurrencyScanner.tpl`,
which the panel writes each time. The renko chart opens with your `Default.tpl`, as every chart
does. If the builder needs more than five minutes, the panel gives up waiting; press the
builder's `Open chart` button later.

![A pair opened from the panel](../images/currency-scanner-renko.png)

## Inputs

| Input | Default | Meaning |
|---|---|---|
| `RefreshSeconds` | 30 | Seconds between recomputations. |
| `ShortlistSize` | 5 | Most pairs on the shortlist. |
| `MinBreadth` | 5 | Pairs of 7 the strong side must lead today. |
| `MaxAdrUsed` | 0.7 | Largest share of the average daily range already used today. |
| `MaxCostBrick` | 0.35 | Largest cost as a share of the suggested brick. |
| `BrickAtrFactor` | 0.25 | Suggested brick as a share of the 24-bar H1 ATR. |
| `CommissionPips` | 0.7 | Commission per round trip in pips, added to the live spread. |
| `SymbolSuffix` | empty | Suffix of the broker's symbol names, if any. |
| `RenkoPeriod` | 63 | Offline period of the renko charts it opens. |
| `BuilderName` | `MeanRenkoBuilder` | Builder put on new M1 charts. |
| `PanelX`, `PanelY` | 12, 24 | Distance of the panel from the left and top edges in the left and top corners. |

## What the test showed

`CurrencyStudy` replays the panel at 10:00 and 15:00 server time (London and New York opens)
over the H1 history the server gives, about four months, and measures the next four hours
([../research/currency-study-2026-12.md](../research/currency-study-2026-12.md)):

- **Activity: a small, real effect.** Shortlisted pairs moved about 7% more than all pairs,
  measured in each pair's normal hourly range. Their range per unit of cost was about 13% higher.
- **Direction: no proven edge.** The shortlist's side was right 56% of the time, but most of the
  profit came from five trades, the 15:00 decisions earned nothing, and the sample is short.

So use it to choose what to open, then read the chart with your own setup.

## Code

| File | Role |
|---|---|
| `mql4/Include/CurrencyStrength/Strength.mqh` | Pairs, scores, breadth, bias, filters, rank, brick. Pure arithmetic. |
| `mql4/Include/CurrencyStrength/Market.mqh` | Reads one pair's inputs at a decision time, live or historical. |
| `mql4/Indicators/CurrencyScanner.mq4` | The panel and the open-renko logic. |
| `mql4/Scripts/CurrencyStrengthTest.mq4` | Hand-computed cases for `Strength.mqh`. |
| `mql4/Scripts/CurrencyStudy.mq4` | The historical replay. |
| `tools/strength-check.js` | Recomputes the study from its rows file and compares every number. |
