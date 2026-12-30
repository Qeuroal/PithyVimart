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

# {{{> install fonts
function install_fonts_on_mac() {
  if [[ ! -r "./assets/remote/font/fonts.tar.gz" ]]; then
    clprint "warning" "fonts.tar.gz is missing or unreadable. Skipping font installation."
    return
  fi
  clprint "info" "Installing fonts..."

  # 解压fonts
  if ! tar -zxvf ./assets/remote/font/fonts.tar.gz -C ./; then
    clprint "error" "Font archive extraction failed."
    return
  fi

  # instal Droid Sans
  rm -rf ~/Library/Fonts/droid_sans_mono
  cp -rf ./fonts/droid_sans_mono ~/Library/Fonts
  # install JetBrainsMono
  rm -rf ~/Library/Fonts/jetbrainsmono
  cp -rf ./fonts/jetbrainsmono ~/Library/Fonts
  # install MesloLGS
  rm -rf ~/Library/Fonts/meslolgs
  cp -rf ./fonts/meslolgs ~/Library/Fonts

  # 删除fonts
  rm -rf ./fonts
}
# <}}}

# {{{> install vimart
function install_vimart_on_mac() {
  backup_vim_data
  install_dependency_on_mac
  install_fonts_on_mac
  print_logo
}
# <}}}




