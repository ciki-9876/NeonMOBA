extends RefCounted
## M4-5 转播解说: one-line commentary for the broadcast HUD of watched league maps. Pure text, deterministic:
## the variant is picked by a counter the caller keeps (never the game rng, so watching changes no result).
## Design: docs/design/比赛日转播设计.md

const REASON_NAMES := {}
const Cast = preload("res://game/league/cast_db.gd")

## kill: n = kills so far on the map (variant counter), streak = killer's streak after this kill
static func kill(team: String, killer: String, victim: String, hero: String, streak: int, first_blood: bool, n: int) -> String:
	if first_blood:
		return ["%s 的 %s 率先拿下人头，击倒 %s！" % [team, killer, victim], "第一滴血！%s 的 %s 解决了 %s。" % [team, killer, victim]][n % 2]
	if streak >= 7:
		return "%s 超神了！%s 已经无人能挡。" % [killer, hero]
	if streak >= 5:
		return "%s 主宰比赛，%s 连续击倒第 %d 人！" % [killer, hero, streak]
	if streak >= 3:
		return "%s 势不可挡，%d 连杀！" % [killer, streak]
	var v := [
		"%s 击倒了 %s。", "%s 抓到机会，%s 倒下了。", "漂亮！%s 解决了 %s。", "%s 一套技能带走了 %s。"]
	return v[n % v.size()] % [killer, victim]

## a hero falls with no killer (terrain, objective): rare, kept for completeness
static func fall(victim: String) -> String:
	return "%s 倒下了。" % victim

## round end: w = winning team name ("" = draw), reason id from rounds.gd ("capture", "wipe", "time" or free text)
static func round_end(w: String, reason: String, score: Array, to_win: int, n: int) -> String:
	var why: String = str(REASON_NAMES.get(reason, reason))
	if w == "":
		return "本回合战平（%s）。" % why
	var lead: int = maxi(int(score[0]), int(score[1]))
	var line := ""
	if lead >= to_win:
		line = "%s 拿下赛点，比赛结束！" % w
	elif lead == to_win - 1 and int(score[0]) != int(score[1]):
		line = "%s 赢下本回合（%s），来到赛点！" % [w, why]
	else:
		line = ["%s 赢下本回合（%s）。", "这一回合属于 %s（%s）。"][n % 2] % [w, why]
	return line

## the core opens / a team is close to capturing it
static func core_open() -> String:
	return "核心开放，双方都在朝中心集结。"

static func capture_close(team: String, pct: int) -> String:
	return "%s 的占领进度已经到了 %d%%，对手必须出手了！" % [team, pct]

static func revive(team: String, hero: String, left: int) -> String:
	return "%s 的 %s 开始读秒复活，本局还剩 %d 次复活。" % [team, hero, left]

static func swap(team: String, in_name: String, out_name: String) -> String:
	return "%s 换人：%s 上场，替下 %s。" % [team, in_name, out_name]

static func map_end(w: String, a: int, b: int) -> String:
	return "%s 拿下本图，回合比分 %d : %d。" % [w, a, b]

## the gold lead as a phrase: lead = team 0 gold − team 1 gold
static func economy(team0: String, team1: String, lead: int) -> String:
	if absi(lead) < 300:
		return "双方经济咬得很紧。"
	return "%s 经济领先 %d。" % [team0 if lead > 0 else team1, absi(lead)]

## M4-6: the broadcast lines of a 外赛区宿敌 ([] for anyone else)
static func rival_quotes(pid: String) -> Array:
	return (Cast.RIVALS[pid]["quotes"] as Array) if Cast.RIVALS.has(pid) else []
