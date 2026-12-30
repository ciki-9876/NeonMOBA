extends RefCounted
## Save structure (D40): the shape of the season Dictionary that Save writes, as closed key lists per record, and a
## checker. Every key the game writes into a checked record must be listed here: a misspelt key, a value of the wrong
## kind, or a missing required key shows up as an error instead of silently doing nothing.
## Prose description: docs/design/存档结构.md. Test: sim/test_save_schema.gd.
## Save.save_season runs check() in debug builds and reports problems as "SAVE SCHEMA: ..." errors (run_all.sh fails on them).
##
## Value codes: N number (int or float), S String, D Dictionary, A Array, B bool, C Color, 0 null; several letters = any of
## them; a trailing "?" = optional (the key may be missing). Only records listed in RECORDS are checked key by key;
## the contents of free-form maps (stats, flags, logs, history tables) are not.

const RECORDS := {
	"season": {"awards": "D?", "cal": "D?", "career": "D", "champion": "S", "city": "D?", "cup": "D?", "done": "A", "forced_down": "A?", "history": "A", "hstats": "D", "human": "S", "leagues": "D", "moves": "D", "news": "A", "no": "N", "phase": "S", "play_mode": "S?", "promo": "A", "pstats": "D", "rng_state": "N", "seed": "N", "train": "D", "week": "N", "window": "D?", "world": "D", "worlds": "D?"},
	"world": {"club": "D?", "coach_v": "B?", "desk": "D?", "fixed": "B", "free": "A", "players": "D", "rels": "D", "seed": "N", "staff": "D", "story": "D", "teams": "A", "walkons": "A"},
	"story": {"budget": "D", "cb_used": "D", "cool": "D", "counters": "D?", "failed": "D", "flags": "D", "happened": "D", "known": "D", "log": "A", "mem": "D", "pending": "A", "scene_last": "D", "scene_missed": "D", "scenes": "D", "stage": "D", "stage_log": "A", "uid": "N", "wk_pity": "N?", "wk_recent": "A?", "wk_seen": "D?"},
	"club": {"bankrupt": "B", "crisis": "N", "ledger": "A", "loans": "A", "money": "N", "staff_pay": "D", "runes": "D?", "base": "D?", "noted": "A?", "rewards": "A?"},
	"player": {"age": "N", "attrs": "D", "bench_streak": "N", "cast": "S", "contract": "D", "curve": "S", "dir": "S?", "dirxp": "N?", "runes": "A?", "fame": "N", "fatigue": "N", "focus": "A", "form": "N", "gender": "S", "id": "S", "langs": "D", "leaving": "B?", "name": "S", "nation": "S", "persona": "D", "played_wk": "B?", "pot": "N?", "pot_range": "A", "prof": "D", "real": "S", "respect": "N", "retired": "B?", "role": "S", "sat": "N", "sig": "D", "spec": "B?", "suspended": "N?", "tagline": "S?", "team": "S", "traits": "A", "wt": "N", "xp": "D"},
	"team": {"budget": "N?", "coach": "S", "col": "C", "human": "B", "id": "S", "league": "S", "name": "S", "players": "A", "region": "S?", "runes": "D", "short": "S", "tier": "N"},
	"league": {"champion": "S", "playoffs": "A", "runner": "S", "teams": "A", "weeks": "A"},
	"series": {"a": "S", "b": "S", "best_of": "N", "draft": "D", "group": "N?", "id": "S", "kind": "S", "league": "S", "lineup": "A?", "maps": "A", "round": "N?", "score": "A", "veto": "D", "week": "N", "winner": "S"},
	"cal": {"day": "N", "focus": "D", "key": "N", "log": "A", "off": "D", "plan": "A", "scouted": "B", "trained": "D", "wk": "D?"},
	"career": {"id": "S", "meta": "A", "pick": "S"},
	"train": {"ai_key": "N", "human_key": "N", "log": "A", "log_key": "N?", "plans": "D"},
	"cup": {"champion": "S", "out": "D", "over": "B", "rounds": "A", "runner": "S", "stages": "N", "teams": "A"},
	"worlds": {"champion": "S", "groups": "A", "names": "D", "over": "B", "place": "D", "rounds": "A", "runner": "S", "shorts": "D", "teams": "A"},
	"city": {"champion": "S", "rounds": "A", "runner": "S", "teams": "A", "third": "S?"},
	"history": {"awards": "D", "champions": "D", "cup": "D", "human": "D", "moves": "D", "no": "N", "runners": "D", "tables": "D", "worlds": "D"},
	"staff": {"age": "N", "coach": "D?", "gender": "S", "handle": "S", "id": "S", "kind": "S", "name": "S", "nation": "S", "persona": "D", "story": "B?", "tagline": "S", "team": "S", "unlock": "S?", "wt": "N?"},
	"contract": {"pay": "S", "years": "N"},
}

const _KIND := {TYPE_INT: "N", TYPE_FLOAT: "N", TYPE_STRING: "S", TYPE_STRING_NAME: "S", TYPE_DICTIONARY: "D", TYPE_ARRAY: "A",
	TYPE_BOOL: "B", TYPE_COLOR: "C", TYPE_NIL: "0"}
const SERIES_LISTS := ["done", "promo"]
const MAX_ERRORS := 40

## problems found in a season Dictionary ([] = fine). Each line: "<where>: <what>".
static func check(season: Dictionary) -> Array:
	var errs := []
	_rec(errs, "season", season, "season")
	var w = season.get("world")
	if w is Dictionary:
		_rec(errs, "world", w, "world")
		if w.get("story") is Dictionary:
			_rec(errs, "story", w["story"], "world.story")
		if w.get("club") is Dictionary:
			_rec(errs, "club", w["club"], "world.club")
		if w.get("players") is Dictionary:
			for pid in w["players"]:
				var p = w["players"][pid]
				_rec(errs, "player", p, "players.%s" % pid)
				if p is Dictionary and p.get("contract") is Dictionary:
					_rec(errs, "contract", p["contract"], "players.%s.contract" % pid)
		if w.get("teams") is Array:
			for t in w["teams"]:
				_rec(errs, "team", t, "teams.%s" % (t.get("id", "?") if t is Dictionary else "?"))
		if w.get("staff") is Dictionary:
			for sid in w["staff"]:
				_rec(errs, "staff", w["staff"][sid], "staff.%s" % sid)
	if season.get("leagues") is Dictionary:
		for lg in season["leagues"]:
			var L = season["leagues"][lg]
			_rec(errs, "league", L, "leagues.%s" % lg)
			if L is Dictionary:
				for key in ["weeks", "playoffs"]:
					_series_rows(errs, L.get(key, []), "leagues.%s.%s" % [lg, key])
	for key in SERIES_LISTS:
		for s in season.get(key, []):
			_rec(errs, "series", s, key)
	for key in ["cal", "career", "train", "cup", "worlds", "city"]:
		if season.get(key) is Dictionary:
			_rec(errs, key, season[key], key)
	for key in ["cup", "worlds", "city"]:
		if season.get(key) is Dictionary:
			_series_rows(errs, season[key].get("rounds", []), key + ".rounds")
	for hh in season.get("history", []):
		_rec(errs, "history", hh, "history.%s" % (hh.get("no", "?") if hh is Dictionary else "?"))
	return errs.slice(0, MAX_ERRORS)

static func _series_rows(errs: Array, rows, where: String) -> void:
	if not rows is Array:
		return
	for row in rows:
		if row is Array:
			for s in row:
				_rec(errs, "series", s, where)

static func _rec(errs: Array, rec: String, v, where: String) -> void:
	if errs.size() >= MAX_ERRORS:
		return
	if not v is Dictionary:
		errs.append("%s: 应为字典（%s），实际 %s" % [where, rec, type_string(typeof(v))])
		return
	var spec: Dictionary = RECORDS[rec]
	for k in v:
		var code = spec.get(str(k))
		if code == null:
			errs.append("%s: 未登记的键 \"%s\"（%s）" % [where, k, rec])
			continue
		var kinds: String = str(code).trim_suffix("?")
		var got: String = _KIND.get(typeof(v[k]), "?")
		if not kinds.contains(got):
			errs.append("%s.%s: 类型应为 %s，实际 %s" % [where, k, kinds, type_string(typeof(v[k]))])
	for k in spec:
		if not str(spec[k]).ends_with("?") and not v.has(k):
			errs.append("%s: 缺少必需的键 \"%s\"（%s）" % [where, k, rec])
