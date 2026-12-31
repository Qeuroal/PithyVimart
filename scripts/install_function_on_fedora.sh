#!/usr/bin/env bash

source "$PWD/scripts/prints.sh" || return 1

# {{{> 安装fedora必备软件
function install_software_on_fedora() {
  local install_required=0 install_optional=0 failed=0 candidate
  local tool required_packages=(glibc-devel fontconfig) optional_packages=() lazygit=()
  for tool in git gcc make curl tar gzip zip unzip jq; do
    tool_installed "$tool" || required_packages+=("$tool")
  done
  tool_installed python3 || optional_packages+=(python3)
  tool_installed tmux || optional_packages+=(tmux)
  tool_installed fzf || optional_packages+=(fzf)
  tool_installed lazygit || lazygit=(lazygit)
  printf 'Required packages\n'
  print_package_info "${required_packages[@]}" neovim ripgrep fd-find npm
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
    if (( ${#optional_packages[@]} )) && ! asroot dnf install -y "${optional_packages[@]}"; then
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

