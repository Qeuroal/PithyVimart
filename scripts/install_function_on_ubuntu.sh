#!/usr/bin/env bash

source ${PWD}/scripts/prints.sh

# {{{> 安装ubuntu必备软件
function install_dependency_on_ubuntu() {
  if [[ "$(has_sudo)" == "0" ]]; then
    clprint "error" "Package installation requires root or sudo access."
    return
  fi

  local required_packages=(git gcc make curl tar gzip zip unzip fontconfig)
  local optional_packages=(python3) lazygit=()
  local_tool_installed tmux || optional_packages+=(tmux)
  local_tool_installed jq || required_packages+=(jq)
  local_tool_installed fzf || optional_packages+=(fzf)
  if ! local_tool_installed lazygit && ! command -v lazygit >/dev/null 2>&1; then
    lazygit=(lazygit)
  fi
  local install_required=0 install_optional=0
  printf 'Required packages\n'
  print_package_info "${required_packages[@]}" neovim ripgrep fd-find npm
  printf '%s\n' 'Compatible installed versions of neovim, ripgrep, fd-find, and Node.js/npm are reused.'
  printf '\n'
  printf 'Optional packages\n'
  print_package_info "${optional_packages[@]}" "${lazygit[@]}"
  printf '\n'
  if ask_confirmation "Install the required packages?"; then
    install_required=1
  fi
  if ask_confirmation "Install the optional packages?"; then
    install_optional=1
  fi
  (( install_required || install_optional )) || return 0

  asroot apt-get update || clprint "error" "APT package list update failed."

  local candidate
  if (( install_required )); then
    asroot apt-get install -y "${required_packages[@]}" || clprint "error" "Required package installation failed."
    install_versioned_dependencies apt-get
  fi

  if (( install_optional )); then
    if (( ${#lazygit[@]} )); then
      candidate=$(LC_ALL=C apt-cache policy lazygit | awk '$1 == "Candidate:" { print $2 }')
      if [[ -n "$candidate" && "$candidate" != "(none)" ]]; then
        optional_packages+=(lazygit)
      else
        clprint "warning" "Lazygit is unavailable in APT. See https://github.com/jesseduffield/lazygit#installation"
      fi
    fi
    asroot apt-get install -y "${optional_packages[@]}" || clprint "error" "Optional package installation failed."
  fi
}
# <}}}

# {{{> 在ubuntu上安装vimart
function install_vimart_on_ubuntu() {
  backup_vim_data
  install_dependency_on_ubuntu
  install_fonts Linux || return 1
  print_logo
}
# <}}}

