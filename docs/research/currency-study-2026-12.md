# Currency strength study, December 2026

Does the CurrencyScanner filter help intraday? The `CurrencyStudy` script replays the panel on
history and measures what happened next. Short answer: it picks pairs that move a little more
than the others, but its direction has no proven edge.

## Method

- **Data:** H1 and D1 of the 28 pairs from RoboForex-Prime. The server gives 2048 H1 bars, so
  the test covers 13 August to 2 December 2026: 159 decisions.
- **Decisions:** 10:00 and 15:00 server time on weekdays (London and New York opens; the server
  runs at New York + 7). A decision uses only bars closed before it.
- **Inputs:** the panel's, from `Market.mqh`: moves in 14-day ATRs, efficiency over 12 H1 bars,
  ATR 6 over ATR 120, 20-day ADR, brick 0.25 × ATR(H1, 24) rounded to 0.2 pip.
- **Cost:** a fixed table of typical spread plus commission per pair (0.5 pip for EURUSD up to
  2.8 for GBPNZD). The terminal keeps no spread history.
- **Outcome:** the next 4 H1 bars of each pair, with no missing bar.
- **t-statistics** are over decisions, not trades: pairs at the same hour move together, so each
  decision counts once.
- **Check:** `tools/strength-check.js` recomputes every move, score, bias, filter, rank and
  summary number from the rows file and finds no difference.

## Activity: does the ranking find the pairs that move?

Top 5 by efficiency × ATR ratio against the mean of all pairs, same decision:

| Measure | Top 5 | All | Ratio | Top ahead | t |
|---|---|---|---|---|---|
| Range in recent H1 ATRs (14 bars) | 2.82 | 2.87 | 0.98 | 46.5% | −1.03 |
| Range in the pair's normal H1 ATR (120 bars) | 2.73 | 2.56 | 1.07 | 54.7% | 3.25 |
| Range per unit of cost | 32.7 | 28.9 | 1.13 | 50.9% | 2.93 |
| Efficiency of the next 4 h | 0.50 | 0.50 | 0.99 | 45.3% | −0.45 |

The top pairs move about 7% more than their usual hourly range, and 13% more per unit of cost.
That is volatility clustering: a pair that has been livelier than usual stays so for a few
hours. Measured against its own recent ATR, it does not move more, and its moves are no cleaner.
A real but small effect.

## Direction: does the bias call the side?

| Rule | Decisions | Trades | Hit | ATRs per trade | Gross pips | Net pips | t |
|---|---|---|---|---|---|---|---|
| 5-day strength gap, every pair | 159 | 4452 | 50.7% | 0.033 | 0.74 | −0.63 | 0.66 |
| Today's strength gap, every pair | 159 | 4452 | 51.3% | 0.063 | 0.69 | −0.68 | 1.24 |
| Both agree + breadth (bias) | 153 | 919 | 51.9% | 0.131 | 1.76 | 0.44 | 1.46 |
| Shortlist: bias + filters + top 5 | 87 | 161 | 56.5% | 0.319 | 4.36 | 3.29 | 1.79 |

The layers do add up, from no edge to a shortlist that looks profitable. It does not survive a
closer look:

- **Five trades carry it.** Without the five best, the shortlist makes 1.14 pips per trade, and
  the largest losses are as big as the largest wins (GBPJPY −94, +92).
- **One session.** 10:00 decisions made 4.7 pips per trade; 15:00 decisions made 0.0.
- **One bad month in four.** September lost 2.5 pips per trade.
- **Four rules were tried** on the same data, so the best t of 1.79 is weaker than it looks.
- **Four months** is one market regime. The H1 history the server gives is too short to test
  another.

## Verdict

Use the panel as a filter for what to open: it points at the currencies that are actually
moving and at pairs where costs weigh less. Do not take its BUY or SELL as a signal; the entry
still comes from the setup on the renko chart. Revisit the direction question when there is a
longer history, for example by saving the panel's readings live for a few months.

## Reproduce

```powershell
# Portable terminal from tools/harness; preset MQL4\Presets\CurrencyStudy.set with
# CloseTerminalWhenDone=true, so the terminal saves the history it downloads.
powershell -File tools\harness\run-portable.ps1 -Portable $P -Ini cstudy.ini -File CurrencyStudy.txt -Marker END
node tools\strength-check.js "$P\MQL4\Files\CurrencyStudy_rows.csv" "$P\MQL4\Files\CurrencyStudy_summary.csv"
```

`cstudy.ini` holds `[StartUp] Script=CurrencyStudy`, `ScriptParameters=CurrencyStudy.set`,
`Symbol=EURUSD`, `Period=H1`. The first run downloads the H1 and D1 history of all 28 pairs,
which needs a graceful close to be saved
([../development.md](../development.md#test-harness)).
