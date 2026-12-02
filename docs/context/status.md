# Status

As of 2 December 2026.

## Done

| Piece | Where |
|---|---|
| Mean Renko builder with brick-size bar and `Open chart` button | [../overview.md](../overview.md) |
| Builder kept off offline charts (template copies remove themselves) | [../reliability.md](../reliability.md) |
| Buying volume per brick, file format 2 | [../file-format.md](../file-format.md) |
| VolumeFlow, VolumeZone, TickDelta | [../INDEX.md](../INDEX.md#other-indicators) |
| Reference check of the three indicators against JS | [../development.md](../development.md#checks) |
| Backtest study and its results | [../research/backtest-2026-12.md](../research/backtest-2026-12.md) |
| Trend-pullback setup, marked as not validated | [../setup/trend-pullback.md](../setup/trend-pullback.md) |
| Portable test harness scripts | `tools/harness/README.md` |

Last verified on 1 December 2026:
- engine test 125/125;
- VFI, VZO and delta match the JS reference to 5e-11 on EURUSD M1, M15 and renko M66;
- everything compiled with 0 errors and 0 warnings and deployed to the owner's terminal.

## Published

- `origin/main` on GitHub stops at `03f0f5d` (open-chart button). Every later commit is local
  until the owner asks for a push.
- After the history rewrite, GitHub still serves one old commit by its SHA. Only deleting and
  recreating the repository removes it. That is the owner's decision.

## Waiting on the owner

- On its next run, the owner's builder rebuilds its renko files once, because the file format
  changed to 2.
- The owner's `Default.tpl` contains a builder and drawings. Every chart opened from it gets
  them. A clean template is recommended; it was not changed.

## Next

1. A currency-strength scanner: a filter that ranks the eight currencies and points to the
   pairs worth opening (requested on 2 December 2026).
2. Rerun the study with 4 to 6 pip bricks, where costs weigh less.
3. Test `VOL_PER_MINUTE` and the combination of VFI on M15 for context with VZO on renko for
   timing ([../guides/reading-volume.md](../guides/reading-volume.md)).
4. Collect live bricks (`MaxBricks` 60000) for a few weeks, then run the study with
   `LiveBricksOnly`.
