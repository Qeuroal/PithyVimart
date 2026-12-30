#!/usr/bin/env bash

source "${PWD}/assets/dotfiles/utils/gits"

function local_tool_installed() {
  local path="$HOME/.local/bin/$1"
  [[ -f "$path" && -x "$path" ]]
}

function tool_version() {
  local output
  if [[ "${1##*/}" == tmux ]]; then
    output=$("$1" -V) || return 1
    [[ "$output" =~ ^tmux[[:space:]]+([0-9]+[.][0-9]+)[a-z]?$ ]] || return 1
    printf '%s\n' "${BASH_REMATCH[1]}"
    return
  fi
  output=$("$1" --version) || return 1
  awk 'NR == 1 { v = (NF == 1 ? $1 : $2); sub(/^v/, "", v); print v }' <<< "$output"
}

function tool_version_at_least() {
  local version=$1 minimum=$2
  [[ "$version" =~ ^[0-9]+([.][0-9]+)*([-+][[:alnum:].-]+)?$ ]] || return 1
  awk -v version="$version" -v minimum="$minimum" 'BEGIN {
    count = split(minimum, required, ".")
    split(version, release, /[-+]/)
    parts = split(release[1], actual, ".")
    if (parts > count) count = parts
    for (i = 1; i <= count; i++) {
      if (actual[i] + 0 != required[i] + 0) {
        exit !(actual[i] + 0 > required[i] + 0)
      }
    }
    exit version ~ /-/
  }'
}

function download_tool_archive() (
  local tool=$1 downloads=$2 extension=$3 replace_archive=$4 automatic=$5
  local repo stage download_status pattern="[.]${extension//./[.]}$"
  local output="$downloads/$tool.$extension"
  case "$tool" in
    yazi) repo=sxyazi/yazi ;;
    dust) repo=bootandy/dust ;;
    lazygit) repo=jesseduffield/lazygit ;;
    fzf) repo=junegunn/fzf ;;
    tmux)
      repo=tmux/tmux-builds
      pattern="^tmux-[0-9]+[.][0-9]+[a-z]?-(linux|macos)-(x86_64|arm64)$pattern"
      ;;
    eza) repo=eza-community/eza ;;
    bat) repo=sharkdp/bat ;;
    zoxide) repo=ajeetdsouza/zoxide ;;
    starship) repo=starship/starship ;;
    delta) repo=dandavison/delta ;;
    uv) repo=astral-sh/uv ;;
    nvim)
      repo=neovim/neovim
      pattern="^nvim-(linux|macos)-(x86_64|arm64)$pattern"
      ;;
    rg)
      repo=BurntSushi/ripgrep
      pattern="^ripgrep-.*$pattern"
      ;;
    fd)
      repo=sharkdp/fd
      pattern="^fd-.*$pattern"
      ;;
    node) ;;
    *) return 1 ;;
  esac
  mkdir -p "$downloads" || return 1
  stage=$(mktemp -d "$downloads/.$tool.XXXXXX") || return 1
  trap 'rm -rf -- "$stage"' EXIT
  if [[ "$tool" == node ]]; then
    download_node_archive "$stage/$tool.$extension" >&2 || return 1
  elif GHDL_AUTO="$automatic" GHDL_NATIVE_ONLY=1 gdl "$repo" "$pattern" "$stage/$tool.$extension" >&2; then
    :
  else
    download_status=$?
    if (( download_status == 75 )); then
      clprint info "Latest release: https://github.com/$repo/releases/latest" >&2
    fi
    return "$download_status"
  fi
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

function download_node_archive() {
  local output=$1 system arch sums checksum filename actual
  local base=https://nodejs.org/dist/latest-v22.x
  case "$(uname -s)" in
    Darwin) system=darwin ;;
    Linux) system=linux ;;
    *) return 1 ;;
  esac
  case "$(uname -m)" in
    x86_64) arch=x64 ;;
    aarch64|arm64) arch=arm64 ;;
    *) clprint error "No configured Node.js archive for $(uname -m)."; return 1 ;;
  esac
  sums=$(curl -fsSL "$base/SHASUMS256.txt") || return 1
  read -r checksum filename <<< "$(awk -v platform="$system-$arch" '
    $2 ~ ("^node-v22[.][0-9]+[.][0-9]+-" platform "[.]tar[.]gz$") { print $1, $2; exit }
  ' <<< "$sums")"
  [[ "$checksum" =~ ^[a-f0-9]{64}$ && -n "$filename" ]] || return 1
  local release=${filename#node-}
  curl -fL --progress-bar -o "$output" "https://nodejs.org/dist/${release%%-"$system"-*}/$filename" || return 1
  if [[ "$system" == darwin ]]; then
    actual=$(shasum -a 256 < "$output") || return 1
  else
    actual=$(sha256sum < "$output") || return 1
  fi
  if [[ "${actual%% *}" != "$checksum" ]]; then
    clprint error "SHA-256 verification failed for '$filename'."
    return 1
  fi
}

function install_tmux_binary() {
  local executable=$1 target=$2 backup="$2.bak" stage=$3
  local identity
  local stat_args=(-c '%d:%i:%Z')
  [[ . -ef "${target%/*}" && "${executable##*/}" == tmux ]] || return 1
  [[ "$(uname -s)" == Darwin ]] && stat_args=(-f '%d:%i:%c')
  if [[ -e ./tmux || -L ./tmux ]]; then
    if [[ ! -f ./tmux || ! -x ./tmux || -e ./tmux.bak || -L ./tmux.bak ]]; then
      clprint error "Cannot safely replace $target. Check the existing file and $backup." >&2
      return 1
    fi
    identity=$(stat "${stat_args[@]}" ./tmux) || return 1
    ask_confirmation "Back up $target to $backup and replace it?" || return 2
    if [[ ! . -ef "${target%/*}" || ! -f ./tmux || ! -x ./tmux || -e ./tmux.bak || -L ./tmux.bak ||
          "$(stat "${stat_args[@]}" ./tmux)" != "$identity" ]]; then
      clprint error "Target or backup changed during confirmation. Skipping $target." >&2
      return 1
    fi
    # Pass the bin directory explicitly. Neither final filename may act as a directory.
    ln -P ./tmux "$stage/tmux.bak" || return 1
    ln -P "$stage/tmux.bak" ./ || return 1
    mv -f "$executable" ./ || return 1
  else
    ln "$executable" ./ || return 1
  fi
  clprint info "Installed tmux at $target."
}

function install_tool_archive() (
  local tool=$1 prefix=$2 local_archive=$3 redownload=$4
  local minimum=${5:-} automatic=${6:-0} version
  local destination="$prefix/$tool"
  local link="$prefix/bin/$tool"
  local downloads="$HOME/Downloads"
  local archive stage payload executable answer candidate
  local download_status=0 extension=tar.gz
  local -a entries

  shopt -s nullglob
  [[ -n "$minimum" ]] && automatic=1
  [[ "$tool" == yazi || "$local_archive" == *.zip ]] && extension=zip
  if [[ "$redownload" == false && -n "$local_archive" && -f "$local_archive" && -r "$local_archive" ]]; then
    archive="$local_archive"
    clprint info "Using local archive '$archive'." >&2
  else
    archive=$(download_tool_archive "$tool" "$downloads" "$extension" "$local_archive" "$automatic") ||
      download_status=$?
  fi
  if (( automatic && download_status != 0 )); then
    return "$download_status"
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
  if [[ "$tool" != tmux && ( -e "$destination" || -L "$destination" || -e "$link" || -L "$link" ) ]]; then
    clprint error "Cannot install $tool because '$destination' or '$link' already exists." >&2
    return 1
  fi
  if [[ "$tool" == node && ( -e "$prefix/bin/npm" || -L "$prefix/bin/npm" ) ]]; then
    clprint error "Cannot install Node.js because '$prefix/bin/npm' already exists." >&2
    return 1
  fi

  mkdir -p "$prefix/bin" || return 1
  local stage_parent="$prefix"
  if [[ "$tool" == tmux ]]; then
    # Pin the destination directory for staging, replacement and cleanup in this subshell.
    cd -P "$prefix/bin" || return 1
    stage_parent=.
  fi
  stage=$(mktemp -d "$stage_parent/.$tool.XXXXXX") || return 1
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
  if [[ -n "$minimum" ]]; then
    version=$(tool_version "$executable") || return 1
    if ! tool_version_at_least "$version" "$minimum"; then
      clprint error "Expected $tool >= $minimum in '$archive', found '${version:-unknown}'." >&2
      return 1
    fi
  fi
  if [[ "$tool" == tmux ]]; then
    install_tmux_binary "$executable" "$link" "$stage"
    return
  fi
  if [[ "$tool" == node && ! -x "$payload/bin/npm" ]]; then
    clprint error "Expected npm in '$archive'." >&2
    return 1
  fi

  local executable_path="${executable#"$payload"/}"
  mkdir "$destination" || return 1
  if ! mv "$payload"/* "$destination/" || ! {
    clprint info "Linking: $destination/$executable_path -> $link"
    ln -s "../$tool/$executable_path" "$link"
  }; then
    mv "$destination" "$stage/rollback" || clprint error "Could not roll back '$destination'." >&2
    return 1
  fi
  if [[ "$tool" == node ]]; then
    clprint info "Linking: $destination/bin/npm -> $prefix/bin/npm"
    if ! ln -s "../$tool/bin/npm" "$prefix/bin/npm"; then
      unlink "$link"
      mv "$destination" "$stage/rollback" || clprint error "Could not roll back '$destination'." >&2
      return 1
    fi
  fi
  clprint info "Installed $tool at '$destination'."
)
