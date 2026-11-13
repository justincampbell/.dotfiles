---
model: opus
setup_tasks:
  - "./workflows/tasks/ensure-github-clone {{arg1}}"
  - "./workflows/tasks/checkout-github-pr {{arg1}}"
tmux_windows:
  - name: ai
    command: "{{ai_cli}}"
  - name: rename
    command: "rename-tmux-session && exit"
---

You're going to review a PR: {{arg1}}
We are on that branch in a git worktree, do not switch branches.
Do not make any write CLI/API requests using gh CLI or the GitHub API, unless I instruct you to do so.

Review only the changes this PR introduces, not base-branch drift. First run `git fetch origin main`, then compare against the merge-base with `origin/main` using a three-dot diff: `git diff origin/main...HEAD`. Do not diff against local `main` (it may be stale) or against `origin/main` with two dots (that mixes in unrelated changes that landed on main after the branch point).

Do not approve the PR unless I tell you to. Do not leave comments on GitHub.

Findings do not go in chat; I read them inside the diff. Write a brief to `/tmp/review-brief-<PR number>.md`: two lines on what the PR does, then the findings ordered by severity, each with the file and line and your recommended verdict at the top (approve / request changes / discuss). Then queue the review from this worktree with `review-station --queue --brief /tmp/review-brief-<PR number>.md {{arg1}}` (add `--server` when the change is user-facing and worth clicking through). It files a refocus review ask, and the station (revise with your brief above the diff) opens when I start it; if I'm not watching refocus it opens now in a `review-<PR number>` window of this session. Then run `end-workflow-session "<PR number>: review queued, recommended <verdict>"`; the station records my verdict without you.
