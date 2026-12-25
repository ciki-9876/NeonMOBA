extends RefCounted
## 出装方案：每个英雄两套，对应两种打法。AI 开局随机选一套照着买；玩家在商店里能看到两套，随时可以换，也可以不理。
## list = 依次要达到的装备节点（items_db.gd）。写 3 级就是先升到 3 级，后面再写 4 级就是接着升满。前面的先买。
## 检查：sim/test_items.gd（节点存在、不自相矛盾、不超过六件）。设计：docs/design/装备分叉升级.md
const ItemsDB = preload("res://items_db.gd")

const PLANS := {
	"drift": [
		{"name": "电弧普攻", "why": "普攻自带连锁，攻速越快电弧越多", "list": ["boots2b", "chip3a", "hero2a", "blade3d", "chip4a", "boots4c", "blade4d", "leech3a"]},
		{"name": "蓄力射线", "why": "靠右键和 Q 的爆发打残，奇点收割", "list": ["boots2b", "core3a", "scope3c", "hero3b", "core4a", "boots4d", "leech3d", "scope4c"]}],
	"blade": [
		{"name": "吸血鏖战", "why": "挥砍打到几个人就吸几份血", "list": ["boots2a", "leech2a", "hero2a", "blade3d", "leech3a", "plate2b", "blade4d", "leech4a"]},
		{"name": "处决刺客", "why": "烙印、处决、收残血，打完就走", "list": ["boots2b", "blade2b", "hero2a", "loop3b", "blade3c", "leech2a", "blade4c", "leech3b"]}],
	"ember": [
		{"name": "一击爆发", "why": "先手把满血的人打掉大半", "list": ["boots2b", "core3a", "hero2a", "scope3c", "core4a", "loop3a", "boots4d", "hero4b"]},
		{"name": "持续灼烧", "why": "技能多、烧得久，放完大招再来一轮", "list": ["boots2b", "core3c", "loop3a", "hero3d", "core4c", "leech3c", "hero4d", "boots4d"]}],
	"falcon": [
		{"name": "极限狙击", "why": "站得更远，远距离命中伤害更高", "list": ["boots2b", "scope3a", "blade3b", "hero2a", "scope4a", "blade4b", "boots4c", "chip3d"]},
		{"name": "速射穿心", "why": "蓄力更快、专打前排的护甲", "list": ["boots2b", "blade3a", "scope3c", "hero3b", "blade4a", "scope4c", "boots4c", "leech3a"]}],
	"cinderline": [
		{"name": "贯穿远射", "why": "一条线上打穿一队人", "list": ["boots2b", "blade3b", "scope3a", "hero2a", "blade4b", "scope4a", "boots4c", "leech3a"]},
		{"name": "寒流压制", "why": "普攻减速，让人追不上也跑不掉", "list": ["boots2b", "chip3d", "blade3a", "hero3b", "chip4d", "blade4a", "leech3b", "boots4c"]}],
	"downpour": [
		{"name": "越打越快", "why": "不停火就一直加速，适合站稳了扫射", "list": ["boots2b", "chip2b", "hero2a", "blade2b", "chip3c", "blade3d", "chip4c", "leech3a"]},
		{"name": "猎杀巨人", "why": "按最大生命打伤害，专治前排", "list": ["boots2b", "chip3b", "scope3b", "hero2a", "chip4b", "leech3b", "scope4b", "boots4c"]}],
	"aegis": [
		{"name": "寒霜前排", "why": "扛在最前面，让对手的普攻变慢", "list": ["boots2a", "plate3b", "hero2a", "coat3a", "plate4b", "cell3c", "coat4a", "boots4a"]},
		{"name": "替人挡刀", "why": "分担队友的伤害，配合 Q 的护盾", "list": ["boots2a", "cell3d", "hero2a", "beacon3d", "cell4d", "plate3d", "coat3a", "beacon4d"]}],
	"anchor": [
		{"name": "拉人必死", "why": "被钩中的人受到更多伤害", "list": ["boots2a", "shock3b", "hero2a", "plate3c", "shock4b", "coat3a", "cell3a", "plate4c"]},
		{"name": "巨兽", "why": "生命越高，锚钩越疼；身边的人走不快", "list": ["boots2a", "cell3c", "hero3a", "shock3d", "cell4c", "plate3d", "shock4d", "coat3b"]}],
	"frost": [
		{"name": "冰封控场", "why": "定身和减速都更久", "list": ["boots2a", "shock3a", "hero2a", "coat3a", "shock4a", "plate3b", "coat4a", "plate4b"]},
		{"name": "贴身消耗", "why": "站在人堆里，灼烧加反伤", "list": ["boots2a", "shock3c", "plate3a", "coat3b", "shock4c", "plate4a", "cell3a", "hero2a"]}],
	"rail": [
		{"name": "蓄力冲锋", "why": "冲得更稳，撞晕的人受到更多伤害", "list": ["boots2a", "hero2a", "plate2b", "shock3b", "plate3c", "coat2a", "scope3d", "shock4b"]},
		{"name": "铜墙铁壁", "why": "残血时更硬，身边的人走不出磁场", "list": ["boots2a", "plate3d", "hero2a", "shock3d", "coat3c", "plate4d", "shock4d", "cell3c"]}],
	"breakwater": [
		{"name": "阵地守护", "why": "队友站在身边就更耐打", "list": ["boots2a", "cell3d", "hero2a", "plate3b", "beacon3d", "cell4d", "coat3d", "plate4b"]},
		{"name": "带刺的墙", "why": "嘲讽住人，让他们打自己", "list": ["boots2a", "plate3a", "hero3a", "coat3a", "plate4a", "cell3a", "coat4a", "hero4a"]}],
	"bedrock": [
		{"name": "地形控场", "why": "定身更久，地陷更容易砸中", "list": ["boots2a", "shock3a", "hero2a", "plate3d", "shock4a", "coat3a", "cell3c", "plate4d"]},
		{"name": "熔岩之躯", "why": "开着岩甲贴上去慢慢磨", "list": ["boots2a", "shock3c", "cell3a", "plate3a", "shock4c", "hero2a", "coat3b", "cell4a"]}],
	"lumen": [
		{"name": "全队治疗", "why": "奶一个，旁边的人也跟着回血", "list": ["boots2a", "beacon3a", "hero2a", "loop3a", "beacon4a", "coat3a", "loop4a", "hero4a"]},
		{"name": "审判", "why": "自己也打输出，治疗跟着变强", "list": ["boots2b", "core3b", "hero2a", "loop3a", "core4b", "beacon3a", "boots4d", "loop4a"]}],
	"seer": [
		{"name": "星辉守护", "why": "给谁加盾，谁就更耐打", "list": ["boots2a", "beacon3b", "hero2a", "loop3a", "beacon4b", "plate3c", "loop4a", "hero4a"]},
		{"name": "控制连锁", "why": "定住的人受到更多伤害，治疗还减半", "list": ["boots2b", "shock3b", "hero3a", "core3d", "shock4b", "loop3a", "hero4a", "core4d"]}],
	"tide": [
		{"name": "潮汐治疗", "why": "法力越多，治疗越高", "list": ["boots2a", "beacon3a", "loop3c", "hero2a", "beacon4a", "cell3b", "loop4c", "hero4b"]},
		{"name": "推着全队走", "why": "全队更快、更能扛技能", "list": ["boots2a", "beacon3c", "hero2a", "coat3d", "beacon4c", "cell3a", "loop3d", "coat4d"]}],
	"echo": [
		{"name": "谐振护盾", "why": "护盾更厚，套上还减伤", "list": ["boots2a", "beacon3b", "hero2a", "loop3a", "beacon4b", "coat3a", "hero4b", "loop4a"]},
		{"name": "战鼓压制", "why": "全队攻速，自己负责沉默和禁疗", "list": ["boots2a", "beacon3c", "core3d", "hero3a", "beacon4c", "loop3d", "core4d", "cell3b"]}],
	"harborlight": [
		{"name": "照看所有人", "why": "右键救一个，另一个也沾光", "list": ["boots2a", "beacon3a", "hero2a", "loop3a", "beacon4a", "cell3b", "hero4b", "loop4a"]},
		{"name": "越打越顺", "why": "有人倒下，技能立刻转好", "list": ["boots2b", "beacon3b", "loop3d", "hero3b", "beacon4b", "coat3a", "loop4d", "boots4d"]}],
	"banner": [
		{"name": "冲锋号令", "why": "战鼓加大招，全队一起压上", "list": ["boots2a", "beacon3c", "hero3c", "loop3a", "beacon4c", "cell3b", "hero4c", "loop4a"]},
		{"name": "护阵", "why": "全队双防，战旗下站得更久", "list": ["boots2a", "beacon3d", "hero2a", "coat3d", "beacon4d", "plate3c", "cell3d", "hero4b"]}],
}

static func plans(hid: String) -> Array:
	return PLANS.get(hid, [])

static func plan_of(h) -> Dictionary:
	var ps: Array = plans(str(h.hid))
	return ps[clampi(int(h.plan), 0, ps.size() - 1)] if not ps.is_empty() else {"name": "", "why": "", "list": []}

## the next single step of the hero's plan he can still take ("" = the plan is finished). A branch he has left is skipped
static func next(g, h) -> String:
	for id in steps(g, h, plan_of(h)["list"]):
		return id
	return ""

## the next step toward each goal of the list, in the order of the list
static func steps(g, h, list: Array) -> Array:
	var out := []
	for t in list:
		var path: Array = g.item_path(h, str(t))
		if path.is_empty() or out.has(path[0]):
			continue
		if h.item_of(str(ItemsDB.DB[path[0]]["fam"])) == "" and h.inv.size() >= g.SLOTS:
			continue
		out.append(path[0])
	return out
