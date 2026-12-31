#!/usr/bin/env bash

source "$PWD/scripts/prints.sh" || return 1

# {{{> 安装ubuntu必备软件
function install_dependency_on_ubuntu() {
  local install_required=0 install_optional=0 failed=0
  local tool required_packages=(fontconfig) optional_packages=() lazygit=()
  for tool in git gcc make curl tar gzip zip unzip jq; do
    tool_installed "$tool" || required_packages+=("$tool")
  done
  tool_installed python3 || optional_packages+=(python3)
  tool_installed tmux || optional_packages+=(tmux)
  tool_installed fzf || optional_packages+=(fzf)
  tool_installed lazygit || lazygit=(lazygit)
  printf 'Required packages\n'
  print_package_info "${required_packages[@]}" neovim ripgrep fd-find npm
  printf '%s\n' 'Compatible installed versions of neovim, ripgrep, fd-find, and Node.js/npm are reused.'
  printf '\n'
  ask_confirmation "Install the required packages?" && install_required=1
  if (( ${#optional_packages[@]} || ${#lazygit[@]} )); then
    printf 'Optional packages\n'
    print_package_info "${optional_packages[@]}" "${lazygit[@]}"
    printf '\n'
    ask_confirmation "Install the optional packages?" && install_optional=1
  fi
  (( install_required || install_optional )) || return 0
  if [[ "$(has_sudo)" == "0" ]]; then
    clprint "error" "Package installation requires root or sudo access."
    return 1
  fi

  if ! asroot apt-get update; then
    clprint "error" "APT package list update failed."
    failed=1
  fi

  local policy candidate
  if (( install_required )); then
    if ! asroot apt-get install -y "${required_packages[@]}"; then
      clprint "error" "Required package installation failed."
      failed=1
    fi
    install_versioned_dependencies apt-get || failed=1
  fi

  if (( install_optional )); then
    if (( ${#lazygit[@]} )); then
      if ! policy=$(LC_ALL=C apt-cache policy lazygit); then
        clprint "error" "Failed to query APT for Lazygit."
        failed=1
      elif candidate=$(awk '$1 == "Candidate:" { print $2 }' <<< "$policy") &&
        [[ -n "$candidate" && "$candidate" != "(none)" ]]; then
        optional_packages+=(lazygit)
      else
        clprint "warning" "Lazygit is unavailable in APT. See https://github.com/jesseduffield/lazygit#installation"
      fi
    fi
    if (( ${#optional_packages[@]} )) && ! asroot apt-get install -y "${optional_packages[@]}"; then
      clprint "error" "Optional package installation failed."
      failed=1
    fi
  fi
  return "$failed"
}
# <}}}

# {{{> 在ubuntu上安装vimart
function install_vimart_on_ubuntu() {
  local failed=0
  backup_vim_data
  install_dependency_on_ubuntu || failed=1
  install_fonts Linux || failed=1
  (( failed == 0 )) && print_logo
  return "$failed"
}
# <}}}

