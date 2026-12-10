#!/usr/bin/env bash

source ${PWD}/scripts/prints.sh

# {{{> 安装ubuntu必备软件
function install_dependency_on_ubuntu() {
  if [[ "$(has_sudo)" == "0" ]]; then
    clprint "error" "Package installation requires root or sudo access."
    return
  fi

  local required_packages=(git gcc make curl jq tar gzip zip unzip fontconfig neovim ripgrep fd-find npm)
  local packages=() optional_packages=(fzf tmux python3)
  local install_required=0 install_optional=0
  printf 'Required packages\n'
  print_package_info "${required_packages[@]}"
  printf '%s\n' 'Compatible installed versions of neovim, ripgrep, fd-find, and Node.js/npm are reused.'
  printf '\n'
  printf 'Optional packages\n'
  print_package_info fzf lazygit tmux python3
  printf '\n'
  if ask_confirmation "Install the required packages?"; then
    install_required=1
  fi
  if ask_confirmation "Install the optional packages?"; then
    install_optional=1
  fi
  (( install_required || install_optional )) || return 0

  asroot apt-get update || clprint "error" "APT package list update failed."

  local package candidate_package policy candidate installed_version apt_installed_version minimum
  if (( install_required )); then
    for package in "${required_packages[@]}"; do
      candidate_package=$package
      case "$package" in
        neovim)
          minimum=0.11.3
          installed_version=$(nvim --version 2>/dev/null | awk 'NR == 1 { sub(/^v/, "", $2); print $2 }')
          ;;
        ripgrep)
          minimum=14
          installed_version=$(rg --version 2>/dev/null | awk 'NR == 1 { print $2 }')
          ;;
        fd-find)
          minimum=8.4
          installed_version=$({ fd --version 2>/dev/null || fdfind --version 2>/dev/null; } |
            awk 'NR == 1 { print $2 }')
          ;;
        npm)
          candidate_package=nodejs
          minimum=22
          installed_version=$(node --version 2>/dev/null | awk 'NR == 1 { sub(/^v/, ""); print }')
          command -v npm >/dev/null 2>&1 || installed_version=
          ;;
        *)
          packages+=("$package")
          continue
          ;;
      esac
      if [[ -n "$installed_version" ]] && dpkg --compare-versions "$installed_version" ge "$minimum"; then
        continue
      fi

      policy=$(LC_ALL=C apt-cache policy "$candidate_package")
      candidate=$(awk '$1 == "Candidate:" { print $2 }' <<< "$policy")
      if [[ -n "$candidate" && "$candidate" != "(none)" ]] && dpkg --compare-versions "$candidate" ge "$minimum"; then
        if [[ "$package" == npm ]]; then
          apt_installed_version=$(awk '$1 == "Installed:" && $2 != "(none)" { print $2 }' <<< "$policy")
          # npm can reuse an older nodejs that still satisfies its own package dependency.
          if [[ -n "$apt_installed_version" ]] && dpkg --compare-versions "$apt_installed_version" lt "$minimum"; then
            packages+=(nodejs)
            command -v npm >/dev/null 2>&1 || packages+=(npm)
          else
            packages+=(npm)
          fi
        else
          packages+=("$package")
        fi
      else
        clprint "warning" "No compatible ${candidate_package} (>= ${minimum}) in APT. Install a compatible version separately."
      fi
    done
    asroot apt-get install -y "${packages[@]}" || clprint "error" "Required package installation failed."
  fi

  if (( install_optional )); then
    if ! command -v lazygit >/dev/null 2>&1; then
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
  install_fonts_on_linux
  print_logo
}
# <}}}

