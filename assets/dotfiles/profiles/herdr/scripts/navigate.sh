#!/usr/bin/env bash
set -eu

# Herdr shell 命令提供 ACTIVE_PANE_ID, 插件读取 PANE_ID.
export HERDR_PANE_ID=${HERDR_ACTIVE_PANE_ID:?}
export HERDR_NAV_PASSTHROUGH_RE=''
case "$1" in
    up|down) HERDR_NAV_PASSTHROUGH_RE='^fzf$' ;;
esac
exec bash "$HOME/.config/herdr/vendor/vim-herdr-navigation/navigate.sh" "$1"
