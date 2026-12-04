#!/usr/bin/env bash
# Hand the plan to the developer agent (DEV_KIND) in a herdr split pane and
# wait until it finishes. Run from the repo, in the background.
#
#   dev.sh               implement <state>/plan.md
#   dev.sh --fix <file>  send follow-up instructions (e.g. accepted review
#                        findings) to the same developer session
#
# The developer writes its report to <state>/dev-report.md (dev-report-fix-N.md).
# Exit 0 = done, 1 = error, 3 = DEV_KIND=none (implement it yourself).
# If the developer blocks on an approval, the user gets a herdr notification
# and dev.sh keeps waiting. Settings: lib.sh (DEV_*).
set -uo pipefail
here="$(cd "$(dirname "$(readlink -f "$0")")" && pwd)"
. "$here/lib.sh"

[ "$DEV_KIND" != none ] || { echo "DEV_KIND=none: no developer agent configured; implement the task yourself." >&2; exit 3; }
[ "${HERDR_ENV:-}" = 1 ] && [ -n "${HERDR_PANE_ID:-}" ] || { echo "dev.sh must run inside a herdr pane." >&2; exit 1; }
state="$(at_state_dir)" || exit 1
top="$(git rev-parse --show-toplevel)"
[ -f "$state/plan.md" ] || { echo "No plan: write $state/plan.md first (see init.sh)." >&2; exit 1; }

name="dev-$(printf '%s' "$state" | md5sum | cut -c1-8)"
alive()  { herdr agent get "$name" >/dev/null 2>&1; }
status() { herdr agent get "$name" 2>/dev/null | jq -r '.result.agent.agent_status // "gone"'; }
seq_no() { herdr agent get "$name" 2>/dev/null | jq -r '.result.agent.state_change_seq // 0'; }
dev_pane() { cat "$state/dev-pane"; }
need_user() {  # <why>
  herdr notification show "Developer needs you" --body "$1 (pane $(dev_pane))" --sound request >/dev/null 2>&1
}
show_pane() { herdr pane read "$(dev_pane)" --source visible 2>/dev/null | grep -v '^[[:space:]]*$' | tail -15 >&2; }

if [ "${1:-}" = "--fix" ]; then
  fix="${2:?usage: dev.sh --fix <file>}"
  [ -f "$fix" ] || { echo "No such file: $fix" >&2; exit 1; }
  alive || { echo "No live developer session ($name); run dev.sh without --fix first." >&2; exit 1; }
  n=$(( $(ls "$state"/dev-report-fix-*.md 2>/dev/null | wc -l) + 1 ))
  report="$state/dev-report-fix-$n.md"
  msg="Follow-up from the manager. Read $fix and apply it. Stay within $state/plan.md. Do not commit. When done, write a short report to $report: what you changed (file list) and how you checked it (commands run, results)."
else
  report="$state/dev-report.md"
  msg="You are the developer on this task. Read $state/plan.md and implement it in this repository. Rules: meet every acceptance criterion; nothing outside the plan's scope; do not edit the plan; do not commit; read CLAUDE.md or AGENTS.md at the repo root if present and follow it; run the relevant tests or checks. When done, write a short report to $report: what you changed (file list), how you checked each acceptance criterion (commands and results), and anything you could not do."
  if ! alive; then
    pane="$(herdr pane split --pane "$HERDR_PANE_ID" --direction right --cwd "$top" --no-focus \
            | jq -r '.result.pane.pane_id // empty')"
    [ -n "$pane" ] || { echo "herdr pane split failed" >&2; exit 1; }
    echo "$pane" > "$state/dev-pane"
    sleep 1   # let the new shell reach its prompt

    args=()
    case "$DEV_KIND" in
      codex)
        args=(-c check_for_update_on_startup=false -s workspace-write -a on-request --add-dir "$state")
        [ -n "$DEV_EFFORT" ] && args+=(-c "model_reasoning_effort=\"$DEV_EFFORT\"") ;;
      claude)
        args=(--add-dir "$state") ;;
    esac
    [ -n "$DEV_MODEL" ] && args+=(--model "$DEV_MODEL")
    # shellcheck disable=SC2206
    [ -n "$DEV_EXTRA_ARGS" ] && args+=($DEV_EXTRA_ARGS)

    herdr agent start "$name" --kind "$DEV_KIND" --pane "$pane" --timeout 60000 -- "${args[@]}" >/dev/null || {
      echo "$DEV_KIND did not become ready in pane $pane (status: $(status))." >&2; show_pane; exit 1; }
    # "ready" can come before the input box accepts text.
    [ -n "$DEV_READY_MATCH" ] && herdr pane wait-output "$pane" --match "$DEV_READY_MATCH" --timeout 30000 >/dev/null 2>&1
    sleep 3
  fi
fi
rm -f "$report"

# Refuse to type into a startup dialog (hook trust, update, folder trust).
if herdr pane read "$(dev_pane)" --source visible 2>/dev/null \
   | grep -qiE 'needs review|trust all|Continue without trusting|Update available|Do you trust|trust this folder'; then
  need_user "Startup dialog"
  echo "The developer is showing a startup dialog; answer it in pane $(dev_pane), then rerun dev.sh:" >&2
  show_pane; exit 1
fi

echo "$DEV_KIND ($name, pane $(dev_pane)) is working..." >&2
# Submit, then make sure a turn really started; retry once if the text was dropped.
seq0="$(seq_no)"
started=0
for _attempt in 1 2; do
  herdr agent prompt "$name" "$msg" >/dev/null 2>&1 || true
  for _ in $(seq 1 20); do
    s="$(status)"
    if [ "$s" = working ] || [ "$s" = blocked ] || { [ "$(seq_no)" -gt "$seq0" ] && [ "$s" != idle ]; }; then
      started=1; break
    fi
    sleep 1
  done
  [ "$started" = 1 ] && break
  sleep 3
done
if [ "$started" = 0 ]; then
  need_user "Prompt not accepted"
  echo "The developer did not start working after 2 attempts. Pane $(dev_pane) shows:" >&2
  show_pane; exit 1
fi

# Follow the agent until it settles in idle/done; tell the user when it is blocked.
notified=0
while :; do
  case "$(status)" in
    idle|done) break ;;
    gone) echo "The developer exited (pane $(dev_pane))." >&2; exit 1 ;;
    blocked)
      if [ "$notified" = 0 ]; then
        need_user "Approval or question"
        notified=1
        echo "The developer is blocked on an approval/question; waiting for the user..." >&2
      fi
      sleep 5 ;;
    *) notified=0 ;;
  esac
  herdr agent wait "$name" --until idle --until done --until blocked --timeout 30000 >/dev/null 2>&1 || true
done

if [ -f "$report" ]; then
  echo "== developer report: $report =="
  cat "$report"
  exit 0
fi
echo "The developer finished but wrote no report ($report). Last output:" >&2
herdr agent read "$name" --source recent-unwrapped --lines 40 2>/dev/null | grep -v '^[[:space:]]*$' | tail -20
exit 1
