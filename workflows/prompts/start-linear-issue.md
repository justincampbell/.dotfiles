---
model: opus
setup_tasks:
  - "./workflows/tasks/checkout-linear-issue {{arg1}}"
windows:
  - name: ai
    command: "{{ai_cli}}"
---

You're going to work on a Linear issue: {{arg1}}

Read the issue with the Linear tools (`get_issue`, then `list_comments` for its discussion) and come up with a plan for implementation.
Before you start, find your planning session as "Finding your planning session" above describes.
We are on the issue's branch in a git worktree, do not switch branches unless the issue instructions say otherwise. The branch name carries the issue identifier, so Linear links the PR to the issue on its own; also put the identifier in the PR title.
Do not change the issue in Linear (state, assignee, comments, description) without my explicit yes.
Use the `/open-pull-request` skill to open a PR.
Use the `/watch-pr` skill to monitor the PR for CI results and review feedback.
If CI fails, find the failing checks with `gh pr checks`, then read each failed run's log with `gh run view <run id> --log-failed`, and fix them.
After pushing fixes, immediately re-run `/watch-pr` to wait for the next state change — do this automatically, without asking. Keep looping while there is something you can advance. A PR sitting in the merge queue still counts as yours: a sibling ahead of it that touches the same files can knock it back into conflict, so keep watching until it merges or leaves the queue. Once the PR is approved and CI is green, enable auto-merge yourself with a bare `gh pr merge <number> --auto --squash` (no `cd` or chaining; compound commands fall through to the permission classifier). Once it is merged, or ready and waiting on a human review, stop watching: report the head SHA and what it waits on, then run `end-workflow-session "<PR number, head SHA, what it waits on>"` as your last action.

# UI-facing work

Use Chrome MCP to validate any user-facing changes in the UI.
Start the dev server if needed.
