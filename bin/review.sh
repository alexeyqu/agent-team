#!/usr/bin/env bash
# Review the work in this worktree against <git-dir>/agent-team/plan.md with
# the configured reviewer (REVIEW_TOOL), in a herdr split pane. Blocks until
# the review ends, then prints the verdict. Run from the repo, in the background.
#
# The reviewer sees only: plan.md (written before implementation), the diff
# from the recorded base commit (untracked files included), and read-only
# file access to the repo. No transcript, no implementer report.
#
# Exit 0 = PASS, 2 = CHANGES_NEEDED, 1 = error. Settings: lib.sh (REVIEW_*).
set -uo pipefail
here="$(cd "$(dirname "$(readlink -f "$0")")" && pwd)"
. "$here/lib.sh"

state="$(at_state_dir)" || exit 1
top="$(git rev-parse --show-toplevel)"
[ -f "$state/plan.md" ] || { echo "No plan: write $state/plan.md first (see init.sh)." >&2; exit 1; }
base="$(cat "$state/base" 2>/dev/null || git rev-parse HEAD)"

round=$(( $(cat "$state/round" 2>/dev/null || echo 0) + 1 ))
[ "$round" -le "$REVIEW_MAX_ROUNDS" ] || { echo "Round limit $REVIEW_MAX_ROUNDS reached; rerun init.sh to start over." >&2; exit 1; }

prompt="$state/prompt-$round.md"
verdict="$state/verdict-$round.md"
done_file="$state/verdict-$round.exit"
rm -f "$verdict" "$done_file"

# Diff base..working tree incl. untracked files, without touching the real index.
tmpidx="$(mktemp)"; trap 'rm -f "$tmpidx"' EXIT
cp "$(git rev-parse --git-path index)" "$tmpidx" 2>/dev/null || true
(cd "$top" && GIT_INDEX_FILE="$tmpidx" git add -A >/dev/null 2>&1)
diff="$(cd "$top" && GIT_INDEX_FILE="$tmpidx" git diff --cached "$base" -- . ':(exclude)*.lock' ':(exclude)package-lock.json')"
stat="$(cd "$top" && GIT_INDEX_FILE="$tmpidx" git diff --cached --stat "$base")"
[ -n "$diff" ] || { echo "Empty diff against $base; nothing to review." >&2; exit 1; }
echo "$round" > "$state/round"

lines="$(printf '%s\n' "$diff" | wc -l)"
note=""
if [ "$lines" -gt "$REVIEW_DIFF_MAX" ]; then
  diff="$(printf '%s\n' "$diff" | head -n "$REVIEW_DIFF_MAX")"
  note="(Diff truncated to $REVIEW_DIFF_MAX of $lines lines; open the files for the rest.)"
fi

prev=""
if [ "$round" -gt 1 ] && [ -f "$state/verdict-$((round-1)).md" ]; then
  prev="## Your previous review (round $((round-1)))
Check whether each finding was fixed, or whether the response below explains
why it was not.

$(cat "$state/verdict-$((round-1)).md")"
  if [ -f "$state/response-$((round-1)).md" ]; then
    prev="$prev

## Response from the implementer
$(cat "$state/response-$((round-1)).md")"
  fi
fi

cat > "$prompt" <<EOF
You are a code reviewer. Another agent was given the task below, wrote this
plan before starting, and has now implemented it. You did not see the work
happen. Judge the result against the plan.

## The plan (written before implementation)
$(cat "$state/plan.md")

## What changed (git diff $base..working tree)
$stat

\`\`\`diff
$diff
\`\`\`
$note

$prev

## Your job
1. For each acceptance criterion: MET, NOT MET or CAN'T TELL, with one line of
   evidence (file:line).
2. Findings: real defects only. Bugs, missing pieces, scope creep beyond the
   plan, things that would break. No style nitpicks. Number them. Open files
   in the repo when the diff alone is not enough. You cannot run code; do not
   claim you ran anything.
3. Last line, exactly one of:
   VERDICT: PASS
   VERDICT: CHANGES_NEEDED

Be brief. Plain markdown.
EOF

runner="$(printf '%q ' "$here/review-pane.sh" "$prompt" "$verdict" "$done_file")"

if [ "${HERDR_ENV:-}" = 1 ] && [ -n "${HERDR_PANE_ID:-}" ]; then
  pane="$(cat "$state/reviewer-pane" 2>/dev/null || true)"
  # Reuse the previous reviewer pane if it still exists, else split a new one:
  # below the developer pane if there is one, else right of the caller.
  if [ -z "$pane" ] || ! herdr pane get "$pane" >/dev/null 2>&1; then
    dev="$(cat "$state/dev-pane" 2>/dev/null || true)"
    if [ -n "$dev" ] && herdr pane get "$dev" >/dev/null 2>&1; then
      split=(--pane "$dev" --direction down)
    else
      split=(--pane "$HERDR_PANE_ID" --direction right)
    fi
    pane="$(herdr pane split "${split[@]}" --cwd "$top" --no-focus | jq -r '.result.pane.pane_id // empty')"
    [ -n "$pane" ] || { echo "herdr pane split failed" >&2; exit 1; }
    echo "$pane" > "$state/reviewer-pane"
  fi
  herdr pane run "$pane" "clear; $runner" >/dev/null
  echo "Reviewing with $REVIEW_TOOL in herdr pane $pane (round $round)..." >&2
  for _ in $(seq 1 $((REVIEW_TIME_LIMIT + 300))); do [ -f "$done_file" ] && break; sleep 1; done
else
  (cd "$top" && bash -c "$runner")
fi

[ -f "$done_file" ] || { echo "Review timed out; see $verdict" >&2; exit 1; }
echo "== verdict round $round: $verdict =="
cat "$verdict"
grep -q 'VERDICT: PASS' "$verdict" && exit 0
grep -q 'VERDICT: CHANGES_NEEDED' "$verdict" && exit 2
echo "(no VERDICT line; $REVIEW_TOOL exit $(cat "$done_file"))" >&2
exit 1
