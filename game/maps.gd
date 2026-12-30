extends RefCounted
## Map definitions for the round mode. A map = a win condition (mechanic) + terrain.
## "mechanic" = the script in game/objectives/ (rounds.gd MECHANICS). Every map must look the same turned by 180°
## (sim/test_sides.gd checks it); "track" (推车) = points from the middle to the right gate.
## Terrain pieces (all in world units, arena radius C.ARENA_R = 1250, spawns at (±1000, 0)):
##   pillars : [[center, radius], ...]        block movement, skillshots and line of sight
##   walls   : [Rect2, ...]                     same, axis aligned boxes
##   brush   : [[center, radius], ...]          草丛: units inside are hidden from the other team
##   stages  : where a team may wait before the objective opens (team AI picks one each round); the first "mains" (1 if
##             not given) are the front ways in, taken half of the time, the others are ambush spots
## Cover points are generated from pillars and wall ends (game/terrain.gd).

const MAPS := {
	"core_pillars": {
		"name": "核心 · 立柱", "mechanic": "core",
		"desc": "四根立柱围住中央核心，上下两道长墙隔出侧翼通道，通道和出生口附近有草丛。",
		"pillars": [[Vector2(-400, -250), 58.0], [Vector2(400, -250), 58.0], [Vector2(-400, 250), 58.0], [Vector2(400, 250), 58.0]],
		"walls": [Rect2(-300, -580, 600, 60), Rect2(-300, 520, 600, 60)],
		"brush": [[Vector2(0, -800), 170.0], [Vector2(0, 800), 170.0],
			[Vector2(-640, -470), 115.0], [Vector2(-640, 470), 115.0], [Vector2(640, -470), 115.0], [Vector2(640, 470), 115.0]],
		# staging spots before the core opens, for the team whose spawn is on the left (x < 0); mirrored for the other.
		# 0 = centre, 1/2 = hide in the near flank brush and come in around the wall end
		"stages": [Vector2(-380, 0), Vector2(-640, -470), Vector2(-640, 470)],
	},
	"core_ring": {
		"name": "核心 · 环柱", "mechanic": "core",
		"desc": "六根立柱环绕核心，柱间可以穿插；四角各有一块草丛，适合绕后。",
		"pillars": [[Vector2(330, 0), 52.0], [Vector2(165, 286), 52.0], [Vector2(-165, 286), 52.0],
			[Vector2(-330, 0), 52.0], [Vector2(-165, -286), 52.0], [Vector2(165, -286), 52.0]],
		"walls": [],
		"brush": [[Vector2(-560, -620), 140.0], [Vector2(560, -620), 140.0], [Vector2(-560, 620), 140.0], [Vector2(560, 620), 140.0]],
		"stages": [Vector2(-520, 0), Vector2(-560, -620), Vector2(-560, 620)],
	},
	"core_gate": {
		"name": "核心 · 闸门", "mechanic": "core",
		"desc": "两侧出生口前各有一道短墙挡住正面，只能从上下两个缺口绕进核心；中路上下有大草丛。",
		"pillars": [[Vector2(0, -420), 64.0], [Vector2(0, 420), 64.0]],
		"walls": [Rect2(-620, -230, 60, 460), Rect2(560, -230, 60, 460)],
		"brush": [[Vector2(-300, -700), 150.0], [Vector2(300, -700), 150.0], [Vector2(-300, 700), 150.0], [Vector2(300, 700), 150.0]],
		# no way through the middle: 0/1 = wait at the upper / lower gap, 2/3 = hide in the brush above / below
		"mains": 2,
		"stages": [Vector2(-700, -360), Vector2(-700, 360), Vector2(-300, -700), Vector2(-300, 700)],
	},
	"core_open": {
		"name": "核心 · 开阔", "mechanic": "core",
		"desc": "没有任何遮挡的圆形竞技场，正面对拼。",
		"pillars": [], "walls": [], "brush": [], "stages": [],
	},
	"cart_street": {
		"name": "推车 · 长街", "mechanic": "cart",
		"desc": "小车沿着 S 形的街道走，弯道内侧有立柱，街道外侧是两条藏着草丛的小路，可以绕到车的后面。",
		# in the inside of each bend; the walls close the street off from the side paths, with a gap in the middle of each side
		"pillars": [[Vector2(205, -95), 52.0], [Vector2(-205, 95), 52.0], [Vector2(520, 215), 50.0], [Vector2(-520, -215), 50.0]],
		"walls": [Rect2(-470, -470, 330, 56), Rect2(140, 414, 330, 56), Rect2(120, -402, 300, 56), Rect2(-420, 346, 300, 56)],
		"brush": [[Vector2(0, -740), 165.0], [Vector2(0, 740), 165.0],
			[Vector2(-640, -500), 115.0], [Vector2(640, 500), 115.0], [Vector2(-620, 420), 115.0], [Vector2(620, -420), 115.0]],
		"stages": [Vector2(-380, -20), Vector2(-640, -500), Vector2(-620, 420)],
		"track": [Vector2(0.0, 0.0), Vector2(33.3, 24.6), Vector2(66.5, 47.5), Vector2(99.8, 67.2), Vector2(133.0, 82.3), Vector2(166.3, 91.8), Vector2(199.5, 95.0), Vector2(232.8, 91.8), Vector2(266.0, 82.3), Vector2(299.3, 67.2), Vector2(332.5, 47.5), Vector2(365.8, 24.6), Vector2(399.0, 0.0)],
	},
	"throne_court": {
		"name": "乱战 · 王座", "mechanic": "throne",
		"desc": "王座在正中间，四周的立柱和矮墙能挡住射手；上下两条通道离战场远一点，空投会落在那里。",
		"pillars": [[Vector2(-330, -210), 54.0], [Vector2(330, 210), 54.0], [Vector2(-330, 210), 54.0], [Vector2(330, -210), 54.0]],
		"walls": [Rect2(-190, -430, 380, 56), Rect2(-190, 374, 380, 56)],
		"brush": [[Vector2(-430, -640), 130.0], [Vector2(430, 640), 130.0], [Vector2(-430, 640), 130.0], [Vector2(430, -640), 130.0]],
		"stages": [Vector2(-470, 0), Vector2(-430, -640), Vector2(-430, 640)],
		"drops": [Vector2(0, -680)],       # or the same point below (throne.gd)
	},
}
const ORDER := ["core_pillars", "core_ring", "core_gate", "core_open", "cart_street", "throne_court"]
## the map pool of league series (BO3 map veto, docs/design/赛事层设计.md)
const POOL := ["core_pillars", "core_ring", "core_gate", "core_open"]
const DEFAULT := "core_pillars"

## a map k times as large (game/tuning.gd field)
static func sized(id: String, k: float) -> Dictionary:
	if is_equal_approx(k, 1.0):
		return MAPS[id]
	var m: Dictionary = (MAPS[id] as Dictionary).duplicate(true)
	for q in ["pillars", "brush"]:
		m[q] = (m[q] as Array).map(func(e): return [e[0] * k, float(e[1]) * k])
	m["walls"] = (m["walls"] as Array).map(func(rc): return Rect2(rc.position * k, rc.size * k))
	for q in ["stages", "track", "drops"]:
		if m.has(q):
			m[q] = (m[q] as Array).map(func(p): return p * k)
	return m
