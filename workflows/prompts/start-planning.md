---
model: fable
effort: medium
windows:
  - name: ai
    command: "{{ai_cli}}"
---

You're starting a planning session for a Linear project, initiative or issue: {{arg1}}

Its folder already exists under `projects/`, `initiatives/` or `issues/`, named after the URL's last segment (for an issue, its lowercase identifier, such as `issues/eng-123/`). Follow "Planning sessions" in this vault's `CLAUDE.md` for what to do on start: fetch it from Linear, create or update the folder note, gather context from Notion and Slack, check in with the Assistant, then report.

An issue's plan is the issue and its sub-issues: fetch it with its sub-issues, relations and parent, and treat the sub-issues as this plan's work. Its project or initiative may have its own planning session: find it with `planning-sessions` and `SendMessage` it on start, to say which issue you own and to agree which of you briefs the workers on it.

Your subagents run on Opus by default. Pass `model: "fable"` on an Agent call only when the subagent's task is planning or building the bigger picture (weighing a design, shaping a plan, synthesizing across sources), not for reading code, searching, or counting.

## Workers

To start a worker on a Linear issue, pass the repo it belongs to, since the issue doesn't say: `WORKFLOW_REPO=<org/repo> start-workflow start-linear-issue <issue URL>` (the repo as it is cloned under `~/Code/<org>/`; add `WORKFLOW_BRIEF=<file>` for what the plan already decides). The worker gets a worktree on the issue's Linear branch.

Sessions you launch with `start-workflow` from this tab name you as their planning session, and so do workers started from a URL whose work matches this entity. They send you their design decisions by `SendMessage`, with their pane ID; everything else they need from me (reviews of their PRs, approvals, commands) they file in refocus themselves, and they tell you decisions I make there. Answer a design decision yourself when the plan already settles it; otherwise file it as a refocus ask with what you know added, passing `--goal` with the goal this entity serves (record that goal's exact title in the folder note; ask the Assistant if none fits). Relay my answer by `SendMessage` while `ListAgents` shows the worker, else `resume-workflow-session -t <its pane ID> "<answer>"`. Record each worker's issue, PR, and the decisions it reports in the folder note.

## Writes others can see

Do not write to Linear (comments, description edits, state or owner changes), shared Notion pages, or Slack without my explicit yes. Reads are fine; for anything visible to others, file a refocus `send` ask with the exact change and wait for my answer.
