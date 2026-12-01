# File format

The builder writes a standard MT4 history file, version 401: a 148-byte header, then one 60-byte
`MqlRates` record per brick. The last record is the forming brick.

## Header

Standard fields: version, copyright, symbol, period (`OfflinePeriod`), digits. The builder also
uses the 13 spare integers at offset 96 to mark and resume its own files:

| Index | Content |
|---|---|
| 0 | Marker `0x424B524D`. A file without it belongs to another tool and is never touched. |
| 1 | Brick size in points |
| 2 | Format version, 1 |
| 3 | `VolumeMode` |
| 4 | Time of the last M1 candle processed |
| 5 | Its volume already counted |
| 6, 7 | Its high and low already seen, relative to the forming brick's open |

Fields 4 to 7 let a restart continue inside the same minute without counting ticks twice.

## Records

| Field | Content |
|---|---|
| `time` | Brick open time ([rules.md](rules.md)) |
| `open`, `high`, `low`, `close` | Brick prices |
| `tick_volume` | Ticks, or ticks per minute, by `VolumeMode` ([settings.md](settings.md)) |
| `spread` | Flags: `1` gap brick, `2` built from candles coarser than M1 |
| `real_volume` | Raw tick count, whatever the `VolumeMode` |

Other indicators can read the flags with `iSpread()` or `spread[]` on the offline chart, for
example to grey out gap bricks.

## Size

When the file holds more than twice `MaxBricks` records, it is rewritten with the last
`MaxBricks` closed bricks plus the forming one.
