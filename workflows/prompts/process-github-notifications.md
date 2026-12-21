---
model: opus
session: notifications
setup_tasks:
  - "./workflows/tasks/ensure-github-clone $SHORTCUT_REPO_URL"
windows:
  - name: ai
    command: "{{ai_cli}}"
---
Process my GitHub notifications to inbox zero.

List them with `gh api notifications --paginate`, and find my login with `gh api user -q .login`. Each thread has a `reason`, a `subject` (type, title, API URL) and a `repository`. Mark a thread done with `gh api -X DELETE notifications/threads/<thread id>` once it is handled. Work through every thread without stopping to ask:

- **A review requested from me personally** (my login is in `gh pr view <PR URL> --json reviewRequests`, as a user rather than through a team): start a review with `start-workflow review-github-pr <PR URL>` from this clone, then mark the thread done. The review session files its own refocus review ask.
- **A review requested only from one of my teams** (an automatic assignment): don't start a review. Mark the thread done and list the PR in your report.
- **A merged or closed PR, a closed issue, or CI activity:** mark it done.
- **A mention, an assignment, or a comment on my own PR or issue that waits on me:** run `refocus show <its HTML URL>` first. If no item has that URL, `refocus add "<what I need to do>" --url <its HTML URL>`. If one does (another session's review ask, say), leave it alone: adding with the same URL would retitle that item. Instead, `refocus reply <its id> "<what came in, with a link>"`. Then mark the thread done.
- **Anything else** that needs a judgement call: file a refocus ask with your recommendation, and keep going with the rest.

When you're done, report a short summary: how many threads were marked done, which reviews you started, the team-only review requests you skipped, and what's left needing my attention.
