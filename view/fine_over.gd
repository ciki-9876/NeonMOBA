extends RefCounted
## What is drawn over the fight in the new look (样片): health bars with a trailing chip, numbers that pop and add up.
## Less than today on purpose: no names in one's own match (the figure, the colour and the badge say it), a skill is only named when it is an ultimate.
const INK := Color(0.09, 0.06, 0.20, 0.92)
const NUM := preload("res://ui/fine/num.gd")
var vw
var chip := {}                 # hero -> share of the bar the white chip still covers
var pops: Array = []           # {p, t, v, text, col, size, dx, key}
var hurt := {}                 # hero -> 0..1, the bar jumps when he is hit

func step(d: float) -> void:
	for h in vw.gm.heroes:
		var k: float = clampf(h.hp / h.max_hp, 0.0, 1.0)
		var c: float = float(chip.get(h, k))
		var hu: float = float(hurt.get(h, 0.0))
		if c > k + 0.001:
			if c - k > 0.004 and hu <= 0.0:
				hu = 1.0
			c = maxf(k, c - d * (0.18 + (c - k) * 2.2))
		else:
			c = k
			hu = 0.0
		chip[h] = c
		hurt[h] = maxf(0.001, hu - d * 5.0) if hu > 0.0 else 0.0
	for q in pops:
		q["t"] = float(q["t"]) + d
	pops = pops.filter(func(q): return float(q["t"]) < float(q["life"]))

func pop(pos: Vector2, text: String, style: String) -> void:
	var col := Color.WHITE
	var size := 21
	match style:
		"big": col = Color("ffd84a"); size = 33
		"skill", "skill_tank", "skill_carry", "skill_support": col = Color("ffe9a8"); size = 27
		"crit": col = Color("ff9a3c"); size = 32
		"heal": col = Color("7dffb0"); size = 25
		"gold": col = Color("ffd84a"); size = 18
		"memory": col = Tok.MEMORY; size = 26
	var raw := text.trim_prefix("+").trim_suffix("!")
	var key := ""
	if raw.is_valid_int() and style != "gold":
		key = "heal" if style == "heal" else "dmg"
		for q in pops:                    # several hits on one hero within a moment are one number
			if q["key"] == key and float(q["t"]) < 0.32 and (q["at"] as Vector2).distance_to(pos) < 60.0:
				q["v"] = int(q["v"]) + int(raw)
				q["text"] = ("+%d" if key == "heal" else "%d") % int(q["v"])
				q["t"] = minf(float(q["t"]), 0.05)
				q["at"] = pos
				if size > int(q["size"]):
					q["size"] = size
					q["col"] = col
				q["size"] = mini(40, int(q["size"]) + 1)
				return
	if key == "" and style == "big":           # a shout is not repeated on the same spot
		for q in pops:
			if q["text"] == text and float(q["t"]) < 0.9 and (q["at"] as Vector2).distance_to(pos) < 160.0:
				return
		size = 27
	if pops.size() > 30:
		pops.pop_front()
	var side: float = vw.rng.randf_range(-1.0, 1.0)
	pops.append({"p": vw.p3(pos, 1.62 if key != "" else 2.25), "at": pos, "t": 0.0, "v": int(raw) if raw.is_valid_int() else 0, "text": text.trim_suffix("!") if key != "" else text, "col": col, "size": size, "dx": side * 26.0 + (18.0 if side > 0 else -18.0), "key": key,
		"life": 0.80 if key != "" else 1.0, "low": style == "heal"})

func draw_pops(o: CanvasItem) -> void:
	for q in pops:
		var t: float = q["t"]
		var u: float = minf(t / 0.55, 1.0)
		var at: Vector2 = vw.cam3.unproject_position(q["p"]) / vw._s2()
		at += Vector2(float(q["dx"]) * (1.0 - pow(1.0 - u, 2.0)), -46.0 * (1.0 - pow(1.0 - u, 3.0)) + 18.0 * u * u)
		var s: float = 1.0 + 0.75 * pow(maxf(0.0, 1.0 - t / 0.11), 2.0)
		var al: float = clampf((float(q["life"]) - t) / 0.25, 0.0, 1.0)
		NUM.draw(o, at, str(q["text"]), int(q["size"]), q["col"], al, s)

func bar(o: CanvasItem, h, w: float) -> void:
	var at: Vector2 = vw._bar_at(h, w)
	var own: bool = h.is_player and not vw.hd.bc_watch
	var col: Color = vw.side_col(h.team) if not own else Color("5fe08c")
	var hu: float = float(hurt.get(h, 0.0))
	at.y -= 3.0 * sin(hu * PI)
	var hh := 9.0
	o.draw_style_box(vw._sb(INK, 6), Rect2(at - Vector2(3, 3), Vector2(w + 6, hh + 10)))
	var k: float = clampf(h.hp / h.max_hp, 0.0, 1.0)
	var c: float = float(chip.get(h, k))
	if c > k:
		o.draw_style_box(vw._sb(Color("fff2d8"), 3), Rect2(at, Vector2(w * c, hh)))
	if k > 0.03:
		o.draw_style_box(vw._sb(col.darkened(0.18), 3), Rect2(at, Vector2(w * k, hh)))
		o.draw_rect(Rect2(at + Vector2(1, 1), Vector2(maxf(0.0, w * k - 2), hh * 0.48)), col.lightened(0.22))
	if h.barrier > 0.0:
		var bw: float = minf(w * 0.5, w * h.barrier / h.max_hp)
		o.draw_rect(Rect2(at + Vector2(minf(w * k, w - bw), 0), Vector2(bw, hh)), Color(0.93, 0.96, 1.0))
	var step_hp := 250.0
	var i := 1
	while i * step_hp < h.max_hp:
		o.draw_rect(Rect2(at + Vector2(w * i * step_hp / h.max_hp - 0.5, 0), Vector2(1, hh * (1.0 if i % 4 == 0 else 0.55))), Color(INK, 0.75))
		i += 1
	o.draw_rect(Rect2(at + Vector2(0, hh + 1.5), Vector2(w * clampf(h.mana / h.mana_max, 0.0, 1.0), 2.5)), Color(0.42, 0.64, 1.0))
	var bc: Vector2 = at + Vector2(-7, hh * 0.5 + 1)
	o.draw_circle(bc, 10.5, INK)
	o.draw_circle(bc, 8.5, {"tank": Tok.TANK, "carry": Tok.CARRY, "support": Tok.SUPPORT}.get(h.role(), Tok.T2))
	Art.draw_role(o, bc, 5.2, h.role(), INK)
	if vw.hd.bc_watch:
		vw._label(at + Vector2(-20, -8), str(h.display_name()), w + 40, 13, col.lightened(0.45))
	var kc := -1.0
	if h.charging != "":
		kc = h.charge
	elif h.casting() and h.cast_t > 0.0 and h.cast_skill == "r":
		kc = clampf(1.0 - h.cast_t / maxf(h.cast_point_total(), 0.01), 0.0, 1.0)
		if h.sdef.has("r"):
			vw._label(at + Vector2(-30, -9), str(h.sdef["r"]["name"]), w + 60, 17, Color("ffe08a"))
	if kc >= 0.0:
		o.draw_style_box(vw._sb(INK, 3), Rect2(at + Vector2(-1, 16), Vector2(w + 2, 7)))
		o.draw_style_box(vw._sb(Tok.WARN if kc >= 1.0 else Color("fff0c4"), 2), Rect2(at + Vector2(0, 17), Vector2(maxf(4.0, w * kc), 5)))
	var x: float = at.x + w + 6.0
	for sn in vw.ST_ICON:
		var on: bool = h.stun > 0.0 if sn == "stun" else h.silence > 0.0 if sn == "silence" else h.mark > 0.0 if sn == "mark" else h.charged > 0.0 if sn == "charged" else h.has_buff(sn)
		var tx = vw._st(str(vw.ST_ICON[sn]))
		if on and tx != null:
			o.draw_texture_rect(tx, Rect2(Vector2(x, at.y - 7), Vector2(24, 24)), false)
			x += 24.0
