extends RefCounted
## 人物外观表：每个人一行参数，头像、过场和 3D 场景都用它。外观以 docs/design/角色设定初稿_第一赛季.md「外观」为准。
const P := preload("res://toy/people.gd")

## [skin, hair colour, hair style, top kind, top colour, accent, backdrop, extra looks]
const L := {
	"hero_pc": ["f3c39a", "3b2f4d", "messy", "hoodie", "2c3157", "ff8a3c", "e2703a", {"band": "e2572e", "eye": "8a4a22", "hair_rim": "ff9a55"}],
	"bear": ["dfa27a", "33291f", "buzz", "jersey", "c79a4f", "f6e7c1", "b88a3a", {"short": true, "build": 1.42, "jaw": 1.10, "head": 1.05, "brow_w": 0.018, "expr": "smile"}],
	"fish": ["f8d6bd", "6b4a3a", "bangs", "hoodie", "8cc7ea", "ffffff", "4a9ad8", {"headset": "eef6ff", "build": 0.82, "eye": "3f6f9c", "expr": "worry"}],
	"rin": ["f6cfb4", "262338", "ponytail", "jacket", "e6e8f2", "3a4a86", "8f98b8", {"inner": "3a4a86", "earring": "e8f0ff", "build": 0.88, "eye": "6a7a9a", "hair_rim": "dfe6ff"}],
	"rock": ["b97f58", "2a2422", "buzz", "jacket", "5f6b74", "ffb35a", "6f7f8c", {"inner": "d8d2c4", "build": 1.34, "jaw": 1.08, "brow_w": 0.017}],
	"mute": ["f0d2c4", "3a3358", "bangs", "hoodie", "5a4a86", "b9a2ff", "5b4a94", {"hood": "5a4a86", "mask": "2c2648", "build": 0.86, "expr": "tired", "eye": "8a7ad0"}],
	"zero": ["f1c8a6", "d8b46a", "slick", "jacket", "57b6f0", "ffffff", "1f5fc4", {"inner": "16223f", "glasses": "e6bf5a", "eye": "2f78b8", "hair_rim": "fff0c0"}],
	"king": ["eec29c", "8d8f9c", "slick", "jersey", "1f7a62", "e8d28a", "2a8a6a", {"brow_w": 0.015, "expr": "tired"}],
	"rex": ["b97a50", "3a2116", "spiky", "jersey", "ffcf3a", "1fa04a", "d9a41e", {"build": 1.36, "jaw": 1.06, "expr": "grin", "short": true}],
	"taro": ["efc4a0", "4a3328", "bob", "jersey", "7a6cff", "e4dcff", "5f54d8", {"build": 0.92, "expr": "smile"}],
	"ghost": ["d8a883", "2d2a3a", "messy", "hoodie", "8a6440", "e8c890", "8c6a48", {"expr": "tired"}],
	"lux": ["f6d4bc", "5a2f3a", "long", "jacket", "e9f7ff", "5fd8ff", "4ab6e0", {"inner": "2a4a7a", "build": 0.90, "expr": "smile"}],
	"tower": ["eac6a0", "23202c", "buzz", "jersey", "4aa8e8", "ffffff", "2f7ac8", {"build": 1.42, "jaw": 1.1}],
	"polar": ["fbe3d4", "f0ecc8", "long", "hoodie", "e8f4ff", "74c8f0", "8fc6e8", {"headset": "74c8f0", "eye": "4a8ac0", "build": 0.9}],
	"jin": ["f2ccaa", "2a2438", "bangs", "jersey", "1f7a62", "e8d28a", "3f9a80", {"build": 0.9, "expr": "smile"}],
	"vex": ["e6bc98", "6a1f4a", "spiky", "jacket", "3a2450", "ff5a9c", "7a3a94", {"inner": "17112a", "expr": "angry", "earring": "ff5a9c"}],
	"yuki": ["fae2d2", "241d30", "bob", "jersey", "7a4aa8", "ff9ad0", "9a6ac8", {"build": 0.86, "expr": "sad"}],
	"match": ["e2b088", "b8442a", "spiky", "jersey", "e2573a", "ffd36a", "d85a34", {"expr": "grin"}],
	"moss": ["d9a57c", "2c3a2c", "bun", "jersey", "e2573a", "ffe0b0", "c86a4a", {"build": 0.88}],
	"ox": ["cf9468", "2a211c", "buzz", "jersey", "ffd23f", "3a3450", "d8b02a", {"build": 1.46, "jaw": 1.12, "brow_w": 0.02}],
	"nova": ["b88060", "f0c060", "ponytail", "jersey", "3a7ad0", "ff6a6a", "2f6ac0", {"expr": "grin"}],
	"volt": ["f6d8c0", "e8d27a", "spiky", "jersey", "6a5cf0", "ffe45a", "5a4ce0", {"eye": "3a7ac0"}],
	"chime": ["f8dcc8", "7a4a2a", "bun", "hoodie", "b08a56", "ffe08a", "a8804a", {"build": 0.80, "expr": "smile"}],
	"kite": ["f0c8a8", "8a5a34", "messy", "jersey", "57b6f0", "ffffff", "3a86d0", {"expr": "calm"}],
	"noon": ["f0ccb0", "1d1a2c", "ponytail", "jersey", "eceaf4", "ffcf3a", "b8b2cc", {"band": "ffcf3a", "build": 0.92}],
	"prince": ["f4d2b4", "c8a060", "slick", "jacket", "4a5464", "ffd23f", "6c7888", {"inner": "f4ecd8", "glasses": "ffd23f", "expr": "grin"}],
	# staff, families, others
	"zhou": ["e3ac86", "b9b4c4", "bald", "vest", "e7dfd0", "c9a86a", "9a6a44", {"vest": "7a5a3e", "glasses": "f4f1ff", "brow_col": "8d8798", "brow_w": 0.017, "build": 1.14}],
	"qin": ["f2caa8", "2a1f2a", "bob", "jacket", "8f2238", "f4e8ea", "a83248", {"inner": "f4eef4", "build": 0.92, "expr": "calm", "earring": "ffd36a"}],
	"qian": ["ecbc92", "2a2430", "slick", "jacket", "6a2a7a", "ffd23f", "8a3a9a", {"inner": "ffe8a0", "build": 1.3, "expr": "grin", "jaw": 1.08}],
	"ake": ["f4d0bc", "9a3f30", "long", "jacket", "34305a", "ff6a8a", "d04a6a", {"headset": "ff6a8a", "expr": "grin", "inner": "ffe8ee"}],
	"oldman": ["d8a985", "e4e2ea", "bald", "vest", "8a8a78", "a0a090", "6a6a5a", {"vest": "4f5a4a", "glasses": "3a3448", "beard": "e4e2ea", "brow_col": "d8d6de"}],
	"stranger": ["d8a985", "e4e2ea", "bald", "vest", "8a8a78", "a0a090", "4a4558", {"vest": "4f5a4a", "glasses": "3a3448", "beard": "e4e2ea", "brow_col": "d8d6de"}],
	"lin": ["eac09a", "6a6470", "slick", "jacket", "2a4a86", "c8e8ff", "2f5a9c", {"inner": "eaf2ff", "brow_w": 0.015}],
	"park": ["efc4a0", "2a2634", "slick", "jacket", "1c5a4a", "e8d28a", "2a7a62", {"inner": "f2ead0", "glasses": "2a2634"}],
	"zhao": ["cf9a72", "2c2622", "buzz", "jacket", "a83224", "ffd9a0", "b8442e", {"inner": "3a2a2a", "expr": "angry", "build": 1.2, "brow_w": 0.02}],
	"erik": ["f8dcc6", "d8b87a", "bangs", "jacket", "4a40a8", "c8c0ff", "5a50c0", {"inner": "e8e4ff", "glasses": "e8e4ff", "eye": "4a7aa8"}],
	"ma": ["dba884", "4a3a30", "bald", "jacket", "c8a02a", "fff0b0", "c09a2a", {"inner": "5a4a3a", "build": 1.28, "expr": "smile"}],
	"roger": ["9a6444", "2a1c18", "buzz", "jacket", "7a4ab0", "f0d8ff", "8a5ac0", {"inner": "2a1f44", "expr": "grin", "beard": "2a1c18"}],
	"gu_coach": ["dcae88", "a8a4b0", "slick", "vest", "6a5038", "d8b888", "7c6248", {"vest": "5a4434", "beard": "b8b4c0", "brow_col": "8d8998"}],
	"hemin": ["f2caa8", "3a2a26", "ponytail", "jacket", "2f7ab0", "ffe08a", "3a86b8", {"inner": "eaf6ff", "expr": "smile", "build": 0.92}],
	"suqing": ["f6d6bc", "2a2838", "bob", "jacket", "d8d8e4", "ffcf3a", "a8a8bc", {"inner": "34344a", "build": 0.88}],
	"wangmeng": ["c98e66", "231d1c", "buzz", "jersey", "7a848e", "ff8a5a", "6a747e", {"build": 1.36, "expr": "angry", "jaw": 1.08, "brow_w": 0.02}],
	"chenmo": ["e8bc98", "3a3440", "messy", "jacket", "56607a", "a8c0d8", "5a6a86", {"inner": "2a3046", "expr": "calm", "beard": "4a4450"}],
	"ali": ["f6d0b2", "8a4a34", "bun", "jacket", "f0a03a", "fff0d0", "e89a3a", {"inner": "fff4e0", "expr": "grin", "build": 0.88}],
	"laohan": ["cf9a74", "6a625c", "messy", "jacket", "3f6a5a", "ffcf6a", "4a7a68", {"inner": "c8c0b0", "beard": "7a7268", "expr": "grin", "build": 1.14}],
	"hans": ["f4d2ba", "c8c0b0", "slick", "jacket", "4a5a6a", "e8d8b0", "5a6a7a", {"inner": "f0ead8", "beard": "c8c0b0", "eye": "4a7aa8", "glasses": "b08a4a"}],
	"bear_mom": ["e6b48e", "3f2c22", "bun", "vest", "f4e8d8", "ffffff", "c8703f", {"vest": "d8693f", "expr": "smile", "build": 1.18}],
	"fish_mom": ["f4d2b8", "4a342c", "bob", "jacket", "8ab8d8", "ffffff", "7aa8c8", {"inner": "fff4e8", "expr": "smile"}],
	"sky_owner": ["e8c4a4", "5a5a64", "slick", "jacket", "22263c", "5fe0ff", "2a3a6a", {"inner": "eaf6ff", "glasses": "c8d8e8", "expr": "calm", "build": 1.08}],
	"sulian": ["eac8a8", "2a2430", "slick", "jacket", "3f4f9a", "ff6a5a", "4a5aa8", {"inner": "ffffff", "expr": "grin"}],
	"yan": ["dcb898", "3a363c", "buzz", "jacket", "343842", "b8c0d0", "4a505e", {"inner": "e8e8f0", "glasses": "2a2a34", "brow_w": 0.017}],
	"kael": ["f4d8c0", "e8ecf6", "bangs", "jersey", "2f56b8", "e0e8ff", "2a4aa0", {"eye": "4a7ae0", "expr": "calm"}],
	"felix": ["f8dcc8", "e8c878", "spiky", "jersey", "d8702f", "fff0d8", "d0702f", {"expr": "grin", "eye": "3a8a6a"}],
	"haru": ["f6dcc4", "2a2636", "bangs", "jacket", "d04468", "ffffff", "c84468", {"inner": "2a2030", "glasses": "2a2636"}],
	"ace": ["9c6446", "1c1416", "buzz", "jersey", "4fa03f", "ffd23f", "4a9a3f", {"cap": "2f6a2a", "expr": "grin"}],
	"duda": ["bb7f56", "3a2118", "long", "jersey", "ffc62f", "1fa04a", "e0a820", {"expr": "grin"}],
	"linh": ["e8c09a", "1c1a22", "long", "jersey", "2fb0a0", "ffffff", "2a9a8c", {"expr": "smile", "build": 0.88}],
	"gu": ["f0d0b4", "2c2a3a", "slick", "jersey", "7a90b8", "e8f0ff", "6a80a8", {"glasses": "e8f0ff", "expr": "calm"}],
	"guwb": ["f0d0b4", "2c2a3a", "slick", "jacket", "7a90b8", "e8f0ff", "6a80a8", {"inner": "e8f0ff", "glasses": "e8f0ff"}],
	"chen": ["f6d6b8", "6a4630", "bangs", "hoodie", "f0a850", "ffffff", "e09a44", {"headset": "ffffff", "expr": "grin"}],
	# people without a story of their own
	"gen_m0": ["f0c49e", "3a3040", "messy", "jersey", "5a86c8", "e8f0ff", "4a74b0", {}],
	"gen_m1": ["d8a67e", "4a3426", "buzz", "jersey", "58a07a", "e8ffe8", "4a8e6a", {"build": 1.2}],
	"gen_m2": ["f6d4b8", "7a5a3a", "bangs", "hoodie", "a86ac8", "ffe8ff", "8f5ab0", {"expr": "smile"}],
	"gen_m3": ["c48c64", "2a2228", "spiky", "jersey", "d86a5a", "ffe0c0", "c05a4a", {"expr": "grin"}],
	"gen_m4": ["efc8a6", "2c3048", "slick", "jacket", "4a5a86", "ffd36a", "4a5a86", {"inner": "eaf0ff"}],
	"gen_m5": ["e6b48c", "8a6a4a", "messy", "hoodie", "d8a03a", "fff0c8", "b8882e", {"headset": "3a3450", "expr": "calm"}],
	"gen_f0": ["f6d2b8", "3a2c3a", "ponytail", "jersey", "5aa8c8", "ffffff", "4a94b4", {"build": 0.88}],
	"gen_f1": ["e2b08a", "6a3a2a", "bob", "hoodie", "e07a9a", "ffe8f0", "c8688a", {"build": 0.88, "expr": "smile"}],
	"gen_f2": ["f8dcc6", "b8803f", "long", "jersey", "7a6ad8", "f0e8ff", "6a5ac0", {"build": 0.88}],
	"gen_f3": ["c89068", "2a201e", "bun", "jacket", "58a86a", "fff0c8", "4a945a", {"inner": "f4f0e0", "build": 0.9, "expr": "grin"}],
	"gen_f4": ["f2caa8", "5a4a8a", "bob", "jersey", "f0b040", "ffffff", "d89a34", {"build": 0.86, "headset": "ffffff"}],
	"gen_f5": ["eec4a0", "2c2a34", "long", "hoodie", "6a90a8", "e8f8ff", "5a7e96", {"build": 0.88, "expr": "tired"}],
}
const COLS := ["band", "eye", "hair_rim", "headset", "inner", "earring", "hood", "mask", "glasses", "cap", "beard", "vest", "brow_col"]

static func look(id: String, o := {}) -> Dictionary:
	var a: Array = L.get(id, L["gen_m0"])
	var d := {"skin": Color(a[0]), "hair_col": Color(a[1]), "hair": a[2], "top": a[3], "top_col": Color(a[4]), "accent": Color(a[5]), "expr": "calm"}
	var ex: Dictionary = a[7]
	for k in ex:
		d[k] = Color(ex[k]) if COLS.has(k) else ex[k]
	return d.merged(o, true)

static func make(id: String, o := {}) -> Node3D:
	return P.make(look(id, o))

static func backdrop(id: String) -> Color:
	return Color((L.get(id, L["gen_m0"]) as Array)[6])
