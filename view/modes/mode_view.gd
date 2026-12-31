extends RefCounted
## The picture of one long map's rules (rails_view.gd, charge_view.gd, towers_view.gd): made by presenter.gd when the match uses obj.id in
## MODES, asked by view3d.gd (build / sync / words), by the minimap (mini), the classic pixel view (flat) and the score plate (bar).
## Only looks at the match, never changes it.
const K := preload("res://toy/kit.gd")
const St := preload("res://toy/stage.gd")
const TokW := preload("res://ui/kit/tok_world.gd")
const U := 0.01

var vw                       # view/view3d.gd (or presenter.gd: then only mini, flat and bar are used)
var gm
var o                        # the objective

func setup(view) -> void:
	vw = view
	gm = vw.gm
	o = gm.rounds.obj

func me() -> int:
	return vw._viewer()

func col(tm: int) -> Color:
	return TokW.side(tm, me())

## the 3D nodes, into vw.arena; again whenever the arena is built again
func build() -> void:
	pass

func sync(_d: float) -> void:
	pass

## text over the 3D picture (vw.bars)
func words() -> void:
	pass

func mini(_m: Control, _c: Vector2, _k: float) -> void:
	pass

func flat(_o2: Node2D, _tick: float) -> void:
	pass

## under the clock; cx = the middle, y = the top
func bar(_ctl: Control, _cx: float, _y: float) -> void:
	pass

# ------------------------------------------------------------ helpers
func ring(at: Vector2, r: float, kind: int, c: Color, y := 0.030, parent = null) -> MeshInstance3D:
	var q := MeshInstance3D.new()
	q.mesh = vw._quad(r * U * 2.0)
	q.material_override = vw._area_mat(kind, c, r * U)
	(vw.arena if parent == null else parent).add_child(q)
	q.position = vw.p3(at, y)
	return q

func lamp(at: Vector2, h: float, c: Color, e: float, r: float) -> OmniLight3D:
	var l: OmniLight3D = St.omni(vw.w3, vw.p3(at, h), c, e, r)
	l.light_cull_mask = 1
	vw.arena_lights.append(l)
	return l

## a flat bar on a control: back, then k of it in c; from_right = it grows to the left
func strip(ctl: Control, q: Rect2, k: float, c: Color, from_right := false) -> void:
	ctl.draw_rect(q.grow(2.0), Tok.a(Tok.BG0, 0.85))
	ctl.draw_rect(q, Tok.a(Tok.T1, 0.14))
	var w: float = q.size.x * clampf(k, 0.0, 1.0)
	ctl.draw_rect(Rect2(Vector2(q.end.x - w if from_right else q.position.x, q.position.y), Vector2(w, q.size.y)), c)
