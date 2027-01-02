# 加入 NeonMOBA 开发

给准备接手一块工作的开发者（人或 Agent）。代码分层和模块说明见 [docs/架构说明.md](docs/架构说明.md)，最新设计见 [docs/design/](docs/design/README.md)。
判断依据和完整评估见 [模块标准化评估](docs/design/模块标准化评估_2026-12-30.md)。

## 一、跑起来

1. 安装 Godot 4.7.2，让 `godot` 命令可用。
2. 克隆本仓库（完整检出约 530 MB）。
3. `godot --headless --import`（首次约 1.5 分钟）。
4. `sim/run_all.sh -q` 快速检查；提交前跑 `sim/run_all.sh` 全部。
5. 用编辑器运行项目，右上角「GM」可以直接跳到任意对局、剧情和生涯时刻，不会碰到自己的存档。

## 二、代码分层和规矩

| 层 | 目录 | 规矩 |
|---|---|---|
| 对战模拟 | `game/match.gd`、`game/rounds.gd`、根目录的 `hero*.gd`、`kit_*.gd`、`team_ai.gd` | 不读画面和界面；玩法随机只用 `g.rng` |
| 经营层 | `game/league/` | 纯数据，能无画面运行；新存档键在 `save_schema.gd` 登记 |
| 剧情 | `game/story/` | 只用 `rules.gd` 里有的条件和效果 |
| 画面 | `view/`、`toy/` | 只读对局状态；随机用 `vw.rng` |
| 界面 | `ui/` | 通过 `game/league/` 的函数改数据；颜色用 `ui/kit/tok.gd` |
| 测试与工具 | `sim/`、`tools/` | 新功能配一个测试 |

## 三、现在可以照着扩展的模块

| 要做什么 | 改哪里 | 先读 | 跑什么测试 |
|---|---|---|---|
| 新英雄（玩法） | `heroes_db.gd`、`game/builds.gd`、`game/runes_db.gd`（招牌能力）、`game/league/draft.gd`（`HERO_PRIOR`，没测过填 0.0） | [新英雄制作规范](docs/新英雄制作规范.md)、[英雄设计体系](docs/design/英雄设计体系_3C.md) | `test_growth`、`test_items`、`test_preview`、`test_hit`、`sim_cli` |
| 长局地图（给现有玩法加图） | `game/maps.gd`、`tools/hero3d/floor_long.py` 生成地面 | [地图制作规范](docs/地图制作规范.md) | `test_maps`（加 `--play 10`）、`smoke_gm` |
| 新玩法（要先有用户确认的设计案） | `game/objectives/`、`view/modes/` | [地图制作规范](docs/地图制作规范.md)、[四种玩法设计案](docs/design/四种玩法设计案.md) | 同上，另写一个 `test_<玩法>` |
| 装备 | `tools/gen_items.py`（不要手改 `items_db.gd`） | [装备分叉升级](docs/design/装备分叉升级.md) | `test_items`、`test_growth` |
| 符文 | `game/runes_db.gd`（`RUNES` 和 `POOL`） | [养成重做](docs/design/养成重做.md) | `test_growth` |
| 角色、战队 | `game/league/cast_db.gd` | [角色设计规范](docs/design/角色设计规范.md)、[台词风格方案](docs/design/台词风格方案.md) | `test_cast` |
| 周末卡、网咖小事 | `game/story/weekend_db.gd`、`game/league/cafe_db.gd` | [周末事件设计](docs/design/周末事件设计.md) | `test_cast`、`test_m3`、`test_cafe` |
| 剧情现场戏 | `game/story/plays/*.txt`，机位 `ui/story/shots.gd`，人物和动作 `ui/story/cast.gd`，地点 `ui/story/sets.gd` | [剧情演绎制作规范](docs/design/剧情演绎制作规范.md)、[剧本格式](docs/design/剧本格式.md) 第七节、[台词风格方案](docs/design/台词风格方案.md) | `test_plays`，再用 `sim/play_rec.gd` 逐个机位看图 |
| 存档新键 | `game/league/save_schema.gd` | [存档结构](docs/design/存档结构.md) | `test_save_schema` |
| 待真人试的功能 | `game/gm_checks.gd` 的 `LIST` | [架构说明](docs/架构说明.md)「GM 测试台」 | `smoke_gm` |

注意：

- **新英雄的表现部分还没有写成规范。** `test_growth` 会点名缺哪些图、骨骼模型（`toy/rig.gd` 的 `DEF` 和 `art/hero3d/`）；`test_fx` 会点名缺的配色、音效和专属特效。现行做法见 [美术样片](docs/design/美术样片.md)。建模脚本 `tools/hero3d/kit.py` 要用仓库外的 KayKit 骨骼文件，用环境变量 `KAYKIT` 指过去。
- 缺图时界面显示占位图 `art/ui/missing.png`，不会报错；占位图不能当成品提交。
- **英雄数值不要现在定死**：赛制改长以后血量、冷却和经济都要重新校准。

## 四、哪些模块先别照着扩展

这几块已经决定要重做，或者还在频繁改。要动之前先问任务分配人。

| 模块 | 原因 | 看哪份文档 |
|---|---|---|
| 赛制、回合经济、旧的六张图 | 已定：取消小回合，一局 = 一张图约 5–6 分钟，BO3、总决赛 BO5。五张长局地图已验收，只在 GM 测试台；生涯里还是旧赛制 | [长局与新地图设计案](docs/design/长局与新地图设计案.md)、[荒野乱斗模式调研](docs/design/荒野乱斗模式调研与借鉴.md) |
| 剧情播放器和生涯接入 | `ui/story/play.gd` 由剧情开发会话一个人改；剧本还不能从生涯里触发，手机和大屏页面还写死在代码里。**写新戏、补机位、做人物和地点可以做，见第三节** | [剧情演绎制作规范](docs/design/剧情演绎制作规范.md) 第六节 |
| 新手流程 | 剧情部分已换成新开篇；`tutorial*.gd` 里还留着教学提示、选拔赛、简化禁选，等对战接进开篇时一起搬 | [开篇流程案](docs/design/开篇流程案.md)、[开篇分镜](docs/design/开篇分镜_校际赛.md) |
| 对战 AI | 「战术」待做 | [待决策事项](docs/design/待决策事项.md) D70 |
| 可走动的网咖 | 刚做完，未实机验收 | [可走动的网吧](docs/design/可走动的网吧.md) |

下面这些大文件改动很密，同一时间只让一个人改：`view/view3d.gd`、`game/match.gd`、`ui/hud.gd`、`view/presenter.gd`、`ui/broadcast.gd`、`ui/league_ui.gd`。

剧情分工：剧情、设定和台词由「剧情专项」会话写；演出方式和代码由开发会话做。

## 五、几个人同时开发时

- 从最新的 `main` 拉分支做事，做完合回 `main`；合并前先拉最新的 `main`，再跑一遍全部测试。
- 开工前看一眼 [待决策事项](docs/design/待决策事项.md)，确认没有正在改同一块的事项。
- 涉及竞技经营、战术、养成、赛事、转会或剧情联动的工作，先阅读 [竞技经营体验迭代](docs/design/竞技经营体验迭代.md)：七项共用体验目标、当前基线、依赖与验收。不把尚未验收的 R7 候选算作已合入能力，不在训练中擅自扩大任务范围。
- 设计文档同时在仓库 `docs/design/` 和 claude.ai 的 NeonMOBA 项目里。改了设计或新写了文档，两边一起更新，同一次提交里改仓库这份。

## 六、提交前检查

- [ ] `sim/run_all.sh` 全部通过
- [ ] 新存档键已登记，含义写进 [存档结构](docs/design/存档结构.md)
- [ ] 需要亲手试的功能已加进 `game/gm_checks.gd`
- [ ] 改了玩法：按 [协作说明](docs/协作说明.md) 把需求原话存进 `docs/session_requests/`
- [ ] 改了设计：同一次提交更新 `docs/design/`
- [ ] 改英雄、对战规则、对战场景后不做平衡和 AI 测试，等改动验收后、用户要求时再做
- [ ] 提交说明写清已测什么、没测什么
