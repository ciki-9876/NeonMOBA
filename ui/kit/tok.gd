class_name Tok
extends RefCounted
## Design tokens (docs/design/美术质量评估与改进方案.md 第五节).
## Style (2026-12-21): the 3D toy look of the art — rounded blocks with a thick lower edge, warm orange as the one accent,
## a rounded typeface (资源圆体). Two layers, like Fluent 2: GLOBAL = raw palette; ALIAS = what a screen means ("surface", "text", "accent").
## Screens use ALIAS functions or the semantic consts; they never write Color(...) literals.

# ---------------------------------------------------------------- global layer (12 colour tokens + roles)
const BG0 := Color("#140F2E")      # base / wells
const BG1 := Color("#231C4A")      # panel (toy block)
const BG2 := Color("#332A68")      # raised / hover
const LINE := Color("#4B4090")     # every border and divider
const T1 := Color("#F6F2FF")       # primary text
const T2 := Color("#C3BBE8")       # secondary text
const T3 := Color("#958CC4")       # hints
const AMBER := Color("#FF9F43")    # spark / primary action / this week's focus (one big use per screen)
const CYAN := Color("#62D2FF")     # selected / interactive / high attribute
const PINK := Color("#FF6FB0")     # neon accent, match + broadcast packaging only
const WIN := Color("#6FE39A")
const LOSE := Color("#FF6F7E")
const WARN := Color("#FFD76A")
const TANK := Color("#74AEFF")
const CARRY := Color("#FF8F5E")
const SUPPORT := Color("#6FE3C0")
const MEMORY := Color("#D9B8FF")   # 前世记忆: what the player has seen before (回合重来), nothing else

# battlefield side colours (docs/design/对战美术评估与优化方案.md A1): the viewer's side is cyan, the opposing side red, nothing else.
# Green is kept for healing only. All ground markings stay below 1.0 so they never enter the glow pass.
const SIDE_ALLY := CYAN
const SIDE_FOE := LOSE
const SIDE_HEAL := SUPPORT
# health bars over heroes (2026-12-03): the side is read from the bar, own side green, opposing side red;
# the old disc under the feet is gone. Heal effects use SIDE_HEAL (mint), a bluer green than HP_ALLY.
const HP_ALLY := WIN
const HP_FOE := LOSE
static func hp_side(team: int, viewer: int) -> Color:
	return HP_ALLY if team == viewer else HP_FOE

# modulate multipliers (not palette colours: they tint a whole node, values above 1 brighten it)
const MOD_SELECTED := Color(1.3, 1.2, 0.7)
const MOD_HILITE := Color(1.2, 1.2, 0.8)
const MOD_IDLE := Color(0.8, 0.8, 0.9)
const MOD_DIM := Color(0.45, 0.42, 0.55)
const MOD_DIM2 := Color(0.4, 0.38, 0.5)
const MOD_DISABLED := Color(0.5, 0.5, 0.55)

# ---------------------------------------------------------------- scales
# font tiers at the 1280x720 base. Display font (Heavy) = 24 / 36, body font (Medium) = 12/14/16/20.
const PX_36 := 36
const PX_24 := 24
const TX_20 := 20
const TX_16 := 16
const TX_14 := 14
const TX_12 := 12
const TIERS: Array[int] = [12, 14, 16, 20, 24, 36]
const PIXEL_TIERS: Array[int] = [24, 36]

const SP_4 := 4
const SP_8 := 8
const SP_12 := 12
const SP_16 := 16
const SP_24 := 24
const SP_32 := 32
const BORDER := 2
const RADIUS := 12               # toy blocks: big soft corners
const RADIUS_S := 8              # chips, bars, small wells
const EDGE := 4                  # the thick lower edge that makes a block look solid

const PALETTE := {
	"bg0": BG0, "bg1": BG1, "bg2": BG2, "line": LINE, "t1": T1, "t2": T2, "t3": T3,
	"amber": AMBER, "cyan": CYAN, "pink": PINK, "win": WIN, "lose": LOSE, "warn": WARN,
	"tank": TANK, "carry": CARRY, "support": SUPPORT,
}

## colour of a team as the viewer sees it: own side cyan, other side red
static func side(team: int, viewer: int) -> Color:
	return SIDE_ALLY if team == viewer else SIDE_FOE

## the same colour pushed above 1.0 so a short effect (hit flash, burst) glows; ground markings must not use this
static func hdr(c: Color, k: float = 2.0) -> Color:
	return Color(c.r * k, c.g * k, c.b * k, c.a)

## skill / hit effects (2026-12-03 feedback: too bright, hid the fight): every channel above 1.0 keeps only
## FX_HDR of its excess, and the whole colour is scaled by FX_ALPHA. 2.6 becomes 1.4, white 3.0 becomes 1.5.
## Hero data and kits keep their HDR colours; the presenter's effect helpers pass them through here.
const FX_HDR := 0.3
const FX_ALPHA := 0.75
static func fx(c: Color, alpha: float = FX_ALPHA) -> Color:
	var o := Color(c)
	for i in 3:
		if o[i] > 1.0:
			o[i] = 1.0 + (o[i] - 1.0) * FX_HDR
	o.a = c.a * alpha
	return o

# fonts are set once by main.gd; before that (tests, headless) they stay null and Godot's fallback font is used
static var sans: Font = null
static var pixel: Font = null          # the display font (资源圆体 Heavy; the name is from the pixel era)

# ---------------------------------------------------------------- alias layer
static func surface(level := 1) -> Color:
	return [BG0, BG1, BG2][clampi(level, 0, 2)]

static func text(level := 1) -> Color:
	return [T1, T2, T3][clampi(level - 1, 0, 2)]

static func accent() -> Color:
	return AMBER

static func select_color() -> Color:
	return CYAN

static func result_color(win: bool) -> Color:
	return WIN if win else LOSE

static func role_color(role: String) -> Color:
	match role:
		"tank": return TANK
		"carry": return CARRY
		"support": return SUPPORT
	return T2

static func a(c: Color, alpha: float) -> Color:
	return Color(c.r, c.g, c.b, alpha)

## the lower edge of a block of this colour
static func edge(c: Color) -> Color:
	return Color(c.r * 0.62, c.g * 0.55, c.b * 0.66, c.a)

## "#rrggbb" for BBCode
static func hexs(c: Color) -> String:
	return "#" + c.to_html(false)

## font for a size: the display font for the two big tiers and everything above, the body font for the rest
static func font_for(size: int) -> Font:
	if size >= PX_24 and pixel != null:
		return pixel
	return sans

# ---------------------------------------------------------------- migration helpers
static func snap_size(size: int) -> int:
	if size > 40:
		return size   # scoreboard / title card sizes are not UI text
	var best: int = TIERS[0]
	for t in TIERS:
		if absi(t - size) < absi(best - size):
			best = t
		# a tie keeps the smaller tier: dense layouts were built around the smaller size
	return best

## nearest palette token, keeping alpha; HDR colours (glow, modulate) pass through untouched
static func snap_color(c: Color) -> Color:
	if c.r > 1.0 or c.g > 1.0 or c.b > 1.0:
		return c
	var best: Color = T1
	var bd := 99.0
	for k in PALETTE:
		var p: Color = PALETTE[k]
		var d: float = (p.r - c.r) * (p.r - c.r) + (p.g - c.g) * (p.g - c.g) + (p.b - c.b) * (p.b - c.b)
		if d < bd:
			bd = d
			best = p
	return Color(best.r, best.g, best.b, c.a)
