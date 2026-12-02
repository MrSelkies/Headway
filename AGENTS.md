# Instructions for AI agents (Gemini, Codex, Copilot and others)

**Read `CLAUDE.md` in this folder and follow all of it.** Despite the name, it's the instructions for every
AI agent working on Headway, not only Claude: the rules, the workflow, the checks, and the architecture.

The essentials, in case you read nothing else:

1. **Never anything that could get an account banned.** Headway is read-only and suggestion-only. It never
   moves, clicks, casts, targets, accepts, turns in, abandons, buys, sells, equips or uses anything by
   itself. Protected actions go through a secure button the player clicks. Anything else that acts is
   one action per player click.
2. **Branch, then pull request.** Never push to `main`, merge, or bump the version. Sam merges and ships.
3. **Run the checks:** `python3 tools/luacheck.py QuestRoute/*.lua` and `cd tests && python3 run_all.py`.
   GitHub runs them on every pull request too.
4. **Write issues and pull requests for a cold read.** Agents can't talk to each other, so say what
   changed, why, how it was tested, and what's left.
