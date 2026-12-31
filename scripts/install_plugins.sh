#!/usr/bin/env bash

set -euo pipefail

source "${BASH_SOURCE[0]%/*}/prints.sh"

export PATH="$PATH:$HOME/.local/bin"
ZSH_PLUGINS_DIR="$HOME/.zsh/plugins"
if ! mkdir -p "$ZSH_PLUGINS_DIR"; then
  clprint "error" "Failed to create Zsh plugin directory '$ZSH_PLUGINS_DIR'." >&2
  exit 1
fi

function sync_plugin() {
  local name=$1
  local path="$ZSH_PLUGINS_DIR/$name"

  if [[ -e "$path/.git" ]]; then
    clprint "info" "Updating Zsh plugin '$name'."
    git -C "$path" pull --ff-only
  else
    git clone "https://github.com/zsh-users/$name.git" "$path"
  fi
}

failed=0
for plugin in zsh-syntax-highlighting zsh-autosuggestions; do
  if ! sync_plugin "$plugin"; then
    clprint "error" "Failed to sync Zsh plugin '$plugin'." >&2
    failed=1
  fi
done
exit "$failed"

