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
## Only on the long maps (GM_ORDER, docs/design/长局与新地图设计案.md):
##   field   : Vector2 half size of a rectangular arena (without it the arena is the circle)
##   home    : how far the spawns are from the middle
##   water   : [Rect2, ...]                     stops whoever walks, not shots and not the view
##   breaks  : [Rect2, ...]                     walls an ultimate can smash for the rest of the map
##   zones   : {id: [name, centre, radius]}     the points of game/objectives/zone.gd
##   packs   : [Vector2, ...]                   where 场地道具 lie, left and right in turn (long.gd pack_spot; zone.gd has its own)
##   cover   : true = a wall between a blast and its victim protects him (match.gd blast)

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
	# the first long map: a prototype, only in the GM panel. 3600 × 2280 after sizing; the second half of each list is the
	# first one turned by 180°
	"zone_yard": {
		"name": "移动据点 · 货场", "mechanic": "zone",
		"desc": "长方形场地，三条路用断开的矮墙隔开。五个据点轮流亮起，站进去的人多的一方得分。",
		"field": Vector2(1500, 950), "home": 1350.0, "cover": true,
		"pillars": [[Vector2(0, -722), 43.0], [Vector2(0, 722), 43.0], [Vector2(-582, -537), 43.0], [Vector2(582, 537), 43.0],
			[Vector2(-762, 637), 43.0], [Vector2(762, -637), 43.0], [Vector2(-622, 727), 43.0], [Vector2(622, -727), 43.0]],
		"walls": [
			Rect2(-1130, -170, 75, 340), Rect2(1055, -170, 75, 340),
			Rect2(-960, -375, 300, 75), Rect2(660, 300, 300, 75), Rect2(225, -375, 225, 75), Rect2(-450, 300, 225, 75),
			Rect2(660, -375, 300, 75), Rect2(-960, 300, 300, 75), Rect2(-420, -75, 75, 150), Rect2(345, -75, 75, 150),
			Rect2(-340, -800, 75, 225), Rect2(265, 575, 75, 225), Rect2(-820, -700, 75, 225), Rect2(745, 475, 75, 225), Rect2(-960, 500, 75, 150), Rect2(885, -650, 75, 150), Rect2(-560, 470, 150, 75), Rect2(410, -545, 150, 75),
			Rect2(-1180, 430, 75, 150), Rect2(1105, -580, 75, 150)],
		"breaks": [Rect2(-190, -75, 75, 150), Rect2(115, -75, 75, 150), Rect2(-450, -375, 225, 75), Rect2(225, 300, 225, 75),
			Rect2(265, -650, 75, 150), Rect2(-340, 500, 75, 150)],
		"water": [Rect2(-750, -60, 225, 120), Rect2(525, -60, 225, 120), Rect2(560, -900, 225, 120), Rect2(-785, 780, 225, 120)],
		"brush": [[Vector2(-450, -855), 95.0], [Vector2(450, 855), 95.0], [Vector2(480, -640), 95.0], [Vector2(-480, 640), 95.0],
			[Vector2(-150, -220), 90.0], [Vector2(150, 220), 90.0], [Vector2(-915, -800), 105.0], [Vector2(915, 800), 105.0],
			[Vector2(-565, 215), 85.0], [Vector2(565, -215), 85.0]],
		"stages": [],
		"zones": {"mid": ["中", Vector2(0, 0), 200.0], "top": ["上", Vector2(0, -650), 191.7], "low": ["下", Vector2(0, 650), 191.7],
			"left": ["左角", Vector2(-720, 640), 191.7], "right": ["右角", Vector2(720, -640), 191.7]},
	},
	# 充能战 (docs/design/四种玩法设计案.md 三). cannon = the one of side 0 and its circle; the other one is the same turned by 180°
	"charge_works": {
		"name": "充能战 · 工厂", "mechanic": "charge",
		"desc": "电池从正中间出来，两队的大炮在自己家门口。中间开阔，上下两侧有立柱和草丛，适合截人和绕过去拔电池。",
		"field": Vector2(1500, 950), "home": 1350.0, "cover": true,
		"cannon": [[Vector2(-820, 0), 150.0]],
		"pillars": [[Vector2(0, -690), 45.0], [Vector2(0, 690), 45.0], [Vector2(-200, -560), 45.0], [Vector2(200, 560), 45.0], [Vector2(-200, 600), 45.0], [Vector2(200, -600), 45.0]],
		"walls": [Rect2(-760, -430, 260, 75), Rect2(500, 355, 260, 75), Rect2(-760, 355, 260, 75), Rect2(500, -430, 260, 75),
			Rect2(-1130, -330, 75, 200), Rect2(1055, 130, 75, 200), Rect2(-1130, 130, 75, 200), Rect2(1055, -330, 75, 200),
			Rect2(-420, -800, 75, 200), Rect2(345, 600, 75, 200), Rect2(-420, 560, 75, 200), Rect2(345, -760, 75, 200),
			Rect2(-960, -760, 75, 150), Rect2(885, 610, 75, 150), Rect2(-960, 610, 75, 150), Rect2(885, -760, 75, 150)],
		"breaks": [Rect2(-600, -110, 75, 220), Rect2(525, -110, 75, 220), Rect2(-330, -340, 180, 75), Rect2(150, 265, 180, 75),
			Rect2(-330, 265, 180, 75), Rect2(150, -340, 180, 75)],
		"water": [Rect2(-140, -500, 280, 95), Rect2(-140, 405, 280, 95)],
		"brush": [[Vector2(-620, -640), 105.0], [Vector2(620, 640), 105.0], [Vector2(-620, 650), 105.0], [Vector2(620, -650), 105.0],
			[Vector2(-200, -800), 95.0], [Vector2(200, 800), 95.0], [Vector2(190, -820), 95.0], [Vector2(-190, 820), 95.0],
			[Vector2(-1000, -470), 85.0], [Vector2(1000, 470), 85.0]],
		"stages": [],
		"packs": [Vector2(-500, -540), Vector2(500, 540), Vector2(-500, 520), Vector2(500, -520), Vector2(-760, 780), Vector2(760, -780)],
	},
	# 双路推塔 (docs/design/四种玩法设计案.md 五). lane = the upper lane as side 0 walks it (the lower one is mirrored), tower / base = the ones
	# of side 0 on it; side 1 has the same turned by 180°
	"twin_towers": {
		"name": "双路推塔 · 城墙", "mechanic": "towers",
		"desc": "上下两条路，每路双方各有一座塔，后面是基地。小兵沿着路走，中间有几条小路可以换路，矮墙能挡住塔的射击。",
		"field": Vector2(1500, 950), "home": 1350.0, "cover": true,
		"lane": [Vector2(-1000, 0), Vector2(-960, -560), Vector2(960, -560), Vector2(1000, 0)],
		"tower": [Vector2(-560, -645)], "base": [Vector2(-1000, 0)],
		"pillars": [],
		"walls": [Rect2(-760, -390, 380, 75), Rect2(380, 315, 380, 75), Rect2(-760, 315, 380, 75), Rect2(380, -390, 380, 75),
			Rect2(-180, -390, 360, 75), Rect2(-180, 315, 360, 75), Rect2(-560, -120, 75, 240), Rect2(485, -120, 75, 240),
			Rect2(-400, -850, 75, 130), Rect2(325, 720, 75, 130), Rect2(325, -850, 75, 130), Rect2(-400, 720, 75, 130),
			Rect2(-800, -850, 75, 130), Rect2(725, 720, 75, 130), Rect2(-800, 720, 75, 130), Rect2(725, -850, 75, 130)],
		"breaks": [Rect2(-330, -60, 75, 120), Rect2(255, -60, 75, 120), Rect2(-75, -250, 150, 60), Rect2(-75, 190, 150, 60)],
		"water": [Rect2(-200, -60, 130, 120), Rect2(70, -60, 130, 120)],
		"brush": [[Vector2(0, -780), 105.0], [Vector2(0, 780), 105.0], [Vector2(-330, -220), 85.0], [Vector2(330, 220), 85.0],
			[Vector2(-330, 220), 85.0], [Vector2(330, -220), 85.0], [Vector2(-600, -800), 90.0], [Vector2(600, 800), 90.0],
			[Vector2(600, -800), 90.0], [Vector2(-600, 800), 90.0]],
		"stages": [],
		"packs": [Vector2(-420, 0), Vector2(420, 0), Vector2(-60, -880), Vector2(60, 880), Vector2(0, -130), Vector2(0, 130)],
	},
	# 双路推车 (docs/design/四种玩法设计案.md 四). track = the way of side 0's cart, start -> end; side 1's is the same turned by 180°
	"twin_rails": {
		"name": "双路推车 · 铁道", "mechanic": "rails",
		"desc": "每队一辆车：左边的队走上路，右边的队走下路，方向相反。两条轨道在中段离得很近，中间有几条小路能随时过去拦车。",
		"field": Vector2(1500, 950), "home": 1350.0, "cover": true,
		"track": [Vector2(-1020, -540), Vector2(-720, -600), Vector2(-360, -430), Vector2(0, -230), Vector2(360, -430), Vector2(720, -600), Vector2(1020, -540)],
		"pillars": [[Vector2(0, -760), 45.0], [Vector2(0, 760), 45.0], [Vector2(-900, -250), 45.0], [Vector2(900, 250), 45.0], [Vector2(-900, 250), 45.0], [Vector2(900, -250), 45.0]],
		"walls": [Rect2(-1130, -150, 75, 300), Rect2(1055, -150, 75, 300), Rect2(-700, -330, 250, 75), Rect2(450, 255, 250, 75),
			Rect2(-700, 150, 75, 150), Rect2(625, -300, 75, 150), Rect2(-430, -90, 75, 180), Rect2(355, -90, 75, 180),
			Rect2(-560, -860, 75, 130), Rect2(485, 730, 75, 130), Rect2(-150, -620, 300, 75), Rect2(-150, 545, 300, 75),
			Rect2(-300, -860, 75, 130), Rect2(225, 730, 75, 130), Rect2(225, -860, 75, 130), Rect2(-300, 730, 75, 130),
			Rect2(485, -860, 75, 130), Rect2(-560, 730, 75, 130)],
		"breaks": [Rect2(-250, -60, 75, 120), Rect2(175, -60, 75, 120)],
		"water": [Rect2(-640, -130, 170, 110), Rect2(470, 20, 170, 110)],
		"brush": [[Vector2(-392, -790), 85.0], [Vector2(392, 790), 85.0], [Vector2(392, -790), 85.0], [Vector2(-392, 790), 85.0],
			[Vector2(0, -450), 80.0], [Vector2(0, 450), 80.0], [Vector2(-860, -760), 100.0], [Vector2(860, 760), 100.0]],
		"stages": [],
		"packs": [Vector2(-560, 60), Vector2(560, -60), Vector2(-120, -800), Vector2(120, 800), Vector2(-1250, 560), Vector2(1250, -560)],
	},
	# 空投大乱斗 (docs/design/空投大乱斗_设计案.md). drops = where the upper crate lands and the big one (the lower one is the upper one turned by 180°)
	"crate_docks": {
		"name": "空投大乱斗 · 码头", "mechanic": "crates",
		"desc": "击倒对手得分。上、中、下三块空地会轮流落下空投，矮墙和水池把它们隔开，可碎墙后面是最近的路。",
		"field": Vector2(1500, 950), "home": 1150.0, "cover": true,
		"drops": [Vector2(0, -660), Vector2(0, 0)],
		"pillars": [[Vector2(-200, -800), 45.0], [Vector2(200, 800), 45.0], [Vector2(-200, 800), 45.0], [Vector2(200, -800), 45.0],
			[Vector2(-545, -165), 45.0], [Vector2(545, 165), 45.0], [Vector2(-545, 165), 45.0], [Vector2(545, -165), 45.0]],
		"walls": [Rect2(-900, -370, 280, 75), Rect2(620, 295, 280, 75), Rect2(-900, 295, 280, 75), Rect2(620, -370, 280, 75),
			Rect2(-880, -190, 75, 130), Rect2(805, 60, 75, 130), Rect2(-880, 60, 75, 130), Rect2(805, -190, 75, 130),
			Rect2(-430, -880, 75, 170), Rect2(355, 710, 75, 170), Rect2(-430, 710, 75, 170), Rect2(355, -880, 75, 170),
			Rect2(-780, -700, 75, 180), Rect2(705, 520, 75, 180), Rect2(-780, 520, 75, 180), Rect2(705, -700, 75, 180),
			Rect2(-1180, -560, 150, 75), Rect2(1030, 485, 150, 75), Rect2(-1180, 485, 150, 75), Rect2(1030, -560, 150, 75),
			Rect2(-420, -100, 75, 200), Rect2(345, -100, 75, 200)],
		"breaks": [Rect2(-470, -370, 170, 75), Rect2(300, 295, 170, 75), Rect2(-470, 295, 170, 75), Rect2(300, -370, 170, 75)],
		"water": [Rect2(-170, -450, 340, 90), Rect2(-170, 360, 340, 90), Rect2(-700, -60, 150, 120), Rect2(550, -60, 150, 120)],
		"brush": [[Vector2(-590, -490), 95.0], [Vector2(590, 490), 95.0], [Vector2(-590, 490), 95.0], [Vector2(590, -490), 95.0],
			[Vector2(-250, -210), 80.0], [Vector2(250, 210), 80.0], [Vector2(300, -560), 85.0], [Vector2(-300, 560), 85.0],
			[Vector2(-640, -850), 95.0], [Vector2(640, 850), 95.0], [Vector2(-1250, 780), 100.0], [Vector2(1250, -780), 100.0]],
		"stages": [],
		"packs": [Vector2(-590, -640), Vector2(590, 640), Vector2(-590, 640), Vector2(590, -640), Vector2(-1330, -420), Vector2(1330, 420)],
	},
}
const ORDER := ["core_pillars", "core_ring", "core_gate", "core_open", "cart_street", "throne_court"]
## the map pool of league series (BO3 map veto, docs/design/赛事层设计.md)
const POOL := ["core_pillars", "core_ring", "core_gate", "core_open"]
const DEFAULT := "core_pillars"
## prototypes: only the GM panel knows them (not in the career, the menu, the codex or the pool)
const GM_ORDER := ["zone_yard", "twin_rails", "charge_works", "twin_towers", "crate_docks"]

## a map k times as large (game/tuning.gd field)
static func sized(id: String, k: float) -> Dictionary:
	if is_equal_approx(k, 1.0):
		return MAPS[id]
	var m: Dictionary = (MAPS[id] as Dictionary).duplicate(true)
	for q in ["pillars", "brush", "cannon"]:
		if not m.has(q):
			continue
		m[q] = (m[q] as Array).map(func(e): return [e[0] * k, float(e[1]) * k])
	for q in ["walls", "water", "breaks"]:
		if m.has(q):
			m[q] = (m[q] as Array).map(func(rc): return Rect2(rc.position * k, rc.size * k))
	for q in ["field", "home"]:
		if m.has(q):
			m[q] = m[q] * k
	for z in m.get("zones", {}).values():
		z[1] *= k
		z[2] *= k
	for q in ["stages", "track", "drops", "packs", "lane", "tower", "base"]:
		if m.has(q):
			m[q] = (m[q] as Array).map(func(p): return p * k)
	return m
