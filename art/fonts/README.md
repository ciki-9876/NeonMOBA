# 内置字体

- `RHRounded-Medium-subset.ttf`（正文 12–20）、`RHRounded-Heavy-subset.ttf`（标题 24、大数字 36、主按钮）：资源圆体 Resource Han Rounded CN v0.990
  （CyanoHao，基于思源黑体，SIL OFL 1.1，许可全文见 `RHRounded-OFL.txt`）。2026-12-21 起替换像素字体，配合 3D 玩具风格。
- `NotoSansSC-Medium-subset.otf`：Noto Sans CJK SC Medium 的子集（SIL OFL 1.1），现在只作为缺字时的后备。

字符集 = GB2312 全部字符 ∪ 仓库内 .gd 出现过的字符 ∪ ASCII 与常用符号。文本里加了字库没有的字时重新裁剪：
下载 GitHub release `CyanoHao/Resource-Han-Rounded` 的 `RHR-CN-0.990.7z`，解压后运行 `python3 tools/gen_fonts.py <解压目录>`，再 `godot --headless --import`。
