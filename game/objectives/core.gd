extends "res://game/objectives/objective.gd"
## 占领核心: the core in the middle opens after UNLOCK s. A side that stands in it alone fills its bar; a full bar wins the
## round. From OVERTIME_AT the bars fill twice as fast.

const UNLOCK := 5.0              # D47: 10 -> 5
const R := 230.0
const CAPTURE_TIME := 6.5        # seconds of uncontested presence to fill the bar. D31 (2026-12-18): 8 -> 4.5; D47 (2026-12-21): 4.5 -> 6.5, because the
                                 # core opens at 5 s now and the fight should go on after the first knock-out
static var fill_time := CAPTURE_TIME      # sim/pv_combat.gd --set cap=..

var bar := [0.0, 0.0]
var who := -1                    # standing in it: 0 / 1, 2 = both, -1 = nobody (for the picture)

func _init() -> void:
	id = "core"

func round_start() -> void:
	bar = [0.0, 0.0]
	who = -1

func radius() -> float:
	return R * Tune.field

func unlock_time() -> float:
	return UNLOCK

func _rate() -> float:
	return (2.0 if r.phase_t >= r.OVERTIME_AT else 1.0) / fill_time

func update(d: float) -> void:
	if not is_open():
		return
	var n := [0, 0]
	for h in r.g.heroes:
		if inside(h):
			n[h.team] += 1
			h.stat_add("core_time", d)
	who = 2 if n[0] > 0 and n[1] > 0 else 0 if n[0] > 0 else 1 if n[1] > 0 else -1
	for tm in 2:
		if n[tm] > 0 and n[1 - tm] == 0:
			bar[tm] = minf(1.0, bar[tm] + d / fill_time * (2.0 if r.phase_t >= r.OVERTIME_AT else 1.0))

func progress(tm: int) -> float:
	return bar[tm]

func gm_set(tm: int, k: float) -> void:
	bar = [0.0, 0.0]
	if tm >= 0:
		bar[tm] = k

func eta(tm: int) -> float:
	return (1.0 - float(bar[tm])) / _rate()

func winner() -> int:
	return 0 if bar[0] >= 1.0 else (1 if bar[1] >= 1.0 else -1)

func win_reason() -> String:
	return "占领核心"

func hud_line(na: String, nb: String, air: bool) -> String:
	if not is_open():
		return "核心 %d 秒后开放" % int(ceil(UNLOCK - r.phase_t))
	var t := "核心开放 · 占领  %s %d%%  /  %s %d%%" % [na, int(bar[0] * 100.0), nb, int(bar[1] * 100.0)] if air else "核心开放，站进圈里占领"
	return t + (" · 决战：占领速度 ×2" if r.phase_t >= r.OVERTIME_AT else "")

func start_line() -> String:
	return "第 %d 秒起占领中央核心" % int(UNLOCK)

func short_line() -> String:
	return "占满中央核心或全歼对手赢下回合"

func rule_line() -> String:
	return "第 %d 秒起中央核心开放，站在核心里且没有对手争夺就推进占领，占满或全歼对手赢下回合" % int(UNLOCK)

func say_open() -> String:
	return "核心开放，双方都在朝中心集结。"

func say_close(team: String, pct: int) -> String:
	return "%s 的占领进度已经到了 %d%%，对手必须出手了！" % [team, pct]
