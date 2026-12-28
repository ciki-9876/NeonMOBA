extends RefCounted
## The colours of the arena: marks on the ground, bars, words over the fight, the sides. They never change with the colour scheme
## of the interface (ui/kit/skins.gd): the fight has to read the same in every one of them. Pages and panels use Tok.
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


const PALETTE := {
	"bg0": BG0, "bg1": BG1, "bg2": BG2, "line": LINE, "t1": T1, "t2": T2, "t3": T3,
	"amber": AMBER, "cyan": CYAN, "pink": PINK, "win": WIN, "lose": LOSE, "warn": WARN,
	"tank": TANK, "carry": CARRY, "support": SUPPORT,
}

static func side(team: int, viewer: int) -> Color:
	return SIDE_ALLY if team == viewer else SIDE_FOE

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
