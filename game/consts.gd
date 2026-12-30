extends RefCounted
## Shared constants (split out of the old main.gd).

const Hero = preload("res://hero.gd")

const PIX := 3.0


const ARENA_BASE := 1250.0
static var ARENA_R := 1250.0         # of the match that runs (game/tuning.gd field)

const TEAM_SIZE := 3

enum S { MENU, SELECT, PLAY, END }

enum M { ROUNDS }   # survival and the old kill-race arena were retired in stage 1.5

const ATLAS_ROWS := [
	["player", 16, 16, 2], ["heart", 7, 7, 2], ["chaser", 16, 16, 2], ["dasher", 16, 16, 2],
	["splitter", 16, 16, 2], ["mini", 10, 10, 2], ["shooter", 16, 16, 2], ["tank", 26, 26, 2],
	["bullet", 10, 4, 1], ["ebullet", 8, 8, 1], ["spark", 3, 3, 1], ["blade_fx", 12, 12, 1],
]

const ATLAS2_ROWS := [
	["sentry", 18, 18, 2], ["colossus", 32, 32, 2], ["frenzy", 20, 20, 2], ["aegis", 20, 20, 2],
	["mender", 18, 18, 2], ["bomber", 12, 12, 2], ["hexer", 18, 18, 2],
	["icon_q", 32, 32, 1], ["icon_w", 32, 32, 1], ["icon_e", 32, 32, 1], ["icon_r", 32, 32, 1], ["icon_attr", 32, 32, 1],
	["shell", 8, 8, 1], ["stun", 9, 9, 1], ["charge", 7, 7, 1], ["silence", 16, 16, 1],
]

const HERO_ROWS2 := [
	["aegis", 18, 18, 2], ["anchor", 18, 18, 2], ["lumen", 18, 18, 2], ["seer", 18, 18, 2],
	["aegis_q", 32, 32, 1], ["aegis_w", 32, 32, 1], ["aegis_e", 32, 32, 1], ["aegis_r", 32, 32, 1],
	["anchor_q", 32, 32, 1], ["anchor_w", 32, 32, 1], ["anchor_e", 32, 32, 1], ["anchor_r", 32, 32, 1],
	["lumen_q", 32, 32, 1], ["lumen_w", 32, 32, 1], ["lumen_e", 32, 32, 1], ["lumen_r", 32, 32, 1],
	["seer_q", 32, 32, 1], ["seer_w", 32, 32, 1], ["seer_e", 32, 32, 1], ["seer_r", 32, 32, 1],
]

const HERO_ROWS3 := [
	["frost", 18, 18, 2], ["ember", 18, 18, 2], ["tide", 18, 18, 2],
	["frost_q", 32, 32, 1], ["frost_w", 32, 32, 1], ["frost_e", 32, 32, 1], ["frost_r", 32, 32, 1],
	["ember_q", 32, 32, 1], ["ember_w", 32, 32, 1], ["ember_e", 32, 32, 1], ["ember_r", 32, 32, 1],
	["tide_q", 32, 32, 1], ["tide_w", 32, 32, 1], ["tide_e", 32, 32, 1], ["tide_r", 32, 32, 1],
]

const HERO_ROWS4 := [
	["rail", 18, 18, 2], ["falcon", 18, 18, 2], ["echo", 18, 18, 2],
	["rail_q", 32, 32, 1], ["rail_w", 32, 32, 1], ["rail_e", 32, 32, 1], ["rail_r", 32, 32, 1],
	["falcon_q", 32, 32, 1], ["falcon_w", 32, 32, 1], ["falcon_e", 32, 32, 1], ["falcon_r", 32, 32, 1],
	["echo_q", 32, 32, 1], ["echo_w", 32, 32, 1], ["echo_e", 32, 32, 1], ["echo_r", 32, 32, 1],
]

const HERO_ROWS5 := [
	["breakwater", 18, 18, 2], ["cinderline", 18, 18, 2], ["harborlight", 18, 18, 2],
	["breakwater_w", 32, 32, 1], ["breakwater_q", 32, 32, 1], ["breakwater_e", 32, 32, 1], ["breakwater_r", 32, 32, 1],
	["cinderline_w", 32, 32, 1], ["cinderline_q", 32, 32, 1], ["cinderline_e", 32, 32, 1], ["cinderline_r", 32, 32, 1],
	["harborlight_w", 32, 32, 1], ["harborlight_q", 32, 32, 1], ["harborlight_e", 32, 32, 1], ["harborlight_r", 32, 32, 1],
]

## D6 (tools/gen_heroes6.py): icons only — the bodies are the self-drawn atlases in art/heroes_b/
const HERO_ROWS6 := [
	["bedrock_w", 32, 32, 1], ["bedrock_q", 32, 32, 1], ["bedrock_e", 32, 32, 1], ["bedrock_r", 32, 32, 1],
	["downpour_w", 32, 32, 1], ["downpour_q", 32, 32, 1], ["downpour_e", 32, 32, 1], ["downpour_r", 32, 32, 1],
	["banner_w", 32, 32, 1], ["banner_q", 32, 32, 1], ["banner_e", 32, 32, 1], ["banner_r", 32, 32, 1],
]

const HERO_ROWS := [
	["blade", 18, 18, 2], ["b_icon_q", 32, 32, 1], ["b_icon_w", 32, 32, 1], ["b_icon_e", 32, 32, 1], ["b_icon_r", 32, 32, 1],
	["mark", 9, 9, 1],
]



