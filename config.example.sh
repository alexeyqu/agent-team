# agent-team machine config. install.sh copies this to
# ~/.config/agent-team/config.sh (never committed). Plain bash assignments.
# Environment variables with the same names override this file for one run.

# Developer: a herdr agent kind (codex, claude, opencode, gemini, ...), or
# "none" to have the manager (Claude) implement every task itself.
DEV_KIND=codex
DEV_MODEL=gpt-6.2-sol          # empty = the tool's default
DEV_EFFORT=medium              # codex reasoning effort
# DEV_READY_MATCH="Ask Codex"  # text shown when the input box is ready (codex default)
# DEV_EXTRA_ARGS=""            # extra CLI args for the developer

# Reviewer: vibe | codex | claude. Runs headless and read-only.
REVIEW_TOOL=vibe
REVIEW_MODEL=mistral-large-4-0 # empty = the tool's default
REVIEW_THINKING=high           # vibe --thinking / codex effort
# REVIEW_MAX_ROUNDS=3
# REVIEW_DIFF_MAX=4000
# REVIEW_TIME_LIMIT=900

# Example: a work machine with only Claude allowed
# DEV_KIND=none
# REVIEW_TOOL=claude
# REVIEW_MODEL=claude-sonnet-5-5
