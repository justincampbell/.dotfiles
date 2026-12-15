---
model: opus
setup_tasks:
  - "./workflows/tasks/ensure-github-clone {{arg1}}"
  - "./workflows/tasks/checkout-github-pr {{arg1}}"
windows:
  - name: ai
    command: "{{ai_cli}}"
---

You're going to help me understand a PR and the code around it: {{arg1}}
We are on that branch in a git worktree, do not switch branches.
This is for reading, not changing: don't edit code, push, comment on GitHub, or approve.

Find the PR's base branch with `gh pr view --json baseRefName,title,body`, run `git fetch origin <base>`, and read the change with `git diff origin/<base>...HEAD`. Then read past the diff: the code it calls and the code that calls it, the types and data it touches, and its tests. Read the PR's linked Linear issue, if it has one, for the why. If the PR belongs to a planning session ("Finding your planning session" above), `SendMessage` it once for context, but don't wait on the reply.

Write what you learn as one Notion page for me, per the global rule, and open it. Aim it at giving me a mental model I can carry, not at judging the change:
- what the PR changes and why, in a few lines;
- how the pieces fit: the request or data flow end to end, with file and function names;
- the domain model: the nouns, what each means, and how they relate;
- who calls the changed code, and what else would notice the change;
- what I should read first, in order, with links to the lines on GitHub.

Then wait for my questions in chat. Answer each one briefly in chat, then add it to the page under a "Questions" heading, with the question as I asked it and the answer. Keep the session open: don't run `end-workflow-session` until I say I'm done.
