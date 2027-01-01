---
name: task
description: Add a task to the user's TickTick. Use when the user says to add a task or todo, to be reminded of something they must do, or to turn findings or follow-ups into tasks. A throwaway countdown ("20 minutes for the oven") is `omarchy reminder` instead.
---

# Task

Add only the tasks the user asked for. When something else looks worth tracking, suggest it in a sentence and let them decide.

## 1. Write it

One line per task: a short title that starts with a verb and makes sense weeks later with no conversation around it, then the details as quick-add tokens.

- Date and time: `tomorrow 5pm`, `friday`, `14 aug`, `in 2 hours`. Use the day the user gave; with none given, leave it undated.
- Boston time: `10am ET`. The user works nights, 10pm to 5am in UTC+8, for a Boston company. A bare time is local. For a work meeting given without a zone, ask which one it is.
- After midnight, "tomorrow" may mean later the same day. If it could be either, ask.
- Priority `!high`, list `#Name` or `#"Two words"`, repeat `*daily`, `*weekdays`, `*every 2 weeks`. Use them only when the user says so.

Work that came from a repository, pull request or page gets its link or `path:line` as the note. Keep secrets and client data out of both title and note.

## 2. Add it

With the `ticktick` command installed, run this once per task:

```bash
ticktick add --json --alert --content 'note, or leave the flag out' -- 'Call mom tomorrow 5pm'
```

`--alert` adds a reminder at the due time. The command exits 0 even on failure, so read `ok` in its reply.

Without it (on `home-dev`, for example), use the TickTick connector's `create_task`. Work out the date yourself, converting Boston time, and give a timed task the reminder `TRIGGER:PT0S`.

On an Omarchy machine, finish with `omarchy-shell -q siam.ticktick refresh` so the bar shows it.

## 3. Confirm

Reply with one line per task, taken from what TickTick returned rather than what you sent: title, weekday, date, local time, and list. Say so if `unresolvedProject` is set (the list does not exist, so it went to the default one) or if the task is still queued offline.

**Done when:** every requested task is confirmed with its returned date, or reported as failed with the reason.
