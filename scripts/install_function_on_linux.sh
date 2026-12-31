#!/usr/bin/env bash

source "$PWD/scripts/prints.sh" || return 1
source "$PWD/scripts/install_function_on_ubuntu.sh" || return 1
source "$PWD/scripts/install_function_on_archlinux.sh" || return 1
source "$PWD/scripts/install_function_on_fedora.sh" || return 1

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

