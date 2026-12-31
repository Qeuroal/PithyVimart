#!/usr/bin/env bash

source ${PWD}/scripts/prints.sh

# {{{> install softwares
function install_dependency_on_mac() {
  local required_packages=(git gnu-sed gnu-tar zip)
  local optional_packages=(python)
  local_tool_installed tmux || optional_packages+=(tmux)
  local_tool_installed jq || required_packages+=(jq)
  local_tool_installed fzf || optional_packages+=(fzf)
  local_tool_installed lazygit || optional_packages+=(lazygit)
  printf 'Required packages\n'
  print_package_info "${required_packages[@]}" neovim ripgrep fd node
  printf '\n'
  printf 'Optional packages\n'
  print_package_info "${optional_packages[@]}"
  printf '\n'
  if ask_confirmation "Install the required packages?"; then
    if xcode-select -p >/dev/null 2>&1; then
      brew install "${required_packages[@]}" || clprint "error" "Required package installation failed."
      install_versioned_dependencies brew
    else
      clprint "error" "Required packages need the Xcode Command Line Tools. Run xcode-select --install."
    fi
  fi
  if ask_confirmation "Install the optional packages?"; then
    brew install "${optional_packages[@]}" || clprint "error" "Optional package installation failed."
  fi
}
# <}}}

# {{{> install vimart
function install_vimart_on_mac() {
  backup_vim_data
  install_dependency_on_mac
  install_fonts Darwin || return 1
  print_logo
}
# <}}}




