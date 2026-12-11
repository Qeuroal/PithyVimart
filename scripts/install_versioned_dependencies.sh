#!/usr/bin/env bash

source "${PWD}/scripts/install_tool_archive.sh"

function installed_tool_meets_minimum() {
  local tool=$1 minimum=$2 executable version
  shift 2
  if [[ "$tool" == node ]] && ! command -v npm >/dev/null 2>&1; then
    return 1
  fi
  for executable in "$tool" "$@"; do
    version=$(tool_version "$executable" 2>/dev/null) || continue
    tool_version_at_least "$version" "$minimum" && return 0
  done
  return 1
}

function install_versioned_package() {
  local manager=$1 minimum=$2 candidate
  shift 2
  case "$manager" in
    apt-get)
      candidate=$(LC_ALL=C apt-cache policy "$1" | awk '$1 == "Candidate:" { print $2 }')
      [[ -n "$candidate" && "$candidate" != "(none)" ]] || return 1
      dpkg --compare-versions "$candidate" ge "$minimum" || return 1
      asroot apt-get install -y "$@"
      ;;
    dnf)
      if rpm -q "$@" >/dev/null 2>&1; then
        asroot dnf upgrade -y "$@"
      else
        asroot dnf install -y "$@"
      fi
      ;;
    pacman) asroot pacman -S --needed --noconfirm "$@" ;;
    brew)
      if [[ -n "$(brew list --versions "$1")" ]]; then
        brew upgrade "$1"
      else
        brew install "$1"
      fi
      ;;
  esac
}

function install_versioned_dependencies() {
  local manager=$1 prefix="$HOME/.local" original_path=$PATH
  local tool minimum proxy_mode local_bin_needed=0 failed=0
  local packages=() aliases=()
  export PATH="$prefix/bin:$PATH"
  for tool in nvim rg fd node; do
    aliases=()
    case "$tool" in
      nvim) minimum=0.11.3; packages=(neovim) ;;
      rg) minimum=14; packages=(ripgrep) ;;
      fd)
        minimum=8.4
        packages=(fd)
        if [[ "$manager" == apt-get || "$manager" == dnf ]]; then
          packages=(fd-find)
          aliases=(fdfind)
        fi
        ;;
      node)
        minimum=22
        packages=(nodejs npm)
        [[ "$manager" == brew ]] && packages=(node)
        ;;
    esac

    if ! installed_tool_meets_minimum "$tool" "$minimum" "${aliases[@]}"; then
      install_versioned_package "$manager" "$minimum" "${packages[@]}" ||
        clprint warning "Could not install a compatible $tool through $manager."
      hash -r
      if ! installed_tool_meets_minimum "$tool" "$minimum" "${aliases[@]}"; then
        proxy_mode=--noproxy
        [[ "$tool" == node ]] && proxy_mode=--proxy
        clprint info "API$proxy_mode: Downloading the official $tool archive (requires >= $minimum)."
        if ! install_tool_archive "$tool" "$prefix" "" true "$minimum"; then
          clprint error "Could not download or install $tool (>= $minimum)."
          failed=1
          continue
        fi
      fi
    fi
    if [[ "$(command -v "$tool")" == "$prefix/bin/$tool" ]]; then
      local_bin_needed=1
    fi
  done
  if (( local_bin_needed )) && [[ "$original_path" != "$prefix/bin" && "$original_path" != "$prefix/bin:"* ]]; then
    clprint info "To use the local tools, run this command and add it to your shell configuration."
    printf '  export PATH=%q:"$PATH"\n' "$prefix/bin"
  fi
  return "$failed"
}
