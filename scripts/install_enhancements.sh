#!/usr/bin/env bash

source "${PWD}/scripts/shared_function.sh" || exit 1
source "${PWD}/scripts/install_tool_archive.sh"

TMUX_MINIMUM=3.8

function tmux_is_compatible() {
  local version
  version=$(tool_version "$1" 2>/dev/null) && tool_version_at_least "$version" "$TMUX_MINIMUM"
}

function package_available() {
  local manager=$1 package=$2 policy candidate

  case "$manager" in
    brew) return 0 ;;
    pacman) pacman -Si "$package" >/dev/null 2>&1 ;;
    dnf) [[ -n "$(dnf -q repoquery --available --queryformat '%{name}' "$package")" ]] ;;
    apt-get)
      policy=$(LC_ALL=C apt-cache policy "$package") || return 1
      candidate=$(awk '$1 == "Candidate:" { print $2; exit }' <<< "$policy")
      [[ -n "$candidate" && "$candidate" != "(none)" ]] || return 1
      [[ "$package" != tmux ]] || dpkg --compare-versions "${candidate#*:}" ge "$TMUX_MINIMUM"
      ;;
  esac
}

function enhancement_installed() {
  local tool=$1
  if [[ "$tool" == tmux ]]; then
    tmux_is_compatible tmux && return 0
    tmux_is_compatible "$HOME/.local/bin/tmux" || return 1
    clprint info 'Use the local tmux with: export PATH="$HOME/.local/bin:$PATH"'
    return 0
  fi
  command -v "$tool" >/dev/null 2>&1 || local_tool_installed "$tool" ||
    { [[ "$tool" == bat ]] && command -v batcat >/dev/null 2>&1; }
}

function pdf_viewer_installed() {
  local viewer=$1 executable version
  if [[ "$viewer" == zathura ]]; then
    executable=$(command -v zathura) || executable="$HOME/.local/bin/zathura"
    version=$("$executable" --version 2>/dev/null) || return 1
    [[ "$version" =~ (^|[[:space:]])pdf-(poppler|mupdf)([[:space:]]|$) ]]
  else
    [[ -d /Applications/Skim.app || -d "$HOME/Applications/Skim.app" ]] || brew list --cask skim >/dev/null 2>&1
  fi
}

function install_enhancement_packages() {
  local manager=$1
  shift
  case "$manager" in
    brew) brew install "$@" ;;
    pacman) asroot pacman -S --needed --noconfirm "$@" ;;
    dnf) asroot dnf install -y "$@" ;;
    apt-get) asroot apt-get install -y "$@" ;;
  esac
}

function install_pdf_viewer() {
  local manager=$1
  shift
  if [[ "$manager" == brew ]]; then
    brew install --cask "$@"
  else
    install_enhancement_packages "$manager" "$@"
  fi
}

function install_enhancements() {
  local platform tool package prefix archive_status index archive candidate
  local manager="" pdf_viewer="" local_only=${LOCAL:-0}
  local installed_manually=false cancelled=false redownload=false
  local tools=(yazi dust lazygit eza bat zoxide starship delta uv tmux)
  local requested_tools=() requested_packages=() available_packages=()
  local pdf_packages=() direct_downloads=()
  local installed_tools=() failed_tools=()
  local pending_tools=() local_archives=() archived_tools=() download_archives=()

  if [[ "$local_only" == 1 ]]; then
    clprint info "Local mode skips Go and PDF viewers (Zathura and Skim)."
  else
    tools+=(go)
    platform=$(uname -s)
    if [[ "$platform" == Linux ]]; then
      pdf_viewer=zathura
      platform=$(get_linux_distro)
    elif [[ "$platform" == Darwin ]]; then
      pdf_viewer=skim
    fi
    case "$platform" in
      Darwin) manager=brew ;;
      ArchLinux|ManjaroLinux) manager=pacman ;;
      fedora) manager=dnf ;;
      Ubuntu) manager=apt-get ;;
    esac
    if [[ -n "$pdf_viewer" ]] && pdf_viewer_installed "$pdf_viewer"; then
      pdf_viewer=
    fi
    case "$pdf_viewer" in
      zathura) pdf_packages=(zathura zathura-pdf-poppler) ;;
      skim) pdf_packages=(skim) ;;
    esac
  fi

  for tool in "${tools[@]}"; do
    if enhancement_installed "$tool"; then
      continue
    fi
    requested_tools+=("$tool")
    if [[ "$tool" == tmux ]] && { command -v tmux >/dev/null || local_tool_installed tmux; }; then
      direct_downloads+=(tmux)
      continue
    fi
    package=$tool
    case "$tool:$manager" in
      dust:apt-get|dust:dnf) package=du-dust ;;
      delta:*) package=git-delta ;;
      go:apt-get) package=golang-go ;;
      go:dnf) package=golang ;;
    esac
    requested_packages+=("$package")
  done

  if (( ${#requested_tools[@]} == 0 && ${#pdf_packages[@]} == 0 )); then
    clprint info "All requested enhancement tools are already installed."
    return
  fi

  printf 'Enhancement packages\n'
  print_package_info "${requested_packages[@]}" "${direct_downloads[@]}" "${pdf_packages[@]}"
  printf '\n'
  ask_confirmation "Install missing or outdated enhancement tools?" || return 0

  if [[ "$local_only" == 1 ]] || (( ${#requested_packages[@]} == 0 && ${#pdf_packages[@]} == 0 )); then
    clprint info "Using archives from $HOME/Downloads or GitHub releases."
  elif [[ -z "$manager" ]] || ! command -v "$manager" >/dev/null 2>&1; then
    clprint warning "No supported package manager is available on $platform."
  elif [[ "$manager" != brew && "$(has_sudo)" == 0 ]]; then
    clprint warning "Automatic package installation requires root or sudo access."
  else
    if [[ "$manager" == apt-get ]]; then
      asroot apt-get update || clprint warning "APT package list update failed. Using cached package information."
    fi

    for package in "${requested_packages[@]}"; do
      if package_available "$manager" "$package"; then
        available_packages+=("$package")
      elif [[ "$package" == tmux ]]; then
        clprint info "No compatible tmux (>= $TMUX_MINIMUM) in $manager. Using tmux/tmux-builds."
      else
        clprint warning "'$package' is unavailable in the enabled repositories."
      fi
    done

    if (( ${#available_packages[@]} > 0 )); then
      install_enhancement_packages "$manager" "${available_packages[@]}" ||
        clprint warning "Automatic enhancement package installation failed."
    fi
    if [[ -n "$pdf_viewer" ]]; then
      install_pdf_viewer "$manager" "${pdf_packages[@]}" || clprint warning "Installation of $pdf_viewer failed."
    fi
  fi

  if [[ -n "$pdf_viewer" ]]; then
    if pdf_viewer_installed "$pdf_viewer"; then
      installed_tools+=("$pdf_viewer")
    else
      failed_tools+=("$pdf_viewer")
    fi
  fi
  for tool in "${requested_tools[@]}"; do
    if enhancement_installed "$tool"; then
      installed_tools+=("$tool")
    elif [[ "$tool" == go ]]; then
      failed_tools+=("$tool")
      clprint warning "Install the full Go toolchain manually: https://go.dev/doc/install" >&2
    else
      pending_tools+=("$tool")
    fi
  done

  shopt -s nullglob
  download_archives=("$HOME/Downloads/"*.{tar.gz,zip})
  for tool in "${pending_tools[@]}"; do
    if [[ "$tool" == tmux ]]; then
      local_archives+=("")
      continue
    fi
    archive=
    for candidate in "${download_archives[@]}"; do
      if [[ "${candidate##*/}" == "$tool"* && -f "$candidate" && -r "$candidate" && "$candidate" -nt "$archive" ]]; then
        archive="$candidate"
      fi
    done
    local_archives+=("$archive")
    [[ -n "$archive" ]] && archived_tools+=("$tool: $archive")
  done
  if (( ${#archived_tools[@]} > 0 )); then
    printf 'Local archives (version not verified)\n' >&2
    printf '  %s\n' "${archived_tools[@]}" >&2
    if ask_confirmation "Download fresh copies and replace these archives?"; then
      redownload=true
    fi
  fi

  for index in "${!pending_tools[@]}"; do
    tool="${pending_tools[index]}"
    enhancement_installed "$tool" && continue
    if [[ -z "$prefix" ]]; then
      IFS= read_prompt "Manual installation prefix [$HOME/.local]: " prefix || return 0
      case "$prefix" in
        '') prefix="$HOME/.local" ;;
        '~') prefix="$HOME" ;;
        '~/'*) prefix="$HOME/${prefix:2}" ;;
        /*) ;;
        *) prefix="$PWD/$prefix" ;;
      esac
    fi
    archive_status=0
    if [[ "$tool" == tmux ]]; then
      tmux_is_compatible "$prefix/bin/tmux" && continue
      install_tool_archive tmux "$prefix" "" true "$TMUX_MINIMUM" || archive_status=$?
    else
      local_tool_installed "$tool" "$prefix" && continue
      install_tool_archive "$tool" "$prefix" "${local_archives[index]}" "$redownload" || archive_status=$?
    fi
    if (( archive_status == 0 )); then
      if local_tool_installed "$tool" "$prefix"; then
        installed_tools+=("$tool")
        installed_manually=true
      fi
    else
      if (( archive_status == 2 )); then
        cancelled=true
        break
      fi
      failed_tools+=("$tool")
      clprint error "Manual installation of $tool failed." >&2
    fi
  done

  if [[ "$installed_manually" == true && "$PATH" != "$prefix/bin" && "$PATH" != "$prefix/bin:"* ]]; then
    clprint info "To use the installed tools, run the following command. Add it to ~/.bashrc or ~/.zshrc to keep it."
    printf '  export PATH=%q:"$PATH"\n' "$prefix/bin"
  fi

  if (( ${#failed_tools[@]} > 0 )); then
    clprint error "Enhancement tools that failed to install: ${failed_tools[*]}" >&2
  fi
  if [[ "$cancelled" == true ]]; then
    clprint warning "Installation cancelled. Installed this run: ${installed_tools[*]:-none}." >&2
    return 2
  fi
  (( ${#failed_tools[@]} == 0 ))
}

result=0
install_enhancements || result=$?
(( result != 2 )) || exit "$result"
bash "${PWD}/scripts/install_plugins.sh" || result=$?
exit "$result"
