#!/bin/bash
# 部署（拷贝文件）到 Mac 后运行一次：让 Godot 导入新增的图片/字体/音频，
# 否则新资源在「运行」时找不到（ResourceLoader.exists 为 false，头像等不显示）。
# 用法：tools/post_deploy_import.sh [项目目录] [Godot 可执行文件]
set -e
DIR="${1:-$(cd "$(dirname "$0")/.." && pwd)}"
GODOT="${2:-}"
if [ -z "$GODOT" ]; then
  for c in godot /Applications/Godot.app/Contents/MacOS/Godot /Applications/Godot_mono.app/Contents/MacOS/Godot; do
    if command -v "$c" >/dev/null 2>&1 || [ -x "$c" ]; then GODOT="$c"; break; fi
  done
fi
[ -n "$GODOT" ] || { echo "找不到 Godot，可作为第 2 个参数传入"; exit 1; }
"$GODOT" --headless --path "$DIR" --import 2>&1 | tail -5
echo "导入完成：$DIR"
