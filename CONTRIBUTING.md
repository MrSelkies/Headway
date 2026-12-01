# Contributing to Headway

Everything you need is in [CLAUDE.md](CLAUDE.md): the one hard rule (Headway never acts for the
player), the workflow, the checks and the architecture. It's written for people and Claude agents alike.

The short version:

1. Pick or open an issue and say you're on it.
2. Work on a branch (`<you>/<topic>`), never on `main`.
3. Before opening a pull request: `python3 tools/luacheck.py QuestRoute/*.lua` and
   `cd tests && python3 run_all.py` (needs `pip install lupa`). GitHub runs both on every pull request too.
4. Open a pull request saying what changed, why, and how you tested it in game.
5. Sam merges and decides when to release.

## Trying your changes in game

Copy (or link) the `QuestRoute` folder into `World of Warcraft\_forever_\Interface\AddOns\` and
`/reload`. New files added to the TOC need a full game restart, not just a reload. `/hw perf` shows how
long a refresh takes; `/hw copy` gives a text export of the plan for bug reports.
