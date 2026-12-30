#!/usr/bin/env bash

source "$PWD/scripts/shared_function.sh" || exit 1
source "$PWD/scripts/install_tool_archive.sh" || exit 1
export LC_ALL=C
set -o pipefail

# Map the executable in use to its owning package, including AUR names and distro aliases.
function package_owner() {
  local path name
  for path in "$1" "$2"; do
    case "$manager" in
      apt-get) name=$(dpkg-query -S "$path" 2>/dev/null) || continue; name=${name%%:*} ;;
      pacman) name=$(pacman -Qoq "$path" 2>/dev/null) || continue ;;
      dnf) name=$(rpm -qf --qf '%{NAME}' "$path" 2>/dev/null) || continue ;;
      brew)
        [[ "$path" == */Cellar/* ]] || continue
        name=${path#*/Cellar/}
        name=${name%%/*}
        ;;
      *) return ;;
    esac
    if [[ "$name" =~ ^[a-zA-Z0-9][a-zA-Z0-9+_.@-]*$ ]]; then
      printf '%s\n' "$name"
      return
    fi
  done
}

function find_entry() {
  local name path
  for name in "$@"; do
    if local_tool_installed "$name"; then
      printf '%s\n' "$HOME/.local/bin/$name"
      return
    fi
    if path=$(type -P "$name") && [[ -f "$path" && -x "$path" ]]; then
      [[ "$path" == /* ]] || path="$PWD/$path"
      printf '%s\n' "$path"
      return
    fi
  done
  return 1
}

# Read installed versions, never pass a missing dependency to an install command.
function package_inventory() {
  case "$manager" in
    apt-get)
      dpkg-query -W -f='${Package} ${db:Status-Status} ${Version}\n' |
        awk '$2 == "installed" {print $1, $3}'
      ;;
    pacman) pacman -Q ;;
    dnf) rpm -qa --qf '%{NAME} %{VERSION}-%{RELEASE}\n' ;;
    brew) brew list --versions ;;
  esac
}

# A query with no pending upgrades exits with status 1 (checkupdates uses 2).
function query_updates() {
  local empty=$1 rows status=0
  shift
  rows=$("$@" 2>&1) || status=$?
  if (( status != 0 )) && [[ "$status" != "$empty" || -n "$rows" ]]; then
    clprint error "$* failed ($status) $rows" >&2
    return 1
  fi
  printf '%s\n' "$rows"
}

function upgrade_arch_source() {
  local source=$1 rows fresh p old arrow new extra blocked=no
  local pending=()
  shift
  if [[ "$source" == pacman ]]; then
    rows=$(query_updates 1 pacman -Qu) || return 1
    if command -v checkupdates >/dev/null; then
      fresh=$(query_updates 2 checkupdates) || return 1
      [[ "$fresh" == "$rows" ]] || blocked=yes
    else
      blocked=yes
    fi
  else
    rows=$(query_updates 1 yay -Qua) || return 1
  fi
  while read -r p old arrow new extra; do
    [[ -n "$p" ]] || continue
    if [[ "$arrow" != "->" || -z "$new" || -n "$extra" || " $* " != *" $p "* ]]; then
      [[ "$source" != pacman ]] || blocked=yes
      continue
    fi
    printf '%s  %s  %s -> %s\n' "$source" "$p" "$old" "$new"
    pending+=("$p")
  done <<< "$rows"
  if [[ "$blocked" == yes ]]; then
    clprint warning "Cannot verify a complete project-only upgrade. Run a full system update before retrying pacman."
    declined+=("$@")
    return 0
  fi
  (( ${#pending[@]} )) || return 0
  if ! ask_confirmation "Upgrade with $source: ${pending[*]}?"; then
    declined+=("${pending[@]}")
  elif [[ "$source" == yay ]]; then
    yay -S --needed --aur "${pending[@]}"
  else
    # Require the complete pending set to remain unchanged across confirmation.
    fresh=$(query_updates 1 pacman -Qu) || return 1
    [[ "$fresh" == "$rows" ]] || { clprint error "pacman candidates changed. Retry the update."; return 1; }
    asroot pacman -S --needed "${pending[@]}"
  fi
}

function upgrade_arch_packages() {
  local foreign p
  local native=() aur=()
  foreign=$(query_updates 1 pacman -Qmq) || return 1
  for p in "$@"; do
    if [[ $'\n'"$foreign"$'\n' == *$'\n'"$p"$'\n'* ]]; then
      aur+=("$p")
    else
      native+=("$p")
    fi
  done
  if (( ${#native[@]} )) && ! upgrade_arch_source pacman "${native[@]}"; then
    failed+=(pacman)
    declined+=("${native[@]}")
  fi
  if (( ${#aur[@]} )) && command -v yay >/dev/null && ! upgrade_arch_source yay "${aur[@]}"; then
    failed+=(yay)
    declined+=("${aur[@]}")
  fi
  return 0
}

function list_upgrades() {
  case "$manager" in
    apt-get)
      # Query all selected packages in one pass, including epoch and distro revision.
      apt-cache policy "$@" | awk '/^[^ ]+:/ {p=$1; sub(/:$/, "", p)}
        $1 == "Candidate:" && $2 != "(none)" {print p, $2, "apt-get"}'
      ;;
    dnf) dnf -q repoquery --upgrades --latest-limit=1 --queryformat '%{name} %{evr} dnf\n' ;;
    brew) brew outdated --json=v2 | jq -r '(.formulae[], .casks[]) | "\(.name) \(.current_version) brew"' ;;
  esac
}

function upgrade_packages() {
  local inventory updates p current candidate source status
  local selected=() regular=()
  inventory=$(package_inventory) || return 1
  for p in "$@"; do
    if [[ " ${selected[*]} " != *" $p "* ]] && awk -v p="$p" '$1==p {found=1} END {exit !found}' <<< "$inventory"; then
      selected+=("$p")
    fi
  done
  (( ${#selected[@]} )) || return 0
  if [[ "$manager" == pacman ]]; then
    upgrade_arch_packages "${selected[@]}"
    return
  fi
  if [[ "$manager" == apt-get ]] && ask_confirmation "Refresh APT package lists before checking?"; then
    asroot apt-get update || return 1
  fi
  updates=$(list_upgrades "${selected[@]}") || return 1
  for p in "${selected[@]}"; do
    current=$(awk -v p="$p" '$1==p {print $2; exit}' <<< "$inventory")
    read -r candidate source <<< "$(awk -v p="$p" '$1==p {print $2,$3; exit}' <<< "$updates")"
    if [[ "$manager" == apt-get && "$p" == tmux ]] && ! apt_tmux_compatible "$candidate"; then
      clprint info "APT has no tmux >= $TMUX_MINIMUM. Checking tmux/tmux-builds instead."
      continue
    fi
    if [[ "$source" == apt-get ]]; then
      status=0
      dpkg --compare-versions "$candidate" gt "$current" || status=$?
      (( status <= 1 )) || return 1
      (( status == 0 )) || candidate=""
    fi
    if [[ -z "$candidate" ]]; then
      if [[ " ${owners[*]} " != *" $p "* ]]; then
        clprint info "$p $current: no package update or configured prebuilt fallback. Skipping."
      fi
      continue
    fi
    printf '%s  %s  %s -> %s\n' "$source" "$p" "$current" "$candidate"
    regular+=("$p")
  done
  if (( ${#regular[@]} )); then
    if ask_confirmation "Upgrade with $manager: ${regular[*]}?"; then
      case "$manager" in
        apt-get) asroot apt-get install --only-upgrade --no-remove "${regular[@]}" || return 1 ;;
        dnf) asroot dnf upgrade "${regular[@]}" || return 1 ;;
        brew) brew upgrade "${regular[@]}" || return 1 ;;
      esac
    else
      declined+=("${regular[@]}")
    fi
  fi
}

# Keep tmux's patch letter and handle eza's multiline version and jq's "jq-X.Y".
function binary_version() {
  local text
  if [[ "$1" == tmux ]]; then
    text=$("$2" -V) || return 1
  else
    text=$("$2" --version) || return 1
  fi
  [[ "$text" =~ ([0-9]+([.][0-9]+)+[a-z]?(-[[:alnum:].-]+)?) ]] || return 1
  printf '%s\n' "${BASH_REMATCH[1]}"
}

function at_least() {
  local actual=$1 required=$2
  if [[ "$actual" =~ ^([0-9.]+)([a-z])$ ]]; then
    actual="${BASH_REMATCH[1]}.$(printf '%d' "'${BASH_REMATCH[2]}")"
  fi
  if [[ "$required" =~ ^([0-9.]+)([a-z])$ ]]; then
    required="${BASH_REMATCH[1]}.$(printf '%d' "'${BASH_REMATCH[2]}")"
  fi
  tool_version_at_least "$actual" "$required"
}

function stage_release() {
  local tool=$1 stage=$2 url=$3 tag=$4 ext=$5
  local archive="$stage/$tool.$ext"
  if [[ "$tool" == node ]]; then
    download_node_archive "$archive" "$tag" || return 1
  else
    [[ "$url" == https://github.com/* ]] || return 1
    curl -fL --progress-bar -o "$archive" -- "$url" || return 1
  fi
  if [[ "$tool" == jq ]]; then
    mkdir -p "$stage/bin" "$stage/opt/jq" &&
      chmod +x "$archive" && mv "$archive" "$stage/opt/jq/jq" &&
      ln -s ../opt/jq/jq "$stage/bin/jq"
  else
    install_tool_archive "$tool" "$stage" "$archive" false "" 1 >/dev/null
  fi
}

# Preserve npm globals and their command links when replacing a local Node distribution.
function keep_node_globals() (
  local old=$1 new=$2 dir file target package resolved
  shopt -s nullglob
  for dir in lib/node_modules bin; do
    [[ -d "$old/$dir" ]] || continue
    [[ -d "$new/$dir" && ! -L "$new/$dir" ]] || return 1
    for file in "$old/$dir/"*; do
      [[ "$file" == *.bak ]] && continue
      [[ -e "$new/$dir/${file##*/}" || -L "$new/$dir/${file##*/}" ]] && continue
      if [[ "$dir" == lib/node_modules ]]; then
        [[ -d "$file" ]] || continue
        cp -pPR "$file" "$new/$dir/" || return 1
      else
        [[ -L "$file" && -f "$file" && -x "$file" ]] || continue
        target=$(readlink "$file") || return 1
        case "$target" in
          ../lib/node_modules/*/*) target=${target#../} ;;
          "$old"/lib/node_modules/*/*) target=${target#"$old"/} ;;
          *) continue ;;
        esac
        [[ "$target" != */../* ]] || continue
        if [[ ! -f "$new/$target" || ! -x "$new/$target" ]]; then
          # A relative npm link resolves again once the staged tree is back at the original path.
          [[ "$target" =~ ^(lib/node_modules/(@[^/]+/)?[^/]+)/ ]] || continue
          package=${BASH_REMATCH[1]}
          [[ -L "$old/$package" && -L "$new/$package" ]] || continue
          [[ "$(readlink "$old/$package")" == "$(readlink "$new/$package")" ]] || continue
          resolved=$(realpath "$file") || return 1
          [[ "$resolved" != "$old/"* ]] || continue
        fi
        ln -s "../$target" "$new/bin/${file##*/}" || return 1
      fi
    done
  done
)

# Resolve the parent directory so PATH aliases cannot hide an NVM installation.
function is_nvm_node() {
  local dir=${1%/*} root=${NVM_DIR:-$HOME/.nvm}
  if [[ "$dir" == "$root"/versions/node/*/bin || "$dir" == */.nvm/versions/node/*/bin ||
        ( -n "${NVM_BIN:-}" && "$dir" -ef "$NVM_BIN" ) ]]; then
    return 0
  fi
  dir=$(realpath "$dir") || return 1
  [[ "$dir" == */.nvm/versions/node/*/bin ]] && return 0
  root=$(realpath "$root/versions/node" 2>/dev/null) || return 1
  [[ "$dir" == "$root/"*/bin ]]
}

function publish_update() {
  local tool=$1 prefix=$2 stage=$3 entry=$4 origin=$5 expected=$6
  local dest="$prefix/opt/$tool" bin="$prefix/bin" path link target opt_path
  local remove_entries=() targets=()
  mkdir -p "$bin" || return 1
  opt_path=$(local_opt_path "$prefix") || return 1
  if [[ "$origin" == layout ]]; then
    path=$(realpath "$bin") || return 1
    if [[ "$path/" == "$dest/"* ]]; then
      clprint error "Cannot replace $dest because it contains $bin."
      return 1
    fi
    if [[ "$tool" == node ]]; then
      keep_node_globals "$dest" "$stage/opt/node" || return 1
    fi
  elif [[ -e "$dest" || -L "$dest" ]]; then
    clprint error "Existing directory does not belong to the active installation: $dest"
    return 1
  fi

  # Check every new command and any conflicting entry before deleting the old installation.
  for link in "$stage/bin/"*; do
    path="$bin/${link##*/}"
    target=$(readlink "$link") || return 1
    [[ -f "$link" && -x "$link" && "$target" == "../opt/$tool/"* &&
       "$(realpath "$link")" == "$stage/opt/$tool/"* ]] || return 1
    target="$opt_path/${target#../opt/}"
    if [[ -e "$path" || -L "$path" ]]; then
      if [[ "$origin" == layout && -L "$path" && "$(realpath "$path")" == "$dest/"* ]]; then
        [[ "$(readlink "$path")" == "$target" ]] && continue
        remove_entries+=("$path")
      elif [[ "$origin" != external || "$path" != "$entry" ]]; then
        clprint error "Unrelated command already exists: $path"
        return 1
      fi
    fi
    targets+=("$target")
  done
  if [[ "$origin" == external ]]; then
    if [[ -w "${entry%/*}" && ( "$(realpath "${entry%/*}")/" == "$(realpath "$HOME")/"* ||
          ( "$EUID" != 0 && -O "$entry" ) ) ]]; then
      if [[ "$entry" != "$bin/$tool" ]]; then
        ask_confirmation "Remove only $entry without a backup and use $bin/$tool?" yes || return 0
      fi
      [[ -f "$entry" && -x "$entry" ]] || return 1
      remove_entries+=("$entry")
    else
      clprint warning "Keeping external program outside writable user directories: $entry"
    fi
  fi

  for path in "${remove_entries[@]}"; do
    unlink "$path" || return 1
  done
  if [[ "$origin" == layout ]]; then
    rm -rf -- "$dest" || return 1
  fi
  mv "$stage/opt/$tool" "$prefix/opt/" || return 1
  for target in "${targets[@]}"; do
    ln -s "$target" "$bin/" || return 1
  done
  for link in "$stage/bin/"*; do
    path="$bin/${link##*/}"
    [[ -f "$path" && -x "$path" && "$(realpath "$path")" == "$dest/"* ]] || return 1
  done
  [[ "$(binary_version "$tool" "$bin/$tool")" == "$expected" ]] || return 1
  clprint info "Updated $tool to $expected. Put $bin first in PATH."
}

function update_binary() (
  local tool=$1 entry=$2 package=$3 prefix="$HOME/.local" origin=external ext=tar.gz
  local resolved current info tag url latest stage minimum="" status=0
  resolved=$(realpath "$entry") || return 1
  if [[ -n "$package" ]]; then
    origin=package
  elif [[ "$tool" == node ]] && is_nvm_node "$entry"; then
    origin=nvm
  elif [[ -L "$entry" && "$entry" == */bin/"$tool" && "$resolved" == "${entry%/bin/*}/opt/$tool/"* &&
          ! -L "${entry%/bin/*}/opt/$tool" ]]; then
    prefix=${entry%/bin/*}
    origin=layout
  fi
  clprint info "$tool [${package:-$origin}] $entry -> $resolved"
  current=$(binary_version "$tool" "$entry") || { clprint error "Cannot verify version at $entry."; return 1; }
  [[ "$tool" == yazi ]] && ext=zip
  if [[ "$tool" == node ]]; then
    tag=$(download_node_archive "" latest) || status=$?
  else
    info=$(GHDL_INFO_ONLY=1 github_tool_release "$tool" "$ext" "" 1) || status=$?
    tag=${info%%$'\n'*}
    url=${info#*$'\n'}
  fi
  if (( status == 3 )); then
    clprint warning "$tool: no matching prebuilt release. Skipping."
    return 0
  fi
  (( status == 0 )) || return 1
  latest=${tag#jq-}
  latest=${latest#v}
  [[ "$latest" =~ ^[0-9]+([.][0-9]+)+[a-z]?$ ]] || { clprint error "Unexpected release tag $tag"; return 1; }
  if at_least "$current" "$latest"; then
    clprint info "$tool $current is up to date."
    return 0
  fi
  case "$tool" in
    tmux) minimum=$TMUX_MINIMUM ;;
    nvim) minimum=0.11.3 ;;
    rg) minimum=14 ;;
    fd) minimum=8.4 ;;
    node) minimum=22 ;;
  esac
  [[ -z "$minimum" ]] || at_least "$latest" "$minimum" || return 1
  if [[ -n "$package" ]]; then
    clprint info "Keeping $package installed. The local command takes priority only if $prefix/bin is first in PATH."
  fi
  if [[ "$origin" == nvm ]]; then
    clprint info "Keeping the NVM installation at $entry. Check PATH to select the active Node.js version."
  fi
  if [[ "$origin" == layout && "$tool" == tmux ]]; then
    ask_confirmation "Replace $resolved ($current -> $latest) without a backup?" yes || return 0
  elif [[ "$origin" == layout ]]; then
    ask_confirmation "Replace $prefix/opt/$tool and all contents, including .bak files ($current -> $latest)?" yes ||
      return 0
  elif [[ "$origin" == external && "$entry" == "$prefix/bin/$tool" ]]; then
    ask_confirmation "Replace $entry ($current -> $latest) with a local link without a backup?" yes || return 0
  else
    ask_confirmation "Update $tool $current -> $latest in $prefix/opt/$tool?" yes || return 0
  fi
  mkdir -p "$prefix/opt" || return 1
  cd -P "$prefix/opt" || return 1
  stage=$(mktemp -d "$PWD/.$tool.update.XXXXXX") || return 1
  trap 'rm -rf -- "./${stage##*/}"' EXIT
  trap 'exit 1' INT TERM HUP
  stage_release "$tool" "$stage" "$url" "$tag" "$ext" || return 1
  if [[ "$(binary_version "$tool" "$stage/bin/$tool")" != "$latest" ]]; then
    clprint error "Downloaded $tool does not match $latest or cannot run."
    return 1
  fi
  if [[ ! -f "$entry" || ! -x "$entry" || "$(realpath "$entry")" != "$resolved" ]]; then
    clprint error "Installation changed during update: $entry"
    return 1
  fi
  if [[ "$tool" == tmux && "$origin" == layout ]]; then
    upgrade_local_tmux "$stage/opt/tmux/tmux" "$prefix" "$stage" confirmed
    return
  fi
  publish_update "$tool" "$prefix" "$stage" "$entry" "$origin" "$latest" || {
    clprint error "Update failed for $tool. Check $prefix/opt/$tool and $prefix/bin. Reinstall if needed."
    return 1
  }
)

function main() {
  local manager="" tool entry package name i
  local tools=(jq nvim rg fd node fzf lazygit tmux yazi dust eza bat zoxide starship delta uv)
  local base=(git gcc make curl tar gzip zip unzip fontconfig python3 npm golang-go zathura zathura-pdf-poppler)
  local packages=(jq neovim ripgrep fzf lazygit tmux yazi eza bat zoxide starship git-delta uv)
  local entries=() owners=() declined=() failed=() names=()
  for name in pacman apt-get dnf brew; do
    if command -v "$name" >/dev/null; then manager=$name; break; fi
  done
  case "$manager" in
    pacman) base=(git gcc make curl tar gzip zip unzip fontconfig python npm go zathura zathura-pdf-poppler) ;;
    dnf) base+=(glibc-devel golang) ;;
    brew) base=(git gnu-sed gnu-tar zip python go skim) ;;
  esac
  for name in git gcc make curl tar gzip zip unzip fc-list python3 npm go zathura gsed gtar; do
    entry=$(find_entry "$name") || continue
    package=$(package_owner "$entry" "$(realpath "$entry")")
    if [[ -n "$package" ]]; then
      base+=("$package")
    elif [[ "$name" != npm ]]; then
      clprint info "$name: $entry has no configured prebuilt fallback. Skipping."
    fi
  done
  case "$manager" in
    pacman) packages+=(fd dust nodejs) ;;
    brew) packages+=(fd dust node) ;;
    *) packages+=(fd-find du-dust nodejs) ;;
  esac

  for tool in "${tools[@]}"; do
    names=("$tool")
    case "$tool" in fd) names+=(fdfind) ;; bat) names+=(batcat) ;; esac
    entry=$(find_entry "${names[@]}") || entry=""
    entries+=("$entry")
    package=""
    if [[ -n "$entry" ]]; then
      package=$(package_owner "$entry" "$(realpath "$entry")")
      [[ -z "$package" ]] || packages+=("$package")
    fi
    owners+=("$package")
  done
  # Keep the package manager's PATH intact. Only the release helper needs a local jq.
  if [[ -n "$manager" ]]; then
    if ! upgrade_packages "${base[@]}" "${packages[@]}"; then
      clprint error "Package manager check or upgrade failed. Keeping package-owned commands."
      failed+=("$manager")
      declined+=("${packages[@]}")
    fi
  fi
  if ! command -v jq >/dev/null && local_tool_installed jq; then
    export PATH="$PATH:$HOME/.local/bin"
  fi
  for (( i=0; i<${#tools[@]}; i++ )); do
    [[ -n "${entries[i]}" ]] || continue
    package=${owners[i]}
    [[ -n "$package" && " ${declined[*]} " == *" $package "* ]] && continue
    if ! update_binary "${tools[i]}" "${entries[i]}" "$package"; then
      failed+=("${tools[i]}")
    fi
  done
  if (( ${#failed[@]} )); then
    clprint error "Failed to update: ${failed[*]}"
    return 1
  fi
  clprint info "Dependency check complete."
}

main
