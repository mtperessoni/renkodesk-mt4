# Status

As of 21 December 2026.

## Done

| Piece | Where |
|---|---|
| Mean Renko builder with brick-size bar and `Open chart` button | [../overview.md](../overview.md) |
| Classic Renko option (`BrickType`), with wicks, same file and no repaint | [../rules.md](../rules.md#classic-renko) |
| Builder kept off offline charts (template copies remove themselves) | [../reliability.md](../reliability.md) |
| Buying volume per brick, file format 2 | [../file-format.md](../file-format.md) |
| VolumeFlow, VolumeZone, TickDelta | [../INDEX.md](../INDEX.md#other-indicators) |
| Reference check of the three indicators against JS | [../development.md](../development.md#checks) |
| Backtest study and its results | [../research/backtest-2026-12.md](../research/backtest-2026-12.md) |
| Trend-pullback setup, marked as not validated | [../setup/trend-pullback.md](../setup/trend-pullback.md) |
| Portable test harness scripts | `tools/harness/README.md` |
| CurrencyScanner panel, with one-click renko, minimize, corners, drag and close | [../indicators/currency-scanner.md](../indicators/currency-scanner.md) |
| Currency strength study and its results | [../research/currency-study-2026-12.md](../research/currency-study-2026-12.md) |
| ATR ratio by hour of day: tested, panel unchanged | [../research/atr-by-hour-2026-12.md](../research/atr-by-hour-2026-12.md) |
| TrendMA (EMAs, VWAP, bordered VWMA, GMMA regime, pullback arrows; trailing line removed), TrendHisto and VwapVwma; reading aids, no edge claimed |
| Setup template `templates/RenkoDesk.tpl` (the owner's Default without third-party indicators and drawings) and README screenshots from it (`tools/harness/SetupShot.mq4`) | [../getting-started.md](../getting-started.md#use-the-setup-template) |
| GMMA regime probe: no help as a direction, maybe as a regime (exploratory) | [../research/gmma-regime-2026-12.md](../research/gmma-regime-2026-12.md) | [../indicators/trend-ma.md](../indicators/trend-ma.md), [../indicators/trend-histo.md](../indicators/trend-histo.md), [../indicators/vwap-vwma.md](../indicators/vwap-vwma.md) |

Last verified on 1 December 2026:
- engine test 125/125;
- VFI, VZO and delta match the JS reference to 5e-11 on EURUSD M1, M15 and renko M66;
- everything compiled with 0 errors and 0 warnings and deployed to the owner's terminal.

Last verified on 2 December 2026:
- strength test 322/322;
- `tools/strength-check.js` recomputes the study with no difference;
- end to end in the portable terminal: panel ready, EURJPY opened from a clean state (template,
  builder, 1000 bricks, offline M63), screenshots in `docs/images/`;
- engine test 233/233 (Mean Renko cases unchanged, classic Renko added);
- strength test 328/328; hourly study runs at 1, 2 and 4 h plus Asia verified by
  `strength-check.js` with no difference;
- classic Renko EURUSD M64 and Mean Renko M63 built, restarted and resumed: `no-repaint.js` and
  `brick-check.js` clean on 1078 and 1212 closed bricks.

Last verified on 8 December 2026:
- TrendMA, VwapVwma and TrendHisto match `tools/trend-check.js` to 5e-11 on every column, on EURUSD
  M1 (65,000 bars), M15 and renko M66, including 241 to 1063 buy arrows per chart;
- everything compiled with 0 errors and 0 warnings and deployed to the owner's terminal.
- Later the same day, TrendMA rewritten (no trailing line, GMMA regime, pullback arrows, new
  look): `trend-check.js` matches every column to 5e-11 on the same three charts (123 to 849 buy
  arrows per chart); `TrendShot` screenshot in `docs/images/trendma-renko.png`; deployed with 0
  errors and 0 warnings.

## Published

- Public repository: `github.com/mtperessoni/renkodesk-mt4` (MIT), created and pushed on 21 December
  2026 with every local commit, description and topics. `origin` points to it.
- The old public repository `meanrenkobars-mt4` still exists and still serves one commit from
  before the history rewrite by its SHA. Deleting it is the owner's decision.
- The social preview (`docs/images/social-preview.png`) is uploaded by hand in the repository's
  Settings; GitHub has no API for it.

## Waiting on the owner

- On its next run, the owner's builder rebuilds its renko files once, because the file format
  changed to 2.
- The owner's `Default.tpl` carries PVSRA, Sessions, VolumeFlow, VolumeZone and drawings
  (checked on 2 December 2026; no builder any more). Every chart opened from it gets them, and
  PVSRA fails with "array out of range" on a fresh M1 chart. It was not changed.

## Next

1. Save the scanner's readings live for a few months, then rerun the direction question on
   that longer history ([../research/currency-study-2026-12.md](../research/currency-study-2026-12.md#verdict)).
2. Rerun the study with 4 to 6 pip bricks, where costs weigh less, and add the GMMA regime and
   the VWAP side as layers ([../research/gmma-regime-2026-12.md](../research/gmma-regime-2026-12.md)).
3. Test `VOL_PER_MINUTE` and the combination of VFI on M15 for context with VZO on renko for
   timing ([../guides/reading-volume.md](../guides/reading-volume.md)).
4. Collect live bricks (`MaxBricks` 60000) for a few weeks, then run the study with
   `LiveBricksOnly`.
