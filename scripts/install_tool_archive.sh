#!/usr/bin/env bash

source "${PWD}/assets/dotfiles/utils/gits"

function local_tool_installed() {
  local path="${2:-$HOME/.local}/bin/$1"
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
  [[ "$version" =~ ^[0-9]+([.][0-9]+)*(-[[:alnum:].-]+)?([+][[:alnum:].-]+)?$ ]] || return 1
  version=${version%%+*}
  awk -v version="$version" -v minimum="$minimum" 'BEGIN {
    count = split(minimum, required, ".")
    split(version, release, /-/)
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

TMUX_MINIMUM=3.8

function tmux_is_compatible() {
  local version
  version=$(tool_version "$1" 2>/dev/null) && tool_version_at_least "$version" "$TMUX_MINIMUM"
}

function github_tool_release() {
  local tool=$1 extension=$2 output=$3 automatic=$4 repo
  local pattern="[.]${extension//./[.]}$"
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
    jq) repo=jqlang/jq; pattern="^jq-(linux|macos)-(amd64|arm64)$" ;;
    *) return 1 ;;
  esac
  GHDL_AUTO="$automatic" GHDL_NATIVE_ONLY=1 gdl "$repo" "$pattern" "$output" || {
    local status=$?
    if (( status == 75 )); then
      clprint info "Latest release: https://github.com/$repo/releases/latest" >&2
    fi
    return "$status"
  }
}

function download_tool_archive() (
  local tool=$1 downloads=$2 extension=$3 replace_archive=$4 automatic=$5
  local stage
  local output="$downloads/$tool.$extension"
  mkdir -p "$downloads" || return 1
  stage=$(mktemp -d "$downloads/.$tool.XXXXXX") || return 1
  trap 'rm -rf -- "$stage"' EXIT
  if [[ "$tool" == node ]]; then
    download_node_archive "$stage/$tool.$extension" >&2 || return 1
  else
    github_tool_release "$tool" "$extension" "$stage/$tool.$extension" "$automatic" >&2 || return $?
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
  local base="https://nodejs.org/dist/${2:-latest-v22.x}"
  case "$(uname -s)" in
    Darwin) system=darwin ;;
    Linux) system=linux ;;
    *) [[ -n "$output" ]] || return 3; return 1 ;;
  esac
  case "$(uname -m)" in
    x86_64) arch=x64 ;;
    aarch64|arm64) arch=arm64 ;;
    *)
      [[ -n "$output" ]] || return 3
      clprint error "No configured Node.js archive for $(uname -m)."
      return 1
      ;;
  esac
  sums=$(curl -fsSL "$base/SHASUMS256.txt") || return 1
  read -r checksum filename <<< "$(awk -v platform="$system-$arch" '
    $2 ~ ("^node-v[0-9]+[.][0-9]+[.][0-9]+-" platform "[.]tar[.]gz$") { print $1, $2; exit }
  ' <<< "$sums")"
  if [[ -z "$output" && -z "$filename" ]]; then
    # A missing platform is only a skip when the response is a valid Node release manifest.
    awk 'NF != 2 || length($1) != 64 || $1 !~ /^[a-f0-9]+$/ {exit 1}
      $2 ~ /^node-v[0-9]+[.][0-9]+[.][0-9]+-/ {valid=1}
      END {if (!valid) exit 1}' <<< "$sums" || return 1
    return 3
  fi
  [[ "$checksum" =~ ^[a-f0-9]{64}$ && -n "$filename" ]] || return 1
  local release=${filename#node-}
  if [[ -z "$output" ]]; then
    printf '%s\n' "${release%%-"$system"-*}"
    return
  fi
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

# Compute the relative link even when bin points to a different filesystem.
function local_opt_path() {
  local bin opt up=""
  bin=$(cd -P "$1/bin" && pwd -P) || return 1
  opt=$(cd -P "$1/opt" && pwd -P) || return 1
  [[ "$bin" != "$opt" ]] || return 1
  while [[ "$opt/" != "$bin/"* ]]; do
    bin=${bin%/*}
    up+="../"
  done
  if [[ "$bin" == "$opt" ]]; then
    printf '%s\n' "${up%/}"
  else
    printf '%s%s\n' "$up" "${opt#"$bin"/}"
  fi
}

# Install a complete directory. Only publish links after all names have been checked.
function install_local_payload() {
  local tool=$1 prefix=$2 payload=$3 relative=$4
  local destination="$prefix/opt/$tool" bin="$prefix/bin" opt_path path name extra
  local commands=("$relative") extras=() linked=()
  case "$tool" in
    node) extras=(npm npx corepack) ;;
    yazi) extras=(ya) ;;
    uv) extras=(uvx) ;;
  esac
  for extra in "${extras[@]}"; do
    path="${relative%/*}/$extra"
    [[ "$relative" == */* ]] || path=$extra
    if [[ -f "$payload/$path" && -x "$payload/$path" ]]; then
      commands+=("$path")
    elif [[ "$extra" == npm ]]; then
      clprint error "Expected npm alongside node in the downloaded archive." >&2
      return 1
    fi
  done
  for path in "${commands[@]}"; do
    name=${path##*/}
    if [[ -e "$bin/$name" || -L "$bin/$name" ]]; then
      clprint error "Cannot install $tool: $bin/$name already exists." >&2
      return 1
    fi
  done
  opt_path=$(local_opt_path "$prefix") || return 1
  mkdir "$destination" || return 1
  if ! mv "$payload"/* "$destination/"; then
    mv "$destination" "$payload.rollback" || clprint error "Could not roll back $destination." >&2
    return 1
  fi
  for path in "${commands[@]}"; do
    name=${path##*/}
    if [[ -x "$destination/$path" ]] && ln -s "$opt_path/$tool/$path" "$bin/"; then
      linked+=("$path")
    else
      for path in "${linked[@]}"; do
        name=${path##*/}
        if [[ -L "$bin/$name" && "$bin/$name" -ef "$destination/$path" ]]; then
          unlink "$bin/$name" || clprint error "Could not remove $bin/$name." >&2
        fi
      done
      mv "$destination" "$payload.rollback" || clprint error "Could not roll back $destination." >&2
      return 1
    fi
  done
  clprint info "Installed $tool at $destination."
}

# For an existing opt install, keep the entry link and replace only the binary.
# For legacy bin installs, copy the old binary before publishing the new link.
function upgrade_local_tmux() (
  local executable=$1 prefix=$2 stage=$3
  local bin="$prefix/bin" destination="$prefix/opt/tmux"
  local target="$bin/tmux" backup="$destination/tmux.bak" identity resolved opt_path temp
  local stat_args=(-c '%d:%i:%Z')
  [[ "$(uname -s)" == Darwin ]] && stat_args=(-f '%d:%i:%c')
  opt_path=$(local_opt_path "$prefix") || return 1
  if [[ -e "$destination" || -L "$destination" ]]; then
    target="$destination/tmux"
    if [[ -L "$destination" || -L "$target" || ! -L "$bin/tmux" || ! "$bin/tmux" -ef "$target" ||
          "$(readlink "$bin/tmux")" != "$opt_path/tmux/tmux" ]]; then
      clprint error "Conflicting tmux installation at $destination." >&2
      return 1
    fi
  fi
  cd -P "${target%/*}" || return 1
  if [[ ! -f ./tmux || ! -x ./tmux || -e "$backup" || -L "$backup" || -e "$bin/tmux.bak" || -L "$bin/tmux.bak" ]]; then
    clprint error "Cannot safely replace $target. Check $bin/tmux.bak and $backup." >&2
    return 1
  fi
  identity=$(stat "${stat_args[@]}" ./tmux "$bin/tmux") || return 1
  resolved=$(stat -L "${stat_args[@]}" ./tmux "$prefix/opt" "$executable") || return 1
  ask_confirmation "Back up $target to $backup and replace it?" || return 2
  if [[ ! . -ef "${target%/*}" || ! ./tmux -ef "$bin/tmux" || ! -f ./tmux || ! -x ./tmux ||
        -e "$backup" || -L "$backup" || -e "$bin/tmux.bak" || -L "$bin/tmux.bak" ||
        "$(stat "${stat_args[@]}" ./tmux "$bin/tmux")" != "$identity" ||
        "$(stat -L "${stat_args[@]}" ./tmux "$prefix/opt" "$executable")" != "$resolved" ]]; then
    clprint error "Target or backup changed during confirmation. Skipping $target." >&2
    return 1
  fi
  if [[ "$target" == "$destination/tmux" ]]; then
    ln ./tmux "$stage/tmux.bak" && ln "$stage/tmux.bak" ./ || return 1
    if ! mv -f "$executable" ./; then
      [[ ./tmux.bak -ef ./tmux ]] && unlink ./tmux.bak
      return 1
    fi
  else
    temp=$(mktemp -d ./.tmux.XXXXXX) || return 1
    trap 'rm -rf -- "$temp"' EXIT
    ln -s "$opt_path/tmux/tmux" "$temp/tmux" || return 1
    mkdir "$destination" || return 1
    if ! cp -pL ./tmux "$backup" || ! mv "$executable" "$destination/" || ! mv -f "$temp/tmux" ./; then
      mv "$destination" "$stage/rollback" || clprint error "Could not roll back $destination." >&2
      return 1
    fi
  fi
  clprint info "Updated tmux. Previous binary: $backup."
)

function install_tool_archive() (
  local tool=$1 prefix=$2 local_archive=$3 redownload=$4
  local minimum=${5:-} automatic=${6:-0} version
  local destination="$prefix/opt/$tool"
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
  mkdir -p "$prefix/bin" "$prefix/opt" || return 1
  # Keep cleanup anchored here even if opt is renamed during confirmation.
  cd -P "$prefix/opt" || return 1
  stage=$(mktemp -d "$PWD/.$tool.XXXXXX") || return 1
  trap 'rm -rf -- "./${stage##*/}"' EXIT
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
    if [[ -e "$link" || -L "$link" ]]; then
      upgrade_local_tmux "$executable" "$prefix" "$stage"
      return
    fi
    if [[ "$executable" != "$payload/tmux" ]]; then
      [[ ! -e "$payload/tmux" && ! -L "$payload/tmux" ]] || return 1
      mv "$executable" "$payload/" || return 1
      executable="$payload/tmux"
    fi
  fi
  install_local_payload "$tool" "$prefix" "$payload" "${executable#"$payload"/}"
)
