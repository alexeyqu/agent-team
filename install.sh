#!/usr/bin/env bash
# Link this repo into ~/.claude and create the machine config if missing.
# Safe to rerun. Existing non-symlink installs are moved aside, not deleted.
set -euo pipefail
repo="$(cd "$(dirname "$(readlink -f "$0")")" && pwd)"
cfg_dir="$HOME/.config/agent-team"

link() {  # <target> <link>
  local target="$1" link="$2"
  mkdir -p "$(dirname "$link")"
  if [ -L "$link" ]; then
    rm "$link"
  elif [ -e "$link" ]; then
    # Back up outside ~/.claude: a copy left in skills/ would load as a 2nd skill.
    mkdir -p "$cfg_dir/backup"
    mv "$link" "$cfg_dir/backup/$(basename "$link").bak.$(date +%Y%m%d%H%M%S)"
    echo "moved existing $link to $cfg_dir/backup/"
  fi
  ln -s "$target" "$link"
  echo "linked $link -> $target"
}

chmod +x "$repo"/bin/*.sh "$repo"/test/*.sh
link "$repo/bin"   "$HOME/.claude/team"
link "$repo/skill" "$HOME/.claude/skills/team"

if [ ! -f "$cfg_dir/config.sh" ]; then
  mkdir -p "$cfg_dir"
  cp "$repo/config.example.sh" "$cfg_dir/config.sh"
  echo "created $cfg_dir/config.sh: edit it for this machine's tools and models"
else
  echo "kept existing $cfg_dir/config.sh"
fi

for t in herdr jq git; do
  command -v "$t" >/dev/null || echo "warning: $t not found in PATH"
done
