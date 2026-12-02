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
| 2 | Format version, 2. A file in another format is rebuilt once. |
| 3 | `VolumeMode` |
| 4 | Time of the last M1 candle processed |
| 5 | Its volume already counted |
| 6, 7 | Its high and low already seen, relative to the forming brick's open |
| 8 | `BrickType`: 0 Mean Renko, 1 classic Renko. Files written before it existed hold 0. |

Fields 4 to 7 let a restart continue inside the same minute without counting ticks twice.

## Records

| Field | Content |
|---|---|
| `time` | Brick open time ([rules.md](rules.md)) |
| `open`, `high`, `low`, `close` | Brick prices |
| `tick_volume` | Ticks, or ticks per minute, by `VolumeMode` ([settings.md](settings.md)) |
| `spread` | Flags, added together: `1` gap brick, `2` built from candles coarser than M1, `4` buying volume estimated from candles |
| `real_volume` | Two numbers packed in 64 bits: raw tick count in the low 32 bits, buying ticks in the high 32 bits |

Unpacking `real_volume`:

```
ticks = real_volume & 0xFFFFFFFF
buy   = real_volume >> 32
delta = 2 × buy − ticks
```

Buying ticks come from the tick rule while the builder runs live: each update's ticks count as
buying when price rose since the previous update, selling when it fell, half and half when it
did not move. Bricks rebuilt from history only have M1 candles, so their buying volume is
estimated from where each candle closed inside its range, and they carry flag `4`.
[indicators/tick-delta.md](indicators/tick-delta.md) shows the result.

Other indicators can read the flags with `iSpread()` or `spread[]` on the offline chart, for
example to grey out gap bricks. Called through `iCustom`, MT4 passes empty `volume[]` and
`spread[]` arrays, so read them with `CopyRates` instead.

## Size

When the file holds more than twice `MaxBricks` records, it is rewritten with the last
`MaxBricks` closed bricks plus the forming one.
