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
- Start one watch on the PR with the `/watch-pr` skill in its persistent form (`gh watch pr <number>` in Monitor, `persistent: true`) and keep it until the PR merges or closes; never start a second one after a push. If CI fails, find the failing checks with `gh pr checks`, then read each failed run's log with `gh run view <run id> --log-failed`, and fix them.
