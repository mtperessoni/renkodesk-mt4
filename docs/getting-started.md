# Getting started

## Install

From the repository, copy `mql4\` into the terminal's `MQL4` folder and compile:

```powershell
powershell -File tools\deploy.ps1 -DataFolder "<terminal data folder>" -MetaEditor "<install folder>\metaeditor.exe"
```

The data folder is the one `File > Open Data Folder` opens. MetaEditor can also compile
`MQL4\Indicators\MeanRenkoBuilder.mq4` by hand.

## Attach

1. Open any chart of the symbol, for example EURUSD M1.
2. Drag `MeanRenkoBuilder` from `Navigator > Indicators` onto it.
3. In `Inputs`, set the brick size and an `OfflinePeriod` such as 63 (see [settings.md](settings.md)).
4. A bar appears below the chart. When it shows `live`, the file is ready.

## Open the renko chart

Click `Open chart` on the bar, or use `File > Open Offline` and pick `<SYMBOL>,M<OfflinePeriod>`.

## Use the setup template

`templates/RenkoDesk.tpl` holds the builder (classic Renko, 2 pips, `M63`), TrendMA and RSI 14.
Copy it into the terminal's `templates` folder (next to `MQL4`; the deploy script does not copy
it). Apply `Template > RenkoDesk` to one chart per symbol, click `Open chart`, then apply it to
the renko chart too: the builder's copy removes itself there. Change the brick in the builder's
inputs or on its bar.

## Keep in mind

- Keep the source chart open. It can be minimized.
- One builder per symbol and `OfflinePeriod`. For two brick sizes, use two builders with two
  periods, for example M63 and M64.
- Never open an offline **M1** chart: it freezes that symbol's M1 history, and the bricks wait for it.
- A template saved from the source chart reapplies the builder with its settings. Do not save it
  as `Default`: MT4 applies `Default.tpl` to every new chart, so each one would start a builder.
  On offline charts the builder removes itself.

If something looks wrong, see [troubleshooting.md](troubleshooting.md).
