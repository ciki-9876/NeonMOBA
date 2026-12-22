extends SceneTree
## 检查：地面上的点投到屏幕，再用鼠标换算回来，误差应该接近 0；再用替身英雄跑一小段，不能报错
var main: Node
var f := 0
func _initialize() -> void:
	GameSettings.path = "user://settings_m3.cfg"
	main = load("res://proto3d/play3d.tscn").instantiate()
	root.add_child(main)
func _process(_d: float) -> bool:
	f += 1
	if f == 4:
		main.mnu.menu_root.visible = false
		main.gm._start_rounds(["tide", "falcon", "aegis"], ["drift", "echo", "bedrock"], 1, 5, {"human": true, "player_slot": 0, "map": "core_ring"})
	if f == 30:
		var v = main.vw
		var worst := 0.0
		for q in [Vector2(0, 0), Vector2(300, -200), Vector2(-420, 260), Vector2(150, 380), Vector2(-250, -330)]:
			var w: Vector2 = main.gm.player.position + q
			var sp: Vector2 = v.cam3.unproject_position(v.p3(w, 0.35)) / v._s2()
			var back: Vector2 = v.ground_at(sp)
			worst = maxf(worst, back.distance_to(w))
		print("note aim error %.3f units, sv %s canvas %s, player at %s" % [worst, str(v.sv.size), str(root.get_visible_rect().size), str(main.gm.player.position)])
		main.gm.set_autopilot(true)
	if f == 60:
		print("note draw calls %d objects %d primitives %d" % [RenderingServer.viewport_get_render_info(v3(), RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME), RenderingServer.viewport_get_render_info(v3(), RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_OBJECTS_IN_FRAME), RenderingServer.viewport_get_render_info(v3(), RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)])
		preload("res://proto3d/stage.gd").grab(root).save_png(preload("res://proto3d/stage.gd").out("aim.png"))
		return true
	return false
func v3() -> RID:
	return main.vw.sv.get_viewport_rid()
