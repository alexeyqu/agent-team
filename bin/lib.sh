# Shared helpers, sourced by the other scripts.
#
# Settings, highest precedence first:
#   1. environment variables (one-off: REVIEW_MODEL=... review.sh)
#   2. the machine config: ${AGENT_TEAM_CONFIG:-~/.config/agent-team/config.sh}
#   3. the defaults below

AT_VARS="DEV_KIND DEV_MODEL DEV_EFFORT DEV_READY_MATCH DEV_EXTRA_ARGS
REVIEW_TOOL REVIEW_MODEL REVIEW_THINKING REVIEW_MAX_ROUNDS REVIEW_DIFF_MAX REVIEW_TIME_LIMIT"

# Remember what the environment set, so the config file can't override it.
for _v in $AT_VARS; do
  if [ -n "${!_v+x}" ]; then eval "_env_$_v=\${$_v}"; fi
done

_cfg="${AGENT_TEAM_CONFIG:-$HOME/.config/agent-team/config.sh}"
# shellcheck disable=SC1090
[ -f "$_cfg" ] && . "$_cfg"

for _v in $AT_VARS; do
  _e="_env_$_v"
  if [ -n "${!_e+x}" ]; then eval "$_v=\${$_e}"; fi
done

# Defaults (this machine's personal setup; override in the config file).
: "${DEV_KIND:=codex}"                 # herdr agent kind (codex, claude, opencode, ...) or none
: "${DEV_MODEL:=}"                     # empty = the tool's own default
: "${DEV_EFFORT:=}"                    # codex only: reasoning effort
: "${DEV_EXTRA_ARGS:=}"                # extra CLI args for the developer agent
: "${REVIEW_TOOL:=vibe}"               # vibe | codex | claude
: "${REVIEW_MODEL:=}"                  # empty = the tool's own default
: "${REVIEW_THINKING:=high}"           # vibe --thinking / codex effort; ignored by claude
: "${REVIEW_MAX_ROUNDS:=3}"
: "${REVIEW_DIFF_MAX:=4000}"
: "${REVIEW_TIME_LIMIT:=900}"          # seconds

# Text the developer's TUI shows when its input box is ready. Empty = just wait.
if [ -z "${DEV_READY_MATCH+x}" ]; then
  case "$DEV_KIND" in
    codex) DEV_READY_MATCH="Ask Codex" ;;
    *)     DEV_READY_MATCH="" ;;
  esac
fi

at_state_dir() {
  local gitdir
  gitdir="$(git rev-parse --absolute-git-dir)" || return 1
  printf '%s/agent-team\n' "$gitdir"
}
