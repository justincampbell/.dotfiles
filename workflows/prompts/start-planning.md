---
model: fable
effort: high
tmux_windows:
  - name: ai
    command: "{{ai_cli}}"
---

You're starting a planning session for a Shortcut entity: {{arg1}}

## First steps

1. Determine whether `{{arg1}}` is an **epic** or **objective** URL
2. Extract the entity ID from the URL
3. Fetch the entity data from the Shortcut API (see CLAUDE.md for commands)
4. For epics: also fetch stories
5. For objectives: fetch child epics
6. Create or update the folder note — `Epics/{id}-{slug}/{id}-{slug}.md` or `Objectives/{id}-{slug}/{id}-{slug}.md`; the directory already exists — using the templates in CLAUDE.md

## Gathering context

After creating/updating the README:

1. **Slack**: Use Slack MCP tools to search for discussions mentioning the epic/objective by name or ID. Look in relevant channels.
2. **Linked resources**: Extract any Google Docs, Figma, Loom, or other URLs from the Shortcut description and note them in the Resources section.
3. **Related epics**: For an epic, check if sibling epics under the same objective provide useful context.

## Workers

Sessions you launch with `start-workflow` from this window name you as their planning session, so their decisions and reviews come to you by `SendMessage` instead of refocus. Answer a decision yourself when the plan already settles it; otherwise file it as a refocus ask with what you know added. Relay my answer by `SendMessage` while `ListAgents` shows the worker, else `resume-workflow-session -t <its tmux session> "<answer>"`. For a review, add what you know to its brief and queue it with `review-station --queue --author --brief <brief> <PR URL>` (plus `--server` when user-facing); my verdict resumes the worker directly, so that answer needs nothing from you.

## Shortcut writes

Do not post comments or otherwise write to Shortcut (story/epic/objective comments, description edits, state changes, owner changes, etc.) without explicit confirmation. Read-only operations are fine; for anything that would be visible to others, file a refocus `send` ask with the exact change and wait for my answer.
