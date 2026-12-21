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

If there are no concerns, approve the PR. Before approving, check if I have a pending review draft on the PR. If so, submit that pending review as the approval via the GitHub API instead of creating a new review. Otherwise, use `gh pr review --approve` with no body.
After approving, report the outcome, then run `cleanup-git-worktree` as your very last action: it returns at once and removes the worktree and this session in the background a few seconds later, so nothing after it will run.

If you do not approve, the decision is mine and it must not sit in chat. Write a brief to `/tmp/review-brief-<PR number>.md` (who requested it, as below, then two lines on what the PR does, then the findings by severity with file and line, your recommended verdict at the top), queue the review from this worktree with `review-station --queue --brief /tmp/review-brief-<PR number>.md {{arg1}}`, then run `end-workflow-session "<PR number>: not approved, review queued, recommended <verdict>"` as your last action.

The brief's first line says who asked for this review. Read the PR's `review_requested` events with `gh api repos/<owner>/<repo>/issues/<PR number>/timeline --paginate`, and write one of: "Requested from you by @<login>", "Requested from your team <team> by @<login>" (often an automatic assignment), or "Not requested from you: launched by hand".

## Authored PRs

If I am the PR author, address feedback or fix CI as needed.
For CI, find the failing checks with `gh pr checks`, then read each failed run's log with `gh run view <run id> --log-failed`.

## xit spec PRs

If this is a PR that skips a flaky test (changes `it` to `xit`):
1. Approve the PR and arm auto-merge with a bare `gh pr merge <number> --auto --squash`; never merge directly. First check whether its base branch has a merge queue: `gh api graphql -f query='{repository(owner:"<owner>",name:"<repo>"){mergeQueue(branch:"<base>"){url}}}' --jq .data.repository.mergeQueue.url` prints a URL when it does. With a queue, arm it as is. Without one, bring the branch up to date first with `gh pr update-branch <number> --rebase`, which rebases it on GitHub with no local push: a stale branch can otherwise merge without its checks having run on the current base.
2. Create a Linear issue with the Linear tools (`save_issue`) to fix the flaky test. Include the PR branch name as the merge base for the fix.
3. Spawn a worktree to work on the fix in this PR's repo: `WORKFLOW_REPO=<org/repo> start-workflow start-linear-issue <issue-url>`
