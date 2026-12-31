#!/usr/bin/env bash

source "$PWD/scripts/prints.sh" || return 1

# {{{> 安装fedora必备软件
function install_software_on_fedora() {
  local install_required=0 install_optional=0 failed=0 candidate
  local required_packages=(git gcc glibc-devel make curl tar gzip zip unzip fontconfig)
  local optional_packages=(python3) lazygit=()
  local_tool_installed tmux || optional_packages+=(tmux)
  local_tool_installed jq || required_packages+=(jq)
  local_tool_installed fzf || optional_packages+=(fzf)
  if ! local_tool_installed lazygit && ! command -v lazygit >/dev/null 2>&1; then
    lazygit=(lazygit)
  fi
  printf 'Required packages\n'
  print_package_info "${required_packages[@]}" neovim ripgrep fd-find npm
  printf '\n'
  printf 'Optional packages\n'
  print_package_info "${optional_packages[@]}" "${lazygit[@]}"
  printf '\n'
  ask_confirmation "Install the required packages?" && install_required=1
  ask_confirmation "Install the optional packages?" && install_optional=1
  (( install_required || install_optional )) || return 0
  if [[ "$(has_sudo)" == "0" ]]; then
    clprint "error" "Package installation requires root or sudo access."
    return 1
  fi

  if (( install_required )); then
    if ! asroot dnf install -y "${required_packages[@]}"; then
      clprint "error" "Required package installation failed."
      failed=1
    fi
    install_versioned_dependencies dnf || failed=1
  fi
  if (( install_optional )); then
    if (( ${#lazygit[@]} )); then
      if ! candidate=$(dnf -q repoquery --available --queryformat '%{name}' lazygit); then
        clprint "error" "Failed to query DNF for Lazygit."
        failed=1
      elif [[ -n "$candidate" ]]; then
        optional_packages+=(lazygit)
      else
        clprint "warning" \
          "Lazygit is unavailable in the enabled repositories. See https://github.com/jesseduffield/lazygit#installation"
      fi
    fi
    if ! asroot dnf install -y "${optional_packages[@]}"; then
      clprint "error" "Optional package installation failed."
      failed=1
    fi
  fi
  return "$failed"
}
# <}}}

# {{{> 在fedora上安装vimart
function install_vimart_on_fedora() {
  local failed=0
  backup_vim_data
  install_software_on_fedora || failed=1
  copy_files || failed=1
  install_fonts Linux || failed=1
  (( failed == 0 )) && print_logo
  return "$failed"
}
# <}}}

