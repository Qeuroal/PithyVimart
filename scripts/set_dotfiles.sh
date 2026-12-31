#!/usr/bin/env bash

source "$PWD/scripts/prints.sh" || exit 1
source "$PWD/scripts/install_tool_archive.sh" || exit 1

PITHY_CONFIG_PATH="$HOME/.config/pithy_configs"

function prepend_config() (
  local dest=$1 marker=$2 content=$3 backup="" tmp

  if [[ -L "$dest" ]]; then
    clprint "warning" "Skipping symlink $dest. Add the following import manually if needed:\n$content"
    return 0
  fi
  if [[ -e "$dest" && ! -f "$dest" ]]; then
    clprint "error" "Expected a regular config file: $dest" >&2
    return 1
  fi
  if [[ -s "$dest" ]]; then
    if grep -Fxq -- "$marker" "$dest"; then
      return 0
    elif [[ $? != 1 ]]; then
      return 1
    fi
    backup="$dest.default.bak"
    if [[ -e "$backup" || -L "$backup" ]]; then
      backup="$dest.sed.bak"
      if [[ -e "$backup" || -L "$backup" ]]; then
        clprint "error" "Cannot import $dest. Backup already exists: $backup" >&2
        return 1
      fi
    fi
  fi

  umask 077
  mkdir -p "${dest%/*}" || return 1
  tmp=$(mktemp "$dest.XXXXXXXX") || return 1
  trap 'rm -f -- "$tmp"' EXIT
  # Preserve the original file mode without platform-specific stat options.
  if [[ -f "$dest" ]]; then
    cp -p "$dest" "$tmp" || return 1
  fi
  printf '%s\n%s\n\n' "$marker" "$content" > "$tmp" || return 1
  if [[ -n "$backup" ]]; then
    cat "$dest" >> "$tmp" || return 1
    cp -p "$dest" "$backup" || return 1
  fi
  mv -f "$tmp" "$dest" || return 1
  clprint "info" "Imported configuration into $dest."
)

function import_tmux_conf() {
  local dest="$HOME/.tmux.conf" marker="# PITHY: import tmux.conf"
  if [[ -e "$dest" ]]; then
    if grep -Fxq -- "$marker" "$dest"; then
      return 0
    elif [[ $? != 1 ]]; then
      return 1
    fi
  fi
  printf '\n%s\n%s\n' "$marker" 'source-file ~/.config/pithy_configs/profiles/tmux/.tmux.conf' >> "$dest" || return 1
  clprint "info" "Imported configuration into $dest."
}

#{{{> configure shell_config
function configure_shell_config() {
  local destfilepath=$1 config_file=$2 import_marker=$3
  local config_path="${PITHY_CONFIG_PATH}/$config_file"
  local relative_path="${config_path#"$HOME"/}"
  local shell_path='"$HOME/'"$relative_path"'"'
  local import_line="[[ -r $shell_path ]] && source $shell_path"

  if [[ ! -r "$config_path" ]]; then
    clprint "error" "Cannot read config file: $config_path"
    return 1
  fi

  if [[ -e "$destfilepath" || -L "$destfilepath" ]]; then
    if [[ ! -f "$destfilepath" || ! -r "$destfilepath" ]]; then
      clprint "error" "Cannot read $destfilepath as a regular file."
      return 1
    fi
    if grep -Fxq -- "$import_marker" "$destfilepath"; then
      return 0
    elif [[ $? != 1 ]]; then
      return 1
    fi
  fi

  if ! printf '\n%s\n%s\n' "$import_marker" "$import_line" >> "$destfilepath"; then
    clprint "error" "Cannot add the $config_file import to $destfilepath."
    return 1
  fi
  clprint "info" "Success to import configure to $destfilepath"
}
#<}}}

#{{{> link dotfiles
function link_dotfiles() {
  local dotfiles_path backup="$PITHY_CONFIG_PATH.bak"
  if ! dotfiles_path=$(realpath "$PWD/assets/dotfiles") || [[ ! -d "$dotfiles_path" ]]; then
    clprint "error" "Cannot resolve the dotfiles directory: $PWD/assets/dotfiles" >&2
    return 1
  fi

  if [[ -L "$PITHY_CONFIG_PATH" && -d "$PITHY_CONFIG_PATH" ]]; then
    [[ "$PITHY_CONFIG_PATH" -ef "$dotfiles_path" ]] && return 0
    unlink "$PITHY_CONFIG_PATH" || return 1
  elif [[ -e "$PITHY_CONFIG_PATH" ]]; then
    if [[ -e "$backup" || -L "$backup" ]]; then
      clprint "error" "Cannot back up $PITHY_CONFIG_PATH. Backup already exists: $backup" >&2
      return 1
    fi
    mv "$PITHY_CONFIG_PATH" "$backup" || return 1
  fi

  if [[ ! -d "$HOME/.config" ]]; then
    mkdir -p "$HOME/.config" || return
  fi

  clprint "info" "Linking: $dotfiles_path -> $PITHY_CONFIG_PATH"
  ln -sf "$dotfiles_path" "$PITHY_CONFIG_PATH"
}
#<}}}

#{{{> config shell
function configure_shell() {
  local zsh_dir="${ZDOTDIR:-$HOME}" failed=0
  configure_shell_config "$zsh_dir/.zshenv" ".env_config" "# PITHY: import .env_config" || failed=1
  configure_shell_config "$zsh_dir/.zshrc" ".shell_config" "# PITHY: import shell_config" || failed=1
  configure_shell_config "$HOME/.bashrc" ".shell_config" "# PITHY: import shell_config" || failed=1
  return "$failed"
}
#<}}}

function main() {
  local failed=0
  link_dotfiles || return 1
  prepend_config "$HOME/.gitconfig" "# PITHY: import gitconfig" \
    $'[include]\n\tpath = ~/.config/pithy_configs/profiles/git/.gitconfig' || failed=1
  prepend_config "$HOME/.ssh/config" "# PITHY: import sshconfig" \
    'Include ~/.config/pithy_configs/profiles/ssh/.sshconfig' || failed=1
  if ! tmux_is_compatible tmux; then
    if tmux_is_compatible "$HOME/.local/bin/tmux"; then
      clprint warning 'Use the local tmux with: export PATH="$HOME/.local/bin:$PATH"'
    else
      clprint warning "The tmux config requires tmux $TMUX_MINIMUM+. Run \`make enhance\` to install or update it."
    fi
  fi
  import_tmux_conf || failed=1
  configure_shell || failed=1
  return "$failed"
}

main
