#!/usr/bin/env bash

source "${PWD}/scripts/prints.sh"
source "${PWD}/scripts/shared_function.sh"
source "${PWD}/assets/dotfiles/utils/gits"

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

function enhancement_installed() {
  local tool=$1
  command -v "$tool" >/dev/null 2>&1 || [[ -x "$HOME/.local/bin/$tool" ]] ||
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

function download_enhancement_archive() (
  local tool=$1 downloads=$2 extension=$3 replace_archive=$4 repo stage download_status
  local output="$downloads/$tool.$extension"
  case "$tool" in
    yazi) repo=sxyazi/yazi ;;
    dust) repo=bootandy/dust ;;
    lazygit) repo=jesseduffield/lazygit ;;
    eza) repo=eza-community/eza ;;
    bat) repo=sharkdp/bat ;;
    zoxide) repo=ajeetdsouza/zoxide ;;
    starship) repo=starship/starship ;;
    delta) repo=dandavison/delta ;;
    uv) repo=astral-sh/uv ;;
    *) return 1 ;;
  esac
  mkdir -p "$downloads" || return 1
  stage=$(mktemp -d "$downloads/.$tool.XXXXXX") || return 1
  trap 'rm -rf -- "$stage"' EXIT
  GHDL_NATIVE_ONLY=1 gdl "$repo" "[.]${extension//./[.]}$" "$stage/$tool.$extension" >&2 || {
    download_status=$?
    if (( download_status == 75 )); then
      clprint info "Latest release: https://github.com/$repo/releases/latest" >&2
    fi
    return "$download_status"
  }
  if [[ "$replace_archive" == *."$extension" && -f "$replace_archive" && ! -L "$replace_archive" ]]; then
    output="$replace_archive"
    mv -f -- "$stage/$tool.$extension" "$output" || return 1
  else
    if [[ -e "$output" || -L "$output" ]]; then
      output="$downloads/$tool-${stage##*.}.$extension"
    fi
    ln "$stage/$tool.$extension" "$output" || return 1
  fi
  clprint info "Downloaded '$output'." >&2
  printf '%s\n' "$output"
)

function install_enhancement_archive() (
  local tool=$1 prefix=$2 local_archive=$3 redownload=$4
  local destination="$prefix/$tool"
  local link="$prefix/bin/$tool"
  local downloads="$HOME/Downloads"
  local archive stage payload executable answer candidate
  local download_status=0 extension=tar.gz
  local -a entries

  shopt -s nullglob
  [[ "$tool" == yazi || "$local_archive" == *.zip ]] && extension=zip
  if [[ "$redownload" == false && -n "$local_archive" && -f "$local_archive" && -r "$local_archive" ]]; then
    archive="$local_archive"
    clprint info "Using local archive '$archive'." >&2
  else
    archive=$(download_enhancement_archive "$tool" "$downloads" "$extension" "$local_archive") || download_status=$?
  fi
  if (( download_status == 75 )); then
    local download_hint="Download the latest $tool .$extension to '$downloads' manually."
    stage=$(mktemp -d "$downloads/.$tool.wait.XXXXXX") || return 1
    trap 'rm -rf -- "$stage"' EXIT
    if [[ "$(uname -s)" == Linux ]]; then
      download_hint+=" Prefer a musl archive for your architecture if available."
    fi
    clprint warning "$download_hint" >&2
    while :; do
      IFS= read_prompt "Install $tool from the downloaded archive? [y]es/[n]o/[c]ancel: " answer || return 2
      case "$answer" in
        c|C) return 2 ;;
        n|N|no|No|NO) return 0 ;;
        y|Y|yes|Yes|YES)
          for candidate in "$downloads/$tool"*.{tar.gz,zip}; do
            if [[ -f "$candidate" && -r "$candidate" &&
              "$candidate" -nt "$stage" && "$candidate" -nt "$archive" ]]; then
              archive="$candidate"
            fi
          done
          [[ -n "$archive" ]] && break
          clprint warning "No new $tool archive found in '$downloads' yet." >&2
          ;;
      esac
    done
    rmdir "$stage" || return 1
  fi
  if [[ -z "$archive" ]]; then
    IFS= read_prompt "Enter the $tool archive filename in $downloads or its full path (Enter to skip): " \
      archive || return 0
  fi
  case "$archive" in
    ''|-) return 0 ;;
    '~/'*) archive="$HOME/${archive:2}" ;;
    /*) ;;
    *) archive="$downloads/$archive" ;;
  esac
  if [[ ! -f "$archive" || ! -r "$archive" || ( "$archive" != *.tar.gz && "$archive" != *.zip ) ]]; then
    clprint error "Cannot read a .tar.gz or .zip archive at '$archive'." >&2
    return 1
  fi
  if [[ -e "$destination" || -L "$destination" || -e "$link" || -L "$link" ]]; then
    clprint error "Cannot install $tool because '$destination' or '$link' already exists." >&2
    return 1
  fi

  mkdir -p "$prefix/bin" || return 1
  stage=$(mktemp -d "$prefix/.$tool.XXXXXX") || return 1
  trap 'rm -rf -- "$stage"' EXIT
  payload="$stage/extracted"
  mkdir "$payload" || return 1
  case "$archive" in
    *.zip)
      if ! command -v unzip >/dev/null 2>&1; then
        clprint error "Install unzip to extract '$archive'." >&2
        return 1
      fi
      unzip -q "$archive" -d "$payload" || return 1
      ;;
    *.tar.gz) tar -xzf "$archive" -C "$payload" || return 1 ;;
  esac

  shopt -s dotglob
  entries=("$payload"/*)
  if [[ ${#entries[@]} == 1 && -d "${entries[0]}" && ! -L "${entries[0]}" ]]; then
    payload="${entries[0]}"
  fi
  executable=$(find "$payload" -type f -name "$tool" -print) || return 1
  if [[ -z "$executable" || "$executable" == *$'\n'* || ! -x "$executable" ]]; then
    clprint error "Expected one executable named '$tool' in '$archive'." >&2
    return 1
  fi

  mkdir "$destination" || return 1
  if ! mv "$payload"/* "$destination/" || ! ln -s "../$tool/${executable#"$payload"/}" "$link"; then
    mv "$destination" "$stage/rollback" || clprint error "Could not roll back '$destination'." >&2
    return 1
  fi
  clprint info "Installed $tool at '$destination' and linked '$link'."
)

function install_enhancements() {
  local platform manager tool package prefix archive_status index archive candidate pdf_viewer
  local installed_manually=false cancelled=false redownload=false
  local tools=(yazi dust lazygit eza bat zoxide starship delta uv)
  local requested_tools=() requested_packages=() available_packages=()
  local pdf_packages=()
  local installed_tools=() failed_tools=()
  local pending_tools=() local_archives=() archived_tools=() download_archives=()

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

  for tool in "${tools[@]}"; do
    if enhancement_installed "$tool"; then
      continue
    fi
    package=$tool
    case "$tool:$manager" in
      dust:apt-get|dust:dnf) package=du-dust ;;
      delta:*) package=git-delta ;;
    esac
    requested_tools+=("$tool")
    requested_packages+=("$package")
  done

  if (( ${#requested_packages[@]} == 0 && ${#pdf_packages[@]} == 0 )); then
    clprint "info" "All enhancement tools are already installed."
    return
  fi

  printf 'Enhancement packages\n'
  print_package_info "${requested_packages[@]}" "${pdf_packages[@]}"
  printf '\n'
  ask_confirmation "Install the missing enhancement tools?" || return 0

  if [[ -z "$manager" ]] || ! command -v "$manager" >/dev/null 2>&1; then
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
    else
      pending_tools+=("$tool")
    fi
  done

  shopt -s nullglob
  download_archives=("$HOME/Downloads/"*.{tar.gz,zip})
  for tool in "${pending_tools[@]}"; do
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
    [[ -x "$prefix/bin/$tool" ]] && continue
    if install_enhancement_archive "$tool" "$prefix" "${local_archives[index]}" "$redownload"; then
      if [[ -x "$prefix/bin/$tool" ]]; then
        installed_tools+=("$tool")
        installed_manually=true
      fi
    else
      archive_status=$?
      if (( archive_status == 2 )); then
        cancelled=true
        break
      fi
      failed_tools+=("$tool")
      clprint error "Manual installation of $tool failed." >&2
    fi
  done

  if [[ "$installed_manually" == true && ":${PATH:-}:" != *":$prefix/bin:"* ]]; then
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
