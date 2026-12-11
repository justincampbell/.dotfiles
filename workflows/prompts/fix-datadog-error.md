---
model: opus
setup_tasks:
  - "./workflows/tasks/ensure-github-clone $SHORTCUT_REPO_URL"
windows:
  - name: ai
    command: "{{ai_cli}}"
---

You're going to fix a Datadog error: {{arg1}}

## Step 1: Investigate the error

Extract the issue ID from the URL — it's the UUID path segment after `/error-tracking/issue/`.

Use the Datadog MCP `get_datadog_error_tracking_issue` tool to fetch the error details.
Then use `search_datadog_spans` to find recent traces with stack traces for this error.

Gather:
- Error message and type
- Stack trace
- Affected service/endpoint
- Frequency and impact (how many occurrences)

## Step 2: File a Linear bug

Create a bug issue in Linear with the Linear connector (`save_issue`), in the team that owns the affected service; when that isn't clear, file a refocus `decide` ask with the likely teams and your recommendation. Check `list_issues` for an existing issue about this error first, and use it if there is one.

The issue should include:
- A clear title describing the error
- The Datadog error URL in the description
- Stack trace summary
- Frequency/impact data
- Your initial analysis of the root cause

## Step 3: Hand off to a Linear issue worker

Write your investigation to `/tmp/datadog-brief-<issue identifier>.md`: the Datadog error URL, the stack trace summary, the root cause analysis, the fix you'd make, and a last line asking for a Datadog notebook that tracks the error rate before and after the fix deploys. Then start the worker on the issue's own branch from this clone:

```
WORKFLOW_REPO=<org/repo> WORKFLOW_BRIEF=/tmp/datadog-brief-<issue identifier>.md start-workflow start-linear-issue <issue URL>
```

It fixes the error, opens the PR, and watches it. Report the issue URL, then run `end-workflow-session "<issue identifier>: handed to a Linear issue worker"` as your last action.

# UI-facing work

Use Chrome MCP to validate any user-facing changes in the UI.
Start the dev server if needed.
