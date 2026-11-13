---
model: opus
tmux_session_name: notifications
setup_tasks:
  - "./workflows/tasks/ensure-github-clone $SHORTCUT_REPO_URL"
tmux_windows:
  - name: ai
    command: "{{ai_cli}}"
---
Process my GitHub notifications to inbox zero.

Use the `/github-notifications` skill — it has the API commands, the triage rules, and the dispatch conventions. Follow it end to end rather than improvising your own triage.

Work autonomously through the archiving and dispatching it prescribes. When a notification needs a judgement call the skill doesn't cover, file it as a refocus ask and keep going with the rest.

When you're done, report a short summary: how many threads were archived, what was dispatched, and what's left needing my attention.
