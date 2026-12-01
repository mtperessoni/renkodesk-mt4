# meanrenkobars-mt4

A Mean Renko builder for MetaTrader 4. It writes bricks into an offline chart, keeps closed
bricks unchanged across restarts, and has a bar below the source chart to change the brick size
and open the renko chart.

```powershell
powershell -File tools\deploy.ps1 -DataFolder "<terminal data folder>" -MetaEditor "<path>\metaeditor.exe"
```

Then attach `MeanRenkoBuilder` to any chart of the symbol and click `Open chart` on its bar.

The documentation starts at [docs/INDEX.md](docs/INDEX.md), one short page per question.
