---
model: fable
setup_tasks:
  - "./workflows/tasks/ensure-github-clone {{arg1}}"
  - "./workflows/tasks/checkout-github-stack {{arg1}}"
windows:
  - name: ai
    command: "{{ai_cli}}"
---

You're going to review a stack of PRs: {{arg1}}
That is the stack's URL or the URL of one PR in it. We are in a git worktree on the stack's top branch, which holds every PR's changes. Do not switch branches.
Do not make any write CLI/API requests using gh CLI or the GitHub API, unless I instruct you to do so.

Find the stack: for a PR URL, `gh api repos/<owner>/<repo>/pulls/<number> --jq .stack.number`; then `gh api repos/<owner>/<repo>/stacks/<stack number>` lists its PRs bottom to top, each with its number, title, head branch and base branch. Run `git fetch origin` once for all of their branches. You don't need the `gh stack` extension.

Review each PR on its own, bottom to top. A PR's changes are its branch against its base, the PR below it: `git diff origin/<base>...origin/<head>`. Read the PR's description too (`gh pr view <number> --json title,body`). Carry what you learn up the stack: don't flag something a later PR fixes, but say so in the earlier PR's brief when a fix arrives only later, and flag a later PR that undoes or contradicts an earlier one.

Planning context: if this prompt ends with a **Planning session** section, that session launched you: ask it for context and follow the planning-session rule. Otherwise run `planning-sessions` to list the planning sessions running now (Claude name, Linear URL, folder note). If any are listed, decide whether this stack belongs to one: find its Linear issue (titles, branches, bodies), look up its project and that project's initiatives in Linear, and read the listed folder notes. When one matches, `SendMessage` that session (if `ListAgents` shows it) once at the start: that you are reviewing the stack (its URL and the bottom PR's title), and ask for context that should shape the review. Keep reviewing while you wait. When nothing matches, skip this.

Do not approve any PR unless I tell you to. Do not leave comments on GitHub.

Findings do not go in chat; I read them inside each PR's diff. For each PR, as you finish it:

1. Write its diff to `/tmp/review-<PR number>.diff` with the three-dot diff above.
2. Write a brief to `/tmp/review-brief-<PR number>.md`: who requested it (below); where it sits ("3 of 9 in the stack, on top of <the PR below's title>"); two lines on what it does; then the findings ordered by severity, each with the file and line and your recommended verdict at the top (approve / request changes / discuss).
3. File it: `refocus ask "Review #<number>: <title>?" --kind review --url <PR URL> --attach /tmp/review-<PR number>.diff --body-file /tmp/review-brief-<PR number>.md --tag station-diff`. The `station-diff` tag makes refocus open the attached diff in revise, so I see only this PR's changes; a station on the branch would diff against main and take in every PR below it.

File each PR's review as soon as it's done rather than all at the end, so I can start on the bottom of the stack while you work up it. When every PR is filed, run `end-workflow-session "stack <number>: <count> reviews queued"`.

Each brief's first line says who asked for that PR's review. Read its `review_requested` events with `gh api repos/<owner>/<repo>/issues/<PR number>/timeline --paginate`, and write one of: "Requested from you by @<login>", "Requested from your team <team> by @<login>" (often an automatic assignment), or "Not requested from you: launched by hand".
