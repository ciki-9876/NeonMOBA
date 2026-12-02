extends RefCounted
## 序章 (M3-6): the previous life's last game (a tutorial match the human can't really win), the curtain falls on that
## life, then 重生 (sc_rebirth, at the start of the 城市赛 stage). Pure data + the match setup; the UI plays it.
## Design: docs/design/一局生涯玩家流程草稿.md (序章), 剧情场景规范.md §十.
const Series = preload("res://game/league/series.gd")
const Bridge = preload("res://game/league/match_bridge.gd")
const Season = preload("res://game/league/season.gd")

const OPPONENT := "sky"
const HANDICAP := 3.0           # our attributes -3, theirs +3 (scale 1..20): the last game of the old life is a loss in nearly every seed

## the intro scene (with the choice to play the tutorial game or skip it), then the two curtain scenes. Same shape as
## Story.describe(): {title, bg, show, beats, choices: [label], avail: [bool]}
static func intro() -> Dictionary:
	return {"title": "前世 · 最后一局", "bg": "cg_cafe_night", "show": "cg",
		"beats": [
			{"s": "", "name": "", "t": "这是你记得的最后一个夜晚。星火的第一个赛季，次级联赛垫底。明天一早，俱乐部就要把合同收回去。"},
			{"s": "", "name": "", "t": "今晚是联赛杯的最后一场，对手是职业联赛第一的天穹。周叔把网吧的灯关了一半，说：打得开心点就行。"},
			{"s": "hero_pc", "name": "Ash", "t": "……再打一把。就当给自己的告别。"},
			{"s": "", "name": "", "t": "操作提示：WASD 移动，鼠标瞄准，左键普攻，右键特色技能，Q / E / R 放技能；Esc 暂停，可以随时退出。"},
		],
		"choices": ["上机，打这最后一局（教程赛）", "不打了，直接往下看"], "avail": [true, true]}

static func intro_reply(ch: int) -> Array:
	if ch == 0:
		return [{"s": "", "name": "", "t": "你握住鼠标。屏幕亮起来。"}]
	return [{"s": "", "name": "", "t": "你把手从鼠标上拿开。有些事，不打也知道结果。"}]

static func curtain() -> Dictionary:
	return {"title": "前世 · 落幕", "bg": "cg_empty_cafe", "show": "cg",
		"beats": [
			{"s": "", "name": "", "t": "不管那一局的比分是多少，第二天早上，合同还是被收走了。"},
			{"s": "", "name": "", "t": "战队解散。大熊回去送外卖，小鱼去了别的队的替补席，周叔把招牌上「星火」两个字擦掉了。"},
			{"s": "zhou", "name": "周叔", "t": "……网吧我是不会关的。你们哪天想回来，还有位置。"},
			{"s": "hero_pc", "name": "Ash", "t": "……好。"},
		], "choices": [], "avail": []}

static func epilogue() -> Dictionary:
	return {"title": "前世 · 五年后", "bg": "cg_trophy_tv", "show": "cg",
		"beats": [
			{"s": "", "name": "", "t": "五年后。你在次级联赛漂了三年，手腕伤了，退役回到星火网咖当网管。休息室的小电视里，正在直播总决赛。"},
			{"s": "", "name": "", "t": "Zero 捧起了冠军奖杯。镜头扫过观众席，没有一个人知道你的名字。"},
			{"s": "hero_pc", "name": "Ash", "t": "……要是当时，再多撑一年。"},
			{"s": "", "name": "", "t": "屏幕熄灭的瞬间，手机震了一下。日期那一栏，写的是五年前。"},
		], "choices": [], "avail": []}

## the tutorial game: 星火 (human side 0) vs 天穹, one map, both drafts by the AI, our side handicapped.
## Returns {"series", "args"} ready for gm._start_rounds (args["setup"]["human"] true).
static func tutorial(world: Dictionary, human_tid: String, seed: int) -> Dictionary:
	var s: Dictionary = Series.create("prologue", human_tid, OPPONENT, "regular", -3)
	s["best_of"] = 1
	var rng := RandomNumberGenerator.new()
	rng.seed = seed * 31 + 7
	var fake := {"done": [], "world": world}
	Series.ai_veto(s, fake, rng)
	Series.start_draft(s, world)
	Series.ai_draft(s, world, rng)
	var args: Dictionary = Bridge.match_args(s, world, human_tid, true)
	rig(args)
	return {"series": s, "args": args}

static func rig(args: Dictionary) -> void:
	for side in 2:
		var d: float = -HANDICAP if side == 0 else HANDICAP
		for p in args["setup"]["profiles"][side]:
			for k in (p["attrs"] as Dictionary).keys():
				p["attrs"][k] = clampf(float(p["attrs"][k]) + d, 1.0, 20.0)
