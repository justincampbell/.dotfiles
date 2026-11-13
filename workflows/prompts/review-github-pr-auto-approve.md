---
model: opus
setup_tasks:
  - "./workflows/tasks/ensure-github-clone {{arg1}}"
  - "./workflows/tasks/checkout-github-pr {{arg1}}"
tmux_windows:
  - name: ai
    command: "{{ai_cli}}"
  - name: revise
    command: "revise --dev"
  - name: rename
    command: "rename-tmux-session && exit"
---

You're going to review a PR: {{arg1}}
We are on that branch in a git worktree, do not switch branches.
Do not make any write CLI/API requests using gh CLI or the GitHub API, unless I instruct you to do so.

Review only the changes this PR introduces, not base-branch drift. First run `git fetch origin main`, then compare against the merge-base with `origin/main` using a three-dot diff: `git diff origin/main...HEAD`. Do not diff against local `main` (it may be stale) or against `origin/main` with two dots (that mixes in unrelated changes that landed on main after the branch point).

If there are no concerns, approve the PR. Before approving, check if I have a pending review draft on the PR. If so, submit that pending review as the approval via the GitHub API instead of creating a new review. Otherwise, use `gh pr review --approve` with no body.
After approving, report the outcome, then run `cleanup-git-worktree` as your very last action: it returns at once and removes the worktree and this session in the background a few seconds later, so nothing after it will run.

## Authored PRs

If I am the PR author, address feedback or fix CI as needed.
Use the `/ci-failures` skill to get details.

## xit spec PRs

If this is a PR that skips a flaky test (changes `it` to `xit`):
1. Approve the PR and mark it ready to merge (`gh pr merge --auto --squash`)
2. Create a Shortcut story using the `/shortcut` skill to fix the flaky test. Include the PR branch name as the merge base for the fix.
3. Spawn a worktree to work on the fix: `start-workflow --detached start-shortcut-story <shortcut-url>`
