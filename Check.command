#!/bin/bash
set -euo pipefail
source "$(dirname "$0")/scripts/common.sh"
find_codex_cli check
command -v python3 >/dev/null || fail "Install Python 3.9 or newer to run tests. / 自检需要 Python 3.9 或更新版本。"
echo "Testing in a temporary Codex home. / 在临时配置目录中自检。"
exec python3 -I "$ROOT/tests/test_plugin.py" "$CODEX" "$@"
