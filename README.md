# agent-team

A small outer harness for coding agents in [herdr](https://github.com/herdrdev/herdr):
Claude Code is the **manager**, another agent is the **developer**, a third model
is the **reviewer**. Each runs in its own herdr pane.

```
┌──────────────┬──────────────┐
│ Claude       │ developer    │  e.g. Codex, interactive
│ (manager)    ├──────────────┤
│              │ reviewer     │  e.g. Vibe, headless, read-only
└──────────────┴──────────────┘
```

The core idea is context isolation. Claude writes a plan **before** any code
exists (`<git-dir>/agent-team/plan.md`: request, acceptance criteria, scope).
The developer and the reviewer see only that plan, the repo and the diff,
never Claude's conversation. The reviewer judges the diff against the plan;
Claude judges the review.

## Install

```bash
git clone <this repo> ~/workspace/agent-team
~/workspace/agent-team/install.sh
$EDITOR ~/.config/agent-team/config.sh   # pick tools and models for this machine
```

`install.sh` symlinks `bin/` to `~/.claude/team` and `skill/` to
`~/.claude/skills/team`, and creates the machine config from
`config.example.sh` if it doesn't exist. The config is never committed.

Needs: herdr, jq, git, Claude Code, plus whichever developer/reviewer CLIs
the config names.

## Use

In a Claude Code session running inside herdr:

```
/team add a --dry-run flag to scripts/sync.sh
```

Claude plans, decides whether to delegate (small tasks it does itself),
runs the developer and the review, judges findings, loops at most
`REVIEW_MAX_ROUNDS` times and reports. Nothing is committed unless asked.

## Configure

`~/.config/agent-team/config.sh` (see `config.example.sh`):

| Variable | Meaning |
|---|---|
| `DEV_KIND` | herdr agent kind for the developer (`codex`, `claude`, `opencode`, ...) or `none` |
| `DEV_MODEL`, `DEV_EFFORT` | developer model and (codex) reasoning effort |
| `REVIEW_TOOL` | `vibe`, `codex` or `claude` |
| `REVIEW_MODEL`, `REVIEW_THINKING` | reviewer model and reasoning level |
| `REVIEW_MAX_ROUNDS`, `REVIEW_DIFF_MAX`, `REVIEW_TIME_LIMIT` | limits |

Environment variables with the same names override the file for one run,
e.g. `REVIEW_MODEL=zai-glm-5-3 ~/.claude/team/review.sh`.

## Scripts

| Script | Does |
|---|---|
| `bin/init.sh [base]` | create the state dir, record the base commit |
| `bin/dev.sh [--fix file]` | run the developer in a pane, wait, print its report |
| `bin/review.sh` | run the reviewer in a pane, wait, print the verdict (exit 0 PASS / 2 CHANGES_NEEDED) |
| `test/planted-bugs.sh` | regression test: the reviewer must catch three planted defects |

## Known traps

- herdr's Codex hook needs a one-time trust in Codex; herdr reports that
  dialog as idle, so `dev.sh` checks for startup dialogs before typing.
- Codex reports "ready" slightly before its input box accepts text; `dev.sh`
  waits for `DEV_READY_MATCH` and checks that a turn actually started.
- Reviewers can't run code. "Verified" from a reviewer means reasoned.
- Code goes to whatever providers the config names. On a work machine, use
  the providers your employer allows.
