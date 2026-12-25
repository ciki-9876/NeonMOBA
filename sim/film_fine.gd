extends SceneTree
## The pages of the 样片 as a film (-- win | team; with --write-movie x.avi --fixed-fps 30): 单图结算 when won, then 战队页 with everybody picked once.
var main: Node
var f := 0
var part := "win"
func _initialize() -> void:
	seed(5)
	if not OS.get_cmdline_user_args().is_empty():
		part = OS.get_cmdline_user_args()[0]
	f = 185 if part == "team" else 0
	GameSettings.path = "user://settings_film.cfg"
	GameSettings.load_all()
	GameSettings.fine_art = true
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
func _process(_d: float) -> bool:
	f += 1
	if f == 4 and part == "win":
		main.gmp._sample("win")
		main.gmp.visible = false
	if f == 180 and part == "win":
		return true
	if f == 190:
		main.gmp._sample("team")
		main.gmp.visible = false
	var t = main.lg.pg.fine_team
	match f:
		262: t.pick("bear")
		318: t._tab("grow")
		368: t.pick(str(t.who[3]))
		424: t._tab("rune")
		470: t.pick("fish")
		530: return true
	return false
