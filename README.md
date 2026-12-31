# NeonMOBA

类 MOBA 体验的电竞经营 + 3V3 对战游戏（Godot 4.7.2）。**要加入开发，先读 [CONTRIBUTING.md](CONTRIBUTING.md)。**

## 测试

无画面测试一键运行（需要 Godot 4.7.2，`godot` 在 PATH 里；GitHub Actions 每次推送自动跑）：

```
sim/run_all.sh          # 全部脚本（test_*、smoke_*、确定性检查），约 9 分钟（2 核）
sim/run_all.sh -q       # 只跑 test_*，约 1.5 分钟
sim/run_all.sh tutorial m46   # 只跑名字里带这些词的
```

每个脚本在独立进程和独立的 user:// 目录里跑；判定：退出码 0、无 SCRIPT ERROR、无存档结构错误（SAVE SCHEMA）、无 FAIL 行。日志在 `/tmp/neon_tests/`。

## 批量模拟（平衡和校准）

```
python3 tools/simpar.py -n 200 -- --mirror --attr_a 13 --attr_b 11      # 并行跑 200 张，输出胜率和 95% 置信区间
python3 tools/simpar.py -n 120 --rows r.jsonl -- --mirror --set_a awareness=19   # 另存每局明细
python3 tools/run_curves.py 200                                          # 能力曲线、单项能力、熟练度
python3 tools/counter_test.py -n 200 --only P6,P1                        # 英雄对位的 2×2 对照（D36），每组约 15 分钟
```

`--` 后面是 `sim/sim_cli.gd` 的参数（见文件开头说明）。同一批种子不管开几个进程结果都一样。

