#!/usr/bin/env bash

source ${PWD}/scripts/prints.sh
source ${PWD}/scripts/install_function_on_ubuntu.sh
source ${PWD}/scripts/install_function_on_archlinux.sh
source ${PWD}/scripts/install_function_on_fedora.sh

# {{{>安装linux平台字体
function install_fonts_on_linux() {
  if [[ ! -e "./assets/remote/font/fonts.tar.gz" ]]; then
    clprint "warning" "The fonts.tar.gz file does not exist. Cancel font installation..."
    return
  fi
  # echo -e "\033[32m==> Installing fonts...\033[0m"
  clprint "info" "Installing fonts..."
  if ! mkdir -p ~/.local/share/fonts; then
    clprint "error" "Could not create the font directory."
    return
  fi

  # 解压fonts
  if ! tar -zxvf ./assets/remote/font/fonts.tar.gz -C ./; then
    clprint "error" "Font archive extraction failed."
    return
  fi

  # Droid Sans Mono Nerd Font
  rm -rf ~/.local/share/fonts/droid_sans_mono
  cp -rf ./fonts/droid_sans_mono ~/.local/share/fonts
  # MesloLGS
  rm -rf ~/.local/share/fonts/meslolgs
  cp -rf ./fonts/meslolgs ~/.local/share/fonts

  # JetBrainsMono
  rm -rf ~/.local/share/fonts/jetbrainsmono
  cp -rf ./fonts/jetbrainsmono ~/.local/share/fonts

  # 删除fonts
  rm -rf ./fonts

  if command -v fc-cache >/dev/null 2>&1; then
    fc-cache -vf ~/.local/share/fonts || clprint "error" "Font cache refresh failed."
  else
    clprint "warning" "Fonts copied, but fc-cache is unavailable. Install fontconfig to refresh the font cache."
  fi
}
# <}}}

# {{{> 在linux平上台安装vimart
function install_vimart_on_linux() {
  distro=`get_linux_distro`
  echo "Linux distro: "${distro}

  if [[ ${distro} == "Ubuntu" ]]; then
    install_vimart_on_ubuntu
  elif [[ ${distro} == "Deepin" ]]; then
    echo "not support ${distro}"
  elif [[ ${distro} == "LinuxMint" ]]; then
    echo "not support ${distro}"
  elif [[ ${distro} == "elementaryOS" ]]; then
    echo "not support ${distro}"
  elif [[ ${distro} == "Debian" ]]; then
    echo "not support ${distro}"
  elif [[ ${distro} == "Raspbian" ]]; then
    echo "not support ${distro}"
  elif [[ ${distro} == "UOS" ]]; then
    echo "not support ${distro}"
  elif [[ ${distro} == "Kali" ]]; then
    echo "not support ${distro}"
  elif [[ ${distro} == "Parrot" ]]; then
    echo "not support ${distro}"
  elif [[ ${distro} == "CentOS" ]]; then
    echo "not support ${distro}"
  elif [[ ${distro} == "fedora" ]]; then
    install_vimart_on_fedora
  elif [[ ${distro} == "openSUSE" ]]; then
    echo "not support ${distro}"
  elif [[ ${distro} == "ArchLinux" ]]; then
    # echo "not support ${distro}"
    install_vimart_on_archlinux
  elif [[ ${distro} == "ManjaroLinux" ]]; then
    # echo "not support ${distro}"
    install_vimart_on_archlinux
  elif [[ ${distro} == "Gentoo" ]]; then
    echo "not support ${distro}"
  elif [[ ${distro} == "Alpine" ]]; then
    echo "not support ${distro}"
  else
    echo "Not support linux distro: "${distro}
  fi
}
# <}}}

