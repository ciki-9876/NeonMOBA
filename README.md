# NeonMOBA

## 测试

无画面测试一键运行（需要 Godot 4.7.2，`godot` 在 PATH 里；GitHub Actions 每次推送自动跑）：

```
sim/run_all.sh          # 全部 29 个脚本，约 2.5 分钟（2 核）
sim/run_all.sh -q       # 只跑 test_*，约 1.5 分钟
sim/run_all.sh tutorial m46   # 只跑名字里带这些词的
```

每个脚本在独立进程和独立的 user:// 目录里跑；判定：退出码 0、无 SCRIPT ERROR、无 FAIL 行。日志在 `/tmp/neon_tests/`。

