#!/bin/bash
set -euo pipefail
source "$(dirname "$0")/scripts/common.sh"
[[ -x "$EXE" && -s "$ROOT/.agents/plugins/marketplace.json" ]] || fail "Extract the full ZIP, or build from source. / 请解压完整插件包，源码版先执行 build.command。"
/usr/bin/codesign --verify --strict --all-architectures "$EXE"
find_codex_cli
echo "Install Prompt Prism · 词简 ($PLUGIN_ID)"
echo "Local source / 本地目录：$ROOT"
echo "Codex settings / 配置目录：${CODEX_HOME:-$HOME/.codex}"
echo "Keep this folder in place. / 安装后请保留此文件夹。"
confirm_action
marketplace_state
"$CODEX" plugin marketplace add "$ROOT" --json >/dev/null
"$CODEX" plugin add "$PLUGIN_ID" --json >/dev/null
installed="$("$CODEX" plugin list --marketplace "$MARKET" --json)"
[[ "$(printf '%s' "$installed" | prism_field installed.0.pluginId)" == "$PLUGIN_ID" ]] || fail "Install check failed. / 未找到已安装的插件。"
[[ "$(printf '%s' "$installed" | prism_field installed.0.enabled)" == true ]] || fail "Installed but disabled. / 已安装，请在插件设置中启用。"
echo 'Installed. Start a new Codex chat and type $prompt-prism:refine or $prompt-prism:keywords'
echo '安装成功。请在 Codex 新对话里输入以上命令并附原文。若未显示，请重启客户端。'
