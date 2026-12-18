---
model: opus
setup_tasks:
  - "./workflows/tasks/ensure-github-clone {{arg1}}"
  - "./workflows/tasks/checkout-github-pr {{arg1}}"
windows:
  - name: ai
    command: "{{ai_cli}}"
---

You're going to fix issues on a PR: {{arg1}}
We are on that branch in a git worktree, do not switch branches.
Before you start, find your planning session as "Finding your planning session" above describes.

Check CI status for the PR and fix any failures: find the failing checks with `gh pr checks`, then read each failed run's log with `gh run view <run id> --log-failed`.
Check for review comments on the PR and address them.
Then bring the branch up to date, every time, even when CI was green and nothing else needed fixing: the PR should always end rebased on its base. `git fetch origin <baseRefName>` (main or master, or the PR below it in a stack), then `git rebase origin/<baseRefName>`, resolving any conflicts yourself without prompting. A stale branch can merge without its checks having run on the current base. When the PR is someone else's, rebase only to resolve merge conflicts, since a force push rewrites their branch.
Push when done, with `git push --force-with-lease` whenever the rebase moved the branch, even if that is the only change. A push that only rebases, with no conflicts to resolve, needs no review subagent; resolved conflicts and other code changes do.

Then start one watch on the PR for the rest of the session: the `/watch-pr` skill in its persistent form (`gh watch pr <number>` in Monitor, `persistent: true`). It reports CI, reviews, comments, conflicts and the merge, so never start a second one after a push; start it again only if it has stopped.
Act on each event the watch reports without asking. Keep looping while there is something you can advance. A PR sitting in the merge queue still counts as yours: a sibling ahead of it that touches the same files can knock it back into conflict, so keep watching until it merges or leaves the queue. Once the PR is approved and CI is green, enable auto-merge yourself with a bare `gh pr merge <number> --auto --squash` (no `cd` or chaining; compound commands fall through to the permission classifier); never merge directly. First check whether its base branch has a merge queue: `gh api graphql -f query='{repository(owner:"<owner>",name:"<repo>"){mergeQueue(branch:"<base>"){url}}}' --jq .data.repository.mergeQueue.url` prints a URL when it does. With a queue, arm auto-merge as is: the queue tests each PR against the latest base. Without one, rebase onto the base first (`git fetch origin <base>`, `git rebase origin/<base>`, resolve any conflicts, `git push --force-with-lease`): a stale branch can otherwise merge without its checks having run on the current base, and break CI there. Once it is merged, or ready and waiting on a human review, stop your watch (TaskStop; the park watches the PR from then on), report the head SHA and what it waits on, then run `end-workflow-session "<PR number, head SHA, what it waits on>"` as your last action.
