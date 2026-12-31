#!/usr/bin/env bash

# {{{> source scripts
source "${PWD}/scripts/shared_function.sh" || exit 1
source "${PWD}/scripts/install_versioned_dependencies.sh"
source "$PWD/scripts/install_function_on_mac.sh" || exit 1
source "$PWD/scripts/install_function_on_linux.sh" || exit 1
# <}}}

# Extract on the destination filesystem so each validated family can be moved into place.
function install_fonts() (
  local platform=$1 archive="$PWD/assets/remote/font/fonts.tar.gz"
  local root="$HOME/.local/share/fonts" stage family src dest font
  local failed=0 installed=0
  [[ "$platform" == Darwin ]] && root="$HOME/Library/Fonts"
  if [[ ! -r "$archive" ]]; then
    clprint warning "fonts.tar.gz is missing or unreadable. Skipping font installation."
    return 0
  fi

  mkdir -p "$root" || return 1
  stage=$(mktemp -d "$root/.pithy-fonts.XXXXXXXX") || return 1
  trap 'rm -rf -- "$stage"' EXIT
  if ! tar -xzf "$archive" -C "$stage"; then
    clprint error "Font archive extraction failed." >&2
    return 1
  fi

  for family in droid_sans_mono meslolgs jetbrainsmono; do
    src="$stage/fonts/$family"
    dest="$root/$family"
    if [[ ! -d "$src" || -L "$src" || -L "$stage/fonts" ]] ||
      ! font=$(find "$src" -type f \( -iname '*.ttf' -o -iname '*.otf' \) -size +12c -print | head -n 1) ||
      [[ -z "$font" ]]; then
      clprint error "Missing font files in archive: $family." >&2
      failed=1
      continue
    fi
    # Check the TrueType or OpenType signature before offering to replace the old directory.
    case "$(od -An -tx1 -N4 "$font" | tr -d '[:space:]')" in
      00010000|4f54544f) ;;
      *)
        clprint error "Invalid font header: $font." >&2
        failed=1
        continue
        ;;
    esac
    if [[ -L "$dest" || ( -e "$dest" && ! -d "$dest" ) ]]; then
      clprint error "Expected a font directory at $dest. Skipping." >&2
      failed=1
      continue
    fi
    if [[ -d "$dest" ]]; then
      ask_confirmation "Replace $dest and all its contents?" || continue
      if ! rm -rf -- "$dest"; then
        failed=1
        continue
      fi
    fi
    if mv "$src" "$dest"; then
      clprint info "Installed fonts at $dest."
      installed=1
    else
      failed=1
    fi
  done

  if [[ "$platform" == Linux && "$installed" == 1 ]]; then
    if command -v fc-cache >/dev/null 2>&1; then
      if ! fc-cache -vf "$root"; then
        clprint error "Font cache refresh failed." >&2
        failed=1
      fi
    else
      clprint warning "Fonts installed, but fc-cache is unavailable. Install fontconfig to refresh the font cache."
    fi
  fi
  return "$failed"
)

function main() {
  local result=0
  # 获取时间
  begin=`get_now_timestamp`
  # 平台类型
  type=$(uname)
  clprint info "Platform type: $type"

  if [[ ${LOCAL:-0} == 1 && ( $type == Linux || $type == Darwin ) ]]; then
    install_local_dependencies || result=$?
    install_fonts "$type" || result=1
    (( result == 0 )) && print_logo
  elif [[ ${type} == "Darwin" ]]; then
    install_vimart_on_mac || result=1
  elif [[ ${type} == "FreeBSD" ]]; then
    # installVimartOnFreebsd
    clprint warning "Not support now!!!"
  elif [[ ${type} == "Linux" ]]; then
    tp=$(uname -a)
    if [[ $tp =~ "Android" ]]; then
      clprint warning "Android isn't suppoted now!!!"
      # installVimartOnAndroid
    else
      install_vimart_on_linux || result=1
    fi
  else
    clprint error "Not support platform type: $type"
  fi

  # 结束时间
  end=`get_now_timestamp`
  # 共运行时间
  second=`expr ${end} - ${begin}`
  min=`expr ${second} / 60`
  clprint info "It takes $min minutes."
  return "$result"
}

main

