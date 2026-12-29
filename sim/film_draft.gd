extends "res://sim/film_feel.gd"
## A film of 禁选 and 对阵 in the new look: a hand looks at heroes, bans, picks, until both teams meet.
##   xvfb-run … godot … --write-movie /tmp/x.avi --fixed-fps 30 --script res://sim/film_draft.gd -- [pics=/tmp/d at=1.0,3.0,…]   (pictures instead of / besides the film)
const Draft := preload("res://game/league/draft.gd")
const Season2 := preload("res://game/league/season.gd")
const Stg := preload("res://toy/stage.gd")
var tm := 0.0
var marks: Array = []

func _process(_d: float) -> bool:
	tm += 1.0 / 30.0
	if o.has("still"):                       # pictures only: draw just before each one
		RenderingServer.render_loop_enabled = not on or (not marks.is_empty() and tm - t0 > float(marks[0]) - 0.14)
	if on and not marks.is_empty() and tm - t0 >= float(marks[0]):
		var x = marks.pop_front()
		_pic(str(x))
	return false
var on := false
var t0 := 0.0

func _pic(x: String) -> void:
	await RenderingServer.frame_post_draw
	var im: Image = root.get_texture().get_image()        # linear light: encode before looking at it (pictures of the film are right)
	im.convert(Image.FORMAT_RGB8)
	im.save_png("%s_%s.png" % [o["pics"], x])

func _run() -> void:
	await _wait(0.2)
	lg = main.lg
	if o.has("pics"):
		marks = Array(str(o["at"]).split(","))
	_enter()
	while Calendar.day(s5) < Calendar.MATCH_DAY:
		Calendar.run_day(s5)
	lg._open_series(Season2.human_series(s5))
	while Draft.veto_action(lg.cur["veto"]) != "done":
		Draft.veto_apply(lg.cur["veto"], str(Draft.veto_left(lg.cur["veto"])[0]))
	lg._step_timer.stop()
	lg.refresh()
	_hand()
	hand = Vector2(640, 520)
	on = true
	t0 = tm
	lg._start_map_draft()
	if o.has("hint"):                        # the first-time hint and the last ten seconds
		lg.bc.t_left = 9.4
		lg.bc.pages["draft"].tell("禁用两个你最怕的英雄：先看对手的 ★ 招牌。")
	var n := 0
	while not Draft.done(lg.cur["draft"]) and n < 400:
		n += 1
		var cur2: Array = Draft.current(lg.cur["draft"])
		if int(cur2[1]) != lg.human_side:
			await _wait(0.1)
			continue
		var pg = lg.bc.pages["draft"]
		await _wait(0.55)
		var ok: Array = Draft.available(lg.cur["draft"], lg.human_side, str(cur2[0]))
		var pick := str(lg.bc.suggest)
		var other := str(ok[(n * 7) % ok.size()])
		var spot := func(h: String) -> Vector2:
			var b: Button = pg.tiles[h]["b"]
			return b.get_global_rect().get_center() + Vector2(0, 10)
		await _to(spot.call(other), 0.35)
		await _wait(0.5)
		await _click(spot.call(pick), 0.35)
		await _wait(0.55)
		await _click(Vector2(640, 688), 0.32)
		await _wait(0.2)
	await _wait(5.0)
	quit()
