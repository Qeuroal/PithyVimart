#!/usr/bin/env bash

source ${PWD}/scripts/prints.sh

function link_starship_profiles() {
  local config_path="$HOME/.config/starship.toml"
  local profile_path="$PWD/assets/dotfiles/profiles/starship/starship.toml"
  local backup_path="$config_path.bak"

  if [[ -L "$config_path" ]]; then
    unlink "$config_path" || {
      clprint "error" "Failed to remove the existing Starship link: $config_path"
      return
    }
  elif [[ -e "$config_path" ]]; then
    mv "$config_path" "$backup_path" || {
      clprint "error" "Failed to back up the Starship config: $config_path -> $backup_path"
      return
    }
  fi

  if [[ ! -d "$HOME/.config" ]]; then
    mkdir -p "$HOME/.config" || {
      clprint "error" "Failed to create the Starship config directory: $HOME/.config"
      return
    }
  fi

  if ln -sf "$profile_path" "$config_path"; then
    clprint "info" "Linked $config_path to $profile_path"
  else
    clprint "error" "Failed to link the Starship config: $config_path -> $profile_path"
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
    return
  }
  if [[ -e "$config_path" || -L "$config_path" ]]; then
    if [[ -d "$config_path" && ! -L "$config_path" ]]; then
      clprint "error" "Lazygit config path is a directory: $config_path"
      return
    fi
    if [[ -e "$backup_path" || -L "$backup_path" ]]; then
      clprint "error" "Cannot back up the Lazygit config because the backup already exists: $backup_path"
      return
    fi
    mv "$config_path" "$backup_path" || {
      clprint "error" "Failed to back up the Lazygit config: $config_path -> $backup_path"
      return
    }
    backed_up=true
  fi

  if ln -s "$profile_path" "$config_path"; then
    clprint "info" "Linked $config_path to $profile_path"
  else
    clprint "error" "Failed to link the Lazygit config: $config_path -> $profile_path"
    if [[ "$backed_up" == true && ! -e "$config_path" && ! -L "$config_path" ]]; then
      mv "$backup_path" "$config_path" || clprint "error" "Failed to restore the Lazygit config: $backup_path"
    fi
  fi
}

function main() {
  link_starship_profiles
  link_lazygit_profile
}

main
