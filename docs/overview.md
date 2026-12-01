# Overview

MeanRenkoBuilder is an MT4 indicator that turns a symbol's price history into Mean Renko bricks
and writes them into an offline chart.

```
source chart (any timeframe)          history folder                 offline chart
┌──────────────────────────┐   writes   ┌──────────────────┐   shows   ┌──────────────────┐
│ MeanRenkoBuilder + bar   │ ─────────▶ │ EURUSD63.hst     │ ────────▶ │ EURUSD,M63       │
│ reads M1 ... W1 history  │            │ one record/brick │           │ renko candles    │
└──────────────────────────┘            └──────────────────┘           └──────────────────┘
```

- The **source chart** hosts the builder. Its timeframe does not matter: the builder reads the
  symbol's M1 history and coarser timeframes on its own. It only works while this chart is open.
- The **history file** `<SYMBOL><OfflinePeriod>.hst` holds one record per brick. The last record
  is the brick that is still forming.
- The **offline chart** (`File > Open Offline`, or `Open chart` on the bar) displays that file.
  Any MT4 indicator or template works on it, because to MT4 it is a normal chart.

The builder keeps the file current on every tick, continues it after a restart instead of
rebuilding it, and never changes a brick once it has closed.

Next: [getting-started.md](getting-started.md). The brick rules are in [rules.md](rules.md).
