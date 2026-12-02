# 内置字体

`NotoSansSC-Medium-subset.otf`：Noto Sans CJK SC Medium 的子集（GB2312 全部汉字与符号 + 项目 .gd / docs 中出现过的字符 + ASCII）。
许可：SIL Open Font License 1.1（Google / Adobe）。可自由内置、再分发。

重新生成：新增文本含字库里没有的字时，用 fontTools 的 pyftsubset 重新裁剪
（字符集 = GB2312 ∪ 仓库内所有非 ASCII 字符），命令见 docs/design/试玩反馈_2026-12-01.md 第五节。

## FusionPixel-12-sc-subset.otf

缝合像素字体（Fusion Pixel Font）12px 比例宽度简体版，v2026.11.10，TakWolf，许可 SIL OFL 1.1（`FusionPixel-OFL.txt`）。
字符集与上面的 Noto 子集相同（GB2312 + 仓库内所有非 ASCII 字符 + ASCII）。只用于「标题 24 / 大数字 36」两档，字号必须是 12 的倍数。
导入设置已改为 antialiasing=0、hinting=0、subpixel_positioning=0（像素字体必须关闭，否则边缘发虚）。
获取方式：GitHub release `TakWolf/fusion-pixel-font` 的 `fusion-pixel-font-12px-proportional-otf-*.zip`，取 `zh_hans` 那个，再用 pyftsubset 裁剪。
