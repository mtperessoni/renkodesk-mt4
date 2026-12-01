# Troubleshooting

## Messages

| Message | Cause | Fix |
|---|---|---|
| `OfflinePeriod must not be a standard timeframe` | A period like 60 or 240 | Pick another number, for example 63. |
| `brick rounded up to N points ...` | Odd number of points | None needed. See [brick-size.md](brick-size.md). |
| `brick size is too small` | Under 2 points | Raise `BrickSize`. |
| `another chart already builds SYMBOL MNN` | A second builder for the same file, often from a template applied to another chart of the symbol | Remove one, or give it another `OfflinePeriod`. Keep the builder out of `Default.tpl`. |
| `not started on the offline chart ...` (journal) | A template put the builder on an offline chart | None needed: it removes itself. Keep the builder out of `Default.tpl`. |
| `XXX.hst belongs to another tool` | The file exists and was not written by the builder | Choose another `OfflinePeriod`. The builder will not touch it. |
| `XXX.hst is in use ...` | Another builder holds the file | Same as above. It retries on its own. |
| `M1 history stopped at ... while ticks arrive` | M1 is not updating, usually because of an offline M1 chart | Close any offline M1 chart of that symbol. |
| `still waiting for M1 history` (journal) | The terminal has not loaded M1 yet | Open an M1 chart of the symbol once, or wait for the connection. |
| `cannot write` / `write ... failed` | Disk or permission problem | Fix the disk. It retries and logs `recovered`. |

## Symptoms

| Symptom | Fix |
|---|---|
| No bar below the chart after an update | Remove the indicator and attach it again. |
| The offline chart stopped moving | Check that the source chart is open and the bar says `live`. |
| Candles look like thin lines | Zoom in. New charts take the default template's zoom. |
| `Open chart` does nothing | Wait for `live`. The file must exist before the chart can open. |
| The size went back to the input value | The inputs changed, which replaces the size chosen on the bar. |
| Bricks differ slightly at the start of the history | Warm-up from the first build ([reliability.md](reliability.md)). |

## Logs

The terminal's `Experts` tab shows the builder's messages. `MeanRenkoDiag` (in Scripts) reports
the M1 and tick state of a symbol into `MQL4\Files\MeanRenkoDiag.txt`.
