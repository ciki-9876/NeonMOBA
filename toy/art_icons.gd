extends RefCounted
## the small icons: runes, weekly actions, base rooms, status marks (art/toy/*.png, 128 px) and the app icons of the PC / phone
## (art/m3/app_*.png, ui_*.png). Items and skills: art_icons2.gd + tools/icon_specs.py
const K := preload("res://toy/kit.gd")
const S := preload("res://toy/stage.gd")
const Pr := preload("res://toy/props.gd")
const N := 128

## app / system icons: [prop, colour a, colour b, tile colour]
const APPS := {
	"app_cal": ["calendar", "ff6f7e", "c3bbe8", "ffd9b0"], "app_league": ["cup", "ffc24a", "8a5842", "4a6ae0"], "app_team": ["people", "ff9f43", "62d2ff", "3f9a78"],
	"app_market": ["swap", "ffd76a", "f6f2ff", "9a4ad0"], "app_finance": ["coins", "ffc83a", "ffffff", "2f9a5a"], "app_web": ["globe", "4aa8ff", "7fe07a", "23366e"],
	"app_chat": ["chat", "ffffff", "ff9f43", "2fa8e0"], "app_notes": ["notebook", "ff8f5e", "ffd76a", "f0c860"], "app_hire": ["horn", "f6f2ff", "62d2ff", "1f8f8a"], "app_live": ["mic", "ff6fb0", "f6f2ff", "8a2f5e"],
	"app_hot": ["flame", "ff5a6e", "ffd0d8", "5a1f3a"], "app_album": ["photo", "62d2ff", "ffd76a", "2f4a9a"], "app_people": ["people", "d9b8ff", "62d2ff", "4a3a8a"], "ui_start": ["spark", "ff9f43", "ffe9b0", "3a2f78"],
	"ui_bell": ["bell", "ffd76a", "ff8f5e", ""], "ui_home": ["home", "ff8f5e", "ffe9c8", "3a2f78"]}
const ACTS := {"act_train": ["dumbbell", "ff9f43", "ffd76a"], "act_rest": ["bed", "6fc3a8", "ffd76a"], "act_scout": ["film", "4a9ae8", "ffd76a"], "act_stream": ["stream", "ff6fb0", "f6f2ff"],
	"act_bond": ["bbq", "c8603a", "7fbf5a"], "act_match": ["swords", "ff6f7e", "62d2ff"], "act_weekend": ["palm", "6fe39a", "ffd76a"]}
const BASES := {"base_gym": ["pc_desk", "4a8ae8", "f6f2ff"], "base_lounge": ["sofa", "e8703f", "ffd76a"], "base_data": ["servers", "6fe39a", "62d2ff"], "base_studio": ["mic", "ff6fb0", "f6f2ff"]}
const RUNES := {"iron": ["plate", "6fe39a", "c9f5d6"], "swift": ["wings", "62d2ff", "e8faff"], "poise": ["shield_star", "8f7fe0", "e4dcff"], "flow": ["hourglass", "7f8cff", "ffd76a"],
	"spring": ["drop", "4fb4ff", "ffffff"], "ward": ["shield", "ffd76a", "fff6d8"], "drain": ["heart", "ff6f7e", "ffffff"], "chill": ["snow", "9fe8ff", "ffffff"], "ember_heart": ["flame", "ff8a3c", "ffe08a"],
	"breach": ["fist", "ff8a4a", "ffd76a"], "edge": ["sword", "ff6f7e", "ffe8ee"], "tempo": ["bullet", "ffd76a", "c98a3a"], "longshot": ["scope", "ffb13c", "fff0d0"], "fatal": ["mark", "ff5a6e", "ffffff"],
	"spark": ["bolt", "9a86ff", "ffffff"], "mercy": ["plus", "6fe3c0", "ffffff"], "hex": ["vortex", "c77bff", "ffd6ff"], "focus": ["eye", "5fa0ff", "ffffff"]}
const STATUS := {"status_stun": ["star", "ffd84a", "ffffff"], "status_root": ["link", "b08aff", "e4d8ff"], "status_silence": ["mute", "ff8fd0", "ffffff"], "status_taunt": ["horn", "ff8a3c", "ffd76a"], "status_mark": ["mark", "ff5a6e", "ffffff"], "status_charged": ["bolt", "ffe04a", "ffffff"]}
func jobs() -> Array:
	var out := []
	for id in APPS:
		out.append(_j("m3/" + id, APPS[id], str(APPS[id][3])))
	for t in [ACTS, BASES, STATUS]:
		for id in t:
			out.append(_j("toy/" + id, t[id], ""))
	for id in RUNES:
		out.append(_j("toy/rune_" + id, RUNES[id], ""))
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
