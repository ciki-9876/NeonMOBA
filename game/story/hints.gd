extends RefCounted
## 分步教学提示（docs/design/新手流程设计.md 第六节）：一组按顺序的步骤，一次只显示当前这一条，完成后打勾、换下一条。
## 纯逻辑：谁来判断「完成」由界面层决定（ui/tutorial_ui.gd 按对局状态采样），这里只管顺序、记录和已学过的跳过。
## 数据：game/story/tutorial_db.gd 的 STEPS（每步 {id, text, done}）；文本里的 {n} 在 start() 的 vars 里替换。

var group := ""
var steps: Array = []          # [{id, text}] still to do, in order (steps learnt in an earlier life are left out)
var shown: Array = []          # ids ticked off in this run, in order (for the pause-menu list)
var learnt: Dictionary = {}    # id -> true: the archive's record of every step ever completed

func start(g: String, defs: Array, known: Dictionary, vars := {}) -> void:
	group = g
	steps = []
	shown = []
	learnt = known
	for d in defs:
		if known.has(str(d["id"])):
			continue
		var t: String = str(d["text"])
		for k in vars:
			t = t.replace("{%s}" % k, str(vars[k]))
		steps.append({"id": str(d["id"]), "text": t})

func current() -> Dictionary:
	return steps[0] if not steps.is_empty() else {}

func current_id() -> String:
	return str(steps[0]["id"]) if not steps.is_empty() else ""

func finished() -> bool:
	return steps.is_empty()

## the step `id` is done. Only the current step counts (steps are in order); returns true when it moved on.
func complete(id: String) -> bool:
	if steps.is_empty() or str(steps[0]["id"]) != id:
		return false
	steps.remove_at(0)
	shown.append(id)
	learnt[id] = true
	return true

## a step that is not the current one but was done anyway (e.g. the player bought something early): drop it silently
func skip_if_pending(id: String) -> void:
	for i in steps.size():
		if str(steps[i]["id"]) == id:
			steps.remove_at(i)
			learnt[id] = true
			return
