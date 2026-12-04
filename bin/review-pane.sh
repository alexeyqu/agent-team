#!/usr/bin/env bash
# Runs inside the reviewer pane: one headless, read-only review.
# Usage: review-pane.sh <prompt-file> <verdict-file> <done-file>
# Tool and model come from REVIEW_TOOL / REVIEW_MODEL / REVIEW_THINKING (lib.sh).
set -uo pipefail
here="$(cd "$(dirname "$(readlink -f "$0")")" && pwd)"
. "$here/lib.sh"
prompt="$1"; verdict="$2"; done_file="$3"

printf '\033[1m── review · %s · %s ──\033[0m\n' "$REVIEW_TOOL" "${REVIEW_MODEL:-default model}"

case "$REVIEW_TOOL" in
  vibe)
    args=(--prompt-file "$prompt" --trust --auto-approve
          --enabled-tools read_file --enabled-tools grep
          --max-turns 25 --time-limit "$REVIEW_TIME_LIMIT" --output text)
    [ -n "$REVIEW_MODEL" ] && args+=(--model "$REVIEW_MODEL")
    [ -n "$REVIEW_THINKING" ] && args+=(--thinking "$REVIEW_THINKING")
    vibe "${args[@]}" 2>/dev/null | tee "$verdict"
    rc=${PIPESTATUS[0]} ;;
  codex)
    args=(exec -s read-only --ephemeral --skip-git-repo-check
          -c check_for_update_on_startup=false -o "$verdict")
    [ -n "$REVIEW_MODEL" ] && args+=(-m "$REVIEW_MODEL")
    [ -n "$REVIEW_THINKING" ] && args+=(-c "model_reasoning_effort=\"$REVIEW_THINKING\"")
    timeout "$REVIEW_TIME_LIMIT" codex "${args[@]}" < "$prompt"
    rc=$?
    echo; cat "$verdict" 2>/dev/null ;;
  claude)
    args=(-p --tools Read,Grep,Glob --no-session-persistence --output-format text)
    [ -n "$REVIEW_MODEL" ] && args+=(--model "$REVIEW_MODEL")
    timeout "$REVIEW_TIME_LIMIT" claude "${args[@]}" < "$prompt" | tee "$verdict"
    rc=${PIPESTATUS[0]} ;;
  *)
    echo "Unknown REVIEW_TOOL '$REVIEW_TOOL' (vibe, codex or claude)" | tee "$verdict"
    rc=1 ;;
esac
echo "$rc" > "$done_file"

if grep -q 'VERDICT: PASS' "$verdict" 2>/dev/null; then
  herdr notification show "Review passed" --sound done >/dev/null 2>&1
else
  herdr notification show "Review: changes needed" --sound request >/dev/null 2>&1
fi
