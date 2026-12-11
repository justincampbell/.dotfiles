---
model: opus
windows:
  - name: ai
    command: "{{ai_cli}}"
---

Help me prepare for this meeting: {{arg1}}

Read the event with the Google Calendar connector (`get_event`); the URL's `eid` is base64 of `<event-id> <organizer-email>`. File the prep doc per this vault's `CLAUDE.md` conventions.

Anything for Slack or the calendar invite goes to me first as a refocus `send` ask with the exact draft; post only what I approve.
