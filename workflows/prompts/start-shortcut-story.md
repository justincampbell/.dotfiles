---
model: opus
setup_tasks:
  - "./workflows/tasks/checkout-shortcut-story {{arg1}}"
tmux_windows:
  - name: ai
    command: "{{ai_cli}}"
  - name: revise
    command: "revise --dev"
  - name: rename
    command: "rename-tmux-session && exit"
---

You're going to work on a Shortcut story: {{arg1}}

Review the story details using the `$ short story [story ID]` CLI and come up with a plan for implementation.
We are on that branch in a git worktree, do not switch branches unless the story instructions say otherwise.
Use the `/open-pull-request` skill to open a PR.
Use the `/watch-pr` skill to monitor the PR for CI results and review feedback.
If CI fails, use the `/ci-failures` skill to get details and fix them.
After pushing fixes, immediately re-run `/watch-pr` to wait for the next state change — do this automatically, without asking. Keep looping while there is something you can advance. A PR sitting in the merge queue still counts as yours: a sibling ahead of it that touches the same files can knock it back into conflict, so keep watching until it merges or leaves the queue. Once the PR is approved and CI is green, enable auto-merge yourself with a bare `gh pr merge <number> --auto --squash` (no `cd` or chaining; compound commands fall through to the permission classifier). Once it is merged, or ready and waiting on a human review, stop watching: report the head SHA and what it waits on, then run `end-workflow-session "<PR number, head SHA, what it waits on>"` as your last action.

# UI-facing work

Use Chrome MCP to validate any user-facing changes in the UI.
Start the dev server if needed.
