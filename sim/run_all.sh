#!/usr/bin/env bash
# 一键跑全部无画面测试：每个脚本在独立的 godot 进程里跑，统一输出 通过 / 失败 / 耗时。
#   sim/run_all.sh                 全部（test_* + smoke_* + sim_cli 确定性）
#   sim/run_all.sh -q              快速：只跑 test_*（约 1–2 分钟）
#   sim/run_all.sh -j 4            并行 4 个（默认 = CPU 核数，最多 4）
#   sim/run_all.sh tutorial m46    只跑名字里带这些词的
# 判定：退出码 0、输出里没有 SCRIPT ERROR 和 SAVE SCHEMA（存档结构检查，见 game/league/save_schema.gd）、没有以 FAIL 开头的行、没有 "RESULT FAIL"。完整日志在 $LOGDIR（默认 /tmp/neon_tests）。
# 环境变量：GODOT（godot 可执行文件，默认 godot），TIMEOUT（每个脚本的秒数上限，默认 600）。
set -u
cd "$(dirname "$0")/.."
GODOT=${GODOT:-godot}
TIMEOUT=${TIMEOUT:-600}
LOGDIR=${LOGDIR:-/tmp/neon_tests}
QUICK=0
JOBS=$(nproc 2>/dev/null || echo 2); [ "$JOBS" -gt 4 ] && JOBS=4
FILTERS=()
while [ $# -gt 0 ]; do
	case "$1" in
		-q) QUICK=1 ;;
		-j) shift; JOBS=$1 ;;
		*) FILTERS+=("$1") ;;
	esac
	shift
done
mkdir -p "$LOGDIR"; rm -rf "$LOGDIR"/*.log "$LOGDIR"/*.res "$LOGDIR"/home_*

# 项目要先导入一次（新克隆的仓库没有 .godot/），否则 preload 会报资源找不到
if [ ! -d .godot/imported ]; then
	echo "首次运行：导入资源…"
	"$GODOT" --headless --import >/dev/null 2>&1
fi

LIST=()
for f in sim/test_*.gd; do LIST+=("$f"); done
if [ "$QUICK" = 0 ]; then
	for f in sim/smoke_*.gd; do LIST+=("$f"); done
	LIST+=("sim/sim_cli.gd:--games 6 --check")
fi
SEL=()
for item in "${LIST[@]}"; do
	if [ ${#FILTERS[@]} -gt 0 ]; then
		keep=0; for w in "${FILTERS[@]}"; do [[ "$item" == *"$w"* ]] && keep=1; done
		[ $keep = 1 ] || continue
	fi
	SEL+=("$item")
done

run_one() {  # $1 = "sim/x.gd" 或 "sim/x.gd:参数"
	local item="$1" script="${1%%:*}" args=""
	[[ "$item" == *:* ]] && args="${item#*:}"
	local name; name=$(basename "$script" .gd); [ -n "$args" ] && name="${name}_check"
	local log="$LOGDIR/$name.log" t0 t1 code
	# 每个脚本用自己的 user:// 目录（存档、局外存档不互相踩；Linux 下 user:// 在 $XDG_DATA_HOME 里）
	export XDG_DATA_HOME="$LOGDIR/home_$name"; mkdir -p "$XDG_DATA_HOME"
	t0=$(date +%s)
	if [ -n "$args" ]; then
		timeout "$TIMEOUT" "$GODOT" --headless --script "res://$script" -- $args >"$log" 2>&1; code=$?
	else
		timeout "$TIMEOUT" "$GODOT" --headless --fixed-fps 60 --script "res://$script" >"$log" 2>&1; code=$?
	fi
	t1=$(date +%s)
	local why=""
	[ $code -eq 124 ] && why="超时(${TIMEOUT}s)"
	[ -z "$why" ] && [ $code -ne 0 ] && why="退出码 $code"
	[ -z "$why" ] && grep -q "SCRIPT ERROR" "$log" && why="SCRIPT ERROR"
	[ -z "$why" ] && grep -q "SAVE SCHEMA" "$log" && why="存档结构不符（SAVE SCHEMA）"
	[ -z "$why" ] && grep -qE "^FAIL\b|RESULT FAIL|^FAILS: [1-9]|^fails: [1-9]" "$log" && why="$(grep -cE '^FAIL\b' "$log") 项 FAIL"
	[ -z "$why" ] && [ -n "$args" ] && ! grep -q '"deterministic":true' "$log" && ! grep -q "DETERMINISM: OK" "$log" && why="确定性检查未通过"
	if [ -z "$why" ]; then printf "通过  %-28s %4ds\n" "$name" $((t1 - t0)); echo "$name ok" >"$LOGDIR/$name.res"
	else
		printf "失败  %-28s %4ds  %s  (日志 %s)\n" "$name" $((t1 - t0)) "$why" "$log"; echo "$name fail" >"$LOGDIR/$name.res"
		# 直接写出原因：GitHub 上不用下载日志也能看到
		grep -E '^FAIL|SCRIPT ERROR|SAVE SCHEMA|RESULT FAIL' "$log" | head -8 | cut -c1-400 | sed 's/^/        /'
	fi
}
export -f run_one; export GODOT TIMEOUT LOGDIR

START=$(date +%s)
echo "共 ${#SEL[@]} 个脚本，并行 $JOBS"
printf '%s\0' "${SEL[@]}" | xargs -0 -P "$JOBS" -I{} bash -c 'run_one "$1"' _ {}
PASS=$(grep -l " ok$" "$LOGDIR"/*.res 2>/dev/null | wc -l)
FAIL=$(grep -l " fail$" "$LOGDIR"/*.res 2>/dev/null | wc -l)
echo "----"
echo "通过 $PASS　失败 $FAIL　用时 $(( $(date +%s) - START )) 秒"
[ "$FAIL" -eq 0 ]
