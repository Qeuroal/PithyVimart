#!/usr/bin/env bash

source ${PWD}/scripts/prints.sh

# {{{> 安装fedora必备软件
function install_software_on_fedora() {
  if [[ "$(has_sudo)" == "0" ]]; then
    clprint "error" "Package installation requires root or sudo access."
    return
  fi

  local required_packages=(git gcc glibc-devel make curl jq tar gzip zip unzip fontconfig)
  local optional_packages=(fzf tmux python3)
  printf 'Required packages\n'
  print_package_info "${required_packages[@]}" neovim ripgrep fd-find npm
  printf '\n'
  printf 'Optional packages\n'
  print_package_info fzf lazygit tmux python3
  printf '\n'
  if ask_confirmation "Install the required packages?"; then
    asroot dnf install -y "${required_packages[@]}" || clprint "error" "Required package installation failed."
    install_versioned_dependencies dnf
  fi
  if ask_confirmation "Install the optional packages?"; then
    if ! command -v lazygit >/dev/null 2>&1; then
      if [[ -n "$(dnf -q repoquery --available --queryformat '%{name}' lazygit)" ]]; then
        optional_packages+=(lazygit)
      else
        clprint "warning" \
          "Lazygit is unavailable in the enabled repositories. See https://github.com/jesseduffield/lazygit#installation"
      fi
    fi
    asroot dnf install -y "${optional_packages[@]}" || clprint "error" "Optional package installation failed."
  fi
}
# <}}}

# {{{> 在fedora上安装vimart
function install_vimart_on_fedora() {
  backup_vim_data
  install_software_on_fedora
  copy_files
  install_fonts_on_linux
  print_logo
}
# <}}}

