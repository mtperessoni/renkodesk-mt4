# Setup: trend pullback on Mean Renko

**Status: hypothesis, not validated.** The December 2026 backtest found no edge after costs
([../research/backtest-2026-12.md](../research/backtest-2026-12.md)). Use it as a checklist for
discretionary reading and paper trading, not as a system.

## Charts

| Chart | Indicators |
|---|---|
| Renko offline chart (2 pips, `M63`) | EMA 14 and EMA 21 (close), PVSRA, Sessions |
| Below it | `VolumeFlow`, `VolumeZone`, `TickDelta` ([../INDEX.md](../INDEX.md#other-indicators)) |

## Rules (as tested)

For a long; a short mirrors it.

1. **Context.** EMA 14 above EMA 21 and the brick closes above EMA 21.
2. **Pullback.** Within the last 6 bricks, a down brick closed at or below EMA 14.
3. **Trigger.** An up brick right after a down brick (the resumption brick).
4. **Filters**, added one at a time in the backtest:
   1. VFI above zero;
   2. VZO rising and below +60 (not stretched);
   3. the trigger brick's delta is buying.
5. **Entry.** At the next price once the trigger brick is known. On historical bricks that is the
   close of the M1 candle that closed it.
6. **Stop.** Beyond the lowest low of the pullback, at least one brick away.
7. **Exit.** At the close of the first brick that closes below EMA 21, or at the stop.

## Warnings (read on the chart, not tested)

- PVSRA climax bar against the position: effort that may stop the move.
- Delta against the trigger brick: absorption.
- New price high while VFI makes a lower high: the flow is fading.

## Checklist

- [ ] EMAs aligned and price on the trend side of EMA 21
- [ ] Pullback touched EMA 14 within 6 bricks
- [ ] Resumption brick closed
- [ ] VFI on the trade side, VZO turning and not stretched
- [ ] Delta with the trade, and no PVSRA climax against it
- [ ] Stop placed beyond the pullback, cost of the trade known
- [ ] Spread plus commission well below the expected move. With 2-pip bricks the setup averaged
      0.1 to 0.4 pips gross per trade, less than typical costs.
