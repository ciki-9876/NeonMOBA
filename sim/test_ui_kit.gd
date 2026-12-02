extends SceneTree
## Design-system checks (headless):  godot --headless --path . --script res://sim/test_ui_kit.gd
## 1. lint: migrated files have no Color( literals, no off-tier font sizes, no off-palette BBCode colours
## 2. tokens: snap helpers, palette values
## 3. theme: every variant exists, neon.tres loads and matches the generator
## 4. kit: components build, danger button needs two clicks

var fails := 0

func ok(cond: bool, msg: String) -> void:
	if cond:
		print("  ok   ", msg)
	else:
		print("  FAIL ", msg)
		fails += 1

func _read(path: String) -> String:
	var f := FileAccess.open(path, FileAccess.READ)
	return f.get_as_text() if f != null else ""

func _init() -> void:
	print("== lint")
	var migrated := ["res://ui/shell.gd", "res://ui/menus.gd", "res://ui/shop_ui.gd", "res://ui/league_ui.gd", "res://ui/kit/kit.gd"]
	var pal_hex: Array[String] = []
	for k in Tok.PALETTE:
		pal_hex.append((Tok.PALETTE[k] as Color).to_html(false).to_lower())
	var re_hex := RegEx.create_from_string("\\[color=#([0-9a-fA-F]{6})\\]")
	var re_lbl := RegEx.create_from_string("_label\\((\\d+)")
	var re_fs := RegEx.create_from_string("font_size(?:\", |=)(\\d+)")
	for p in migrated:
		var t := _read(p)
		ok(t != "", p + " readable")
		ok(not "Color(" in t, p + " has no Color( literal")
		var bad_hex := 0
		for m in re_hex.search_all(t):
			if not (m.get_string(1).to_lower() in pal_hex):
				bad_hex += 1
		ok(bad_hex == 0, p + " BBCode colours all in palette (bad=%d)" % bad_hex)
		var bad_sz := 0
		for rx in [re_lbl, re_fs]:
			for m in rx.search_all(t):
				if not (int(m.get_string(1)) in Tok.TIERS):
					bad_sz += 1
		ok(bad_sz == 0, p + " font sizes on tiers (bad=%d)" % bad_sz)
	# in-match files may keep literals, but must not grow (baseline set 2026-12-02)
	var baseline := {"res://ui/hud.gd": 64, "res://ui/broadcast.gd": 60, "res://view/presenter.gd": 94, "res://view/grid.gd": 4}
	for p in baseline:
		var n := _read(p).count("Color(")
		ok(n <= int(baseline[p]), "%s Color( literals %d <= baseline %d" % [p, n, baseline[p]])

	print("== tokens")
	ok(Tok.snap_size(13) == 12 and Tok.snap_size(15) == 14 and Tok.snap_size(11) == 12 and Tok.snap_size(14) == 14, "sizes snap to the nearest tier")
	ok(Tok.snap_size(18) == 16 and Tok.snap_size(22) == 20, "ties keep the smaller tier")
	ok(Tok.snap_size(32) == 36 and Tok.snap_size(56) == 56, "big sizes: 32->36, scoreboard sizes untouched")
	ok(Tok.snap_color(Color(0.3, 0.8, 1.0, 0.5)) == Color(Tok.CYAN.r, Tok.CYAN.g, Tok.CYAN.b, 0.5), "cyan-ish snaps to CYAN, alpha kept")
	ok(Tok.snap_color(Color(2.0, 0.5, 0.5)) == Color(2.0, 0.5, 0.5), "HDR colour passes through")
	ok(Tok.BG0.to_html(false).to_lower() == "0b0a18" and Tok.AMBER.to_html(false).to_lower() == "ffb547", "palette values")
	ok(Tok.role_color("tank") == Tok.TANK and Tok.result_color(false) == Tok.LOSE, "alias layer")

	print("== theme")
	var gen := UITheme.build(null, null)
	var saved: Theme = load("res://ui/kit/neon.tres") as Theme
	ok(saved != null, "neon.tres loads")
	for ty in ["ButtonPrimary", "ButtonDanger", "ButtonText", "PanelL2", "PanelFloat", "PanelBar", "ChipOk", "ChipBad", "ChipWarn", "ChipInfo", "LabelH", "LabelBody", "LabelT2", "LabelHint", "LabelTitle", "LabelBig", "BarWarn", "BarDanger", "BarFatigue", "ButtonTab", "ButtonTabOn", "ButtonTask", "ButtonWinClose", "PanelGlass", "PanelCard"]:
		ok(gen.get_type_list().has(ty), "variant " + ty)
	if saved != null:
		ok(saved.get_type_list().size() == gen.get_type_list().size(), "neon.tres is current (re-run tools/gen_theme.gd if this fails)")
		ok(saved.get_font_size("font_size", "LabelTitle") == 24, "pixel title tier = 24")
		ok(saved.get_font("font", "LabelBig") != null, "pixel font present in neon.tres")

	print("== kit")
	var root := Control.new()
	root.theme = saved
	get_root().add_child(root)
	var hit := [0]
	var danger := Kit.button("放弃生涯", "ButtonDanger", func() -> void: hit[0] += 1)
	root.add_child(danger)
	danger.pressed.emit()
	ok(hit[0] == 0 and danger.text == "再点一次确认", "danger button arms on first press")
	danger.pressed.emit()
	ok(hit[0] == 1 and danger.text == "放弃生涯", "danger button fires on second press")
	var plain := Kit.button("确定", "", func() -> void: hit[0] += 10)
	root.add_child(plain)
	plain.pressed.emit()
	ok(hit[0] == 11, "plain button fires once")
	var ch := Kit.chip("心情好", "ok")
	ok(ch.theme_type_variation == "ChipOk" and ch.get_child_count() == 1, "chip builds")
	var br := Kit.bar(12.0, 20.0, "fatigue")
	ok(br.theme_type_variation == "BarFatigue" and br.value == 12.0, "bar builds")
	var lb := Kit.label("标题", "LabelTitle")
	ok(lb.theme_type_variation == "LabelTitle", "label variant")
	var tp := Kit.tip(Kit.label("x"), "说明")
	ok(tp.tooltip_text == "说明", "tooltip")
	root.queue_free()
	print("RESULT: %d failure(s)" % fails)
	quit(1 if fails > 0 else 0)
