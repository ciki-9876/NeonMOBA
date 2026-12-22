extends RefCounted
## every icon of the game (art/toy/*.png, 128 px) and the app icons of the PC / phone (art/m3/app_*.png, ui_*.png)
const K := preload("res://toy/kit.gd")
const S := preload("res://toy/stage.gd")
const Pr := preload("res://toy/props.gd")
const H := preload("res://toy/heroes.gd")
const Heroes := preload("res://heroes_db.gd")
const N := 128

## app / system icons: [prop, colour a, colour b, tile colour]
const APPS := {
	"app_cal": ["calendar", "ff6f7e", "c3bbe8", "ffd9b0"], "app_league": ["cup", "ffc24a", "8a5842", "4a6ae0"], "app_team": ["people", "ff9f43", "62d2ff", "3f9a78"],
	"app_market": ["swap", "ffd76a", "f6f2ff", "9a4ad0"], "app_finance": ["coins", "ffc83a", "ffffff", "2f9a5a"], "app_web": ["globe", "4aa8ff", "7fe07a", "23366e"],
	"app_chat": ["chat", "ffffff", "ff9f43", "2fa8e0"], "app_notes": ["notebook", "ff8f5e", "ffd76a", "f0c860"], "ui_start": ["spark", "ff9f43", "ffe9b0", "3a2f78"],
	"ui_bell": ["bell", "ffd76a", "ff8f5e", ""], "ui_home": ["home", "ff8f5e", "ffe9c8", "3a2f78"]}
const ACTS := {"act_train": ["dumbbell", "ff9f43", "ffd76a"], "act_rest": ["bed", "6fc3a8", "ffd76a"], "act_scout": ["film", "4a9ae8", "ffd76a"], "act_stream": ["stream", "ff6fb0", "f6f2ff"],
	"act_bond": ["bbq", "c8603a", "7fbf5a"], "act_match": ["swords", "ff6f7e", "62d2ff"], "act_weekend": ["palm", "6fe39a", "ffd76a"]}
const BASES := {"base_gym": ["pc_desk", "4a8ae8", "f6f2ff"], "base_lounge": ["sofa", "e8703f", "ffd76a"], "base_data": ["servers", "6fe39a", "62d2ff"], "base_studio": ["mic", "ff6fb0", "f6f2ff"]}
const RUNES := {"iron": ["plate", "6fe39a", "c9f5d6"], "swift": ["wings", "62d2ff", "e8faff"], "poise": ["shield_star", "8f7fe0", "e4dcff"], "flow": ["hourglass", "7f8cff", "ffd76a"],
	"spring": ["drop", "4fb4ff", "ffffff"], "ward": ["shield", "ffd76a", "fff6d8"], "drain": ["heart", "ff6f7e", "ffffff"], "chill": ["snow", "9fe8ff", "ffffff"], "ember_heart": ["flame", "ff8a3c", "ffe08a"],
	"breach": ["fist", "ff8a4a", "ffd76a"], "edge": ["sword", "ff6f7e", "ffe8ee"], "tempo": ["bullet", "ffd76a", "c98a3a"], "longshot": ["scope", "ffb13c", "fff0d0"], "fatal": ["mark", "ff5a6e", "ffffff"],
	"spark": ["bolt", "9a86ff", "ffffff"], "mercy": ["plus", "6fe3c0", "ffffff"], "hex": ["vortex", "c77bff", "ffd6ff"], "focus": ["eye", "5fa0ff", "ffffff"]}
const ITEMS := {"blade": ["sword", "ff8f5e", "f4f8ff"], "chip": ["chip", "4a8ae8", "bff4ff"], "core": ["orb", "9a7bff", "e0d0ff"], "cap": ["battery", "62d2ff", "4a5a9a"], "plate": ["plate", "a8b4c8", "7f8ca8"],
	"coat": ["coat", "7a6ce8", "bff4ff"], "battery": ["battery", "6fe39a", "3f6a5a"], "gel": ["potion", "6fe39a", "ffffff"], "leech": ["drop", "ff5a6e", "ffffff"], "boots": ["boot", "e8a24a", "ffe8b0"],
	"scope": ["scope", "ffb13c", "8a94a8"], "lens": ["lens", "62d2ff", "c8a05a"], "pierce": ["bullet", "e8e4f4", "e8a24a"], "drill": ["drill", "ff8f5e", "d8e0f0"], "rage": ["flame", "ff5a4a", "ffd76a"],
	"coil": ["coil", "e8903a", "6a5a9a"], "qcirc": ["chip", "7a5ae8", "ffd0ff"], "wound": ["potion", "c04a8a", "ffffff"], "reso": ["lens", "b07bff", "ffd76a"], "reactive": ["shield", "ff9f43", "8a94a8"],
	"barrier": ["shield_star", "4aa8ff", "e8faff"], "pod": ["heart", "6fe39a", "ffffff"], "gauntlet": ["gauntlet", "a04a5a", "e8c06a"], "thruster": ["rocket", "ff6f4a", "f4f0ff"], "tboots": ["boot", "5a7ab0", "d8e8ff"],
	"hawk": ["eye", "ffb13c", "ffffff"], "beacon": ["beacon", "2f9a8a", "d8ffb0"], "annihil": ["swords", "ff4a5a", "ffb04a"], "storm": ["bolt", "ffe04a", "ffffff"], "singular": ["vortex", "7a5aff", "ff9df0"],
	"permafrost": ["snow", "7fd0ff", "ffffff"], "undying": ["heart", "ffb04a", "ffffff"], "bloodrage": ["sword", "8a1f3a", "ff7a8a"], "chipx": ["chip", "ff9f43", "fff0b0"], "protocol": ["star", "ffd76a", "ffffff"]}
const STATUS := {"status_stun": ["star", "ffd84a", "ffffff"], "status_root": ["link", "b08aff", "e4d8ff"], "status_silence": ["mute", "ff8fd0", "ffffff"], "status_taunt": ["horn", "ff8a3c", "ffd76a"], "status_mark": ["mark", "ff5a6e", "ffffff"], "status_charged": ["bolt", "ffe04a", "ffffff"]}
## skill icons: hero -> {slot: [prop, a, b]}; the tile takes the hero's colour
const SKILLS := {
	"drift": {"w": ["bolt", "62e8ff", "ffffff"], "q": ["dash", "62e8ff", "ffffff"], "e": ["coil", "ffd76a", "4a3f9a"], "r": ["vortex", "9a7bff", "62e8ff"]},
	"blade": {"w": ["dash", "ff5a6e", "ffd0d8"], "q": ["drop", "ff3a5a", "ffffff"], "e": ["mark", "ff5a6e", "ffffff"], "r": ["slash", "ff5a6e", "ffffff"]},
	"ember": {"w": ["meteor", "ff8a3c", "ffe08a"], "q": ["flame", "ff6a2a", "ffd76a"], "e": ["heart", "ff8a3c", "ffffff"], "r": ["sun", "ff7a2a", "ffe08a"]},
	"falcon": {"w": ["scope", "ffd05a", "8a6a3c"], "q": ["ring", "ffb13c", "fff0c8"], "e": ["eye", "ffb63c", "ffffff"], "r": ["bullet", "ffe8b0", "c98a3a"]},
	"cinderline": {"w": ["link", "ff8a3c", "ffd76a"], "q": ["flame", "ff5a2a", "ffe08a"], "e": ["wings", "ff8a4a", "ffe0b0"], "r": ["rocket", "ff6a3a", "ffe8c8"]},
	"downpour": {"w": ["dash", "ffd84a", "7fd8ff"], "q": ["gun", "3a6ab0", "cfe0f4"], "e": ["bullet", "7fd8ff", "3a5a8a"], "r": ["rain", "7fd8ff", "ffffff"]},
	"aegis": {"w": ["shield", "5f8fe8", "ffcf5e"], "q": ["shield_star", "4aa8ff", "e8faff"], "e": ["plate", "ffcf5e", "8fa8e0"], "r": ["horn", "ffcf5e", "ff8f5e"]},
	"anchor": {"w": ["hook", "d99a45", "8a94a8"], "q": ["quake", "8a7a6a", "ffb04a"], "e": ["coat", "b87a3a", "7fe8ff"], "r": ["anchor", "7f8cb0", "d99a45"]},
	"frost": {"w": ["crystal", "8fe0ff", "dff6ff"], "q": ["shield", "9fdcff", "ffffff"], "e": ["plate", "8fc4ee", "dff1ff"], "r": ["snow", "bff4ff", "ffffff"]},
	"rail": {"w": ["dash", "8fb4ff", "ff9a5a"], "q": ["magnet", "ff5a5a", "8fb4ff"], "e": ["coat", "3f5fd0", "8fb4ff"], "r": ["ring", "8fb4ff", "ff9a5a"]},
	"breakwater": {"w": ["gate", "4a8ab8", "a8b8c8"], "q": ["quake", "5a7a98", "58c8ff"], "e": ["plate", "8fa4b8", "ffd04a"], "r": ["wave", "58c8ff", "e0f8ff"]},
	"bedrock": {"w": ["quake", "a98a68", "ffb04a"], "q": ["shield", "a98a68", "7fb85a"], "e": ["rock", "a98a68", "7fb85a"], "r": ["spikes", "c8a47a", "6a5348"]},
	"lumen": {"w": ["plus", "ffe08a", "ffffff"], "q": ["sun", "ffd05a", "fff6d8"], "e": ["heart", "ffd07a", "ffffff"], "r": ["wings", "fff0c0", "ffd05a"]},
	"seer": {"w": ["link", "c9a8ff", "ffe28a"], "q": ["shield_star", "8a6ae8", "ffe28a"], "e": ["star", "ffe28a", "ffffff"], "r": ["moon", "c9b0ff", "ffe28a"]},
	"tide": {"w": ["drop", "4fe3dc", "ffffff"], "q": ["vortex", "2fb8c8", "dffcff"], "e": ["heart", "4fe3dc", "ffffff"], "r": ["wave", "3fd0e0", "ffffff"]},
	"echo": {"w": ["link", "ff6fc0", "ffffff"], "q": ["mute", "ff8fd0", "ffffff"], "e": ["note", "ff9df0", "ffffff"], "r": ["wave", "ff6fc0", "ffd6f4"]},
	"harborlight": {"w": ["lamp", "e0503f", "d8ffb0"], "q": ["link", "6fe3b0", "f7f0dc"], "e": ["flame", "7fd88a", "f4ffd0"], "r": ["wave", "4fc89a", "f4ffd0"]},
	"banner": {"w": ["flag", "ff5a92", "ffd066"], "q": ["horn", "ffd066", "ff5a92"], "e": ["shield", "ff7aa8", "ffd066"], "r": ["arrow", "ffd066", "ff5a92"]},
}

func jobs() -> Array:
	var out := []
	for id in APPS:
		out.append(_j("m3/" + id, APPS[id], str(APPS[id][3])))
	for t in [ACTS, BASES, STATUS]:
		for id in t:
			out.append(_j("toy/" + id, t[id], ""))
	for id in RUNES:
		out.append(_j("toy/rune_" + id, RUNES[id], ""))
	for id in ITEMS:
		out.append(_j("toy/item_" + id, ITEMS[id], ""))
	for hid in SKILLS:
		var col: Color = Heroes.HEROES[hid]["col"]
		var mx: float = maxf(col.r, maxf(col.g, col.b))
		var c := Color(col.r / mx, col.g / mx, col.b / mx).lerp(Color("5a44b8"), 0.42).darkened(0.18)
		for s in SKILLS[hid]:
			out.append(_j("toy/skill_%s_%s" % [hid, s], SKILLS[hid][s], c.to_html(false)))
	return out

func _j(nm: String, d: Array, tile: String) -> Dictionary:
	return {"name": nm, "w": N, "h": N, "ss": 2, "line": 1.6, "alpha": true, "fn": build.bind(d, tile)}

func build(w: Node3D, _sv, d: Array, tile: String) -> void:
	S.env(w, Color(0, 0, 0, 0), Color("c0b6f0"), 0.74, {"glow": 0.0, "ssao": false, "sat": 1.06, "con": 1.02, "curve": 1.35, "alpha": true})
	S.sun(w, Vector3(-40, 32, 0), Color("fff0da"), 1.32, false)
	S.sun(w, Vector3(-14, -145, 0), Color("9fc4ff"), 0.45, false)
	var p: Node3D = Pr.make(str(d[0]), d[1], d[2])
	var hold := K.pivot(w, Vector3.ZERO, Vector3(10, -20, 0))
	hold.add_child(p)
	if tile != "":
		var t := Color(tile)
		K.part(w, K.rbox(Vector3(1.96, 1.96, 0.40), 0.44, 8), K.mat(t.darkened(0.28), {"rim": 0.0, "line": 1.2}), Vector3(0, -0.05, -1.05))
		K.part(w, K.rbox(Vector3(1.96, 1.86, 0.44), 0.42, 8), K.mat(t, {"rim": 0.25, "line": 0.0}), Vector3(0, 0.03, -1.02))
		hold.scale = Vector3.ONE * 0.80
	S.cam(w, Vector3(0, 0, 9.0), Vector3.ZERO, 14.2 if tile != "" else 12.6)
