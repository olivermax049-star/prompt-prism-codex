#!/bin/bash
set -euo pipefail
source "$(dirname "$0")/scripts/common.sh"
find_codex_cli
echo "Remove $PLUGIN_ID and its local marketplace? / 卸载词简插件及对应本地来源？"
echo "Codex settings / 配置目录：${CODEX_HOME:-$HOME/.codex}"
confirm_action
marketplace_state
if [[ "$REGISTERED" == no ]]; then echo "Nothing to remove. / 未发现该本地来源。"; exit 0; fi
installed="$("$CODEX" plugin list --marketplace "$MARKET" --json)"
if [[ "$(printf '%s' "$installed" | prism_field installed.0.pluginId || true)" == "$PLUGIN_ID" ]]; then
    "$CODEX" plugin remove "$PLUGIN_ID" --json >/dev/null
fi
"$CODEX" plugin marketplace remove "$MARKET" --json >/dev/null
echo "Removed. / 已移除插件及其本地来源。"
