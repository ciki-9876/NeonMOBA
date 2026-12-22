extends "res://input/player_input.gd"
## 3D 原型用的输入：键位不变，只把鼠标位置换算到 3D 地面上。
func _press(s: String) -> void:
	if gm.player == null or gm.player.dead or gm.autopilot:
		return
	gm.player.ctl_aim = vw.mouse_ground()
	var err: String = gm.player.press(s)
	if err != "":
		_deny(err)

func _hold_move(d: float) -> void:
	super(d)
	if gm.player != null and not gm.autopilot:
		gm.player.ctl_aim = vw.mouse_ground()
