#!/bin/bash
# 平面素材重新生成：把 toy/ 里的 3D 模型渲染成头像、英雄图、图标、过场图和基地图，写回 art/m3 和 art/toy。
#   icons = 符文、日程、状态、应用；icons2 = 装备和技能（内容写在 tools/icon_specs.py，合成用 tools/gen_icons.py）
#   tools/render_art.sh [faces|heroes|icons|icons2|scenes|maps ...]      （不带参数 = 全部；需要能用 Vulkan 的机器，没有显示器时用 xvfb-run）
cd "$(dirname "$0")/.." || exit 1
SETS="${*:-faces heroes icons icons2 scenes}"; OUT=$(mktemp -d); RUN=""
[ -z "$DISPLAY" ] && [ "$(uname)" = Linux ] && RUN="xvfb-run -a -s '-screen 0 320x240x24'"
[[ " $SETS " == *" icons2 "* ]] && python3 tools/gen_icons.py specs
for s in $SETS; do
  [ "$s" = maps ] && continue
  eval $RUN ${GODOT:-godot} --rendering-driver vulkan --audio-driver Dummy --fixed-fps 60 --path . --script res://toy/render.gd -- --set $s --out "$OUT/$s" | grep -E "ERROR|done"
done
mkdir -p art/m3 art/toy
[ -d "$OUT/scenes" ] && python3 tools/art_layers.py "$OUT/scenes"
for s in faces scenes; do [ -d "$OUT/$s" ] && cp "$OUT/$s"/*.png art/m3/; done
if [ -z "$*" ] || [[ " $* " == *" maps "* ]]; then
  eval $RUN ${GODOT:-godot} --rendering-driver vulkan --audio-driver Dummy --fixed-fps 60 --path . --script res://toy/shot_maps.gd -- --out "$OUT/maps" | grep -E "ERROR|^ok"
  eval $RUN ${GODOT:-godot} --rendering-driver vulkan --audio-driver Dummy --fixed-fps 60 --path . --script res://toy/shot_maps.gd -- --fine --out "$OUT/maps" | grep -E "ERROR|^ok"
  cp "$OUT/maps"/*.png art/toy/
fi
for s in heroes icons; do [ -d "$OUT/$s/toy" ] && cp "$OUT/$s/toy"/*.png art/toy/; [ -d "$OUT/$s/m3" ] && cp "$OUT/$s/m3"/*.png art/m3/; done
[ -d "$OUT/icons2" ] && python3 tools/gen_icons.py compose "$OUT/icons2"
echo "素材已写回；打开一次 Godot 编辑器（或 tools/post_deploy_import.sh）完成导入"
