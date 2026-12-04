#!/usr/bin/env bash
# Start a task: create the per-worktree state dir, record the base commit and
# reset review rounds. Prints the state dir and the active setup.
# Usage: init.sh            (base = HEAD)
#        init.sh <commit>   (base = that commit, e.g. origin/main)
set -euo pipefail
here="$(cd "$(dirname "$(readlink -f "$0")")" && pwd)"
. "$here/lib.sh"
state="$(at_state_dir)"
mkdir -p "$state"
rm -f "$state"/verdict-* "$state"/prompt-* "$state"/response-* "$state"/fix-* \
      "$state"/dev-report* "$state/round"
git rev-parse "${1:-HEAD}" > "$state/base"
echo "$state"
echo "developer: $DEV_KIND ${DEV_MODEL:+($DEV_MODEL)} | reviewer: $REVIEW_TOOL ${REVIEW_MODEL:+($REVIEW_MODEL)}" >&2
