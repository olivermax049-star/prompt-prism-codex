#!/bin/bash
# Call from one of the launchers at the root of this package.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")" && pwd -P)"
PLUGIN_ID="prompt-prism@prompt-prism-local"
MARKET="prompt-prism-local"
EXE="$ROOT/plugins/prompt-prism/bin/prism-mcp"
fail() { echo "$*" >&2; exit 1; }
find_codex_cli() {
    local path
    for path in "$(command -v codex || true)" \
        "/Applications/ChatGPT.app/Contents/Resources/codex-cli/CodexCLI.app/Contents/MacOS/codex" \
        "/Applications/Codex.app/Contents/Resources/codex" \
        /opt/homebrew/bin/codex /usr/local/bin/codex; do
        if [[ -n "$path" && -x "$path" && -f "$path" ]]; then
            CODEX="$path"
            break
        fi
    done
    [[ -n "${CODEX:-}" ]] || fail "Codex CLI not found. / 请先安装支持插件的 Codex CLI。"
    # Check.command probes the CLI inside the temporary test profile.
    if [[ "${1:-}" == "check" ]]; then return 0; fi
    "$CODEX" plugin add --help >/dev/null 2>&1 || fail "Update Codex CLI for plugin support. / 请升级 Codex CLI。"
}
prism_field() {
    /usr/bin/plutil -extract "$1" raw -o - - 2>/dev/null
}
marketplace_state() {
    local json name path idx=0
    json="$("$CODEX" plugin marketplace list --json)"
    printf '%s' "$json" | /usr/bin/plutil -extract marketplaces json -o - - >/dev/null || fail "Cannot verify marketplaces. / 无法核对插件来源。"
    REGISTERED=no
    while name="$(printf '%s' "$json" | prism_field "marketplaces.$idx.name")"; do
        if [[ "$name" == "$MARKET" ]]; then
            path="$(printf '%s' "$json" | prism_field "marketplaces.$idx.root")"
            if [[ "$path" != "$ROOT" ]]; then
                fail "A different folder already provides $MARKET. / 同名来源已存在，请先从原目录卸载： $path"
            fi
            REGISTERED=yes
            break
        fi
        idx=$((idx + 1))
    done
}
confirm_action() {
    printf 'Type y to proceed. Press Return to cancel. / 输入 y 继续，直接回车取消 > '
    read -r response || exit 0
    [[ "$response" == "y" || "$response" == "Y" ]] || { echo "Canceled / 已取消"; exit 0; }
}
