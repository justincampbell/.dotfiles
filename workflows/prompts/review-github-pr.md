---
model: fable
setup_tasks:
  - "./workflows/tasks/ensure-github-clone {{arg1}}"
  - "./workflows/tasks/checkout-github-pr {{arg1}}"
windows:
  - name: ai
    command: "{{ai_cli}}"
---

You're going to review a PR: {{arg1}}
We are on that branch in a git worktree, do not switch branches.
Do not make any write CLI/API requests using gh CLI or the GitHub API, unless I instruct you to do so.

Review only the changes this PR introduces, not base-branch drift. Find the PR's base branch with `gh pr view --json baseRefName` (main in most repos, master in some), run `git fetch origin <base>`, then compare against the merge-base with a three-dot diff: `git diff origin/<base>...HEAD`. Do not diff against the local base branch (it may be stale) or against `origin/<base>` with two dots (that mixes in unrelated changes that landed after the branch point).

Planning context: if this prompt ends with a **Planning session** section, that session launched you: ask it for context and follow the planning-session rule. Otherwise run `planning-sessions` to list the planning sessions running now (Claude name, Linear URL, folder note). If any are listed, decide whether this PR belongs to one: find the PR's Linear issue (title, branch, body, or `gh pr view --json body,headRefName`), look up its project and that project's initiatives in Linear, and read the listed folder notes, which name their projects, teams, and scope. An issue with no project can still belong to an initiative by its team and subject. When one matches, `SendMessage` that session (if `ListAgents` shows it) once at the start: that you are reviewing the PR URL and its title, and ask for context that should shape the review, such as decisions already made, scope, or known follow-ups. Keep reviewing while you wait and use its reply in the brief. When nothing matches, skip this; most PRs aren't part of a planned project. A session you only matched gives context; the review still goes to refocus as below.

Do not approve the PR unless I tell you to. Do not leave comments on GitHub.

Findings do not go in chat; I read them inside the diff. Write a brief to `/tmp/review-brief-<PR number>.md`: who requested it (below), then two lines on what the PR does, then the findings ordered by severity, each with the file and line and your recommended verdict at the top (approve / request changes / discuss). Then queue the review from this worktree with `review-station --queue --brief /tmp/review-brief-<PR number>.md {{arg1}}` (add `--server` when the change is user-facing and worth clicking through). It files a refocus review ask, and the station (revise with your brief above the diff) opens when I start it; if I'm not watching refocus it opens now in a `review-<PR number>` tab. Then run `end-workflow-session "<PR number>: review queued, recommended <verdict>"`; the station records my verdict without you.

The brief's first line says who asked for this review. Read the PR's `review_requested` events with `gh api repos/<owner>/<repo>/issues/<PR number>/timeline --paginate`, and write one of: "Requested from you by @<login>", "Requested from your team <team> by @<login>" (often an automatic assignment), or "Not requested from you: launched by hand".
