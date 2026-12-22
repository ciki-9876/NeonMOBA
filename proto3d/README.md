# 3D 玩具风原型（分支 `proto/3d-toy`）

2026-12-21 的美术样张原型。**只换显示层**：对局规则、AI、数值、界面都是 main 里的原样代码。模型全部由 GDScript 生成，没有外部素材。

## 亲手打一局

用 Godot 4.7 打开项目，运行场景 `res://proto3d/play3d.tscn` → 自由对战。键位和正式版一样（WASD、鼠标、右键、Q/E/R）。

- 有模型的英雄：烬星、重锚、星语、绯刃、霜铠、圣光。其他英雄用按职业区分的替身。
- 像素化版本：启动前设环境变量 `PV_PIX=3`（3D 画面按 1/3 分辨率渲染，再放大成像素）。

## 出样张

图片写到 `$PROTO_OUT`（没设就写到 `user://proto3d`）。

```
godot --path . --script res://proto3d/run_match.gd -- --view 3d --seed 13 --times 118.9     # 同一场对局的某个时刻；--view 2d 是现在的画面
godot --path . --script res://proto3d/run_match.gd -- --view 3d --seed 13 --clip 116.6,124.2,30   # 录一段（逐帧 jpg）
godot --path . --script res://proto3d/shot_cafe.gd -- wide      # 星火网咖：wide / close / night
godot --path . --script res://proto3d/portraits.gd              # 四个人 × 四种表情
godot --path . --script res://proto3d/test_heroes.gd            # 六个英雄
godot --path . --script res://proto3d/ui_team.gd                # 战队页示意（先出上面两组图）
godot --path . --script res://proto3d/test_aim.gd               # 鼠标瞄准换算的误差检查
```

## 文件

| 文件 | 作用 |
|---|---|
| `kit.gd` | 建模工具：圆角块、放样、旋转体、拉伸多边形、晶体；卡通着色和描边材质 |
| `people.gd` | 参数化的人物：发型、衣服、体型、8 种表情 |
| `heroes.gd` | 6 个英雄和替身 |
| `view3d.gd` | 3D 对战视图，继承 `view/presenter.gd`，读同一份对局状态 |
| `input3d.gd` | 把鼠标位置换算到 3D 地面 |
| `cafe.gd` | 星火网咖场景 |

## 还没有的

12 个英雄的模型、各技能的专属特效、受击和倒地动作、场馆的灯光变化、真机帧率测试。场景里 143 次绘制调用、约 70 万个三角形，大头是观众席，可以再减。
