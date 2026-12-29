extends SceneTree
## The skill icons of the new look: art/ui/skill_<hero>_<w|q|e|r>.png, 192 px. They show the thing of the hero (docs/design/技能标志设计.md)
## doing what the skill does, on the colour of the hero: the same models that fly about in a match, so icon and effect are one.
## Square = one presses it, round = passive, golden frame = ultimate. ui/art.gd puts them in place of the old ones while the new look is on.
##   xvfb-run -a godot --rendering-driver vulkan --audio-driver Dummy --path . --script res://tools/render_skills.gd [-- aegis,blade ...]
const K := preload("res://toy/kit.gd")
const S := preload("res://toy/stage.gd")
const DIR := "res://art/hero3d/fx_%s"
const N := 576                       # painted three times as large
## [light, body, depth] of the ground
const COL := {"aegis": ["d6ecff", "2f6be0", "0b1c50"], "anchor": ["ffe0a0", "1c8494", "072a36"], "frost": ["ffffff", "4fb4ea", "10386a"], "rail": ["ffe2a8", "d8641e", "401606"],
	"breakwater": ["fff6c0", "e0a51c", "4c2e06"], "bedrock": ["e8ffb4", "559e3c", "11301a"], "drift": ["b4fbff", "a62cc4", "260a40"], "blade": ["ffc2cf", "8c1234", "1d0612"],
	"ember": ["fff0b0", "ea5a1c", "420e08"], "falcon": ["fff4c4", "2c919e", "0a2c38"], "cinderline": ["ffd68a", "b02c1c", "300808"], "downpour": ["d4f4ff", "2c80e4", "0b2354"],
	"lumen": ["fffbe4", "e0a430", "50280a"], "seer": ["ffeaa8", "6c42d6", "190e48"], "tide": ["dcfff8", "16a6b2", "05303e"], "echo": ["ffdcf4", "e2429c", "46083a"],
	"harborlight": ["fff0b8", "1f9676", "07302c"], "banner": ["ffe49a", "6234a6", "1c0c3e"]}
## one thing: a ninth number rolls it round its own length first.
## one icon: {"back": picture behind (art/fx/paint_*), "bs": its size, "bt": its turn, "front": picture in front, "fs", "ft", "fp": size, turn, place,
##   "o": things [name, x, y, size, turn x, turn y, turn z, z], "l": lines of pieces [name, size, gap, [points], twist]}
## Places: -1 .. 1 across the icon. A thing of size 1 fills the icon; it is centred on its own middle. It looks at the viewer at turn y 0.
const I := {
	"aegis_w": {"back": "stroke", "bs": 1.5, "bt": 25, "o": [["shield", 0.10, 0.06, 0.92, -8, -34, -14, 0]], "front": "hit", "fs": 0.55, "fp": [0.58, 0.42]},
	"aegis_q": {"back": "sun", "bs": 1.2, "o": [["shield", -0.50, -0.12, 0.56, 0, 24, 10, -0.6], ["shield", 0.50, -0.12, 0.56, 0, -24, -10, -0.6], ["shield", 0, 0.04, 0.92, -6, 0, 0, 0.2]]},
	"aegis_e": {"back": "crest", "bs": 1.0, "o": [["shield", 0, 0, 0.94, -8, 18, 0, 0]]},
	"aegis_r": {"back": "nova", "bs": 1.2, "o": [["shield", 0, 0.44, 0.50, 0, 0, 0, -0.8], ["shield", -0.56, 0.10, 0.56, 0, 42, 0, -0.2], ["shield", 0.56, 0.10, 0.56, 0, -42, 0, -0.2], ["shield", -0.32, -0.40, 0.62, 0, 22, 0, 0.5], ["shield", 0.32, -0.40, 0.62, 0, -22, 0, 0.5]]},
	"anchor_w": {"back": "stroke", "bs": 1.4, "bt": 45, "l": [["link", 0.30, 0.19, [[-0.95, 0.95], [-0.45, 0.35], [-0.12, 0.28]], 1.57]], "o": [["anchor", 0.18, -0.16, 0.94, -14, 26, 42, 0.3]]},
	"anchor_q": {"back": "quake", "bs": 1.25, "o": [["anchor", 0, 0.12, 1.02, -10, 20, 0, 0]], "front": "hit", "fs": 0.7, "fp": [0.0, -0.62]},
	"anchor_e": {"back": "field", "bs": 1.3, "l": [["link", 0.42, 0.26, [[-0.62, 0.50], [0.62, -0.50]], 1.57], ["link", 0.42, 0.26, [[-0.62, -0.50], [0.62, 0.50]], 1.57]]},
	"anchor_r": {"back": "hole", "bs": 1.3, "l": [["link", 0.26, 0.165, [[-1.0, 0.9], [-0.1, 0.1]], 1.57], ["link", 0.26, 0.165, [[1.0, 0.9], [0.1, 0.1]], 1.57], ["link", 0.26, 0.165, [[-1.0, -0.6], [-0.1, -0.1]], 1.57], ["link", 0.26, 0.165, [[1.0, -0.6], [0.1, -0.1]], 1.57]], "o": [["anchor", 0, 0.0, 0.98, -10, 16, 0, 0.6]]},
	"frost_w": {"back": "rift", "bs": 1.3, "bt": 40, "o": [["ice", 0.44, 0.24, 1.02, 0, 30, -24, 0], ["ice", 0.0, -0.10, 0.80, 0, 0, -26, 0.3], ["ice", -0.38, -0.40, 0.58, 0, 60, -30, 0.6]]},
	"frost_q": {"back": "crest", "bs": 1.1, "o": [["icewall", -0.44, 0.02, 0.86, 0, 34, 6, -0.3], ["icewall", 0.44, 0.02, 0.86, 0, -34, -6, -0.3], ["icewall", 0, -0.10, 0.94, -6, 4, 0, 0.4]]},
	"frost_e": {"back": "flake", "bs": 1.25, "o": [["ice", 0, 0, 1.0, 0, 25, 0, 0]]},
	"frost_r": {"back": "flake", "bs": 1.5, "o": [["berg", 0, -0.08, 1.10, 6, 20, 0, 0]], "front": "hit", "fs": 0.5, "fp": [0.42, 0.55]},
	"rail_w": {"back": "stroke", "bs": 1.5, "bt": 25, "o": [["magnet", 0.10, 0.06, 1.0, 90, 0, -56, 0.2], ["gear", -0.60, -0.56, 0.40, 72, 0, 0, 0.4], ["screw", -0.62, 0.44, 0.36, 0, 30, 40, 0]], "front": "hit", "fs": 0.6, "fp": [0.68, 0.40]},
	"rail_q": {"back": "field", "bs": 1.3, "o": [["magnet", -0.52, 0.06, 0.82, 90, 0, -90, 0], ["magnet", 0.52, 0.06, 0.82, 90, 0, 90, 0], ["gear", 0, 0.10, 0.44, 76, 0, 0, 0.6], ["screw", -0.06, -0.46, 0.36, 0, 20, 30, 0.5], ["screw", 0.06, 0.62, 0.30, 0, 20, -40, 0.3]]},
	"rail_e": {"back": "field", "bs": 1.0, "o": [["gear", -0.14, 0.12, 0.92, 74, 0, 0, 0], ["screw", 0.40, -0.40, 0.66, 0, 30, 34, 0.6]]},
	"rail_r": {"back": "zap", "bs": 1.3, "o": [["magnet", 0, 0.0, 0.92, 90, 0, 180, 0.3], ["gear", -0.66, 0.44, 0.42, 72, 0, 0, 0], ["gear", 0.68, 0.36, 0.38, 72, 0, 20, 0], ["screw", -0.62, -0.46, 0.40, 0, 30, 60, 0.4], ["gear", 0.56, -0.56, 0.46, 70, 0, 10, 0.6]]},
	"breakwater_w": {"back": "gate", "bs": 1.0, "o": [["gate", -0.45, 0, 0.92, 0, 48, 0, 0], ["gate", 0.45, 0, 0.92, 0, -48, 0, 0]], "front": "hit", "fs": 0.7, "fp": [0, 0]},
	"breakwater_q": {"back": "surf", "bs": 1.5, "o": [["gate", 0.10, 0.16, 1.0, -16, 28, 14, 0]], "front": "splash", "fs": 0.95, "fp": [0.0, -0.46]},
	"breakwater_e": {"back": "gate", "bs": 1.2, "o": [["gate", 0, 0, 0.92, -4, 0, 0, 0]]},
	"breakwater_r": {"back": "swirl", "bs": 1.5, "o": [["gate", 0, 0.52, 0.56, 30, 0, 0, -0.8], ["gate", -0.62, 0.0, 0.62, 30, 70, 0, -0.1], ["gate", 0.62, 0.0, 0.62, 30, -70, 0, -0.1], ["gate", 0, -0.48, 0.66, 30, 0, 0, 0.8]]},
	"bedrock_w": {"back": "quake", "bs": 1.3, "o": [["boulder", 0.42, 0.26, 0.92, 0, 20, -8, 0], ["boulder", -0.10, -0.16, 0.66, 0, 80, 0, 0.4], ["boulder", -0.52, -0.46, 0.46, 0, 160, 8, 0.7]]},
	"bedrock_q": {"back": "crest", "bs": 1.3, "o": [["slab", 0, 0.58, 0.50, 0, 0, 0, -0.4], ["slab", -0.58, 0.10, 0.50, 0, 24, 12, 0], ["slab", 0.58, 0.10, 0.50, 0, -24, -12, 0], ["slab", -0.34, -0.50, 0.50, 0, 16, -8, 0.5], ["slab", 0.36, -0.50, 0.50, 0, -16, 10, 0.5]]},
	"bedrock_e": {"back": "rift", "bs": 1.0, "o": [["boulder", 0, 0.02, 1.02, 0, 24, 0, 0]]},
	"bedrock_r": {"back": "quake", "bs": 1.4, "o": [["fist", 0, 0.02, 1.12, 0, 20, 0, 0.2], ["chunk", -0.70, 0.40, 0.26, 20, 20, 0, 0], ["chunk", 0.70, 0.52, 0.22, 50, 20, 0, 0], ["chunk", 0.74, -0.06, 0.18, 10, 70, 0, 0.3]]},
	"drift_w": {"back": "stroke", "bs": 1.6, "bt": 35, "o": [["pixel", -0.70, -0.52, 0.18, 15, 30, 0, 0], ["pixel2", -0.48, -0.30, 0.21, 15, 30, 0, 0.1], ["pixel", -0.22, -0.10, 0.25, 15, 30, 0, 0.2], ["pixel2", 0.08, 0.10, 0.29, 15, 30, 0, 0.3], ["pixel", 0.44, 0.34, 0.40, 15, 30, 0, 0.4], ["pixel2", -0.02, -0.40, 0.14, 15, 30, 0, 0.3], ["pixel2", -0.30, 0.26, 0.13, 15, 30, 0, 0.2], ["pixel", 0.44, -0.20, 0.15, 15, 30, 0, 0.2]]},
	"drift_q": {"back": "nova", "bs": 1.3, "o": [["pixel", -0.30, 0.44, 0.27, 15, 30, 0, 0], ["pixel", -0.30, 0.10, 0.27, 15, 30, 0, 0], ["pixel", -0.30, -0.24, 0.27, 15, 30, 0, 0], ["pixel", -0.30, -0.58, 0.27, 15, 30, 0, 0], ["pixel", -0.62, 0.10, 0.24, 15, 30, 0, 0], ["pixel2", 0.08, 0.24, 0.22, 15, 30, 0, 0.2], ["pixel2", 0.32, -0.08, 0.19, 15, 30, 0, 0.3], ["pixel2", 0.52, 0.40, 0.16, 15, 30, 0, 0.3], ["pixel2", 0.62, -0.38, 0.13, 15, 30, 0, 0.3], ["pixel2", 0.20, -0.48, 0.17, 15, 30, 0, 0.3]]},
	"drift_e": {"back": "zap", "bs": 1.3, "o": [["pixel", -0.16, 0.12, 0.50, 20, 32, 0, 0], ["pixel2", 0.26, -0.24, 0.40, 20, 32, 0, 0.6]]},
	"drift_r": {"back": "hole", "bs": 1.6, "o": [["pixel", -0.66, 0.54, 0.26, 30, 40, 10, 0], ["pixel2", 0.66, 0.46, 0.23, 10, 60, 20, 0], ["pixel2", -0.70, -0.36, 0.21, 40, 10, 0, 0], ["pixel", 0.60, -0.58, 0.27, 20, 20, 30, 0], ["pixel", -0.20, -0.74, 0.15, 20, 20, 30, 0], ["pixel2", 0.06, 0.74, 0.15, 20, 20, 30, 0], ["pixel2", 0.34, -0.22, 0.10, 20, 20, 30, 0], ["pixel", -0.30, 0.18, 0.10, 20, 20, 30, 0]]},
	"blade_w": {"back": "stroke", "bs": 1.6, "bt": 40, "o": [["moon", 0.0, 0.04, 1.08, 0, 0, -40, 0], ["petal", -0.62, -0.50, 0.30, 60, 20, 40, 0.4], ["petal", 0.62, -0.40, 0.24, 70, 20, 100, 0.4], ["petal", -0.40, 0.62, 0.22, 60, 20, 200, 0.4]]},
	"blade_q": {"back": "swirl", "bs": 1.2, "o": [["petal", 0, 0.50, 0.62, 78, 0, 0, 0], ["petal", 0.48, 0.15, 0.62, 78, 0, -72, 0], ["petal", 0.30, -0.42, 0.62, 78, 0, -144, 0], ["petal", -0.30, -0.42, 0.62, 78, 0, 144, 0], ["petal", -0.48, 0.15, 0.62, 78, 0, 72, 0]]},
	"blade_e": {"back": "moon", "bs": 1.3, "o": [["moon", 0, 0.05, 1.0, 0, 0, 120, 0], ["petal", 0.10, -0.42, 0.34, 70, 0, 30, 0.5]]},
	"blade_r": {"back": "sun", "bs": 1.4, "o": [["moon", 0.0, 0.34, 0.86, 0, 0, 90, 0], ["moon", -0.32, -0.20, 0.86, 0, 0, 210, 0.1], ["moon", 0.32, -0.20, 0.86, 0, 0, 330, 0.2], ["petal", 0.70, 0.66, 0.24, 70, 0, 30, 0.6], ["petal", -0.72, 0.60, 0.22, 70, 0, 160, 0.6], ["petal", 0.02, -0.76, 0.22, 70, 0, 160, 0.6]]},
	"ember_w": {"back": "flame", "bs": 1.6, "bt": 45, "o": [["rock", 0.26, 0.22, 0.86, 20, 40, 0, 0.3], ["chunk", -0.36, -0.36, 0.34, 20, 60, 0, 0.3], ["chunk", -0.66, -0.62, 0.22, 60, 60, 0, 0.3]]},
	"ember_q": {"back": "sun", "bs": 1.5, "o": [["chunk", -0.50, 0.42, 0.42, 20, 40, 0, 0.3], ["chunk", 0.54, 0.36, 0.38, 60, 40, 0, 0.3], ["chunk", 0.46, -0.48, 0.44, 10, 90, 0, 0.3], ["chunk", -0.50, -0.42, 0.36, 80, 0, 0, 0.3], ["rock", 0, 0, 0.58, 30, 10, 0, 0.6]]},
	"ember_e": {"back": "flame", "bs": 1.5, "o": [["chunk", 0, -0.12, 0.86, 20, 40, 0, 0.3]]},
	"ember_r": {"back": "nova", "bs": 1.5, "o": [["rock", 0.08, 0.10, 1.18, 30, 60, 0, 0], ["chunk", -0.70, -0.60, 0.30, 20, 20, 0, 0.6], ["chunk", 0.66, -0.66, 0.26, 60, 20, 0, 0.6], ["chunk", -0.14, -0.78, 0.22, 60, 80, 0, 0.6]]},
	"falcon_w": {"back": "stroke", "bs": 1.6, "bt": 40, "o": [["dive", 0.0, 0.0, 1.22, -18, 66, 26, 0]], "front": "hit", "fs": 0.4, "fp": [0.66, 0.56]},
	"falcon_q": {"back": "nova", "bs": 1.3, "o": [["plume", 0.0, 0.48, 0.70, -90, 0, 0, 0.0], ["plume", 0.42, 0.24, 0.70, -90, 0, -60, 0.02], ["plume", 0.42, -0.24, 0.70, -90, 0, -120, 0.04], ["plume", -0.0, -0.48, 0.70, -90, 0, -180, 0.06], ["plume", -0.42, -0.24, 0.70, -90, 0, -240, 0.08], ["plume", -0.42, 0.24, 0.70, -90, 0, -300, 0.1]], "front": "hit", "fs": 0.6, "fp": [0, 0]},
	"falcon_e": {"back": "hawk", "bs": 1.3, "o": [["plume", -0.16, 0.02, 1.0, -90, 0, 12, 0], ["plume", 0.24, -0.04, 0.88, -90, 0, -22, 0.3]]},
	"falcon_r": {"back": "beacon", "bs": 1.3, "o": [["hawk", 0, 0.0, 1.24, 62, 0, 0, 0]]},
	"cinderline_w": {"back": "fire", "bs": 1.3, "l": [["rope", 0.44, 0.24, [[-0.90, -0.74], [-0.30, -0.70], [0.16, -0.40], [0.02, -0.02], [-0.32, 0.22], [-0.10, 0.60], [0.42, 0.66], [0.86, 0.40]], 0]], "front": "hit", "fs": 0.55, "fp": [0.76, 0.42]},
	"cinderline_q": {"back": "cross", "bs": 1.3, "l": [["rope", 0.44, 0.24, [[-0.70, -0.62], [0.70, 0.62]], 0], ["rope", 0.44, 0.24, [[-0.70, 0.62], [0.70, -0.62]], 0]], "o": [["hydrant", -0.66, -0.52, 0.52, 0, 20, 0, 0.5], ["hydrant", 0.66, -0.52, 0.52, 0, -20, 0, 0.5], ["hydrant", -0.66, 0.56, 0.42, 0, 20, 0, -0.2], ["hydrant", 0.66, 0.56, 0.42, 0, -20, 0, -0.2]]},
	"cinderline_e": {"back": "flame", "bs": 1.2, "l": [["rope", 0.42, 0.23, [[-0.48, -0.10], [-0.36, 0.38], [0, 0.54], [0.36, 0.38], [0.48, -0.06], [0.30, -0.46], [-0.06, -0.52], [-0.36, -0.36], [-0.48, -0.10]], 0]]},
	"cinderline_r": {"back": "nova", "bs": 1.4, "l": [["rope", 0.34, 0.19, [[-0.98, -0.60], [-0.70, -0.72], [-0.52, -0.46]], 0]], "o": [["pike", 0.08, 0.08, 1.24, -30, 52, 26, 0.3]], "front": "hit", "fs": 0.55, "fp": [0.62, 0.58]},
	"downpour_w": {"back": "stroke", "bs": 1.5, "bt": 20, "o": [["duck", 0.40, 0.14, 0.86, 0, 52, -10, 0.3], ["duck", -0.26, -0.18, 0.58, 0, 52, 0, 0], ["duck", -0.66, -0.42, 0.40, 0, 52, 8, -0.2]]},
	"downpour_q": {"back": "volley", "bs": 1.4, "o": [["duck", 0.08, 0.04, 0.96, -16, 58, 16, 0.2]], "front": "splash", "fs": 0.62, "fp": [-0.46, -0.50]},
	"downpour_e": {"back": "splash", "bs": 1.1, "o": [["duck", 0, 0, 0.94, 4, 28, 0, 0]]},
	"downpour_r": {"back": "rain", "bs": 1.4, "o": [["duck", 0.02, -0.20, 0.82, 0, 28, 0, 0.6], ["duck", -0.56, 0.46, 0.52, 20, -30, 24, 0], ["duck", 0.56, 0.42, 0.56, 10, 40, -24, 0], ["duck", -0.62, -0.62, 0.40, 0, 40, 0, 0.4], ["duck", 0.68, -0.60, 0.42, 0, -30, 0, 0.4]]},
	"lumen_w": {"back": "sun", "bs": 1.2, "o": [["wingl", 0.42, 0.06, 0.88, 0, 0, 0, 0], ["wingr", -0.42, 0.06, 0.88, 0, 0, 0, 0]], "front": "hit", "fs": 0.62, "fp": [0, 0.0]},
	"lumen_q": {"back": "beacon", "bs": 1.4, "bt": 90, "o": [["feather", 0.04, 0.08, 1.26, 90, 0, 16, 0], ["feather", -0.56, 0.44, 0.50, 90, 0, 16, -0.3], ["feather", 0.62, 0.30, 0.44, 90, 0, 16, -0.3]], "front": "hit", "fs": 0.6, "fp": [-0.14, -0.60]},
	"lumen_e": {"back": "sun", "bs": 1.2, "o": [["wingl", 0.02, 0.0, 1.02, 0, 0, 14, 0]]},
	"lumen_r": {"back": "wings", "bs": 1.5, "o": [["wingl", 0.48, 0.02, 1.16, 0, 0, 0, 0], ["wingr", -0.48, 0.02, 1.16, 0, 0, 0, 0], ["feather", 0, -0.10, 0.96, -90, 0, 0, 0.5]], "front": "hit", "fs": 0.55, "fp": [0, 0.46]},
	"seer_w": {"back": "astral", "bs": 1.2, "l": [["thread", 0.24, 0.20, [[-0.62, -0.44], [-0.22, 0.42]], 0], ["thread", 0.24, 0.20, [[-0.22, 0.42], [0.20, -0.14]], 0], ["thread", 0.24, 0.20, [[0.20, -0.14], [0.62, 0.46]], 0]], "o": [["star", -0.62, -0.44, 0.40, 0, 10, 10, 0.4], ["star", -0.22, 0.44, 0.32, 0, -10, 0, 0.4], ["star", 0.20, -0.14, 0.30, 0, 10, 20, 0.4], ["star", 0.62, 0.46, 0.46, 0, 10, -10, 0.4]]},
	"seer_q": {"back": "crest", "bs": 1.2, "l": [["thread", 0.24, 0.20, [[0, 0.68], [0.64, 0.22]], 0], ["thread", 0.24, 0.20, [[0.64, 0.22], [0.40, -0.56]], 0], ["thread", 0.24, 0.20, [[0.40, -0.56], [-0.40, -0.56]], 0], ["thread", 0.24, 0.20, [[-0.40, -0.56], [-0.64, 0.22]], 0], ["thread", 0.24, 0.20, [[-0.64, 0.22], [0, 0.68]], 0]], "o": [["star", 0, 0.66, 0.30, 0, 0, 0, 0.4], ["star", 0.64, 0.20, 0.28, 0, 0, 0, 0.4], ["star", 0.40, -0.56, 0.28, 0, 0, 0, 0.4], ["star", -0.40, -0.56, 0.28, 0, 0, 0, 0.4], ["star", -0.64, 0.20, 0.28, 0, 0, 0, 0.4], ["star", 0, 0.0, 0.56, 0, 0, 0, 0.6]]},
	"seer_e": {"back": "astral", "bs": 1.2, "o": [["star", 0, 0.0, 0.76, 0, 14, 0, 0]]},
	"seer_r": {"back": "nova", "bs": 1.2, "o": [["hoop", 0, 0, 1.24, 64, 0, 24, 0], ["hoop", 0, 0, 1.02, 70, 0, -46, 0.1], ["star", 0, 0, 0.48, 0, 10, 0, 0.6]]},
	"tide_w": {"back": "splash", "bs": 1.3, "o": [["fish", 0.12, 0.16, 0.94, -10, 70, 24, 0.3], ["fish", -0.46, -0.44, 0.52, -10, 70, 40, 0]]},
	"tide_q": {"back": "swirl", "bs": 1.45, "o": [["fish", 0, 0.52, 0.52, 0, 90, 0, 0], ["fish", 0.52, 0, 0.52, 0, 90, -90, 0.2], ["fish", 0, -0.52, 0.52, 0, 90, 180, 0.4], ["fish", -0.52, 0, 0.52, 0, 90, 90, 0.2]]},
	"tide_e": {"back": "chord", "bs": 1.0, "o": [["fish", 0, 0, 1.0, 0, 62, 10, 0]]},
	"tide_r": {"back": "surf", "bs": 1.5, "o": [["whale", 0.0, 0.06, 1.20, -22, 48, 12, 0]]},
	"echo_w": {"back": "chord", "bs": 1.3, "o": [["phones", 0, 0.02, 1.02, 0, 24, 0, 0]]},
	"echo_q": {"back": "sound", "bs": 1.4, "o": [["catring", 0, 0.04, 1.06, 0, 0, 0, 0], ["tape", 0, -0.06, 0.62, 0, 0, 0, 0.5]]},
	"echo_e": {"back": "chord", "bs": 1.1, "o": [["note", -0.24, 0.14, 0.80, 0, 0, 6, 0], ["note", 0.36, -0.24, 0.62, 0, 0, -8, 0.4]]},
	"echo_r": {"back": "sound", "bs": 1.5, "o": [["cat", 0, 0, 1.02, 0, 24, 0, 0], ["note", -0.72, 0.52, 0.34, 0, 0, 14, 0.4], ["note", 0.74, 0.40, 0.30, 0, 0, -14, 0.4]]},
	"harborlight_w": {"back": "beacon", "bs": 1.2, "o": [["lantern", 0, 0.0, 1.02, 0, 20, 0, 0]]},
	"harborlight_q": {"back": "stroke", "bs": 1.4, "bt": 40, "l": [["thread", 0.24, 0.20, [[-0.95, -0.90], [0.95, 0.90]], 0]], "o": [["lantern", 0.20, 0.0, 0.86, 0, 24, -18, 0.4]]},
	"harborlight_e": {"back": "sun", "bs": 1.0, "o": [["lantern", 0, 0, 0.90, 0, 20, 0, 0]], "front": "hit", "fs": 0.4, "fp": [0, -0.08]},
	"harborlight_r": {"back": "beacon", "bs": 1.6, "o": [["tower", 0, -0.04, 1.20, 0, 20, 0, 0]], "front": "hit", "fs": 0.6, "fp": [0, 0.56]},
	"banner_w": {"back": "rally", "bs": 1.2, "o": [["flag", 0.0, 0.0, 1.08, 0, 24, 4, 0]]},
	"banner_q": {"back": "sound", "bs": 1.4, "o": [["horn", 0, 0.02, 1.06, 0, 56, 12, 0]]},
	"banner_e": {"back": "crest", "bs": 1.0, "o": [["flag", 0, 0, 0.98, 0, 24, 0, 0]]},
	"banner_r": {"back": "rally", "bs": 1.4, "o": [["flag", -0.46, 0.06, 0.88, 0, 24, 14, 0], ["flag", 0.46, 0.06, 0.88, 0, 24, -10, 0], ["flag", 0, -0.02, 1.10, 0, 24, 0, 0.5]]},
}

const FINAL := """shader_type canvas_item;
render_mode unshaded, blend_disabled;
uniform sampler2D obj : filter_linear;
uniform sampler2D back : filter_linear_mipmap, repeat_disable;
uniform sampler2D front : filter_linear_mipmap, repeat_disable;
uniform vec4 bt = vec4(0.0, 0.0, 1.0, 0.0);     // place, size, turn
uniform vec4 ft = vec4(0.0, 0.0, 0.0, 0.0);
uniform vec3 hi : source_color; uniform vec3 mid : source_color; uniform vec3 deep : source_color;
uniform float shape = 0.0;                       // 0 square, 1 round
uniform float ult = 0.0;
vec3 pic(sampler2D t, vec2 p, vec4 o) {
	if (o.z <= 0.0) return vec3(0.0);
	p -= o.xy; float c = cos(o.w), s = sin(o.w); p = vec2(c * p.x + s * p.y, -s * p.x + c * p.y) / o.z;
	vec2 u = vec2(p.x, -p.y) * 0.5 + 0.5;
	return (u.x < 0.0 || u.y < 0.0 || u.x > 1.0 || u.y > 1.0) ? vec3(0.0) : texture(t, u).rgb;
}
float edge(vec2 p) {                             // < 0 inside
	if (shape > 0.5) return length(p) - 0.965;
	vec2 q = abs(p) - vec2(0.965 - 0.27); return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - 0.27;
}
void fragment() {
	vec2 p = vec2(UV.x, 1.0 - UV.y) * 2.0 - 1.0;
	float d = edge(p);
	vec3 c = mix(mid * 1.12, deep, smoothstep(0.10, 1.25, length(p - vec2(-0.10, 0.18))));
	vec3 b = pic(back, p, bt);
	c = mix(c, mix(mid, hi, 0.55), b.r * 0.55) + mid * b.b * 0.35;
	c *= 1.0 - 0.45 * smoothstep(0.1, -1.1, p.y);
	float sh = 0.0;                               // the shadow of the thing on the ground behind it
	for (int i = 0; i < 12; i++) { float a = float(i) * 2.4; sh += texture(obj, UV + vec2(0.020, -0.040) * -1.0 * vec2(1.0, 1.0) + vec2(cos(a), sin(a)) * 0.012 * sqrt(float(i))).a; }
	c = mix(c, deep * 0.35, 0.62 * sh / 12.0);
	float glow = 0.0;
	for (int i = 0; i < 16; i++) { float a = float(i) * 0.3927; glow = max(glow, texture(obj, UV + vec2(cos(a), sin(a)) * 0.016).a); }
	vec4 o = texture(obj, UV);
	c = mix(c, hi, 0.55 * glow * (1.0 - o.a));   // a thin light seam sets it off
	c = mix(c, o.rgb / max(o.a, 0.001), o.a);
	vec3 f = pic(front, p, ft);
	c = mix(c, mix(hi, vec3(1.0), f.r), clamp(f.r * 1.4, 0.0, 1.0)) + hi * f.b * 0.40;
	// the frame: a dark line, a bevel, a dark line
	float w = 0.085;
	vec3 fr = ult > 0.5 ? mix(vec3(0.86, 0.50, 0.05), vec3(1.0, 0.90, 0.42), smoothstep(-0.9, 0.9, p.y)) : shape > 0.5 ? mix(vec3(0.20, 0.21, 0.25), vec3(0.52, 0.54, 0.60), smoothstep(-0.9, 0.9, p.y)) : mix(vec3(0.34, 0.35, 0.40), vec3(0.88, 0.90, 0.95), smoothstep(-0.9, 0.9, p.y));
	float in_ = -d;
	c = mix(c, vec3(0.03, 0.03, 0.05), 0.55 * smoothstep(w + 0.10, w, in_));
	c = mix(c, vec3(0.03, 0.03, 0.05), smoothstep(w + 0.020, w + 0.008, in_));
	c = mix(c, fr * (0.82 + 0.30 * smoothstep(0.02, w, in_)), smoothstep(w, w - 0.012, in_));
	c = mix(c, vec3(0.03, 0.03, 0.05), smoothstep(0.024, 0.012, in_));
	COLOR = vec4(c, smoothstep(0.004, -0.012, d));
}"""

var todo: Array = []
var _mat := {}
var _mesh := {}

func mesh(name: String) -> Mesh:
	if not _mesh.has(name):
		var n: Node3D = (load(DIR % name + ".glb") as PackedScene).instantiate()
		_mesh[name] = (n.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
		n.free()
	return _mesh[name]

func mat(name: String) -> ShaderMaterial:
	if not _mat.has(name):
		var m := ShaderMaterial.new()
		m.shader = preload("res://toy/rig.gdshader")
		m.set_shader_parameter("tex", load(DIR % name + "_col.png"))
		m.set_shader_parameter("mask", load(DIR % name + "_mask.png"))
		m.set_shader_parameter("glow", 0.7)
		m.set_shader_parameter("bright", 0.94)
		var l := ShaderMaterial.new()
		l.shader = preload("res://toy/rig_line.gdshader")
		l.set_shader_parameter("tex", load(DIR % name + "_col.png"))
		l.set_shader_parameter("px", 7.0)
		m.next_pass = l
		_mat[name] = m
	return _mat[name]

func put(w: Node3D, name: String, pos: Vector3, size: float, rot: Basis, slim := 1.0) -> void:
	var g := MeshInstance3D.new()
	g.mesh = mesh(name)
	g.material_override = mat(name)
	var b := g.mesh.get_aabb()
	var s: float = size * 1.46 / maxf(b.size.x, maxf(b.size.y, b.size.z))
	var bs := rot * Basis.from_scale(Vector3(s * slim, s, s))
	g.transform = Transform3D(bs, pos - bs * b.get_center())
	w.add_child(g)

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	for k: String in I:
		if a.is_empty() or k.split("_")[0] in a[0].split(","):
			todo.append(k)
	_run.call_deferred()

func _run() -> void:
	for id in todo:
		var q: Dictionary = I[id]
		var hid: String = id.split("_")[0]
		var slot: String = id.split("_")[1]
		var sv := SubViewport.new()
		sv.size = Vector2i(N, N) * 2
		sv.own_world_3d = true
		sv.transparent_bg = true
		sv.msaa_3d = Viewport.MSAA_4X
		sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		root.add_child(sv)
		var w := Node3D.new()
		sv.add_child(w)
		var hi := Color(COL[hid][0])
		S.env(w, Color(0, 0, 0, 0), Color("d2d6f2"), 0.46, {"glow": 0.0, "ssao": false, "sat": 1.18, "con": 1.08, "curve": 1.0, "alpha": true})
		S.sun(w, Vector3(-44, -32, 0), Color("fff4e0"), 1.25, true)
		S.sun(w, Vector3(-12, 150, 0), hi, 0.9, false)
		for l in q.get("l", []):
			_line(w, l)
		for t in q.get("o", []):
			put(w, t[0], Vector3(t[1], t[2], t[7]), t[3], Basis(Vector3(0, 0, 1), deg_to_rad(t[6])) * Basis(Vector3(1, 0, 0), deg_to_rad(t[4])) * Basis(Vector3(0, 1, 0), deg_to_rad(t[5])) * Basis(Vector3(0, 0, 1), deg_to_rad(float(t[8]) if t.size() > 8 else 0.0)), 0.56 if t[0] in ["feather", "plume"] else 1.0)
		var cam := Camera3D.new()
		cam.fov = 14.0
		cam.position = Vector3(0, 0, 1.0 / tan(deg_to_rad(7.0)) * 1.02)
		w.add_child(cam)
		var out := SubViewport.new()
		out.size = Vector2i(N, N)
		out.transparent_bg = true
		out.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		root.add_child(out)
		var r := ColorRect.new()
		r.size = Vector2(N, N)
		var m := ShaderMaterial.new()
		m.shader = Shader.new()
		m.shader.code = FINAL
		m.set_shader_parameter("obj", sv.get_texture())
		m.set_shader_parameter("back", load("res://art/fx/paint_%s.png" % q["back"]))
		m.set_shader_parameter("bt", Vector4(0, 0, float(q.get("bs", 1.0)), deg_to_rad(float(q.get("bt", 0.0)))))
		if q.has("front"):
			var fp: Array = q.get("fp", [0, 0])
			m.set_shader_parameter("front", load("res://art/fx/paint_%s.png" % q["front"]))
			m.set_shader_parameter("ft", Vector4(fp[0], fp[1], float(q.get("fs", 0.6)), deg_to_rad(float(q.get("ft", 0.0)))))
		for i in 3:
			m.set_shader_parameter(["hi", "mid", "deep"][i], Color(COL[hid][i]))
		m.set_shader_parameter("shape", 1.0 if slot == "e" else 0.0)
		m.set_shader_parameter("ult", 1.0 if slot == "r" else 0.0)
		r.material = m
		out.add_child(r)
		for _i in 3:
			await process_frame
		await RenderingServer.frame_post_draw
		var im := out.get_texture().get_image()
		im.resize(192, 192, Image.INTERPOLATE_LANCZOS)
		im.save_png("res://art/ui/skill_%s.png" % id)
		sv.queue_free()
		out.queue_free()
	quit()

## pieces along a line of points
func _line(w: Node3D, l: Array) -> void:
	var pts: Array = (l[3] as Array).map(func(p): return Vector3(p[0], p[1], 0))
	if pts.size() > 2:                                   # rounder
		for _k in 2:
			var n := [pts[0]]
			for i in pts.size() - 1:
				n.append((pts[i] as Vector3).lerp(pts[i + 1], 0.25))
				n.append((pts[i] as Vector3).lerp(pts[i + 1], 0.75))
			n.append(pts[-1])
			pts = n
	var len := [0.0]
	for i in range(1, pts.size()):
		len.append(len[-1] + (pts[i - 1] as Vector3).distance_to(pts[i]))
	var cnt := maxi(1, int(round(len[-1] / float(l[2]))))
	var g := MeshInstance3D.new()
	g.mesh = mesh(l[0])
	var b := g.mesh.get_aabb()
	var sc: float = float(l[1]) / b.size.z
	for i in cnt:
		var s: float = (i + 0.5) * len[-1] / cnt
		var k := 1
		while k < len.size() - 1 and len[k] < s:
			k += 1
		var a: Vector3 = pts[k - 1]
		var c: Vector3 = pts[k]
		var u: float = (s - len[k - 1]) / maxf(0.0001, len[k] - len[k - 1])
		var bs := Basis.looking_at((c - a).normalized(), Vector3(0, 0, 1)) * Basis(Vector3(0, 0, 1), float(l[4]) * i + 0.4)
		var q := MeshInstance3D.new()
		q.mesh = g.mesh
		q.material_override = mat(l[0])
		q.transform = Transform3D(bs.scaled_local(Vector3(sc, sc, sc * (1.02 if l[0] in ["rope", "thread"] else 1.0))), a.lerp(c, u) - bs * b.get_center() * sc)
		w.add_child(q)
	g.free()
