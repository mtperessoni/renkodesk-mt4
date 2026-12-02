# Reliability

## No repaint

A brick that has closed is never rewritten. After a restart or a recompile, the builder reads
its own file and continues from the forming brick instead of rebuilding. Only the last record,
the brick still forming, changes on each tick.

`tools/no-repaint.js` checks this against copies taken before a restart
([development.md](development.md)).

## Restarting the terminal

Close the terminal with File > Exit (or the window's close button): it saves the profile only
then. When it opens again:

- every chart comes back, including the M1 and renko charts the CurrencyScanner opened;
- each builder keeps its own settings, so each pair keeps its brick size;
- each builder resumes from its file: closed bricks stay identical and the forming brick picks up
  the M1 candles it missed while the terminal was closed;
- the CurrencyScanner panel comes back in the same mode, corner and place.

After a crash or a forced stop, the terminal reopens the profile saved at the last proper close,
so charts opened since then are missing. The renko files are safe either way: open the pair again
and its builder resumes the same file.

Checked on 2 December 2026 with `tools/harness/RestartCheck.mq4`: EURJPY and GBPCHF opened through
the scanner, 1000 closed bricks each unchanged after the restart, brick sizes 58 and 32 points
kept, the last M1 candle processed moved on from 16:02 to 16:04, and the panel came back
minimized in the bottom right corner.

## First build

On the first run, or after a setting that changes bricks, the builder builds from history. It
starts two days back and doubles the window until it has `MaxBricks` plus 50 warm-up bricks. The
grid is absolute, so a later start gives the same bricks after a few of them.

## Connection gaps

After a disconnection the terminal receives new ticks before it backfills the missing M1
candles. When the gap is longer than a minute, the builder waits until the terminal is connected
and the M1 count for the gap has been stable for 5 seconds, then processes the missed candles in
order. Bricks inside the gap are real bricks, not a jump.

If ticks arrive but M1 stays 3 minutes behind, the builder warns once. The usual cause is an
offline M1 chart of the same symbol.

## Failures

A read or write error closes the file and retries after 1 s, doubling up to 60 s. It alerts
once and logs `recovered` when it works again. A file written by another tool stops the builder
for good, to protect that file.

## Duplicates

Two builders on the same symbol and `OfflinePeriod` would corrupt the file. A second one on
another chart is refused at start. A second one that starts while the profile loads is refused
when it tries to open the file, because writers lock it against other writers.

## Closed-brick gap flag

When one price jump completes a brick that opened and closed inside it, that brick gets the gap
flag: no trade happened inside its body ([file-format.md](file-format.md)).
