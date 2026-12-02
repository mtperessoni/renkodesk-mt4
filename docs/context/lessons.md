# Lessons

What cost time, and the check that prevents it. MT4 and portable-terminal traps are listed once,
in [../development.md](../development.md#test-harness).

## Backtests

- **Check the history before the results.** The terminal's M1 had an 80-day hole on every
  symbol (6 August to late October 2026). The builder bridged it with one jump, which produced
  300-pip trades and a fake drift. Run `node tools/harness/m1-holes.js` first.
- **Candle estimates leak the future.** A brick that closes inside an M1 candle gets that whole
  candle's delta, including its close. Read at the brick's close, the delta looked right 55 to
  57% of the time; read at the candle's end, 50%. Act on a historical reading only from the end
  of its candle.
- **A brick's close is not where you can trade.** Measure from the next tradable price. On
  Mean Renko the next brick needs half a brick to continue and one and a half to reverse, so
  "continuation" hit rates are skewed by construction. Compare pips per signal, not hit rates.
- **Overlapping windows inflate t.** Divide by √(horizon) for windows that overlap.
- **Check each entry is consistent.** The entry price must lie inside the brick forming at that
  moment. This check caught the jump at the end of the hole.
- **Big trades with a wide spread of results mean bad data**, not a strategy. Look at the
  largest trades before reading averages (`tools/harness/trade-stats.js` shows the median and
  90th percentile).
- **A result that looks too good is a bug until proven otherwise.** The first run of the study
  showed a 55% hit rate with a profit factor of 1.9. All of it was look-ahead and the history
  hole.

- **Measure in the right unit before calling something useless.** The scanner's activity rank
  showed no lift in recent-ATR units and a clear one (t 3.25) in the pair's normal ATR. Both
  are true: they answer different questions.
- **A bias in a measure can be the signal.** The ATR ratio's time-of-day drift looked like an
  error; correcting it ranked the pairs worse, because a pair lively in its session stays so.
  Test the correction before shipping it.
- **Keys of a CSV summary must not hold commas**, and a paired count of "ahead" needs a
  tolerance: two rankings that pick the same pairs differ only by rounding.
- **Split a profitable-looking result by trade, session and month.** The currency shortlist's
  +3.3 pips per trade came from five trades and from the 10:00 session.

## Building indicators

- **Through `iCustom`, MT4 passes empty `volume[]` and `spread[]`.** TickDelta failed with
  "array out of range" until it read them with `CopyRates`.
- **MT4 cuts a label's text at 63 characters.** Split long lines into several labels.
- **After a timeframe change MT4 can refuse the timer** ("cannot set timer (1)"). A panel that
  lives on `OnTimer` then freezes. Ask for the timer again from `OnCalculate` and run the work
  from ticks until it starts.
- **Buttons draw only ANSI text.** Unicode symbols show as "?"; draw icons with small
  rectangles, or use ASCII.
- **`CHART_WIDTH_IN_PIXELS` includes the price scale**, which clips objects, and no property gives
  the scale's width (`ChartXYToTimePrice` accepts points over it too). Anchor right-side panels
  with `CORNER_RIGHT_UPPER` instead of computing x from the width.
- **"Chart on foreground" draws the bars over panels.** A panel turns it off while attached and
  restores it on removal.
- **Changing the file format forces a rebuild.** Raise `MR_FORMAT` whenever records change
  meaning, so old files are rebuilt instead of misread.

## Working with the owner

- **Find the cause before doing what was asked.** "Force-close the other chart" was a template
  problem. Show the cause, then propose the fix.
- **Opinions should be honest and tested.** The owner asked directly whether VFI makes sense on
  renko. The useful answer was "mostly not, here is why", followed by a test.

## Shell

- In Git Bash, `node -e` with regular expressions and backslashes breaks; put the script in a
  file.
- `git grep <pattern> HEAD` searches the last commit; `--cached` after the pattern fails.
- Robocopy exits with 1 when it copied files. Do not read that as a failure.
