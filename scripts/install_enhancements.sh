#!/usr/bin/env bash

source "${PWD}/scripts/prints.sh"
source "${PWD}/scripts/shared_function.sh"

function package_available() {
  local manager=$1 package=$2 policy

  case "$manager" in
    brew) return 0 ;;
    pacman) pacman -Si "$package" >/dev/null 2>&1 ;;
    dnf) [[ -n "$(dnf -q repoquery --available --queryformat '%{name}' "$package")" ]] ;;
    apt-get)
      policy=$(LC_ALL=C apt-cache policy "$package") || return 1
      awk '$1 == "Candidate:" && $2 != "(none)" { found = 1 } END { exit !found }' <<< "$policy"
      ;;
  esac
}

function install_enhancements() {
  local platform manager tool package
  local tools=(yazi dust lazygit eza bat zoxide starship delta uv)
  local requested_packages=() available_packages=()

  platform=$(uname -s)
  if [[ "$platform" == Linux ]]; then
    platform=$(get_linux_distro)
  fi
  case "$platform" in
    Darwin) manager=brew ;;
    ArchLinux|ManjaroLinux) manager=pacman ;;
    fedora) manager=dnf ;;
    Ubuntu) manager=apt-get ;;
    *)
      clprint "error" "Enhancement package installation is not supported on $platform."
      return
      ;;
  esac

  if ! command -v "$manager" >/dev/null 2>&1; then
    clprint "error" "Package manager '$manager' was not found."
    return
  fi

  for tool in "${tools[@]}"; do
    if command -v "$tool" >/dev/null 2>&1 || { [[ "$tool" == bat ]] && command -v batcat >/dev/null 2>&1; }; then
      continue
    fi
    package=$tool
    case "$tool:$manager" in
      dust:apt-get|dust:dnf) package=du-dust ;;
      delta:*) package=git-delta ;;
    esac
    requested_packages+=("$package")
  done

  if (( ${#requested_packages[@]} == 0 )); then
    clprint "info" "All enhancement tools are already installed."
    return
  fi

  printf 'Enhancement packages\n'
  print_package_info "${requested_packages[@]}"
  printf '\n'
  ask_confirmation "Install the available enhancement packages?" || return 0

  if [[ "$manager" != brew && "$(has_sudo)" == 0 ]]; then
    clprint "error" "Package installation requires root or sudo access."
    return
  fi
  if [[ "$manager" == apt-get ]]; then
    asroot apt-get update || clprint "warning" "APT package list update failed. Using cached package information."
  fi

  for package in "${requested_packages[@]}"; do
    if package_available "$manager" "$package"; then
      available_packages+=("$package")
    else
      clprint "warning" "'$package' is unavailable in the enabled repositories. Skipping."
    fi
  done

  (( ${#available_packages[@]} > 0 )) || return 0
  case "$manager" in
    brew) brew install "${available_packages[@]}" ;;
    pacman) asroot pacman -S --needed --noconfirm "${available_packages[@]}" ;;
    dnf) asroot dnf install -y "${available_packages[@]}" ;;
    apt-get) asroot apt-get install -y "${available_packages[@]}" ;;
  esac || clprint "error" "Enhancement package installation failed."
}

install_enhancements

bash "${PWD}/scripts/install_plugins.sh"
