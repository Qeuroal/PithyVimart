#!/usr/bin/env bash

source ${PWD}/scripts/prints.sh
source "$PWD/scripts/install_tool_archive.sh" || exit 1

PITHY_CONFIG_PATH="$HOME/.config/pithy_configs"

function is_gnu_sed() {
  if ! command -v sed &> /dev/null; then
    echo 0
  elif [[ "$(uname)" == 'Darwin' && "$(command -v sed | grep -c 'gnu-sed')" -eq 0 ]]; then
    echo 0
  else
    echo 1
  fi
}

function sed_improt_prelude() {
  if [[ $# -ne 3 ]]; then
    clprint "error" "parameter error: expect 1 parameters."
    return
  fi
  local destfilepath="$1"
  local import_signal="$2"
  local import_content="$3"

  if [[ "$(is_gnu_sed)" -eq 1 ]]; then
    if [[ ! -e "$destfilepath.default.bak" ]]; then
      # 添加空行使用 -e '1{x;p;x;}'
      sed -i.default.bak -e "1i\\$import_signal" -e "1i$import_content" $destfilepath
    else
      sed -i.sed.bak -e "1i\\$import_signal" -e "1i$import_content" $destfilepath
    fi
    clprint "info" "Success to import configure to $destfilepath"
  else
    echo "$import_content" | tee -a ${destfilepath} > /dev/null
    clprint "warning" "WARNING: The $destfilepath configuration should be placed at the beginning of the file."
    clprint "info" "HALF success to import configure to $destfilepath"
  fi
}

function preimport_gitconfig() {
  if [[ $# -ne 2 ]]; then
    clprint "error" "parameter error: expect 1 parameters."
    return
  fi
  local destfilepath="$1"
  local import_signal="$2"

    sed_improt_prelude "$destfilepath" "$import_signal" '[include]\n	path = ~/.config/pithy_configs/profiles/git/.gitconfig'
}

function preimport_sshconfig() {
  if [[ $# -ne 2 ]]; then
    clprint "error" "parameter error: expect 1 parameters."
    return
  fi
  local destfilepath="$1"
  local import_signal="$2"

  sed_improt_prelude "$destfilepath" "$import_signal" 'Include ~/.config/pithy_configs/profiles/ssh/.sshconfig\n'
}

function import_tmux_conf() {
  if [[ $# -ne 2 ]]; then
    clprint "error" "parameter error: expect 1 parameters."
    return
  fi
  local destfilepath="$1"
  local import_signal="$2"

  echo 'source-file ~/.config/pithy_configs/profiles/tmux/.tmux.conf' | tee -a ${destfilepath} > /dev/null
  clprint "info" "Success to import configure to $destfilepath"
}

function import_configure() {
  local destfilepath=""
  local import_signal=""
  local hook_func=""

  if [[ $# -eq 3 ]]; then
    destfilepath="$1"
    import_signal="$2"
    hook_func="$3"
  else
    clprint "error" "parameter error: expect 3 parameters."
    return
  fi

  if [[ ! -e "${destfilepath}" ]]; then
    mkdir -p $(dirname ${destfilepath})
    echo '' >> ${destfilepath}
  elif [[ -d "${destfilepath}" ]]; then
    clprint "error" "The ${destfilepath} is directory."
    return
  fi

  if [[ "$(grep -c -- "$import_signal" < "$destfilepath")" == "0" ]]; then
    # preimport_* 函数自行导入 import signal
      [[ ! "$hook_func" =~ "preimport_" ]] && (echo '' | tee -a ${destfilepath} > /dev/null; echo "$import_signal" | tee -a ${destfilepath} > /dev/null)
    $hook_func "${destfilepath}" "${import_signal}"
    return 0
  fi

  return 2
}

#{{{> configure shell_config
function configure_shell_config() {
  local destfilepath=$1 config_file=$2 import_marker=$3
  local config_path="${PITHY_CONFIG_PATH}/$config_file"
  local relative_path="${config_path#"$HOME"/}"
  local shell_path='"$HOME/'"$relative_path"'"'
  local import_line="[[ -r $shell_path ]] && source $shell_path"

  if [[ ! -r "$config_path" ]]; then
    clprint "error" "Cannot read config file: $config_path"
    return
  fi

  if [[ -e "$destfilepath" || -L "$destfilepath" ]]; then
    if [[ ! -f "$destfilepath" || ! -r "$destfilepath" ]]; then
      clprint "error" "Cannot read $destfilepath as a regular file."
      return
    fi
    if grep -Fxq -- "$import_marker" "$destfilepath"; then
      return
    fi
  fi

  if ! printf '\n%s\n%s\n' "$import_marker" "$import_line" | tee -a "$destfilepath" > /dev/null; then
    clprint "error" "Cannot add the $config_file import to $destfilepath."
    return
  fi
  clprint "info" "Success to import configure to $destfilepath"
}
#<}}}

#{{{> link dotfiles
function link_dotfiles() {
  local dotfiles_path
  if ! dotfiles_path=$(realpath "$PWD/assets/dotfiles") || [[ ! -d "$dotfiles_path" ]]; then
    clprint "error" "Cannot resolve the dotfiles directory: $PWD/assets/dotfiles" >&2
    return 1
  fi

  if [[ -d "$PITHY_CONFIG_PATH" ]]; then
    if [[ -L "$PITHY_CONFIG_PATH" ]]; then
      unlink "$PITHY_CONFIG_PATH" || return
    else
      mv "$PITHY_CONFIG_PATH" "$PITHY_CONFIG_PATH.bak" || return
    fi
  elif [[ -e "$PITHY_CONFIG_PATH" ]]; then
    mv "$PITHY_CONFIG_PATH" "$PITHY_CONFIG_PATH.bak" || return
  fi

  if [[ ! -d "$HOME/.config" ]]; then
    mkdir -p "$HOME/.config" || return
  fi

  clprint "info" "Linking: $dotfiles_path -> $PITHY_CONFIG_PATH"
  ln -sf "$dotfiles_path" "$PITHY_CONFIG_PATH"
}
#<}}}

#{{{> config shell
function configure_shell() {
  local zsh_dir="${ZDOTDIR:-$HOME}"
  configure_shell_config "$zsh_dir/.zshenv" ".env_config" "# PITHY: import .env_config"
  configure_shell_config "$zsh_dir/.zshrc" ".shell_config" "# PITHY: import shell_config"
  configure_shell_config "$HOME/.bashrc" ".shell_config" "# PITHY: import shell_config"
}
#<}}}

function main() {
  import_configure "$HOME/.gitconfig" "# PITHY: import gitconfig" "preimport_gitconfig"
  import_configure "$HOME/.ssh/config" "# PITHY: import sshconfig" "preimport_sshconfig"
  if ! tmux_is_compatible tmux; then
    if tmux_is_compatible "$HOME/.local/bin/tmux"; then
      clprint warning 'Use the local tmux with: export PATH="$HOME/.local/bin:$PATH"'
    else
      clprint warning "The tmux config requires tmux $TMUX_MINIMUM+. Run \`make enhance\` to install or update it."
    fi
  fi
  import_configure "$HOME/.tmux.conf" "# PITHY: import tmux.conf" "import_tmux_conf"

  link_dotfiles || return
  configure_shell
}

main
