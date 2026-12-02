# 内置字体

`NotoSansSC-Medium-subset.otf`：Noto Sans CJK SC Medium 的子集（GB2312 全部汉字与符号 + 项目 .gd / docs 中出现过的字符 + ASCII）。
许可：SIL Open Font License 1.1（Google / Adobe）。可自由内置、再分发。

重新生成：新增文本含字库里没有的字时，用 fontTools 的 pyftsubset 重新裁剪
（字符集 = GB2312 ∪ 仓库内所有非 ASCII 字符），命令见 docs/design/试玩反馈_2026-12-01.md 第五节。
