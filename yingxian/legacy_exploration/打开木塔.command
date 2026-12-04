#!/bin/zsh
set -e
BASE="$(cd "$(dirname "$0")" && pwd)"
if [[ -n "${GODOT_BIN:-}" && -x "$GODOT_BIN" ]]; then
  ENGINE="$GODOT_BIN"
elif [[ -x "$BASE/../../work/tools/godot/Godot.app/Contents/MacOS/Godot" ]]; then
  ENGINE="$BASE/../../work/tools/godot/Godot.app/Contents/MacOS/Godot"
elif [[ -x /Applications/Godot.app/Contents/MacOS/Godot ]]; then
  ENGINE=/Applications/Godot.app/Contents/MacOS/Godot
elif command -v godot >/dev/null 2>&1; then
  ENGINE="$(command -v godot)"
else
  echo '请安装 Godot 4.5+，导入 godot/project.godot；或设置 GODOT_BIN 为 Godot 可执行文件路径。'
  read -r
  exit 1
fi
mkdir -p "$BASE/godot/.godot/runtime_logs"
"$ENGINE" --headless --editor --path "$BASE/godot" --import --log-file "$BASE/godot/.godot/runtime_logs/import.log"
exec "$ENGINE" --path "$BASE/godot" --log-file "$BASE/godot/.godot/runtime_logs/explore.log"
