---
model: opus
tmux_session_name: pull-requests
setup_tasks:
  - "./workflows/tasks/ensure-github-clone $SHORTCUT_REPO_URL"
tmux_windows:
  - name: ai
    command: "{{ai_cli}}"
---
Monitor my open pull requests and shepherd them toward merge.

Use the `/pull-request-manager` skill — it has the scan procedure, the status classification, and the rules for dispatching work to waiting agents via `relay`. Follow it end to end rather than improvising your own scan.

It will start its own monitoring loop; let it run and present the dashboard after each scan.
