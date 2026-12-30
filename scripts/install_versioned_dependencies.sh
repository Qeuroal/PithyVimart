#!/usr/bin/env bash

source "${PWD}/scripts/install_tool_archive.sh"

function local_tool_installed() {
  local path="$HOME/.local/bin/$1"
  [[ -f "$path" && -x "$path" ]]
}

# GitHub release selection needs jq, so fetch its standalone binary directly.
function install_local_jq() (
  local bin="$HOME/.local/bin" system arch stage
  case "$(uname -s)" in
    Linux) system=linux ;;
    Darwin) system=macos ;;
    *) return 1 ;;
  esac
  case "$(uname -m)" in
    x86_64|amd64) arch=amd64 ;;
    aarch64|arm64) arch=arm64 ;;
    *) return 1 ;;
  esac
  mkdir -p "$bin" || return 1
  stage=$(mktemp -d "$bin/.jq.XXXXXX") || return 1
  trap 'rm -rf -- "$stage"' EXIT
  curl -fL --progress-bar -o "$stage/jq" "https://github.com/jqlang/jq/releases/latest/download/jq-$system-$arch" &&
    chmod +x "$stage/jq" && "$stage/jq" --version &&
    [[ ! -e "$bin/jq" && ! -L "$bin/jq" ]] && ln "$stage/jq" "$bin/jq"
)

function install_local_dependencies() {
  local required=0 optional=0 failed=0 tool
  local prefix="$HOME/.local"
  ask_confirmation "Install missing local tools (jq, Neovim, ripgrep, fd, Node.js/npm)?" && required=1
  ask_confirmation "Install fzf and lazygit locally (including jq if needed)?" && optional=1
  (( required || optional )) || return 0

  if [[ "$PATH" != "$prefix/bin" && "$PATH" != "$prefix/bin:"* ]]; then
    printf 'To use local tools, add to your shell configuration: export PATH=%q:"$PATH"\n' "$prefix/bin"
    export PATH="$prefix/bin:$PATH"
  fi
  if (( required )) || ! command -v fzf >/dev/null || ! command -v lazygit >/dev/null; then
    if ! command -v jq >/dev/null && ! install_local_jq; then
      clprint error "Could not install jq in $prefix/bin. GitHub downloads require jq."
      failed=1
    fi
  fi
  if (( required )); then
    install_versioned_dependencies local || failed=1
  fi
  if (( optional )); then
    for tool in fzf lazygit; do
      command -v "$tool" >/dev/null && continue
      if ! install_tool_archive "$tool" "$prefix" "" true "" 1; then
        clprint error "Could not install $tool in $prefix."
        failed=1
      fi
    done
  fi
  return "$failed"
}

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
  [[ "$manager" == local ]] || export PATH="$prefix/bin:$PATH"
  for tool in nvim rg fd node; do
    aliases=()
    case "$tool" in
      nvim) minimum=0.11.3; packages=(neovim) ;;
      rg) minimum=14; packages=(ripgrep) ;;
      fd)
        minimum=8.4
        packages=(fd)
        local_tool_installed fd || aliases=(fdfind)
        if [[ "$manager" == apt-get || "$manager" == dnf ]]; then
          packages=(fd-find)
        fi
        ;;
      node)
        minimum=22
        packages=(nodejs npm)
        [[ "$manager" == brew ]] && packages=(node)
        ;;
    esac

    if ! installed_tool_meets_minimum "$tool" "$minimum" "${aliases[@]}"; then
      if local_tool_installed "$tool"; then
        clprint error "Existing $prefix/bin/$tool does not meet the requirements. Skipping reinstallation."
        failed=1
        continue
      fi
      if [[ "$manager" != local ]]; then
        install_versioned_package "$manager" "$minimum" "${packages[@]}" ||
          clprint warning "Could not install a compatible $tool through $manager."
        hash -r
      fi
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
