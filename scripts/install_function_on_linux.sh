#!/usr/bin/env bash

source ${PWD}/scripts/prints.sh
source ${PWD}/scripts/install_function_on_ubuntu.sh
source ${PWD}/scripts/install_function_on_archlinux.sh
source ${PWD}/scripts/install_function_on_fedora.sh

# {{{>安装linux平台字体
function install_fonts_on_linux() {
  if [[ ! -r "./assets/remote/font/fonts.tar.gz" ]]; then
    clprint "warning" "fonts.tar.gz is missing or unreadable. Skipping font installation."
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
  clprint "info" "Linux distro: ${distro}"

  if [[ ${distro} == "Ubuntu" ]]; then
    install_vimart_on_ubuntu
  elif [[ ${distro} == "Deepin" ]]; then
    clprint "warning" "Unsupported Linux distro: ${distro}"
  elif [[ ${distro} == "LinuxMint" ]]; then
    clprint "warning" "Unsupported Linux distro: ${distro}"
  elif [[ ${distro} == "elementaryOS" ]]; then
    clprint "warning" "Unsupported Linux distro: ${distro}"
  elif [[ ${distro} == "Debian" ]]; then
    clprint "warning" "Unsupported Linux distro: ${distro}"
  elif [[ ${distro} == "Raspbian" ]]; then
    clprint "warning" "Unsupported Linux distro: ${distro}"
  elif [[ ${distro} == "UOS" ]]; then
    clprint "warning" "Unsupported Linux distro: ${distro}"
  elif [[ ${distro} == "Kali" ]]; then
    clprint "warning" "Unsupported Linux distro: ${distro}"
  elif [[ ${distro} == "Parrot" ]]; then
    clprint "warning" "Unsupported Linux distro: ${distro}"
  elif [[ ${distro} == "CentOS" ]]; then
    clprint "warning" "Unsupported Linux distro: ${distro}"
  elif [[ ${distro} == "fedora" ]]; then
    install_vimart_on_fedora
  elif [[ ${distro} == "openSUSE" ]]; then
    clprint "warning" "Unsupported Linux distro: ${distro}"
  elif [[ ${distro} == "ArchLinux" ]]; then
    install_vimart_on_archlinux
  elif [[ ${distro} == "ManjaroLinux" ]]; then
    install_vimart_on_archlinux
  elif [[ ${distro} == "Gentoo" ]]; then
    clprint "warning" "Unsupported Linux distro: ${distro}"
  elif [[ ${distro} == "Alpine" ]]; then
    clprint "warning" "Unsupported Linux distro: ${distro}"
  else
    clprint "warning" "Unsupported Linux distro: ${distro}"
  fi
}
# <}}}

