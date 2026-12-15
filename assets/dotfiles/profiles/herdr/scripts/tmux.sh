#!/usr/bin/env bash
set -euo pipefail

herdr=${HERDR_BIN_PATH:?}
pane=${HERDR_ACTIVE_PANE_ID:?}

pane_count() {
    "$herdr" tab get "${HERDR_ACTIVE_TAB_ID:?}" | jq -er '(.result // .) | (.tab // .) | .pane_count'
}

foreground() {
    "$herdr" pane process-info --pane "$pane" |
        jq -r '(.result // .) | (.process_info // .) | .foreground_processes[].name'
}

split_right() {
    local ratio=0.5
    if [[ $(pane_count) == 1 ]]; then
        ratio=0.55
    fi
    exec "$herdr" pane split "$pane" --direction right --ratio "$ratio" --focus
}

status() {
    local programs name icon count suffix='' cwd=${HERDR_ACTIVE_PANE_CWD:-$PWD}
    programs=$(foreground) || programs=
    name=${programs%%$'\n'*}
    case "${name##*/}" in
        ''|ash|bash|csh|dash|fish|ksh|sh|tcsh|zsh|-bash|-zsh) icon='' ;;
        nvim) icon=' ' ;;
        vi|vim) icon=' ' ;;
        git|lazygit) icon=' ' ;;
        python|python3|python3.*) icon=' ' ;;
        node) icon=' ' ;;
        ranger|yazi) icon='󰇥 ' ;;
        btop|htop|top) icon=' ' ;;
        agy|aider|amp|claude|cline|codex|copilot|crush|cursor-agent|droid|gemini|goose|grok|kilo|kilocode|kimi|\
        kimi-code|kiro-cli|kiro-cli-chat|llm|ollama|opencode|openhands|pi|qwen|vibe) icon='󰙴 ' ;;
        *) icon="${name##*/}::" ;;
    esac
    count=$(pane_count) || count=1
    if (( count > 1 )); then
        suffix=$(printf '%s' "$count" | sed 'y/0123456789/⁰¹²³⁴⁵⁶⁷⁸⁹/')
    fi
    local directory=${cwd##*/}
    printf '%s%s%s' "$icon" "${directory:-/}" "$suffix" | tr -d '[:cntrl:]'
    printf '\n'
}

case "${1:-}" in
    split) split_right ;;
    status) status ;;
    *) exit 2 ;;
esac
