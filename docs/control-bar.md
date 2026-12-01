# Control bar

The builder runs in a thin bar below the source chart:

```
MeanRenkoBuilder EURUSD,M65   Brick [-] [2.0] [+] pips  [Open chart]  offline EURUSD,M65 | live | 1000 bricks
```

| Control | What it does |
|---|---|
| `-` / `+` | Change the brick by one pip (two points with `UNIT_POINTS`). |
| Size field | Type any size and press Enter. Commas work as decimal points. Invalid values are ignored. |
| `Open chart` | Opens the offline chart, or brings it to the front when it is already open. Does nothing until the status is `live`. |
| Status | `building...`, `live` with the number of bricks, `retrying: <reason>` or `stopped: <reason>`. |

## Changing the size

A new size rebuilds the file, then refreshes the offline chart. It takes a second or two.

The chosen size is stored in a hidden chart object, so it is saved with the profile and survives
a restart. Changing `BrickSize` in the inputs replaces it. Removing the indicator deletes it.

## From another program

An expert advisor or script can drive the bar through chart events:

```mql4
EventChartCustom(sourceChartId, 7301, 30, 0, "");  // set the brick to 30 points
EventChartCustom(sourceChartId, 7302, 0, 0, "");   // open or bring up the offline chart
```
