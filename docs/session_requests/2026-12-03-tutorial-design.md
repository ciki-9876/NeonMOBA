# 2026-12-03 新手流程设计（前世 · 开端）

需求原文（第一段的提出见 `2026-12-03-acceptance-fixes.md`）：

> 如果按你的设计，教学部分包含哪些剧情流程

> 学长的名字、江驰的大学和隔壁学校的名字。——你自己定
> 第 1 幕江驰用哪个英雄。——按你的建议来
> 每一场对战都能跳过，跳过时按「赢」的走向继续
> 上一轮的三个问题也按你的建议设计

设计：`docs/design/新手流程设计.md`。

> 开工，先做全部台词

台词：`game/story/tutorial_db.gd`，审稿稿 `docs/design/新手流程台词.md`。

> 继续第 2 步

接线：`ui/tutorial_ui.gd`、`ui/tutorial_draft.gd`、`game/story/tutorial.gd`、`game/story/hints.gd`；实施记录见设计文档第十三节。

> 继续 3、4 步

美术：`tools/gen_m3_art.py --tutorial`（3 插图 + 3 头像）；难度：`sim/calib_tutorial.gd`、`foe_hp`（`game/rounds.gd`、`game/match.gd`、`tutorial_db.MATCHES`）；记录见设计文档第十三节。

> 克制提示可以改成不下断言的措辞。

改动：`game/story/tutorial_db.gd`（COUNTERS 说明、禁选提示、第 4 幕台词）、`ui/tutorial_draft.gd`（对位提示文案）。

> 克制提示可以改成不下断言的措辞。接下来你回顾一下整个项目……从工程架构、系统设计、游戏乐趣三个方面，你的评价以及建议

回顾：`docs/design/项目回顾_2026-12-03.md`。

> 本次复盘你最后提出的建议都落到待决策事项，其中「一键跑全部测试 + 自动集成，顺手清理目录」现在就开始做

实现：`sim/run_all.sh`、`.github/workflows/tests.yml`、目录清理；建议登记为 D34–D40，完成项记为 R1。

> 做 D37 并行模拟器和 D32 能力曲线。同时现有最新代码需要 git push，我让同事也来玩

实现：`tools/simpar.py`、`sim_cli --sens`、`hero_ai.gd`（意识守点、躲避上限）、新手局 `foe_hp` 重新校准；记录见 `核心对战规则与选手属性设计.md`（D32 复核）。

> D36 和 D41 开始做

实现：`tools/counter_test.py`（对位 2×2 对照）；`hero.gd`（硬控、拉拽、击退打断蓄力）、`kit_data.gd`（技能推断新增「能打断」）、`hero_ai.gd`（主动打断、反应 / 决断 / 配合以 11 为中心的陡化、心态压力局面扩大）、`game/profiles.gd`（灵敏度 0.30、生疏 / 熟悉 84 / 92%）、`tutorial_db.COUNTERS`（只保留实测成立的对位）、`ui/tutorial_draft.gd`（文案）。记录见 `英雄设计体系_3C.md` 七（四）、`核心对战规则与选手属性设计.md`（D41）。

> 我想你先把主菜单功能做了，当前游戏主菜单还是实验 demo 版本，不是一个属于该游戏的正常菜单功能、样式和布局，至少要包含开始新游戏、继续游戏、设置、图鉴等功能（更多功能你自己设计并补充）。然后我才能开新档来试玩冲刺

实现：`ui/main_menu.gd`、`ui/menu_page.gd`、`ui/codex.gd`、`ui/settings_page.gd`、`ui/help_page.gd`、`game/settings.gd`；`ui/menus.gd`、`ui/league_ui.gd`（继续 / 新游戏 / 记忆空间入口）、`input/player_input.gd`；设计见 `主菜单设计.md`

## 2026-12-18 · 完成「现在可以开发的 11 项」

> 先把现在可以开发的 11 项任务完成

（11 项指 2026-12-18 盘点里列出的：D31、D42、D43、D35、D18 + D39、D38-F2、D38-F3、D38-F4、D22、D40 第一部分、D44 + D45。）
结果见各设计文档的对应章节和 `待决策事项.md`。

## 2026-12-21 · 玩家视角评估（目标、战斗、养成、美术、其他）

> 从玩家视角评估游戏当前各方面体验及玩法完整性：
> 1. 一个新玩家进来是否有明确的目标以及达成目标的方式，这个目标是否能在玩家耐心耗尽前达成并产生新的钩子？
> 2. 战斗本身的体验是否足够有趣、精彩？
> 3. 队伍养成的理解门槛是否足够低，而养成深度与广度是否足够高
> 4. 整体的美术效果是否满足你最大能力所能做到的程度？是否有你更擅长的风格来重构整个游戏的美术风格？
> 5. 其他你认为游戏明显值得去做、迭代的部分

结果：`docs/design/玩家视角评估_2026-12-21.md`，样张在 `docs/design/art_review/评估_*`；3D 玩具风原型在分支 `proto/3d-toy`；评估脚本 `sim/pv_*.gd`、`tools/pv_*.py`。没有改游戏代码。
