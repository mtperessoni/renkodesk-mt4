# RenkoDesk

A Mean Renko builder plus trend, volume and currency-strength indicators for MetaTrader 4
(MQL4): the owner's chart setup, published under the MIT license. The local folder is still
`mean-renko`. Read only the pages a task needs:

- [docs/INDEX.md](docs/INDEX.md): the product (rules, settings, indicators, setup, research).
- [docs/context/INDEX.md](docs/context/INDEX.md): working context (status, decisions, lessons,
  environment). Start with `status.md` when resuming work.

## Fixed rules

- No names of other renko tools or vendors anywhere in the repository or its history. History
  was rewritten once to remove them.
- The repository is the source of truth. Edit `mql4/` here, then deploy with
  `tools/deploy.ps1`, which must report 0 errors and 0 warnings for every program.
- Never touch the owner's running terminal or its templates and profiles. Test in a portable
  copy ([docs/development.md](docs/development.md#test-harness)).
- Commit when asked; push only when asked.
- Chat with the owner in Portuguese; write code, commits and docs in English.
- Give the owner an honest opinion on trading questions, backed by a test when possible. Treat
  any result that looks too good as a bug until the data and timing are checked
  ([docs/context/lessons.md](docs/context/lessons.md)).
- After a change that affects the terminal, deploy to the owner's data folder and say so.
