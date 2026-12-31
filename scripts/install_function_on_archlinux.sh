#!/usr/bin/env bash

function install_software_on_archlinux() {
  local install_required=0 install_optional=0 failed=0
  local required_packages=(git gcc make curl tar gzip zip unzip fontconfig)
  local optional_packages=(python)
  local_tool_installed tmux || optional_packages+=(tmux)
  local_tool_installed jq || required_packages+=(jq)
  local_tool_installed fzf || optional_packages+=(fzf)
  local_tool_installed lazygit || optional_packages+=(lazygit)
  printf 'Required packages\n'
  print_package_info "${required_packages[@]}" neovim ripgrep fd npm
  printf '\n'
  printf 'Optional packages\n'
  print_package_info "${optional_packages[@]}"
  printf '\n'
  ask_confirmation "Install the required packages?" && install_required=1
  ask_confirmation "Install the optional packages?" && install_optional=1
  (( install_required || install_optional )) || return 0
  if [[ "$(has_sudo)" == "0" ]]; then
    clprint "error" "Package installation requires root or sudo access."
    return 1
  fi

  if (( install_required )); then
    if ! asroot pacman -S --needed --noconfirm "${required_packages[@]}"; then
      clprint "error" "Required package installation failed."
      failed=1
    fi
    install_versioned_dependencies pacman || failed=1
  fi
  if (( install_optional )); then
    if ! asroot pacman -S --needed --noconfirm "${optional_packages[@]}"; then
      clprint "error" "Optional package installation failed."
      failed=1
    fi
  fi
  return "$failed"
}

# {{{> 在archlinux安装vimart
function install_vimart_on_archlinux() {
  local failed=0
  backup_vim_data
  install_software_on_archlinux || failed=1
  install_fonts Linux || failed=1
  (( failed == 0 )) && print_logo
  return "$failed"
}
# <}}}
