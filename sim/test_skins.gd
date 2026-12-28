extends SceneTree
## Colour schemes of the new look (ui/kit/skins.gd): every word can be read, no two tokens are the same colour (switching maps one to
## the other), no orange, and switching back to today's look gives exactly today's tokens.
##   godot --headless --path . --script res://sim/test_skins.gd
const Skins := preload("res://ui/kit/skins.gd")
var fails := 0
func ok(c: bool, m: String) -> void:
	if not c:
		fails += 1
		print("  FAIL ", m)

static func lin(v: float) -> float:
	return v / 12.92 if v <= 0.03928 else pow((v + 0.055) / 1.055, 2.4)
static func lum(c: Color) -> float:
	return 0.2126 * lin(c.r) + 0.7152 * lin(c.g) + 0.0722 * lin(c.b)
static func contrast(a: Color, b: Color) -> float:
	var x := lum(a)
	var y := lum(b)
	return (maxf(x, y) + 0.05) / (minf(x, y) + 0.05)

func _init() -> void:
	var was := Tok.table()
	for id in Skins.ORDER:
		var d := Skins.get_skin(id)
		var t: Dictionary = d["tok"]
		var seen := {}
		for k in t:
			var h: String = (t[k] as Color).to_html(false)
			ok(not seen.has(h), "%s: %s and %s are the same colour" % [id, k, seen.get(h, "")])
			seen[h] = k
		if id == "ember":
			continue
		var pane: Color = Color(d["glass"], 1.0)
		var rows := [["T1 on BG1", t["T1"], t["BG1"], 7.0], ["T2 on BG1", t["T2"], t["BG1"], 4.5], ["T3 on BG1", t["T3"], t["BG1"], 3.0], ["T1 on BG0", t["T1"], t["BG0"], 7.0], ["T1 on BTN", t["T1"], t["BTN"], 5.5],
			["txt on pane", d["txt"], pane, 7.0], ["sub on pane", d["sub"], pane, 4.5], ["mut on pane", d["mut"], pane, 3.0], ["key on pane", d["key"], pane, 3.5],
			["words on the accent", d["on"], d["accent"], 3.0], ["BG0 on AMBER (main button)", t["BG0"], t["AMBER"], 3.0], ["HUD words on their plate", d["ink"], d["plate"], 7.0], ["HUD quiet words", d["inks"], d["plate"], 4.5]]
		for k in ["CYAN", "WIN", "LOSE", "WARN", "TANK", "CARRY", "SUPPORT", "PINK", "MEMORY"]:
			rows.append([k + " on BG1", t[k], t["BG1"], 3.0])
		for p in ["win", "lose"]:
			rows.append([p + ": title on its stroke", d[p]["band_on"], d[p]["band"], 2.8])
		for r in rows:
			var c := contrast(r[1], r[2])
			ok(c >= float(r[3]), "%s: %s has contrast %.2f, needs %.1f" % [id, r[0], c, r[3]])
		for k in ["AMBER", "SEL", "WARN", "CARRY", "PINK"]:
			var c: Color = t[k]
			ok(not (c.h * 360.0 > 14.0 and c.h * 360.0 < 40.0 and c.s > 0.45 and c.v > 0.5), "%s: %s is orange" % [id, k])
	for id in Skins.ORDER:
		Skins.use(id)
	ok(Tok.AMBER == Color("FF9F43"), "the old scheme is today's tokens")
	Skins.use("sky")
	ok(Tok.BG1 == Color("F8FBFF") and Tok.outline(Tok.T1).r > 0.9 and Skins.now(Color("FF9F43")) == Tok.AMBER, "a scheme is in use")
	Skins.use("")
	for k in was:
		ok(Tok.table()[k] == was[k], "back to today's look: " + k)
	print("RESULT: %d failure(s)" % fails)
	quit(1 if fails > 0 else 0)
