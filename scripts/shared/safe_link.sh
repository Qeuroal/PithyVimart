#!/usr/bin/env bash

_check_link_source() {
  local src="$1" dst="$2"
  if [[ ! -e "$src" ]]; then
    clprint error "Missing source: $src" >&2
    return 1
  fi
  if [[ ! -L "$dst" && "$src" -ef "$dst" ]]; then
    clprint error "Source and destination are the same file: $src -> $dst" >&2
    return 1
  fi
  if [[ -d "$dst" && ! -L "$dst" ]]; then
    local current
    current=$(realpath "$dst") || {
      clprint error "Cannot resolve destination: $dst" >&2
      return 1
    }
    if [[ "$src" == "${current%/}/"* ]]; then
      clprint error "Cannot move $dst because it contains the source: $src" >&2
      return 1
    fi
  fi
}

_restore_config() {
  local dst="$1" backup="$2"
  [[ -n "$backup" ]] || return 0
  if [[ -e "$dst" || -L "$dst" ]] || ! mv "$backup" "$dst"; then
    clprint error "Cannot restore $dst. Original configuration: $backup" >&2
    return 1
  fi
}

function safe_link() {
  if [[ $# != 2 || -z "$1" || -z "$2" ]]; then
    printf 'Usage: bash scripts/shared/safe_link.sh SOURCE DEST | --unlink DEST\n' >&2
    return 1
  fi

  local src="$1" dst="$2" backup="" timestamp prompt parent
  if [[ "$src" != --unlink ]]; then
    src=$(realpath "$src") || {
      clprint error "Cannot resolve source path: $1" >&2
      return 1
    }
    _check_link_source "$src" "$dst" || return 1
    if [[ -L "$dst" && "$dst" -ef "$src" ]]; then
      return 0
    fi
  elif [[ ! -L "$dst" && ! -e "$dst" ]]; then
    return 0
  fi

  if [[ -L "$dst" || -e "$dst" ]]; then
    timestamp=$(date +%Y%m%d_%H%M%S) || {
      clprint error "Cannot generate backup timestamp for $dst" >&2
      return 1
    }
    backup="${dst}.bak_$timestamp"
    if [[ -z "${NOSAFELINK:-}" ]]; then
      local default_answer=no
      [[ "$src" != --unlink ]] && default_answer=yes
      if [[ -L "$dst" ]]; then
        prompt="移除软链接 $dst?"
        [[ "$src" != --unlink ]] && prompt="替换软链接 $dst?"
      else
        prompt="将 $dst 移到 $backup?"
        [[ "$src" != --unlink ]] && prompt="将 $dst 备份到 $backup 并替换为软链接?"
      fi
      ask_confirmation "$prompt" "$default_answer" || {
        clprint info "Cancelled: $dst" >&2
        return 1
      }
    fi
    if [[ -e "$backup" || -L "$backup" ]]; then
      clprint error "Backup already exists: $backup" >&2
      return 1
    fi
    if ! mv -n "$dst" "$backup" || [[ -e "$dst" || -L "$dst" ]]; then
      clprint error "Failed to move $dst to $backup" >&2
      return 1
    fi
  else
    parent=$(dirname "$dst") || {
      clprint error "Cannot determine parent directory for $dst" >&2
      return 1
    }
    mkdir -p "$parent" || {
      clprint error "Failed to create directory: $parent" >&2
      return 1
    }
  fi

  if [[ "$src" != --unlink ]]; then
    if [[ ! -e "$src" ]]; then
      clprint error "Source no longer exists: $src" >&2
      _restore_config "$dst" "$backup"
      return 1
    fi
    clprint info "Linking: $src -> $dst"
    if ! ln -sn "$src" "$dst"; then
      clprint error "Failed to link: $src -> $dst" >&2
      _restore_config "$dst" "$backup"
      return 1
    fi
  fi

  if [[ -z "${NOSAFELINK:-}" && -L "$backup" ]]; then
    unlink "$backup" || {
      clprint error "Failed to remove the old symlink: $backup" >&2
      return 1
    }
  elif [[ -n "$backup" ]]; then
    clprint info "Backup: $backup"
  fi
}

if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
  source scripts/prints.sh || {
    printf '%s\n' 'Failed to load scripts/prints.sh' >&2
    exit 1
  }
  source assets/dotfiles/utils/prompts || {
    clprint error "Failed to load assets/dotfiles/utils/prompts" >&2
    exit 1
  }
  safe_link "$@"
fi
