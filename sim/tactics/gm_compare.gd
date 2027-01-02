extends RefCounted
## GM-only adaptation of the sealed watch.gd launch and observation protocol (2b169d3).
## Replay from kick-off. No recorded inputs, hidden state, training files or global RNG.
const Maps = preload("res://game/maps.gd")
const Heroes = preload("res://heroes_db.gd")
const Sixth = preload("res://sim/tactics/sixth.gd")
const Seventh = preload("res://sim/tactics/seventh.gd")
const Meter = preload("res://sim/tactics/meter.gd")

const NAMES := ["原版", "R6", "R7"]
const TITLES := ["据点", "充能", "推车", "推塔", "空投"]
const IDS := ["zone_yard", "charge_works", "twin_rails", "twin_towers", "crate_docks"]
# First three fixtures per map from the published schedule, never reserve.
const LINEUPS := [
	["aegis falcon echo rail cinderline banner", "breakwater cinderline banner frost blade lumen", "rail blade lumen breakwater downpour tide"],
	["bedrock drift seer aegis ember tide", "aegis downpour tide anchor drift seer", "frost blade lumen rail downpour echo"],
	["frost downpour harborlight bedrock ember echo", "breakwater blade echo aegis drift lumen", "anchor ember banner frost falcon tide"],
	["rail falcon seer bedrock drift harborlight", "anchor blade echo breakwater ember lumen", "frost downpour harborlight anchor falcon tide"],
	["frost blade banner aegis ember lumen", "anchor ember tide breakwater falcon seer", "breakwater falcon echo anchor downpour tide"],
]
const JOB := {
	"push":"推车", "stop":"拦车", "backup":"补位", "relief":"接防", "advance":"提前转点",
	"stand":"守点", "wing":"侧翼", "escape":"撤离", "open":"开箱", "siege":"攻塔",
	"deliver":"交电", "pick":"捡电", "escort":"护送", "cut":"截击", "line":"让路",
	"defend":"回防", "mid":"争中", "help":"补位", "support":"保护", "anchor":"留守",
	"rotate":"转点", "scout":"探点", "shadow":"护送", "intercept":"截击", "disengage":"脱离"
}
const VERB := {"idle":"待机", "move":"移动", "attack":"进攻", "guard":"守位", "amove":"前压"}

var arena := 0
var sample := 0
var flipped := false
var mode := 0 # 0 watch, 1 compare allies, 2 compare opponents
var slot := 1
var order := [0, 1, 2]
var blind := false
var revealed := false
var notes := []
var last := {}
var actions := []
var stamp := -1

func lineup() -> Array:
	return Array(LINEUPS[arena][sample].split(" "))

func heroes(offset: int) -> Array:
	return lineup().slice(offset, offset+3).map(func(id): return Heroes.HEROES[id].name)

func match_seed() -> int:
	return 68700000 + arena * 1000 + sample

func new_mask(on: bool) -> void:
	blind = on
	revealed = false
	order = [0, 1, 2]
	if blind:
		var rng := RandomNumberGenerator.new()
		rng.randomize()
		for i in [2, 1]:
			var j := rng.randi_range(0, i)
			var tmp = order[i]
			order[i] = order[j]
			order[j] = tmp

func label(index: int) -> String:
	if not blind:
		return NAMES[index]
	return ["甲", "乙", "丙"][index] + (" · " + NAMES[order[index]] if revealed else "")

func setup(g, index: int) -> Dictionary:
	var human := mode != 0
	var right := flipped and not human
	var side := int(mode == 2 or right)
	var ids := lineup()
	var a := ids.slice(0, 3)
	var b := ids.slice(3)
	var opts := {"map":IDS[arena], "human":human, "player_slot":slot if human else 0}
	if not human:
		opts.league_watch = true
		opts.broadcast = {"watch":true, "label":"GM 对照", "series_score":[0,0], "map_no":1,
			"map_name":Maps.MAPS[IDS[arena]].name}
	g._start_rounds(b if right else a, a if right else b, 1, match_seed(), opts)
	var version: int = order[index]
	if version == 1:
		Sixth.attach(g, side)
	elif version == 2:
		if mode == 1:
			_attach_allies(g)
		else:
			Seventh.attach(g, side, "r7_final")
	notes.clear()
	last.clear()
	actions.clear()
	stamp = -1
	return {"arena":arena, "index":index, "mode":mode, "side":side, "seed":match_seed(),
		"slot":slot, "version":version, "right":right}

# The sealed attach() refuses a mixed team. Transfer only the two AI slots,
# after their ordinary setup, keeping the human controller entirely untouched.
func _attach_allies(g) -> void:
	Sixth.attach(g, 0)
	var battery: bool = g.rounds.obj.id == "charge"
	var captain = Seventh.ChargeCaptain.new() if battery else Seventh.Captain.new()
	g.brains[0] = Meter.transfer(g.brains[0], captain)
	for u in g.team_heroes(0):
		if u != g.player and not u.is_player and u.ai != null:
			var bot = Seventh.ChargePlayer.new() if battery else Seventh.Player.new()
			u.ai = Meter.transfer(u.ai, bot)

func _event(r, key: String, value, detail: String) -> void:
	if last.get(key) == value:
		return
	last[key] = value
	notes.push_front("%d 节  %02d:%02d   %s" % [r.round_n, floori(r.phase_t/60), floori(r.phase_t)%60, detail])
	if notes.size() > 4:
		notes.pop_back()

# Never inspect an opponent's orders, target, position, inventory or fog data.
# In watch mode the test team is the observed team. In play only allies are read.
func observe(g, current: Dictionary, force := false) -> void:
	var r = g.rounds
	var now: int = r.round_n*10000 + floori(r.phase_t*4) + (0 if r.phase == "live" else 5000)
	if not force and now == stamp:
		return
	stamp = now
	var team: int = current.side if current.mode == 0 else 0
	var brain = g.brains[team]
	var jobs: Dictionary = brain.duty if "duty" in brain else {}
	var o = r.obj
	actions.clear()
	for u in g.team_heroes(team):
		var desc: String
		if u.dead:
			desc = "阵亡"
		elif u.ai == null:
			desc = "手动" if u.is_player else "暂停"
		else:
			var ai = u.ai
			desc = "撤退" if ai.retreating else str(VERB.get(ai.mode, "行动"))
			if (not blind or revealed) and r.phase == "live" and jobs.has(u.uid):
				var job: String = jobs[u.uid].job
				desc += "  /  " + str(JOB.get(job, "机动"))
		actions.append(str(u.def.name)+"   "+desc)
		if u.deaths:
			_event(r, "down%d"%u.uid, u.deaths, "%s  累计阵亡 %d 次" % [u.def.name, u.deaths])
		if o.id == "charge" and (o.carried(u) or last.get("load%d"%u.uid,0)):
			_event(r, "load%d"%u.uid, o.carried(u), "%s  携电 %d" % [u.def.name, o.carried(u)])
		if o.id == "crates" and u.stats.get("drops",0):
			_event(r, "drop%d"%u.uid, u.stats.drops, "%s  已开箱 %d" % [u.def.name, u.stats.drops])
	if r.phase != "live":
		return
	match o.id:
		"zone":
			_event(r, "zone", o.zone_id(), "争夺  "+o.zone_name(o.zone_id()))
			if o.warned():
				_event(r, "next", [r.round_n,o.next_id()], "即将转点  "+o.zone_name(o.next_id()))
		"rails":
			_event(r, "cart", o.state[team], "本方推车  "+["停推", "全速", "减速"][o.state[team]])
		"charge":
			_event(r, "power", o.power[team], "本方炮台  %d 电"%o.power[team])
		"towers":
			for b in o.towers[team]+[o.bases[team]]:
				var status := "倒塌" if b.dead else ("有盾" if o.shielded(b) else "破盾")
				var title := "基地" if b.kind == "base" else ("上塔" if b.position.y < 0 else "下塔")
				_event(r, "tower%d"%b.uid, status, "本方"+title+"  "+status)
		"crates":
			for c in o.crates:
				var landed: bool = c.t >= o.WARN
				_event(r, "crate%d_%d"%[r.round_n,c.id], landed,
					("大箱" if c.big else "小箱")+("落地" if landed else "预告"))
