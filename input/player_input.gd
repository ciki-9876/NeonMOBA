extends Node2D
const TokW := preload("res://ui/kit/tok_world.gd")
## Player control (3C): WASD move, mouse aim, left button = basic attack (hold to keep firing),
## right button = the hero's signature skill, Q / E / R = skills toward the cursor.
## Every skill is hold-to-preview: key down shows what it would cover (game/preview.gd), key up casts it; the right button or
## Esc drops a Q / E / R preview. A skill that charges starts charging on key down and fires on key up, as before.
## Captain's orders (game/orders.gd): 1–4 = 集合 / 开打 / 撤 / 守核心, F or the middle button = 集火 / 保护 by what it points at.
## Writes the hero's virtual controller (hero.gd ctl_*) every frame; the AI writes the same controller.
## (split out of the old monolithic main.gd — see docs/架构说明.md)

const C = preload("res://game/consts.gd")
const Unit = preload("res://unit.gd")
const Hero = preload("res://hero.gd")
const HeroAI = preload("res://hero_ai.gd")
const TeamAI = preload("res://team_ai.gd")
const HeroesDB = preload("res://heroes_db.gd")
const ItemsDB = preload("res://items_db.gd")
const Grid = preload("res://view/grid.gd")
const Ring = preload("res://view/ring.gd")
const Preview = preload("res://game/preview.gd")

const MatchT = preload("res://game/match.gd")
var gm: MatchT

const PresenterT = preload("res://view/presenter.gd")
var vw: PresenterT
const HudT = preload("res://ui/hud.gd")
var hd: HudT
const ShopUIT = preload("res://ui/shop_ui.gd")
var shp: ShopUIT
const MenusT = preload("res://ui/menus.gd")
var mnu: MenusT
## main.gd (composition root)
var app: Node = null

# player control
const SKILL_KEYS := {KEY_Q: "q", KEY_E: "e", KEY_R: "r"}
var targeting := ""        # the skill whose key is held (its preview is on screen)
var selected: Node2D = null
var right_held := false
var right_t := 0.0
var marker_pos := Vector2.ZERO
var marker_t := 0.0
var marker_col := Color.GREEN
# ============================================================ input
func _league() -> bool:
	return app != null and "lg" in app and app.lg != null and app.lg.active()

func _pause_hint() -> void:
	if not gm.paused:
		hd.sub_lbl.text = ""
		return
	hd.sub_lbl.text = ("[ Esc 继续    Q 结束本图（剩余部分直接出结果） ]" if _league() else "[ Esc 继续    Q 退出到菜单 ]") \
		+ "\n[ S 屏幕震动：%s    H 命中顿帧：%s ]" % [FxPrefs.on_off(FxPrefs.shake), FxPrefs.on_off(FxPrefs.hitstop)]

func _unhandled_input(ev: InputEvent) -> void:
	if ev is InputEventKey and not ev.pressed and SKILL_KEYS.has(ev.physical_keycode):
		_release(str(SKILL_KEYS[ev.physical_keycode]))
		return
	if ev is InputEventKey and ev.pressed and not ev.echo:
		var k: int = ev.physical_keycode
		if gm.state == C.S.MENU:
			if mnu.main_menu.handle_key(ev.keycode):
				get_viewport().set_input_as_handled()
			return
		if gm.state == C.S.SELECT:
			if k == KEY_ESCAPE: mnu._show_menu()
			elif k in [KEY_ENTER, KEY_KP_ENTER] and mnu.menu_arena.visible: mnu._start_from_menu()
			return
		if gm.state == C.S.END:
			if gm.dead_timer > 0.6:
				if _league():
					if k in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER, KEY_ESCAPE]: app.lg.on_match_done()
				elif k == KEY_R or k == KEY_SPACE or k == KEY_ENTER: gm._restart()
				elif k == KEY_ESCAPE: mnu._show_menu()
			return
		if k == KEY_ESCAPE:
			if shp.shop_open:
				shp._close_shop()
			elif hd.stats_panel.visible:
				hd.stats_panel.visible = false
			elif targeting != "":
				targeting = ""
			else:
				gm.paused = not gm.paused
				hd.center_lbl.label_settings.font_size = 72
				hd.center_lbl.label_settings.font_color = Color(0.4, 1.0, 1.0)
				hd.center_lbl.modulate.a = 1.0
				hd.center_lbl.text = "暂停" if gm.paused else ""
				hd.center_lbl.label_settings.font_color = TokW.T1
				hd.end_dim.visible = gm.paused
				_pause_hint()
			return
		if gm.paused:
			if k == KEY_S or k == KEY_H:
				if k == KEY_S: FxPrefs.shake = not FxPrefs.shake
				else: FxPrefs.hitstop = not FxPrefs.hitstop
				FxPrefs.save_prefs()
				_pause_hint()
				return
			if k == KEY_Q:
				gm.paused = false
				if _league():
					app.lg.on_match_done(true)   # the rest of this map is decided by the instant resolver
				else:
					mnu._show_menu()
			return
		# spectating a league map: camera mode keys (A5)
		if hd.bc_watch:
			if k == KEY_V:
				vw.set_cam_mode({"director": "follow", "follow": "free", "free": "director"}[vw.cam_mode])
				return
			if k == KEY_F:
				vw.set_cam_mode("follow")
				return
			if k == KEY_X:
				vw.toggle_speed()
				return
		if k == KEY_B:
			if shp.shop_open: shp._close_shop()
			else: shp._open_shop()
			return
		if k == KEY_TAB:
			hd.board.visible = not hd.board.visible
			hd._update_board()
			return
		if k == KEY_C:
			hd.stats_panel.visible = not hd.stats_panel.visible
			return
		if shp.shop_open:
			return
		if k == KEY_SPACE and gm.rounds != null and gm.rounds.phase == "buy" and not gm.autopilot and not hd.bc_watch:
			gm.rounds.ready_now = true       # done shopping: the round starts at once
			return
		# round mode: the dead player decides on reviving (R = start the countdown, X = stay down)
		if gm.player != null and gm.player.dead and gm.rounds != null and gm.player.revive_wait and not gm.autopilot:
			if k == KEY_R:
				if not gm.rounds.request_revive(gm.player):
					hd.toast(gm.rounds.revive_block(gm.player), Color(1.0, 0.6, 0.6), 2.0)
					vw.sfx("deny", 1.0, -3.0, 0.15)
				return
			if k == KEY_X:
				gm.rounds.decline_revive(gm.player)
				return
		var order_map := {KEY_1: "gather", KEY_2: "fight", KEY_3: "back", KEY_4: "core"}
		if gm.orders != null and (order_map.has(k) or k == KEY_F):
			if k == KEY_F:
				_order_mark()
			else:
				_order(order_map[k])
			return
		if SKILL_KEYS.has(k):
			_begin(str(SKILL_KEYS[k]))
		elif k == KEY_F6 and bool(gm.last_cfg.get("setup", {}).get("league_watch", false)):
			hd.toast("观战中：比赛由 AI 进行", Color(0.6, 1.0, 1.0), 2.0)
		elif k == KEY_F6:
			gm.set_autopilot(not gm.autopilot)
			hd.toast("AI 托管：%s（F6 切换）" % ("开" if gm.autopilot else "关"), Color(0.6, 1.0, 1.0), 2.5)
		elif k == KEY_F10 and OS.is_debug_build():
			gm.god = not gm.god  # dev shortcut: invulnerable hero for testing
			hd.toast("测试免疫伤害：%s" % ("开" if gm.god else "关"), Color(1, 1, 0.5), 2.0)
		elif k == KEY_F7 and OS.is_debug_build():
			gm.player.gold += 3000.0  # dev shortcut: +3000 gold

	elif ev is InputEventMouseButton:
		if gm.state != C.S.PLAY or gm.paused or shp.shop_open or gm.player == null or gm.autopilot:
			return
		if ev.button_index == MOUSE_BUTTON_MIDDLE and ev.pressed and gm.orders != null:
			_order_mark()
		if ev.button_index == MOUSE_BUTTON_RIGHT:
			right_held = ev.pressed
			if not ev.pressed:
				_release("w")
			elif targeting != "" and targeting != "w":
				targeting = ""                       # drops the preview; the right-click skill stays unused
				vw.sfx("select", 0.7, -10.0, 0.1)
			elif gm.player.sdef["w"].has("charge"):
				_press("w")
			else:
				_begin("w")

## key down: check what can be checked without an aim, then show the preview until the key comes up
func _begin(s: String) -> void:
	var p = gm.player
	if p == null or p.dead or gm.autopilot or gm.state != C.S.PLAY:
		return
	var err: String = "正在蓄力" if p.charging != "" else p.ready_error(s)
	if err != "":
		_deny(err, s)
		return
	targeting = s

## key up: cast what was being previewed (nothing when the preview was dropped or another key took over)
func _release(s: String) -> void:
	if targeting != s:
		return
	targeting = ""
	if gm.state == C.S.PLAY and not gm.paused and not shp.shop_open:
		_press(s)

## the picture of the held skill; {} when nothing is held. A charging skill shows its shape at the current charge
func preview() -> Dictionary:
	var p = gm.player
	if p == null or p.dead or gm.autopilot or gm.state != C.S.PLAY:
		return {}
	if targeting != "":
		return Preview.of(p, targeting, p.ctl_aim)
	if p.charging != "":
		return Preview.of(p, p.charging, p.ctl_aim, p.charge)
	return {}

## a key let go while the window is in the background never arrives: drop the preview instead of casting later
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		targeting = ""

func _press(s: String) -> void:
	if gm.player == null or gm.player.dead or gm.autopilot:
		return
	gm.player.ctl_aim = _aim(true)
	var err: String = gm.player.press(s)
	if err != "":
		_deny(err, s)

# ------------------------------------------------------------ captain's orders (game/orders.gd)
func _order(id: String, unit = null) -> void:
	var err: String = gm.orders.give(id, unit)
	if err != "":
		_deny(err)
		return
	vw.sfx("select")
	if not GameSettings.orders_used:        # the first-time hint has done its job
		GameSettings.orders_used = true
		GameSettings.save_all()

## F / middle button: an opponent = 集火, a team mate or oneself = 保护. Uses the real mouse position (no hands spread).
func _order_mark() -> void:
	var why: String = gm.orders.block_reason()
	if why != "":
		_deny(why)
		return
	var u = _order_target(vw.aim_point())
	if u == null:
		_deny("把鼠标指向对手或队友")
		return
	_order("protect" if u.team == gm.player.team else "focus", u)

## the hero the mouse means: the nearest one right at it (visible opponent, team mate, oneself),
## otherwise the nearest visible opponent within 260
func _order_target(p: Vector2):
	var best = null
	var bd := 1e9
	for h in gm.heroes:
		var d: float = p.distance_to(h.position)
		if not h.dead and gm.visible_to(h, gm.player.team) and d <= h.radius + 60.0 and d < bd:
			bd = d
			best = h
	if best != null:
		return best
	bd = 260.0
	for h in gm.heroes:
		var d2: float = p.distance_to(h.position)
		if not h.dead and h.team != gm.player.team and gm.visible_to(h, gm.player.team) and d2 <= bd:
			bd = d2
			best = h
	return best

func _unit_at(p: Vector2, foes_only: bool):
	var best_u = null
	var bd := 1e9
	for h in gm.heroes:
		if h.dead or h == gm.player: continue
		if foes_only and (h.team == gm.player.team or not h.targetable()): continue
		var d2: float = p.distance_to(h.position)
		if d2 < h.radius + 18.0 and d2 < bd:
			bd = d2
			best_u = h
	return best_u

func _ally_at(p: Vector2):
	var best_u = null
	var bd := 1e9
	for h in gm.heroes:
		if h.dead or h.team != gm.player.team:
			continue
		var dd: float = p.distance_to(h.position)
		if dd < h.radius + 70.0 and dd < bd:
			bd = dd
			best_u = h
	return best_u

func _marker(p: Vector2, col: Color) -> void:
	marker_pos = p
	marker_t = 0.45
	marker_col = col

## says no: slot = the skill that did not go off (over the hero and on its tile), "" = something else (the line above the dock)
func _deny(msg: String, slot := "") -> void:
	var over: bool = slot != "" and vw.get("fover") != null and bool(vw.get("toy"))
	if hd.skin != null:
		hd.skin.refuse(slot, _why_kind(msg))
	if over:
		vw.get("fover").refuse(msg, _why_kind(msg))
	else:
		hd.deny_lbl.text = msg
		hd.deny_lbl.modulate.a = 1.0
		var tw := hd.deny_lbl.create_tween()
		tw.tween_interval(0.8)
		tw.tween_property(hd.deny_lbl, "modulate:a", 0.0, 0.4)
	vw.sfx("deny", 1.0 if _why_kind(msg) != "cd" else 1.25, -3.0 if _why_kind(msg) != "cd" else -11.0, 0.15)

static func _why_kind(msg: String) -> String:
	if msg.begins_with("蓝不够"):
		return "mana"
	if msg.begins_with("冷却中") or msg.begins_with("正在") or msg.contains("被动技能"):
		return "cd"
	for w in ["晕眩", "沉默", "嘲讽", "星界", "打断", "定身"]:
		if msg.contains(w):
			return "cc"
	return "other"

## a skill that had been started and never went off: stunned or silenced in the middle of it (nothing told the player so far)
var _was := {"s": "", "charge": false, "cd": 0.0}
func _watch_cast() -> void:
	var p = gm.player
	if p == null or gm.autopilot or gm.state != C.S.PLAY or p.dead:
		_was["s"] = ""
		return
	var s: String = str(_was["s"])
	if s != "" and not (p.casting() and p.cast_skill == s) and p.charging != s:
		if float(p.cds[s]) <= float(_was["cd"]):              # it did not go off
			var why: String = p.cc_word()
			if why != "":
				_deny("被%s打断" % why, s)
			elif bool(_was["charge"]) and not p.ctl_hold:
				_deny("蓄力太短，没放出去", s)
			elif p.mana < p.sv(s, "mana"):
				_deny("蓝不够", s)
			elif not p.dash.is_empty() or p.knock != Vector2.ZERO:
				_deny("施法被打断", s)
	_was["s"] = p.cast_skill if p.casting() else p.charging
	_was["charge"] = p.charging != ""
	if str(_was["s"]) != "":
		_was["cd"] = float(p.cds[_was["s"]])

## the mouse in the arena, through the captain's hands when they count (game/hands.gd, D35)
func _aim(_press_now: bool) -> Vector2:
	var p: Vector2 = vw.aim_point()
	if gm.hands == null:
		return p
	gm.hands.raw = p
	return gm.hands.now(gm.player)

## every frame: WASD + mouse into the player's controller (skipped while the AI drives it: F6)
func _hold_move(_d: float) -> void:
	var h = gm.player
	if h == null or gm.autopilot:
		return
	if gm.state != C.S.PLAY or gm.paused or shp.shop_open or h.dead:
		h.ctl_move = Vector2.ZERO
		h.ctl_fire = false
		h.ctl_hold = false
		return
	var mv := Vector2.ZERO
	if Input.is_physical_key_pressed(KEY_W): mv.y -= 1.0
	if Input.is_physical_key_pressed(KEY_S): mv.y += 1.0
	if Input.is_physical_key_pressed(KEY_A): mv.x -= 1.0
	if Input.is_physical_key_pressed(KEY_D): mv.x += 1.0
	h.ctl_move = mv.normalized()
	h.ctl_aim = _aim(false)
	h.ctl_fire = Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	h.ctl_hold = Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)

func _inp_world_cleared() -> void:
	selected = null
	targeting = ""

func _inp_match_started() -> void:
	selected = gm.player

func _inp_match_ended(_win: bool) -> void:
	targeting = ""

## per-frame input housekeeping that used to be done inside the simulation
func _inp_tick() -> void:
	if selected != null and (not is_instance_valid(selected) or (not selected.is_hero and selected.dead)):
		selected = gm.player
	_watch_cast()
	if targeting != "" and gm.player != null and not gm.player.dead and gm.player.cc_word() != "" and not gm.autopilot:
		_deny("被%s，放不出来" % gm.player.cc_word(), targeting)
		targeting = ""
	if targeting != "" and (gm.player == null or gm.player.dead or gm.player.silence > 0.0 or gm.autopilot or gm.paused or shp.shop_open):
		targeting = ""
