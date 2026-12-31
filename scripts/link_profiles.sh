#!/usr/bin/env bash

source "$PWD/scripts/prints.sh" || exit 1

function link_starship_profiles() {
  local config_path="$HOME/.config/starship.toml"
  local profile_path="$PWD/assets/dotfiles/profiles/starship/starship.toml"
  local backup_path="$config_path.bak"

  if [[ -L "$config_path" ]]; then
    unlink "$config_path" || {
      clprint "error" "Failed to remove the existing Starship link: $config_path"
      return 1
    }
  elif [[ -e "$config_path" ]]; then
    if [[ -e "$backup_path" || -L "$backup_path" ]]; then
      clprint "error" "Cannot back up the Starship config because the backup already exists: $backup_path" >&2
      return 1
    fi
    mv "$config_path" "$backup_path" || {
      clprint "error" "Failed to back up the Starship config: $config_path -> $backup_path"
      return 1
    }
  fi

  if [[ ! -d "$HOME/.config" ]]; then
    mkdir -p "$HOME/.config" || {
      clprint "error" "Failed to create the Starship config directory: $HOME/.config"
      return 1
    }
  fi

  clprint "info" "Linking: $profile_path -> $config_path"
  if ! ln -sf "$profile_path" "$config_path"; then
    clprint "error" "Failed to link the Starship config: $profile_path -> $config_path"
    return 1
  fi
}

function link_lazygit_profile() {
  local config_dir="${XDG_CONFIG_HOME:-$HOME/.config}/lazygit"
  local config_path="$config_dir/config.yml"
  local profile_path="$PWD/assets/dotfiles/profiles/lazygit/config.yml"
  local backup_path="$config_path.bak"
  local backed_up=false

  if [[ -L "$config_path" && "$config_path" -ef "$profile_path" ]]; then
    return 0
  fi

  mkdir -p "$config_dir" || {
    clprint "error" "Failed to create the Lazygit config directory: $config_dir"
    return 1
  }
  if [[ -e "$config_path" || -L "$config_path" ]]; then
    if [[ -d "$config_path" && ! -L "$config_path" ]]; then
      clprint "error" "Lazygit config path is a directory: $config_path"
      return 1
    fi
    if [[ -e "$backup_path" || -L "$backup_path" ]]; then
      clprint "error" "Cannot back up the Lazygit config because the backup already exists: $backup_path"
      return 1
    fi
    mv "$config_path" "$backup_path" || {
      clprint "error" "Failed to back up the Lazygit config: $config_path -> $backup_path"
      return 1
    }
    backed_up=true
  fi

  clprint "info" "Linking: $profile_path -> $config_path"
  if ! ln -s "$profile_path" "$config_path"; then
    clprint "error" "Failed to link the Lazygit config: $profile_path -> $config_path"
    if [[ "$backed_up" == true && ! -e "$config_path" && ! -L "$config_path" ]]; then
      mv "$backup_path" "$config_path" || clprint "error" "Failed to restore the Lazygit config: $backup_path"
    fi
    return 1
  fi
}

function link_herdr_profile() {
  local config_dir="${XDG_CONFIG_HOME:-$HOME/.config}/herdr"
  local profile_dir="$PWD/assets/dotfiles/profiles/herdr"
  local name src dst backup failed=0

  mkdir -p "$config_dir" || {
    clprint "error" "Failed to create the Herdr config directory: $config_dir"
    return 1
  }

  for name in config.toml scripts vendor; do
    src="$profile_dir/$name"
    dst="$config_dir/$name"
    backup=""

    if [[ -L "$dst" && "$dst" -ef "$src" ]]; then
      continue
    fi
    if [[ ! -e "$src" ]]; then
      clprint "error" "Herdr profile is missing: $src"
      failed=1
      continue
    fi
    if [[ -e "$dst" || -L "$dst" ]]; then
      backup="$dst.bak"
      if [[ -e "$backup" || -L "$backup" ]]; then
        clprint "error" "Cannot back up the Herdr $name because the backup already exists: $backup"
        failed=1
        continue
      fi
      mv "$dst" "$backup" || {
        clprint "error" "Failed to back up the Herdr $name: $dst -> $backup"
        failed=1
        continue
      }
    fi

    clprint "info" "Linking: $src -> $dst"
    if ! ln -s "$src" "$dst"; then
      clprint "error" "Failed to link the Herdr $name: $src -> $dst"
      if [[ -n "$backup" && ! -e "$dst" && ! -L "$dst" ]]; then
        mv "$backup" "$dst" || clprint "error" "Failed to restore the Herdr $name: $backup"
      fi
      failed=1
    fi
  done
  return "$failed"
}

function main() {
  local failed=0
  link_starship_profiles || failed=1
  link_lazygit_profile || failed=1
  link_herdr_profile || failed=1
  return "$failed"
}

main
