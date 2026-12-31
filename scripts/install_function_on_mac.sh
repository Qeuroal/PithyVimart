#!/usr/bin/env bash

source "$PWD/scripts/prints.sh" || return 1

# {{{> install softwares
function install_dependency_on_mac() {
  local failed=0
  local tool required_packages=() optional_packages=()
  for tool in git zip jq; do
    tool_installed "$tool" || required_packages+=("$tool")
  done
  tool_installed gsed || required_packages+=(gnu-sed)
  tool_installed gtar || required_packages+=(gnu-tar)
  tool_installed python3 || optional_packages+=(python)
  tool_installed tmux || optional_packages+=(tmux)
  tool_installed fzf || optional_packages+=(fzf)
  tool_installed lazygit || optional_packages+=(lazygit)
  printf 'Required packages\n'
  print_package_info "${required_packages[@]}" neovim ripgrep fd node
  printf '\n'
  if (( ${#optional_packages[@]} )); then
    printf 'Optional packages\n'
    print_package_info "${optional_packages[@]}"
    printf '\n'
  fi
  if ask_confirmation "Install the required packages?"; then
    if xcode-select -p >/dev/null 2>&1; then
      if (( ${#required_packages[@]} )) && ! brew install "${required_packages[@]}"; then
        clprint "error" "Required package installation failed."
        failed=1
      fi
      install_versioned_dependencies brew || failed=1
    else
      failed=1
      clprint "error" "Required packages need the Xcode Command Line Tools. Run xcode-select --install."
    fi
  fi
  if (( ${#optional_packages[@]} )) && ask_confirmation "Install the optional packages?"; then
    if ! brew install "${optional_packages[@]}"; then
      clprint "error" "Optional package installation failed."
      failed=1
    fi
  fi
  return "$failed"
}
# <}}}

# {{{> install vimart
function install_vimart_on_mac() {
  local failed=0
  backup_vim_data
  install_dependency_on_mac || failed=1
  install_fonts Darwin || failed=1
  (( failed == 0 )) && print_logo
  return "$failed"
}
# <}}}




