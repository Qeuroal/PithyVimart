#!/usr/bin/env bash

PITHY_CONFIG_PATH="$HOME/.config/pithy_configs"

#{{{> backup personal vim configure
function backup_vim_data() {
  # echo -e "\033[32m==> Backuping vim data...\033[0m"
  clprint "info" "Backuping vim data..."
}
#<}}}

#{{{> copy and link files
function copy_files() {
  # echo -e "\033[32m==> Copying files...\033[0m"
  clprint "info" "Copying files..."

  local srcpath=${PWD}
  local destpath=$HOME
  if [[ $# -eq 1 ]]; then
    srcpath=${PWD}
    destpath="$1"
  elif [[ $# -eq 2 ]]; then
    srcpath="$1"
    destpath="$2"
  fi

  clprint "info" "srcpath: $srcpath"
  clprint "info" "destfilepath: $destpath"

}
#<}}}

#{{{> 判断文件是否存在
function is_exist_file()
  {
    local filename=$1
    if [[ -f "$filename" ]]; then
      echo 1
    else
      echo 0
    fi
  }
#<}}}

#{{{> print PithyVimart logo
function print_logo() {
  local color="${FG_CYAN:-}"
  local normal="${C_RESET:-}"
  printf "%s" "$color"
  echo ''
  echo '________ _____ _____ ______           ___    _______                             _____ '
  echo '___  __ \___(_)__  /____  /_ _____  ____ |  / /___(_)_______ ___ ______ ___________  /_'
  echo '__  /_/ /__  / _  __/__  __ \__  / / /__ | / / __  / __  __ `__ \_  __ `/__  ___/_  __/'
  echo '_  ____/ _  /  / /_  _  / / /_  /_/ / __ |/ /  _  /  _  / / / / // /_/ / _  /    / /_  '
  echo '/_/      /_/   \__/  /_/ /_/ _\__, /  _____/   /_/   /_/ /_/ /_/ \__,_/  /_/     \__/  by Qeuroal.'
  echo '                             /____/                                                    '
  echo ''
  echo 'Finish PithyVimart installment!'
  echo 'Just enjoy it!'
  echo ''
  printf "%s" "$normal"
}
#<}}}

#{{{> 获取linux发行版名称
function get_linux_distro()
  {
    if grep -Eq "Ubuntu" /etc/*-release; then
      echo "Ubuntu"
    elif grep -Eq "Deepin" /etc/*-release; then
      echo "Deepin"
    elif grep -Eq "Raspbian" /etc/*-release; then
      echo "Raspbian"
    elif grep -Eq "uos" /etc/*-release; then
      echo "UOS"
    elif grep -Eq "LinuxMint" /etc/*-release; then
      echo "LinuxMint"
    elif grep -Eq "elementary" /etc/*-release; then
      echo "elementaryOS"
    elif grep -Eq "Debian" /etc/*-release; then
      echo "Debian"
    elif grep -Eq "Kali" /etc/*-release; then
      echo "Kali"
    elif grep -Eq "Parrot" /etc/*-release; then
      echo "Parrot"
    elif grep -Eq "CentOS" /etc/*-release; then
      echo "CentOS"
    elif grep -Eq "fedora" /etc/*-release; then
      echo "fedora"
    elif grep -Eq "openSUSE" /etc/*-release; then
      echo "openSUSE"
    elif grep -Eq "Arch Linux" /etc/*-release; then
      echo "ArchLinux"
    elif grep -Eq "ManjaroLinux" /etc/*-release; then
      echo "ManjaroLinux"
    elif grep -Eq "Gentoo" /etc/*-release; then
      echo "Gentoo"
    elif grep -Eq "alpine" /etc/*-release; then
      echo "Alpine"
    else
      echo "Unknown"
    fi
  }
#<}}}

#{{{> 获取当前时间戳
function get_now_timestamp() {
  local cur_sec_and_ns=`date '+%s-%N'`
  echo ${cur_sec_and_ns%-*}
}
#<}}}

#{{{> has sudo
function has_sudo() {
  if [[ "$(id -u)" == "0" ]] || sudo -v &>/dev/null; then
    echo 1
  else
    echo 0
  fi
}
#<}}}

#{{{> asroot
function asroot() {
  if [[ "$(id -u)" == "0" ]]; then
    "$@"
  else
    sudo "$@"
  fi
}
#<}}}

#{{{> 通用交互询问函数 (默认拒绝)
# 参数 $1: 提示字符串
function ask_confirmation() {
  local prompt_text="${1:-是否继续？}"
  local choice
  
  # 注意提示词改为了 [y/N]，大写 N 表示默认是拒绝
  read -p "$prompt_text [y/N]: " choice
  case "$choice" in
    y|Y|yes|Yes ) 
      return 0 ;; # 只有明确输入 y/Y 才返回 0 (同意)
    * ) 
      return 1 ;; # 其他任何输入 (包括直接回车) 都返回 1 (拒绝)
  esac
}
#<}}}

function print_package_info() {
  local info_file="$(dirname "${BASH_SOURCE[0]}")/docs/package_info.csv"
  if [[ ! -r "$info_file" ]]; then
    printf '  %s\n' "$@"
    return
  fi

  awk -v packages="$(printf '%s\n' "$@")" '
    NR > 1 && (separator = index($0, ",")) {
      name = substr($0, 1, separator - 1)
      description = substr($0, separator + 1)
      sub(/\r$/, "", description)
      if (description ~ /^".*"$/) {
        description = substr(description, 2, length(description) - 2)
        gsub(/""/, "\"", description)
      }
      descriptions[name] = description
    }
    END {
      count = split(packages, requested, "\n")
      for (i = 1; i <= count; i++) {
        name = requested[i]
        printf "  %-13s %s\n", name, descriptions[name]
      }
    }
  ' "$info_file"
}

