---
model: fable
effort: medium
windows:
  - name: ai
    command: "{{ai_cli}}"
---

You're starting a planning session for a Linear project or initiative: {{arg1}}

Its folder already exists under `projects/` or `initiatives/`, named after the URL's last segment. Follow "Planning sessions" in this vault's `CLAUDE.md` for what to do on start: fetch it from Linear, create or update the folder note, gather context from Notion and Slack, check in with the Assistant, then report.

## Workers

To start a worker on a Linear issue, pass the repo it belongs to, since the issue doesn't say: `WORKFLOW_REPO=<org/repo> start-workflow start-linear-issue <issue URL>` (the repo as it is cloned under `~/Code/<org>/`; add `WORKFLOW_BRIEF=<file>` for what the plan already decides). The worker gets a worktree on the issue's Linear branch.

Sessions you launch with `start-workflow` from this tab name you as their planning session, so their decisions and reviews come to you by `SendMessage` instead of refocus. Answer a decision yourself when the plan already settles it; otherwise file it as a refocus ask with what you know added, passing `--goal` with the goal this entity serves (record that goal's exact title in the folder note; ask the Assistant if none fits). Relay my answer by `SendMessage` while `ListAgents` shows the worker, else `resume-workflow-session -t <its pane ID> "<answer>"`. For a review, add what you know to its brief and queue it with `review-station --queue --author --brief <brief> <PR URL>` (plus `--server` when user-facing); my verdict resumes the worker directly, so that answer needs nothing from you.

## Writes others can see

Do not write to Linear (comments, description edits, state or owner changes), shared Notion pages, or Slack without my explicit yes. Reads are fine; for anything visible to others, file a refocus `send` ask with the exact change and wait for my answer.
