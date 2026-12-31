#!/usr/bin/env bash

function install_software_on_archlinux() {
  if [[ "$(has_sudo)" == "0" ]]; then
    clprint "error" "Package installation requires root or sudo access."
    return
  fi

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
  if ask_confirmation "Install the required packages?"; then
    asroot pacman -S --needed --noconfirm "${required_packages[@]}" ||
      clprint "error" "Required package installation failed."
    install_versioned_dependencies pacman
  fi
  if ask_confirmation "Install the optional packages?"; then
    asroot pacman -S --needed --noconfirm "${optional_packages[@]}" ||
      clprint "error" "Optional package installation failed."
  fi
}

# {{{> 在archlinux安装vimart
function install_vimart_on_archlinux() {
  backup_vim_data
  install_software_on_archlinux
  install_fonts Linux || return 1
  print_logo
}
# <}}}
