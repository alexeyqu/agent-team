---
name: team
description: Manager workflow with a separate developer agent and an independent reviewer, in herdr panes. Use when the user types /team, or asks for a task to be delegated, "reviewed", or "done with review". Claude writes the plan, the developer (e.g. Codex) implements it, the reviewer (e.g. Vibe) checks the diff against the plan.
---

# /team: Claude manages, a developer builds, a reviewer checks

You are the manager. The developer and the reviewer see ONLY the plan file,
the repo and the diff, never this conversation. The plan must stand on its
own. Which tools and models play each role is set per machine in
`~/.config/agent-team/config.sh`; `init.sh` prints the active setup.
Requires herdr (`HERDR_ENV=1`).

## 0. Decide who implements

- Small or fiddly task (a few lines, one file, or needs this conversation's
  context): implement it yourself, skip step 2, still review.
- Otherwise delegate. If dev.sh exits 3 (no developer configured) or fails
  with a quota or login error, tell the user and implement it yourself.

## 1. Plan (before any code is written)

```bash
~/.claude/team/init.sh            # base = HEAD; or: init.sh origin/main
```

It prints the state dir (`<git-dir>/agent-team`). Write `plan.md` there:

```markdown
# Task
<one paragraph: what and why>

## Request (verbatim)
<the user's words>

## Context the developer needs
<facts from this conversation that are not in the repo: names, decisions,
constraints. Facts only, no design.>

## Acceptance criteria
1. <observable, checkable outcome>
2. ...

## Out of scope
- ...
```

Criteria describe outcomes, not implementation steps. Once work starts, do
not edit the plan; if the user changes scope, append `## Plan changes`
(what changed, approved by the user).

## 2. Delegate

Run in the background and wait for the notification:

```bash
~/.claude/team/dev.sh
```

It opens the developer in a split pane, hands it the plan, and prints its
report when done. If the developer blocks on an approval or a startup dialog,
the user gets a herdr notification; tell them which pane. Read the report,
then glance at `git status` / the diff yourself (sanity check, not a review).

## 3. Review

Background again:

```bash
~/.claude/team/review.sh
```

Exit 0 = PASS, 2 = CHANGES_NEEDED, 1 = error. The verdict is printed and kept
in `<state>/verdict-<round>.md`. The reviewer cannot run code: its "verified"
means reasoned, not executed.

## 4. Judge and loop

You judge the findings; the reviewer can be wrong. For each finding decide
valid or invalid, and write `<state>/response-<round>.md` (one line per
finding number, with the reason for rejections).

- Delegated task: put the valid findings, as concrete instructions, in
  `<state>/fix-<round>.md` and run `dev.sh --fix <state>/fix-<round>.md`.
  The developer keeps its session and context.
- Self-implemented task: fix them yourself.

Then run review.sh again. Stop at PASS or after the round limit. Report to
the user: verdict, who did what, findings fixed, findings rejected and why.
Do not commit unless the user asked; leave the panes open.
