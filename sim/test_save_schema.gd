extends SceneTree
## D40 save structure: real careers pass game/league/save_schema.gd, and the checker catches the mistakes it is for
## (misspelt key, wrong value kind, missing required key) in every checked record.
##   godot --headless --script res://sim/test_save_schema.gd
const Season = preload("res://game/league/season.gd")
const Schema = preload("res://game/league/save_schema.gd")
const Meta = preload("res://game/league/meta.gd")
var fails := 0

func check(name: String, ok: bool, info := "") -> void:
	print(("PASS " if ok else "FAIL ") + name + ("" if info == "" else "  (" + info + ")"))
	if not ok:
		fails += 1

func _clean(name: String, s: Dictionary) -> void:
	var errs := Schema.check(s)
	check(name, errs.is_empty(), "; ".join(errs.slice(0, 4)))

func _initialize() -> void:
	# 1. real careers: prologue, every meta node, three seasons each (quick resolver) — checked at every stage
	var all_nodes: Array = []
	for n in Meta.NODES:
		all_nodes.append(str(n.get("id", n)) if n is Dictionary else str(n))
	for seed in [2, 9]:
		var s := Season.create(seed, {"prologue": true, "meta": all_nodes if seed == 9 else []})
		_clean("seed %d: new career" % seed, s)
		for yr in 3:
			Season.quick_to_end(s)
			_clean("seed %d: end of S%d" % [seed, yr + 1], s)
			if Season.career_over(s):
				break
			s = Season.next_season(s)
			_clean("seed %d: start of S%d" % [seed, yr + 2], s)
	var rs := Season.create(4, {"random": true})
	_clean("random world", rs)

	# 2. the checker catches mistakes
	var base := Season.create(5, {})
	var bad := base.duplicate(true)
	bad["weeek"] = 3
	_expect("misspelt top-level key", bad, "weeek")
	bad = base.duplicate(true)
	bad["week"] = "3"
	_expect("wrong kind (String for a number)", bad, "season.week")
	bad = base.duplicate(true)
	bad.erase("human")
	_expect("missing required key", bad, "human")
	bad = base.duplicate(true)
	var pid: String = str(bad["world"]["players"].keys()[0])
	bad["world"]["players"][pid]["fatigeu"] = 0.5
	_expect("misspelt player key", bad, "fatigeu")
	bad = base.duplicate(true)
	bad["world"]["story"]["flagz"] = {}
	_expect("misspelt story key", bad, "flagz")
	bad = base.duplicate(true)
	(bad["leagues"]["sec"]["weeks"][0][0] as Dictionary)["socre"] = [0, 0]
	_expect("misspelt series key", bad, "socre")
	bad = base.duplicate(true)
	bad["world"]["teams"][0]["players"] = "x"
	_expect("wrong kind inside a team", bad, "players")
	# optional keys may be missing
	var opt := base.duplicate(true)
	opt.erase("cal")
	_clean("optional key missing is fine", opt)
	# every record named in RECORDS has at least one key and only known value codes
	var codes_ok := true
	for rec in Schema.RECORDS:
		for k in Schema.RECORDS[rec]:
			for ch in str(Schema.RECORDS[rec][k]).trim_suffix("?"):
				if not "NSDABC0".contains(ch):
					codes_ok = false
	check("schema uses only known value codes", codes_ok)
	print("RESULT %s (%d fails)" % ["OK" if fails == 0 else "FAIL", fails])
	quit(1 if fails > 0 else 0)

func _expect(name: String, s: Dictionary, needle: String) -> void:
	var errs := Schema.check(s)
	var hit := false
	for e in errs:
		if str(e).contains(needle):
			hit = true
	check("detects " + name, hit, "; ".join(errs.slice(0, 3)))
