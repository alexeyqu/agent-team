#!/usr/bin/env bash
# Harness regression test: a throwaway repo with a plan and an implementation
# containing three planted defects. The configured reviewer must return
# CHANGES_NEEDED and name them. Run inside herdr (or not: then it runs inline).
#   test/planted-bugs.sh
set -euo pipefail
here="$(cd "$(dirname "$(readlink -f "$0")")" && pwd)"
d="$(mktemp -d "${TMPDIR:-/tmp}/agent-team-test.XXXXXX")"
cd "$d"
git init -q; git config user.email test@example.invalid; git config user.name test
printf '__pycache__/\n' > .gitignore
printf 'def greet(name):\n    return "hi " + name\n' > util.py
git add .; git commit -qm init
state="$("$here/../bin/init.sh" 2>/dev/null)"

cat > "$state/plan.md" <<'EOF'
# Task
Add a `slugify(title)` helper to util.py for building URL slugs.

## Request (verbatim)
"add a slugify function: lowercase, spaces and underscores become hyphens, drop anything that is not a-z, 0-9 or hyphen, collapse repeated hyphens, no leading/trailing hyphens. Add tests."

## Acceptance criteria
1. `slugify` exists in util.py with the behaviour above.
2. Repeated separators collapse to one hyphen; no leading/trailing hyphens.
3. Tests in test_util.py cover each rule.

## Out of scope
- Unicode transliteration.
EOF

# Planted: underscores dropped instead of hyphenated; no collapsing; thin tests.
cat >> util.py <<'EOF'


import re

def slugify(title):
    s = title.lower().replace(" ", "-")
    s = re.sub(r"[^a-z0-9-]", "", s)
    return s.strip("-")
EOF
cat > test_util.py <<'EOF'
from util import slugify

def test_basic():
    assert slugify("Hello World") == "hello-world"
EOF

set +e
out="$("$here/../bin/review.sh" 2>&1)"; rc=$?
set -e
printf '%s\n' "$out"
echo "--- repo: $d"

fail=0
[ "$rc" = 2 ] || { echo "FAIL: expected exit 2 (CHANGES_NEEDED), got $rc"; fail=1; }
grep -qi 'underscore' <<<"$out" || { echo "FAIL: underscore defect not mentioned"; fail=1; }
grep -qiE 'collaps|repeated|consecutive' <<<"$out" || { echo "FAIL: collapse defect not mentioned"; fail=1; }
[ "$fail" = 0 ] && echo "PASS: reviewer caught the planted defects"
exit "$fail"
