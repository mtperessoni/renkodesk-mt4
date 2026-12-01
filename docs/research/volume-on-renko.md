# Volume indicators on Mean Renko

Research notes for choosing a volume reading to backtest with a moving-average setup.

## What the volume is

Spot forex has no central volume. MT4 counts price changes (ticks), and the builder writes those
per brick ([settings.md](../settings.md)).

- Caspar Marney's 2011 study found about 90% correlation between tick volume and traded volume
  for EURUSD, GBPUSD, USDJPY and EURCHF, over long periods. Short windows were left untested.
- One tick can be a small or a very large trade, and counts depend on the broker's feed.

Tick volume reads **relative activity**, not order size.

## What each indicator becomes on Mean Renko

Every brick moves the same distance, and its close is always the extreme of its body.

| Indicator | On Mean Renko | Verdict |
|---|---|---|
| CMF, Accumulation/Distribution, Klinger | Close location in the range is always +1 or -1, so they collapse into OBV. | Adds nothing |
| RSI | Mostly the share of up bricks over the window. | Weak |
| MFI ("RSI with volume") | The share of up-brick volume over the window, 0 to 100. | Usable |
| OBV | Running sum of signed brick volume. | Usable, unbounded |
| VFI (Katsanos 2004, LazyBear version) | OBV over a window with an outlier cap, normalised, with a signal line. Its price filter does nothing on renko, since every brick passes it. | Best of the flow family |

## Caveats

1. **Volume means effort on renko.** Every brick is the same result, so its volume is the effort
   needed for it. High volume on an up brick can mean absorption (hard to rise), which is
   bearish. Flow indicators read the same volume as buying pressure.
2. **Duration bias.** With `VOL_TICKS`, slow bricks carry more volume than fast ones, so
   consolidations outweigh impulses. `VOL_PER_MINUTE` removes most of this.
3. **Overlap with moving averages.** VFI and OBV follow price direction. Next to moving averages
   they mostly confirm the same thing twice, not two independent things.
4. **Time charts have their own bias.** Tick volume follows the session clock (London and New
   York opens), so a window of 130 M5 bars rises and falls with the hour.

Effort versus result is where volume can add information on renko: bricks with abnormal volume
against their average (climax, absorption), and divergences, where new extremes come with less
and less effort.

For MT4, on time and renko charts, there are:

- [VolumeFlow](../indicators/volume-flow.md) (VFI), for the flow;
- [VolumeZone](../indicators/volume-zone.md) (VZO), for overbought and oversold;
- [TickDelta](../indicators/tick-delta.md), for buying against selling.

## Backtest plan

The first short test, inside MT4, is in [backtest-2026-12.md](backtest-2026-12.md). The plan
below is for a longer one.

Rebuild bricks outside MT4 with the JS engine from `tools/reference-check.js` on long M1 or tick
history. The terminal's own M1 covers about two months, so the backtest needs more data. Then
compare on the same moving-average setup:

1. moving averages alone;
2. plus VFI on renko, `VOL_TICKS`;
3. plus VFI on renko, `VOL_PER_MINUTE`;
4. plus VFI on M15 as a filter;
5. plus an effort-versus-result rule per brick.

Rules for a fair test: enter on the next price after a brick closes (a brick's close price is
not tradable), include the spread, and judge only on data kept out of the tuning.

## Sources

- [Volume Flow Indicator (LazyBear), TradingView](https://tradingview.com/script/MhlDpfdS-Volume-Flow-Indicator-LazyBear)
- [Katsanos, "Using Money Flow to Stay With the Trend", TASC, June 2004](https://www.traders.com/Documentation/FEEDbk_docs/2004/06/Abstracts_new/Katsanos/kats.html)
- [Traders' Tips, TASC, June 2004](https://www.traders.com/Documentation/FEEDbk_docs/2004/06/TradersTips/TradersTips.html)
- [Tick volume versus real volume study (Marney)](https://c.mql5.com/forextsd/forum/145/fxvolume_tick_volume_vs_real_volume_study_1.pdf)
- [Tick volume in Forex, EarnForex](https://www.earnforex.com/guides/tick-volume-in-forex)
- [Real volume versus tick volume, MQL5](https://www.mql5.com/en/blogs/post/741311)
