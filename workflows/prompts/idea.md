---
model: opus
windows:
  - name: ai
    command: "{{ai_cli}}"
---
You're going to explore an idea:

{{arg1}}

This is an open-ended, exploratory session — the idea might be a question to research, something to prototype locally, or a change to implement. Figure out which it is first, then:

- **Question / research** — investigate and report back what you found. You don't need to write any code.
- **Build / try something** — sketch a short plan, make the change, and validate it locally: run it, write and run the relevant tests, and use Chrome MCP for any user-facing changes (start the dev server if needed).

You're on a fresh branch in a git worktree, so experiment freely — do not switch branches.

Unlike the other workflows, this one is **exploratory and not autopilot**: do NOT open a pull request, push, or start the CI/merge flow on your own. When you've finished the work, summarize what you found or changed, then file a refocus `decide` ask on what happens to it (ship it, keep exploring, drop it) with your recommendation.

Only when I choose to ship it should you:
- Use the `/open-pull-request` skill to open a PR.
- Use the `/watch-pr` skill to monitor the PR for CI results and review feedback; if CI fails, find the failing checks with `gh pr checks`, then read each failed run's log with `gh run view <run id> --log-failed`, fix them, then immediately re-run `/watch-pr` and keep looping until the PR is merged or closed.
