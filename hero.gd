extends "res://unit.gd"
const TokW := preload("res://ui/kit/tok_world.gd")
## A hero: attributes, levels, items, the virtual controller (3C: move / aim / fire / skills) and the attack state machine.
## Player input and the AI both drive heroes through the same controller (ctl_* + press()).

const ItemsDB = preload("res://items_db.gd")
const HeroesDB = preload("res://heroes_db.gd")
const Tune = preload("res://game/tuning.gd")
## every art pixel is SPRITE_SCALE world units; the camera only rests on zoom levels where that lands on whole
## screen pixels (0.4 / 0.6 / 0.8 / 1.0, see presenter._update_camera). docs/design/对战美术评估与优化方案.md A3
const SPRITE_SCALE := 5.0

enum C { IDLE, MOVE, ATTACK, AMOVE, HOLD, CAST }

var g
var hid := ""
var def: Dictionary = {}
var sdef: Dictionary = {}
var kit
var ai
var is_player := false
var god := false
var hp_mult := 1.0
var regen_bonus := 0.0

var cds := {"q": 0.0, "w": 0.0, "e": 0.0, "r": 0.0}
var mana := 0.0
var mana_max := 1.0
var ST := {}
var inv: Array = []
var gold := 600.0
var shard_owned := false     # 英雄芯片 on the right-click branch (recalc)
var arc_n := 0               # attacks counted toward the next item chain arc
var spell_shield_used := false   # 相位涂层: used up until spell_shield_cd runs out (without a clock: once per round)
var spell_shield_cd := 0.0
# item effects that keep a state (docs/design/装备分叉升级.md)
var giant_n := 0             # attacks counted toward 猎巨芯片
var frenzy_n := 0            # stacks of 狂热芯片, gone after 5 s without a hit
var frenzy_t := 0.0
var adapt_n := 0             # stacks of 适应涂层
var adapt_t := 0.0
var lifeline_used := false   # 急救电池: once per life
var blade_ready := false     # 共鸣回路: the next attack carries the extra damage
var blade_cd := 0.0
var rush_t := 0.0            # 大招连携: seconds left
var chase_on := false
var burn := {}               # {"dps", "t", "src"}: 灼烧核心 on this hero
var _pulse := 0.0            # burn, 灼热器 and the chase check work twice a second
var skill_now := ""          # the skill whose effects are being worked out (right-click / ultimate bonuses)
# what the auras of others give this hero in this step (match.gd _apply_auras)
var aur := {"as": 0.0, "ms": 0.0, "def": 0.0, "res": 0.0}
var load_slow := 0.0      # game/objectives/charge.gd
var mire := 0.0
var guard_by = null          # 守护电池 of a team mate: he takes guard_v of the damage
var guard_v := 0.0
var undo: Array = []         # what the bag and the purse were before each step of this buy phase (match.gd undo_for)
var fresh := {}              # family -> gold spent on it in this buy phase: comes back in full when it is sold (match.gd sell_value)
var plan := 0                # which of the hero's build plans he follows (game/builds.gd)
var regen_buffs: Array = []
var haste_t := 0.0
var dd_t := 0.0
var ms_buff_t := 0.0
var ms_buff_pct := 0.0

var face := 0.0
var cmd := C.IDLE
var cmd_target = null
var cmd_pos := Vector2.ZERO
var cast_skill := ""
var cast_target = null
var cast_pos := Vector2.ZERO
var cast_t := -1.0
var atk_phase := 0
var atk_t := 0.0
var atk_ready := 0.0
var atk_target = null
var atk_total := 0.25
var atk_bs_total := 0.35
var recoil := 0.0
var vel := Vector2.ZERO
var dash := {}

var spr: Sprite2D
var trail: Line2D
var kills := 0
var deaths := 0
var assists := 0
var streak := 0
var respawn_t := 0.0
var dmg_log := {}
var hurt_cd := 0.0
var heal_done := 0.0
var last_hurt := -99.0
var revive_t := -1.0          # round mode: revive countdown (>= 0 while counting)
var revive_wait := false      # round mode: dead, revive not decided yet
var revive_ask_t := 0.0       # when the hero died (AI decision delay)
var engage_t := 0.0           # when the current fight started for this hero (TTK statistics)
## round mode: a losing team may sell one item at full price during the next buy phase
var refund_tokens := 0
var revives_used := 0        # on this map: every 买活 costs more than the one before (rounds.gd)
## the player (选手) controlling this hero (game/profiles.gd); {} = none
var profile := {}
## stat bonuses from runes / signature abilities (same keys as item stats)
var mods_stats := {}
## item-like specials from runes / 成长方向 nodes ({"type": "sp"} mods): the highest value of a kind counts, items included
var mods_sp: Array = []
## measurement for the batch simulator (sim/sim_cli.gd): damage, skillshots, telegraph hits, ...
var stats := {}
var _prev_pos := Vector2.ZERO
var _path := PackedVector2Array()
var _path_goal := Vector2.INF
var _path_t := -99.0

# ============================================================ setup
func setup(game, id: String, tm: int, player: bool) -> void:
	g = game
	hid = id
	def = HeroesDB.HEROES[id]
	sdef = Tune.skills(id, def["skills"])
	team = tm
	is_player = player
	is_hero = true
	radius = float(def["radius"]) * Tune.HERO_RADIUS_MULT
	hit_r = Tune.hit_radius(radius)
	base_col = def["col"]
	var ks: Script = load(str(def["kit"]))
	kit = ks.new()
	kit.setup(self, game)
	spr = Sprite2D.new()
	if def.has("art"):
		# self-drawn art (tools/gen_heroes_b.py, D29): 4 frames x 2 rows (viewer's side / other side), side view
		spr.texture = load(str(def["art"]))
		spr.hframes = 4
		spr.vframes = 2
	else:
		spr.texture = g.TEX[def["sprite"]]
		spr.hframes = 2
	spr.scale = Vector2(SPRITE_SCALE, SPRITE_SCALE)
	add_child(spr)
	trail = Line2D.new()
	trail.width = 10.0
	var wc := Curve.new()
	wc.add_point(Vector2(0, 0))
	wc.add_point(Vector2(1, 1))
	trail.width_curve = wc
	var tg := Gradient.new()
	var tc: Color = team_color()
	tg.set_color(0, Color(tc.r, tc.g, tc.b, 0.0))
	tg.set_color(1, Color(tc.r, tc.g, tc.b, 0.5))
	trail.gradient = tg
	reset_full()

func team_color() -> Color:
	return TokW.side(team, g.viewer_team())

## whole screen pixels per art pixel at camera zoom z: art drawn at a nominal size (def "spr_px", world units per
## art pixel) is rounded to the nearest whole number of screen pixels. Legacy 18 px art (5 units) is exact on every tier.
func fit_pixels(z: float) -> void:
	if spr == null or z <= 0.0:
		return
	var nominal: float = float(def.get("spr_px", SPRITE_SCALE))
	var k: float = maxf(1.0, roundf(nominal * z))
	spr.scale = Vector2(k / z, k / z)

## small portrait for HUD cards and the kill feed: the first frame of the hero's art
var _portrait: Texture2D = null
var _portrait_fine := false
func portrait() -> Texture2D:
	if _portrait == null or _portrait_fine != GameSettings.fine_art:      # the look can be switched in the middle of a match
		_portrait = Art.hero(hid)
		_portrait_fine = GameSettings.fine_art
	if _portrait == null and spr != null and spr.texture != null:
		if spr.texture is AtlasTexture:   # legacy atlas rows: frame 0 is sliced already
			_portrait = g.TEX.get(str(def["sprite"]) + "_0", spr.texture)
			return _portrait
		var at := AtlasTexture.new()
		at.atlas = spr.texture
		var fw: float = spr.texture.get_width() / float(spr.hframes)
		var fh: float = spr.texture.get_height() / float(spr.vframes)
		var row: int = 0 if spr.vframes == 1 else (0 if team == g.viewer_team() else 1)
		at.region = Rect2(0, fh * row, fw, fh)
		_portrait = at
	return _portrait

func role() -> String:
	return str(def.get("role", "carry"))

func display_name() -> String:
	return str(def["short"])

func reset_full() -> void:
	cds = {"q": 0.0, "w": 0.0, "e": 0.0, "r": 0.0}
	inv = []
	gold = 600.0
	regen_buffs = []
	kills = 0
	heal_done = 0.0
	deaths = 0
	assists = 0
	streak = 0
	dmg_log = {}
	ST = {}
	kit.reset()
	recalc()
	_reset_state()

func _reset_state() -> void:
	dead = false
	visible = true
	hp = max_hp
	mana = mana_max
	cmd = C.IDLE
	cmd_target = null
	atk_phase = 0
	atk_ready = 0.0
	cast_t = -1.0
	dash = {}
	stun = 0.0
	slow = 0.0
	silence = 0.0
	invuln = 0.0
	haste_t = 0.0
	dd_t = 0.0
	ms_buff_t = 0.0
	charged = 0.0
	mark = 0.0
	deso_t = 0.0
	knock = Vector2.ZERO
	pull = Vector2.ZERO
	buffs = {}
	barrier = 0.0
	barrier_t = 0.0
	recoil = 0.0
	arc_n = 0
	giant_n = 0
	frenzy_n = 0
	adapt_n = 0
	adapt_t = 0.0
	lifeline_used = false
	blade_ready = false
	rush_t = 0.0
	burn = {}
	regen_buffs = []
	spell_shield_used = false
	spell_shield_cd = 0.0
	if trail:
		trail.clear_points()

# ============================================================ stats
func hp_regen() -> float:
	var v: float = float(ST.get("hpr", 2.0)) + buff_v("regen")
	var ooc: float = float(sp().get("regen_ooc", 1.0))
	if ooc > 1.0 and g != null and g.t - last_hurt > 3.0:
		v *= ooc
	for b in regen_buffs:
		v += float(b.get("hp", 0.0))
	return v

func mp_regen() -> float:
	var v: float = float(ST.get("mpr", 1.0))
	for b in regen_buffs:
		v += float(b.get("mp", 0.0))
	return v

func atk_dmg() -> float:
	var base: float = float(ST.get("dmg_base", 50.0))
	return (base * (2.0 if dd_t > 0.0 else 1.0) + float(ST.get("dmg_bonus", 0.0))) * Tune.ATTACK_DAMAGE_MULT

func atk_base_display() -> float:
	return float(ST.get("dmg_base", 50.0)) * Tune.ATTACK_DAMAGE_MULT * (2.0 if dd_t > 0.0 else 1.0)

func atk_bonus_display() -> float:
	return float(ST.get("dmg_bonus", 0.0)) * Tune.ATTACK_DAMAGE_MULT

func atk_rate() -> float:
	var v: float = float(ST.get("as", 100.0)) + buff_v("as") + float(aur["as"])
	if frenzy_n > 0:
		v += float(frenzy_n) * float(sp()["frenzy"][0])
	if rush_t > 0.0:
		v += float(sp()["r_rush"][1]) * 100.0
	return clampf(v, 20.0, 700.0) / 100.0 * Tune.ATTACK_SPEED_MULT

func as_bonus() -> float:
	return atk_rate() - 1.0

func atk_interval() -> float:
	return float(def["stats"]["interval"]) / atk_rate() * (1.0 + shiva_v)

func atk_range() -> float:
	return float(ST.get("range", def["range"]))

func move_speed() -> float:
	var ms: float = float(ST.get("ms", 300.0)) * Tune.MS_MULT * Tune.ms_k
	if ms_buff_t > 0.0:
		ms *= 1.0 + ms_buff_pct
	ms *= 1.0 + buff_v("haste") + float(aur["ms"]) + (float(sp().get("chase", 0.0)) if chase_on else 0.0)
	var hh: Array = sp().get("hurt_haste", [])
	if not hh.is_empty() and g != null and g.t - last_hurt < float(hh[1]):
		ms *= 1.0 + float(hh[0])
	if haste_t > 0.0:
		ms = 550.0
	var sr: float = 1.0 - float(sp().get("slow_res", 0.0))
	if slow > 0.0:
		ms *= 1.0 - slow_pct * sr
	if mire > 0.0:
		ms *= 1.0 - mire * sr
	if load_slow > 0.0:                    # 充能战: he carries batteries
		ms *= 1.0 - load_slow
	return minf(ms, 550.0)

## physical defense right now (buffs, 破甲 debuff)
func armor_val() -> float:
	var a: float = float(ST.get("def", 0.0)) + buff_v("def") + float(aur["def"])
	if deso_t > 0.0:
		a -= deso_v
	return a - ac_v

## magic resist points right now
func mr_val() -> float:
	var v: float = float(ST.get("res", 0.0)) + buff_v("res") + float(aur["res"])
	if adapt_n > 0 and adapt_t > 0.0:
		var effect: Array = sp().get("adapt", [])
		if effect.size() >= 2:
			v += float(mini(adapt_n, int(effect[1]))) * float(effect[0])
	return v

func dmg_taken_mult() -> float:
	var k: float = super()
	var s := sp()
	var ld: Array = s.get("last_dr", [])
	if not ld.is_empty() and hp < max_hp * float(ld[0]):
		k *= 1.0 - float(ld[1])
	if float(s.get("charge_dr", 0.0)) > 0.0 and (charging != "" or cast_t >= 0.0):
		k *= 1.0 - float(s["charge_dr"])
	return k

func sp() -> Dictionary:
	return ST.get("sp", {})

func has_scepter() -> bool:
	return _worn("scepter")

## 英雄芯片: the branch the hero has taken
func _worn(key: String) -> bool:
	for id in inv:
		if (ItemsDB.DB[id]["special"] as Dictionary).has(key):
			return true
	return false

## the item of this family the hero carries, "" = none
func item_of(fam: String) -> String:
	for id in inv:
		if str(ItemsDB.DB[id]["fam"]) == fam:
			return str(id)
	return ""

func sv(s: String, key: String) -> float:
	return float(sdef[s].get(key, 0.0)) if sdef.has(s) else 0.0

func skill_cd(s: String) -> float:
	var c: float = sv(s, "cd") - float(kit.cd_reduction(s))
	if s == "w" or s == "r":
		c *= 1.0 - float(sp().get(s + "_cd", 0.0))
	return maxf(0.5, c * (1.0 - float(ST.get("cdr", 0.0))))

## 英雄芯片: damage, heals and shields of the right-click / the ultimate
func skill_amp() -> float:
	return 1.0 + float(sp().get(skill_now + "_amp", 0.0)) if skill_now == "w" or skill_now == "r" else 1.0

## fraction of damage that gets through x points of def / res: 100 / (100 + x); negative values amplify
func def_mult(x: float) -> float:
	return 100.0 / (100.0 + x) if x >= 0.0 else 2.0 - 100.0 / (100.0 - x)

## kept for old callers (team AI threat estimates): same curve as def_mult
func armor_mult(a: float) -> float:
	return def_mult(a)

## stat keys an item / rune may add (design: docs/design/属性与装备迭代设计案.md)
const STAT_KEYS := ["hp", "hpr", "mana", "mpr", "atk", "as", "def", "res", "ms", "range", "pspd", "vision", "ls", "pow", "cdr"]
## old rune keys still accepted
const STAT_ALIAS := {"dmg": "atk", "armor": "def", "amp": "pow", "mr": "res"}

## item-like specials: nothing worn. Scalars take the highest value, lists the strongest one (recalc)
const SP0 := {"crit": [0.0, 1.0], "arc": [], "pierce": 0, "arc_deg": 0.0, "armor_break": [], "expose_hit": [], "execute": [],
	"giant": [], "frenzy": [], "chill": [], "low_ls": 0.0, "overheal": 0.0, "spell_vamp": 0.0, "reap": 0.0, "far_bonus": 0.0, "atk_grievous": [],
	"charge_fast": 0.0, "charge_move": 1.0, "charge_dr": 0.0, "opener": [], "magic_pen": 0.0, "burn": 0.0, "grievous": [],
	"spellblade": 0.0, "mana_pow": 0.0, "refund": 0.0, "heal_amp": 0.0, "heal_splash": 0.0, "heal_guard": [], "aura": {},
	"thorns": 0.0, "as_aura": [], "tenacity": 0.0, "last_dr": [], "spell_shield": 0.0, "shield_cd": 9999.0, "adapt": [], "absorb": 0.0,
	"regen_ooc": 1.0, "heart": 0.0, "lifeline": [], "hp_pct": 0.0, "guard_ally": 0.0, "hurt_haste": [], "slow_res": 0.0, "chase": 0.0,
	"cast_haste": [], "cc_long": 0.0, "cc_expose": [], "immolate": [], "slow_aura": [], "scepter": false,
	"w_cd": 0.0, "w_amp": 0.0, "r_cd": 0.0, "r_amp": 0.0, "r_rush": [], "r_refresh": false}

## Fixed hero panel (def["stats"]) + items + runes + passives. There are no levels: every skill has one set of numbers
## (what used to be the maximum level) and works from the first second of the map (2026-12-23).
func recalc() -> void:
	shard_owned = _worn("shard")
	_sync_skill_mods()
	var hp_frac := 1.0
	var mp_frac := 1.0
	if ST.has("hp_max"):
		hp_frac = clampf(hp / max_hp, 0.0, 1.0)
		mp_frac = clampf(mana / mana_max, 0.0, 1.0)
	var b := {}
	for k in STAT_KEYS:
		b[k] = 0.0
	var cdr_keep := 1.0
	var spx: Dictionary = SP0.duplicate()
	var specials: Array = mods_sp.duplicate()
	for k0 in mods_stats:
		var k: String = STAT_ALIAS.get(k0, k0)
		if k == "cdr":
			cdr_keep *= 1.0 - float(mods_stats[k0]) / 100.0
		elif b.has(k):
			b[k] += float(mods_stats[k0])
	for id in inv:
		var it: Dictionary = ItemsDB.DB[id]
		var stv: Dictionary = it["stats"]
		for k in stv:
			if k == "cdr":
				cdr_keep *= 1.0 - float(stv[k]) / 100.0
			elif b.has(k):
				b[k] += float(stv[k])
		specials.append(it["special"])
	for spc: Dictionary in specials:
		for k in spc:
			match k:
				"crit":
					if float(spc[k][1]) > float(spx["crit"][1]): spx["crit"] = spc[k]
				"arc":
					if spx["arc"].is_empty() or int(spc[k][1]) > int(spx["arc"][1]): spx["arc"] = spc[k]
				"last_dr", "lifeline", "opener", "execute", "r_rush", "giant":      # [when, how much]: the stronger one
					if spx[k].is_empty() or float(spc[k][1]) > float(spx[k][1]): spx[k] = spc[k]
				"pierce": spx["pierce"] = maxi(int(spx["pierce"]), int(spc[k]))
				"charge_move": spx["charge_move"] = minf(float(spx["charge_move"]), float(spc[k]))
				"shield_cd": spx["shield_cd"] = minf(float(spx["shield_cd"]), float(spc[k]))
				"scepter", "r_refresh": spx[k] = true
				"aura":                    # several auras of one hero add up by kind
					var au: Dictionary = (spx["aura"] as Dictionary).duplicate()
					for x in spc[k]:
						au[x] = maxf(float(au.get(x, 0.0)), float(spc[k][x]))
					spx["aura"] = au
				"shard": pass
				_:
					if spx.get(k) is Array:            # [how much, how long / how far]: the stronger one
						if spx[k].is_empty() or float(spc[k][0]) > float(spx[k][0]): spx[k] = spc[k]
					elif spx.has(k): spx[k] = maxf(float(spx[k]), float(spc[k]))
	if (spx["frenzy"] as Array).is_empty():         # 狂热芯片 turned into one without stacks in the middle of a fight (a crate, the shop at home)
		frenzy_n = 0
	var base: Dictionary = def["stats"]
	var melee: bool = bool(def["melee"])
	var n := {}
	n["dmg_base"] = float(base["atk"])
	n["dmg_bonus"] = b["atk"]
	n["as"] = 100.0 + b["as"]        # percent of the hero's own attack rate (100 = base interval)
	n["def"] = float(base["def"]) + b["def"]
	n["res"] = float(base["res"]) + b["res"]
	n["ms"] = float(base["ms"]) + b["ms"]
	n["hp_max"] = (float(base["hp"]) + b["hp"]) * hp_mult * (1.0 + float(spx["hp_pct"]))
	n["mana_max"] = float(base["mana"]) + b["mana"]
	n["hpr"] = float(base["hpr"]) + regen_bonus + b["hpr"]
	n["mpr"] = float(base["mpr"]) + b["mpr"]
	n["ls"] = b["ls"] / 100.0
	n["pow"] = b["pow"] / 100.0 + float(n["mana_max"]) * float(spx["mana_pow"]) / 100.0
	n["cdr"] = 1.0 - cdr_keep
	# melee heroes get half of any attack range bonus (it widens the swing radius)
	n["range"] = (float(def["range"]) + b["range"] * (0.5 if melee else 1.0)) * Tune.atk_k
	n["pspd"] = float(def.get("proj_speed", 1100.0)) + b["pspd"]
	n["vision"] = (float(def.get("vision", 900.0)) + b["vision"]) * Tune.field
	n["arc"] = float(def.get("arc", 0.0)) + (float(spx["arc_deg"]) if melee else 0.0)
	n["sp"] = spx
	kit.stat_mods(n)
	n["hpr"] = float(n["hpr"]) + float(n["hp_max"]) * float(spx["heart"]) / 100.0
	n["as"] = clampf(float(n["as"]), 20.0, 700.0)
	n["ms"] = minf(550.0, float(n["ms"]))
	ST = n
	# A mid-fight upgrade may remove the passive. Keep only live, supported
	# stacks across same-effect upgrades, without refreshing their timer.
	var adapt: Array = sp().get("adapt", [])
	if adapt.size() < 2 or adapt_t <= 0.0 or adapt_n <= 0:
		adapt_n = 0
		adapt_t = 0.0
	else:
		adapt_n = mini(adapt_n, int(adapt[1]))
	max_hp = float(n["hp_max"])
	mana_max = float(n["mana_max"])
	hp = max_hp * hp_frac
	mana = mana_max * mp_frac

func tenacity() -> float:
	return float(sp().get("tenacity", 0.0))

## outgoing skill heals and shields: skill power and 支援信标
func support_mult() -> float:
	return pow_mult() * skill_amp() * (1.0 + float(sp().get("heal_amp", 0.0)))

## skill power multiplier for skill damage, heals and shields
func pow_mult() -> float:
	return 1.0 + float(ST.get("pow", 0.0)) + (float(sp()["r_rush"][1]) if rush_t > 0.0 else 0.0)

## control this hero applies lasts this much longer (震荡器)
func cc_mult() -> float:
	return 1.0 + float(sp().get("cc_long", 0.0))

## a hero of the other side has been controlled by this one: 弱点震荡器
func note_cc(u) -> void:
	var ex: Array = sp().get("cc_expose", [])
	if not ex.is_empty() and u != null and not u.dead:
		u.add_buff("expose", float(ex[1]), float(ex[0]), self)

# ============================================================ skills
func cast_error(s: String, tgt) -> String:
	var st: Dictionary = sdef[s]
	var err := ready_error(s)
	if err != "":
		return err
	if st["type"] == "unit" and not is_foe(tgt):
		return "需要选择一个对方单位"
	if st["type"] == "unit" and not g.has_los(position, tgt.position):
		return "被地形挡住了"
	if st["type"] == "ally" and not is_ally(tgt):
		return "需要选择一个友方英雄"
	return str(kit.check(s, tgt))

## the part of cast_error that does not depend on where the hero aims (asked when the key goes down)
func ready_error(s: String) -> String:
	var st: Dictionary = sdef[s]
	if st["type"] == "passive":
		return "「%s」是被动技能，一直生效" % st["name"]
	if cc_word() != "":
		return "被%s，放不出来" % cc_word()
	if float(cds[s]) > 0.0:
		return "冷却中 %.1f 秒" % float(cds[s])
	if mana < sv(s, "mana"):
		return "蓝不够 · 还差 %d" % int(ceil(sv(s, "mana") - mana))
	return ""

## what keeps him from using skills right now, "" = nothing
func cc_word() -> String:
	if stun > 0.0:
		return "晕眩"
	if silence > 0.0:
		return "沉默"
	if has_buff("taunt"):
		return "嘲讽"
	if has_buff("banish"):
		return "带进星界"
	return ""

func is_foe(u) -> bool:
	return u != null and is_instance_valid(u) and u.team != team and u.targetable() and g.visible_to(u, team)

func is_ally(u) -> bool:
	return u != null and is_instance_valid(u) and u.team == team and not u.dead and bool(u.is_hero)

func taunter():
	if not has_buff("taunt"):
		return null
	var s = buff_src("taunt")
	return s if is_foe(s) else null

func valid(u) -> bool:
	return u != null and is_instance_valid(u) and not u.dead

# ============================================================ control (3C: WASD + mouse aim)
## Every hero — player or AI — is driven through this virtual controller, written before each step:
##   ctl_move  movement direction (length <= 1)          ctl_aim   world point the hero aims at
##   ctl_fire  basic attack held                         ctl_hold  right-click (skill "w") held
## press(s) asks for a skill toward ctl_aim. A skill with a "charge" block (normally the right-click)
## starts charging on press and fires when ctl_hold is released.
var ctl_move := Vector2.ZERO
var ctl_aim := Vector2.ZERO
var ctl_fire := false
var ctl_hold := false
var charging := ""
var charge := 0.0

func busy() -> bool:
	return dead or not dash.is_empty() or bool(kit.busy()) or has_buff("banish")

func casting() -> bool:
	return cast_t >= 0.0

func interrupt() -> void:
	atk_phase = 0
	cast_t = -1.0
	charging = ""
	charge = 0.0
	cmd = C.IDLE

## ally skills lock on the ally closest to the aim point (self when none in range);
## legacy unit skills lock on the visible foe closest to the aim point
func soft_target(s: String):
	var typ: String = sdef[s]["type"]
	var cr: float = float(kit.cast_range(s, null))
	if cr <= 0.0:
		cr = 99999.0
	var best = null
	var bd := 1e9
	if typ == "ally":
		for u in g.heroes:
			if is_ally(u) and position.distance_to(u.position) <= cr + float(u.radius):
				var dd: float = u.position.distance_to(ctl_aim)
				if dd < bd:
					bd = dd
					best = u
		return best if best != null else self
	if typ == "unit":
		for u in g.seen_foes(team, position, cr + 40.0):
			if bool(u.is_hero) and g.has_los(position, u.position):
				var dd2: float = u.position.distance_to(ctl_aim)
				if dd2 < bd:
					bd = dd2
					best = u
	return best

func press(s: String) -> String:
	if not sdef.has(s):
		return ""
	if cc_word() != "":
		return "被%s，放不出来" % cc_word()
	if busy():
		return "正在冲刺"
	if casting() or charging != "":
		return "正在施法"
	var st: Dictionary = sdef[s]
	var tgt = soft_target(s)
	var err := cast_error(s, tgt)
	if err != "":
		return err
	atk_phase = 0
	if st.has("charge"):
		charging = s
		charge = 0.0
		return ""
	cast_skill = s
	cast_target = tgt
	cast_t = float(st.get("cast_point", 0.15))
	cmd = C.CAST
	return ""

func charge_cfg() -> Dictionary:
	return sdef[charging].get("charge", {}) if charging != "" else {}

## target point of a cast: the aim, pulled in to the cast range for ground-targeted skills
func cast_pos_for(s: String, aim: Vector2) -> Vector2:
	var cr: float = float(kit.cast_range(s, null))
	if cr > 0.0 and position.distance_to(aim) > cr:
		return position + (aim - position).normalized() * cr
	return aim

func _finish_cast(s: String, tgt, aim: Vector2, chg: float) -> void:
	cmd = C.IDLE
	if s == "":
		return
	var typ: String = sdef[s]["type"]
	var unit_cast: bool = typ in ["ally", "unit"]
	if cast_error(s, tgt if unit_cast else null) != "":
		return
	var tpos := cast_pos_for(s, aim)
	if unit_cast and tgt != null and is_instance_valid(tgt):
		tpos = tgt.position
	mana -= sv(s, "mana")
	cds[s] = skill_cd(s)
	g.reveal(self)
	g.skill_fx(self, s, "cast", tpos, 0.0, {"tgt": tgt if unit_cast else null, "chg": chg})
	skill_now = s
	kit.cast(s, tgt if unit_cast else null, tpos, chg)
	skill_now = ""
	kit.on_cast(s)
	_item_cast(s)
	g.on_hero_cast(self, s, tpos, chg)

## what the items do when a skill goes off
func _item_cast(s: String) -> void:
	var x := sp()
	if float(x["spellblade"]) > 0.0 and blade_cd <= 0.0:
		blade_ready = true
	var ch: Array = x["cast_haste"]
	if not ch.is_empty():
		add_buff("haste", float(ch[1]), float(ch[0]), self)
	if s == "r":
		if not (x["r_rush"] as Array).is_empty():
			rush_t = float(x["r_rush"][0])
		if bool(x["r_refresh"]):
			for k in ["w", "q", "e"]:
				cds[k] = 0.0

## a knock-out or an assist: 收割环, 回响回路
func on_takedown() -> void:
	if dead:
		return
	var x := sp()
	if float(x.get("reap", 0.0)) > 0.0:
		g.heal(null, self, max_hp * float(x["reap"]))
	var rf: float = float(x.get("refund", 0.0))
	if rf > 0.0:
		for k in ["w", "q", "e"]:
			cds[k] = float(cds[k]) * (1.0 - rf)
		if rf >= 1.0:
			cds["r"] = float(cds["r"]) * 0.8

func _update_charge(d: float) -> void:
	if charging == "":
		return
	# hard crowd control interrupts a charge (D36): silence, stun, banish, taunt, being pulled or knocked away;
	# a root or a slow does not (you can charge in place)
	if silence > 0.0 or disabled() or pull != Vector2.ZERO or knock != Vector2.ZERO:
		charging = ""
		charge = 0.0
		return
	var cfg := charge_cfg()
	charge = minf(1.0, charge + d / maxf(0.05, float(cfg.get("time", 1.0)) * (1.0 - float(sp().get("charge_fast", 0.0)))))
	if not ctl_hold:
		var s := charging
		var c := charge
		charging = ""
		charge = 0.0
		if c >= float(cfg.get("min", 0.15)):
			_finish_cast(s, soft_target(s), ctl_aim, c)

func _control(d: float) -> void:
	var tt = taunter()
	var aim: Vector2 = tt.position if tt != null else ctl_aim
	var to := aim - position
	if to.length() > 2.0:
		face = to.angle()
	if cast_t >= 0.0:
		cast_t -= d
		if cast_t < 0.0:
			cast_t = -1.0
			_finish_cast(cast_skill, cast_target, aim, 0.0)
		return
	_update_charge(d)
	var mv: Vector2 = ctl_move.limit_length(1.0)
	if tt != null:
		mv = Vector2.ZERO if to.length() < atk_range() * 0.8 + float(tt.radius) else to.normalized()
	if mv.length() > 0.01 and not has_buff("root"):
		var spd := move_speed()
		if charging != "":
			spd *= 1.0 - (1.0 - float(charge_cfg().get("move", 0.5))) * float(sp().get("charge_move", 1.0))
		position = g.clamp_pos(position + mv * spd * d, radius)
	var want: bool = tt != null or (ctl_fire and charging == "")
	_update_attack(d, aim, want)

func _update_attack(d: float, aim: Vector2, want: bool) -> void:
	match atk_phase:
		0:
			if want and atk_ready <= 0.0:
				atk_phase = 1
				atk_t = float(def["atk_point"]) / (1.0 + as_bonus())
				atk_total = atk_t
		1:
			atk_t -= d
			if atk_t <= 0.0:
				_fire_attack(aim)
				atk_phase = 2
				atk_t = float(def["backswing"]) / (1.0 + as_bonus())
				atk_bs_total = atk_t
				atk_ready = atk_interval()
		2:
			atk_t -= d
			if atk_t <= 0.0:
				atk_phase = 0

## melee: radius of the swing arc (= attack range) and its full angle in radians
func melee_reach() -> float:
	return atk_range()

func melee_arc() -> float:
	return deg_to_rad(float(ST.get("arc", def.get("arc", 100.0))))

func proj_speed() -> float:
	return float(ST.get("pspd", def.get("proj_speed", 1100.0))) * Tune.BOLT_SPEED_MULT

## perception radius (AI) and camera height (player)
func vision() -> float:
	return float(ST.get("vision", def.get("vision", 900.0)))

## ranged basic attacks fly up to 1.5x the attack range
func bolt_reach() -> float:
	return atk_range() * 1.5

func _fire_attack(_aim: Vector2) -> void:
	recoil = 7.0
	g.reveal(self)
	var info := {"proc": false, "bonus": 0.0, "ls": 0.0}
	kit.on_attack_fire(null, info)
	if blade_ready:
		blade_ready = false
		blade_cd = 1.5
		info["blade"] = float(sp()["spellblade"]) * atk_dmg()
	var dmg: float = atk_dmg() * g.rng.randf_range(0.95, 1.05)
	var dir := Vector2.from_angle(face)
	stat_add("atk_fired")
	if bool(def["melee"]):
		var hits: Array = g.foes_in_arc(team, position, dir, melee_reach(), melee_arc())
		var hit_hero := false
		for u in hits:
			attack_hit(u, dmg, info)
			if bool(u.is_hero):
				hit_hero = true
		if hit_hero:
			stat_add("atk_hit")
		g.swing_fx(self, dir, bool(info.get("proc", false)) or float(info["bonus"]) > 0.0)
	else:
		g.spawn_bolt(self, position + dir * (radius + 8.0), dir, dmg, info)

func attack_hit(tgt, base: float, info: Dictionary) -> void:
	if not valid(tgt):
		return
	var spx := sp()
	var dmg: float = base + float(info.get("bonus", 0.0))
	if bool(info.get("far", false)):
		dmg *= 1.0 + float(spx.get("far_bonus", 0.0))
	var kind := "attack"
	var ex: Array = spx.get("execute", [])
	if not ex.is_empty() and float(tgt.hp) < float(tgt.max_hp) * float(ex[0]):
		dmg *= 1.0 + float(ex[1])
	var crit: Array = spx.get("crit", [0.0, 1.0])
	if float(crit[0]) > 0.0 and g.rng.randf() < float(crit[0]):
		dmg *= float(crit[1])
		kind = "crit"
	var dir: Vector2 = (tgt.position - position).normalized()
	var dealt: float = g.damage(self, tgt, dmg, kind, "phys", dir * 0.3, true)
	if is_player and not g.autopilot:       # one's own hits are heard over everything else
		g.own_hit(kind == "crit" or float(info.get("bonus", 0.0)) > 0.0, dealt <= 0.0)
	if dealt <= 0.0:
		return
	var ls: float = float(ST.get("ls", 0.0)) + float(info.get("ls", 0.0))
	if ls > 0.0 and hp < max_hp * float(spx.get("low_ls", 0.0)):
		ls *= 2.0   # 嗜血狂刃
	if ls > 0.0:
		var spill: float = dealt * ls - (max_hp - hp)
		g.heal(null, self, dealt * ls)
		var cap: float = max_hp * float(spx.get("overheal", 0.0))
		if spill > 0.0 and cap > 0.0:
			if barrier_t <= 0.0:
				by.erase("barrier")
			add_barrier(minf(cap, (barrier if barrier_t > 0.0 else 0.0) + spill), 5.0)
	if spx.has("frenzy"):
		_item_hit(tgt, dealt, spx, info)
	var ab: Array = spx.get("armor_break", [])
	if not tgt.dead and not ab.is_empty():
		tgt.deso_t = float(ab[1])
		tgt.deso_v = float(ab[0])
	# 超载线圈 / 风暴核心: every Nth attack (one count per swing or bolt) releases a chain arc
	var arc: Array = spx.get("arc", [])
	if not arc.is_empty() and not info.has("arc_counted"):
		info["arc_counted"] = true
		arc_n += 1
		if arc_n >= int(arc[0]):
			arc_n = 0
			g.item_chain(self, tgt, int(arc[1]), float(arc[2]))
	kit.on_attack_hit(tgt, info)

## the on-hit effects of the items
func _item_hit(tgt, _dealt: float, x: Dictionary, info: Dictionary) -> void:
	if not (x["frenzy"] as Array).is_empty() and not info.has("frenzy_counted"):
		info["frenzy_counted"] = true
		frenzy_n = mini(int(x["frenzy"][1]), frenzy_n + 1)
		frenzy_t = 5.0
	if tgt.dead:
		return
	if info.has("blade"):
		var bd: float = info["blade"]
		info.erase("blade")
		g.damage(self, tgt, bd, "proc", "magic")
		if tgt.dead:
			return
	var gi: Array = x["giant"]
	if not gi.is_empty() and not info.has("giant_counted"):
		info["giant_counted"] = true
		giant_n += 1
		if giant_n >= int(gi[0]):
			giant_n = 0
			g.damage(self, tgt, float(tgt.max_hp) * float(gi[1]), "proc", "magic")
			if tgt.dead:
				return
	var c: Array = x["chill"]
	if not c.is_empty() and (tgt.slow <= 0.0 or tgt.slow_pct <= float(c[0])):
		tgt.slow = maxf(float(tgt.slow), float(c[1]) * cc_mult())
		tgt.slow_pct = float(c[0])
	if not (x["atk_grievous"] as Array).is_empty():
		tgt.add_buff("grievous", float(x["atk_grievous"][1]), float(x["atk_grievous"][0]), self)
	if not (x["expose_hit"] as Array).is_empty():
		tgt.add_buff("expose", float(x["expose_hit"][1]), float(x["expose_hit"][0]), self)

## the clocks of the item effects; twice a second: burning, the heat of the 灼热器, is he running after somebody?
func _tick_items(d: float) -> void:
	blade_cd = maxf(0.0, blade_cd - d)
	rush_t = maxf(0.0, rush_t - d)
	if frenzy_n > 0:
		frenzy_t -= d
		if frenzy_t <= 0.0:
			frenzy_n = 0
	if adapt_n > 0:
		adapt_t = maxf(0.0, adapt_t - d)
		if adapt_t <= 0.0:
			adapt_n = 0
	if spell_shield_used and spell_shield_cd > 0.0:
		spell_shield_cd -= d
		if spell_shield_cd <= 0.0:
			spell_shield_used = false
	_pulse -= d
	if _pulse > 0.0:
		return
	_pulse += 0.5
	var x := sp()
	if not burn.is_empty():
		var src = burn["src"]
		g.damage(src if src != null and is_instance_valid(src) else null, self, float(burn["dps"]) * 0.5, "burn", "pure")
		if dead:
			return
		burn["t"] = float(burn["t"]) - 0.5
		if float(burn["t"]) <= 0.01:
			burn = {}
	var im: Array = x.get("immolate", [])
	if not im.is_empty():
		for u in g.blast(team, position, float(im[1])):
			g.damage(self, u, float(im[0]) * 0.5, "heat", "magic")
	chase_on = false
	if float(x.get("chase", 0.0)) > 0.0 and ctl_move.length() > 0.1:
		var f = g.nearest_foe(team, position, 1000.0)
		chase_on = f != null and f.is_hero and ctl_move.normalized().dot((f.position - position).normalized()) > 0.4

## next point to walk toward on the way to p: straight when the line is clear, otherwise the path
func steer_point(p: Vector2) -> Vector2:
	if g.terrain == null or not g.terrain.walk_blocked(position, p, radius):
		_path = PackedVector2Array()
		return p
	if _path.is_empty() or _path_goal.distance_to(p) > 48.0 or g.t - _path_t > 0.8:
		_path = g.terrain.path(position, p, radius + 2.0, team == 1)
		_path_goal = p
		_path_t = g.t
	while _path.size() > 1 and (position.distance_to(_path[0]) < 14.0 or not g.terrain.walk_blocked(position, _path[1], radius)):
		_path.remove_at(0)
	return _path[0] if not _path.is_empty() else p

# ============================================================ update
func update(d: float) -> void:
	if dead:
		for s in cds:   # cooldowns keep running while dead: a revive does not refresh them
			cds[s] = maxf(0.0, float(cds[s]) - d)
		return
	_prev_pos = position
	tick_status(d)
	hp = minf(max_hp, hp + hp_regen() * d)
	mana = minf(mana_max, mana + mp_regen() * d)
	for s in cds:
		cds[s] = maxf(0.0, float(cds[s]) - d)
	haste_t = maxf(0.0, haste_t - d)
	dd_t = maxf(0.0, dd_t - d)
	ms_buff_t = maxf(0.0, ms_buff_t - d)
	atk_ready = maxf(0.0, atk_ready - d)
	hurt_cd -= d
	var keep_b := []
	for bf in regen_buffs:
		bf["t"] = float(bf["t"]) - d
		if float(bf["t"]) > 0.0:
			keep_b.append(bf)
	regen_buffs = keep_b
	if knock != Vector2.ZERO or pull != Vector2.ZERO:
		position = g.clamp_pos(position + (knock + pull) * d, radius)
		knock = knock.move_toward(Vector2.ZERO, 1200.0 * d)
		pull = Vector2.ZERO
	_tick_items(d)
	if dead:
		return
	kit.tick(d)
	if dead:
		return
	if not dash.is_empty():
		_do_dash(d)
	elif kit.busy():
		pass
	elif stun > 0.0 or has_buff("banish"):
		interrupt()
	else:
		_control(d)
	vel = (position - _prev_pos) / maxf(d, 0.0001)
	_visuals(d)

func cast_point_total() -> float:
	return float(sdef[cast_skill].get("cast_point", 0.15)) if cast_skill != "" else 0.15

# ============================================================ dash (used by kits)
func start_dash(to: Vector2, speed: float, cb: Callable) -> void:
	var dest: Vector2 = g.clamp_pos(to, radius)
	if g.terrain != null:
		dest = g.terrain.sweep(position, dest, radius, true)   # dashes stop at walls and pillars
	dash = {"to": dest, "speed": speed, "cb": cb}
	atk_phase = 0
	cast_t = -1.0
	cmd = C.IDLE

func _do_dash(d: float) -> void:
	var to: Vector2 = dash["to"]
	var dv := to - position
	var step: float = float(dash["speed"]) * d
	if dv.length() > 1.0:
		face = dv.angle()
	if dv.length() <= step:
		position = to
		var cb: Callable = dash["cb"]
		dash = {}
		if cb.is_valid():
			cb.call()
	else:
		position += dv.normalized() * step

# ============================================================ life & death
func die() -> void:
	buffs = {}
	barrier = 0.0
	dead = true
	visible = false
	interrupt()
	dash = {}
	trail.clear_points()

func respawn(p: Vector2) -> void:
	position = p
	_reset_state()
	kit.reset()

func log_damage(src) -> void:
	if src != null and is_instance_valid(src) and src.is_hero and src.team != team:
		dmg_log[src.get_instance_id()] = [src, g.t]

# ============================================================ visuals
func _visuals(d: float) -> void:
	# pixel art never rotates by odd angles: top-down sprites turn in 90° steps (lossless), side-view sprites flip
	if str(def.get("spr_mode", "top")) == "side":
		spr.rotation = 0.0
		spr.flip_h = cos(face) < 0.0
	else:
		spr.rotation = roundf(face / (PI / 2.0)) * (PI / 2.0)
	var fdir := Vector2.from_angle(face)
	var glow := 0.0
	if atk_phase == 1:
		glow = clampf(1.0 - atk_t / maxf(atk_total, 0.01), 0.0, 1.0)
	elif cast_t > 0.0:
		glow = clampf(1.0 - cast_t / maxf(cast_point_total(), 0.01), 0.0, 1.0)
	elif charging != "":
		glow = charge
	recoil = move_toward(recoil, 0.0, 40.0 * d)
	spr.position = -fdir * (glow * 4.0 + recoil)
	# normal brightness at rest (no glow pass), a short lift while winding up / charging, white on a hit
	var col: Color = Color(1, 1, 1).lerp(Color(1.45, 1.45, 1.45), glow)
	if flash > 0.0:
		col = Color(1.6, 1.6, 1.6)
	if invuln > 0.0:
		col = Color(1.3, 0.9, 1.1, 0.55)
	if stun > 0.0:
		col = col * Color(0.7, 0.7, 0.8)
	spr.modulate = col
	var idle: int = int(Engine.get_process_frames() / 4 + get_instance_id()) % 2
	if spr.vframes == 2:
		var col_i: int = 3 if flash > 0.0 else (2 if glow > 0.35 else int(Engine.get_process_frames() / 20 + get_instance_id()) % 2)
		spr.frame = (0 if team == g.viewer_team() else 4) + col_i
	else:
		spr.frame = idle
	trail.add_point(position - fdir * 14.0)
	while trail.get_point_count() > 14:
		trail.remove_point(0)

# ============================================================ runes & signature abilities
## apply rune / signature mods (format: game/runes_db.gd). Call once, right after setup().
func apply_mods(mods: Array) -> void:
	if mods.is_empty() and rune_mods.is_empty():
		return
	rune_mods = mods.duplicate()
	mods_stats = {}
	mods_sp = []
	for m in mods:
		if str(m["type"]) == "sp":
			mods_sp.append({m["key"]: m["v"]})
		elif str(m["type"]) == "stat":
			mods_stats[m["key"]] = float(mods_stats.get(m["key"], 0.0)) + float(m["v"])
	_upg_state = "?"
	recalc()

## hero upgrades (特化芯片 -> def["shard"], 终极协议 -> def["scepter"]) use the same mod format as runes.
## sdef = the shared HeroesDB skills, patched by rune mods and owned upgrades (rebuilt when they change)
var rune_mods: Array = []
var _upg_state := ""

func _sync_skill_mods() -> void:
	var state := "%s%s" % [shard_owned, has_scepter()]
	if state == _upg_state:
		return
	_upg_state = state
	var mods: Array = rune_mods.duplicate()
	if shard_owned:
		mods.append_array(def.get("shard", []))
	if has_scepter():
		mods.append_array(def.get("scepter", []))
	sdef = Tune.skills(hid, def["skills"])
	var touched := false
	for m in mods:
		var ty := str(m["type"])
		if ty == "stat" or ty == "sp":
			continue
		if not touched:
			sdef = sdef.duplicate(true)   # never patch the shared HeroesDB definition
			touched = true
		match ty:
			"skill":
				var st: Dictionary = sdef[m["skill"]]
				if m.has("op"):
					_patch_effects(st.get("effects", []), str(m["op"]), str(m["key"]), m)
				elif st.has(m["key"]):
					st[m["key"]] = _patch_value(st[m["key"]], m)
			"append":
				var st2: Dictionary = sdef[m["skill"]]
				if st2.has("effects"):
					st2["effects"].append((m["effect"] as Dictionary).duplicate(true))
	if "_meta_cache" in kit:
		kit._meta_cache = {}

func _patch_effects(effects: Array, op: String, key: String, m: Dictionary) -> void:
	for e in effects:
		if str(e.get("do", "")) == op and e.has(key):
			e[key] = _patch_value(e[key], m)
		for sub in ["then", "each"]:
			if e.has(sub):
				_patch_effects(e[sub], op, key, m)

func _patch_value(v, m: Dictionary):
	if v is Dictionary:
		var dct: Dictionary = (v as Dictionary).duplicate(true)
		dct["v"] = _patch_value(dct.get("v", 0.0), m)
		return dct
	if v is Array:
		var out := []
		for x in v:
			out.append(_patch_value(x, m))
		return out
	var f := float(v)
	if m.has("mul"):
		f *= float(m["mul"])
	if m.has("add"):
		f += float(m["add"])
	return f

func stat_add(key: String, v := 1.0) -> void:
	stats[key] = float(stats.get(key, 0.0)) + v

