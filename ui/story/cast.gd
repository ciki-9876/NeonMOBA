extends RefCounted
## 剧本里的人：名字 → 编号、模型、换色、说话的音高。没有专属模型的人用网咖客人的模型换色。
const WHO := {
	"我": {"id": "me", "name": "江驰", "rig": "p_me0", "p": 1.0},
	"陈一帆": {"id": "chen", "rig": "p_chen", "p": 1.16},
	"顾文博": {"id": "guwb", "rig": "p_guwb", "p": 0.86},
	"唐骁": {"id": "prince", "rig": "p_prince", "p": 1.06},
	"大熊": {"id": "bear", "rig": "p_bear0", "p": 0.72},
	"小鱼": {"id": "fish", "rig": "p_fish0", "p": 1.36},
	"周叔": {"id": "zhou", "rig": "p_zhou", "p": 0.62},
	"汤圆": {"id": "tang", "rig": "p_tang", "p": 1.55},
	"沈总": {"id": "shen", "rig": "p_shen", "p": 0.78},
	"凌霄": {"id": "zero", "name": "Zero", "rig": "f_track", "col": ["f1c8a6", "d8b46a", "57b6f0"], "p": 0.96},
	"主持人": {"id": "host", "rig": "f_tie", "col": ["f2caa8", "3a2c34", "e8e2f0"], "p": 1.10},
	"记者": {"id": "press", "rig": "f_girl", "col": ["fadcc6", "2c2434", "c8d4e8"], "p": 1.4},
	"解说": {"id": "voice", "rig": "", "p": 1.02},
	"西装男": {"id": "suit", "rig": "p_coach", "col": ["dcae88", "24222c", "20222c"], "p": 0.8},
	"社员": {"id": "clubman", "rig": "f_track", "col": ["f0c8a8", "3a2c28", "2c4f8c"], "p": 1.2},
	"社员乙": {"id": "clubman2", "rig": "f_girl", "col": ["f6d4bc", "2a2028", "8fb0d8"], "p": 1.4},
	"金桥甲": {"id": "gold1", "rig": "f_track", "col": ["e2b088", "2c2628", "7a1f38"], "p": 1.0},
	"金桥乙": {"id": "gold2", "rig": "f_hood", "col": ["f4cfae", "3a2c4a", "7a1f38"], "p": 1.2},
	"观众": {"id": "crowd", "rig": "f_hood", "p": 1.0},
	"客人": {"id": "guest", "rig": "f_hood", "p": 1.0},
}
## 坐满一屋子的人：[模型, 皮肤, 头发, 衣服]
const FOLK := [["f_track", "e2b088", "2c2628", "7a1f38"], ["f_hood", "f4cfae", "5a4438", "4f7a98"], ["f_girl", "fadcc6", "7a4634", "e8a0a8"], ["f_tie", "ecc09a", "2c2834", "9aa8d8"], ["f_track", "f0c8a8", "6a4a34", "7a1f38"],
	["f_hood", "f8dcc8", "b0703c", "8a62c8"], ["f_girl", "f0c8a8", "2a2430", "6fa890"], ["f_track", "d8a67e", "241d1c", "4a5a78"], ["f_hood", "e6b890", "2a2428", "7a1f38"], ["f_tie", "d8a67e", "4a3428", "c8c0a8"]]

## 剧本里的动作词 → 动作（坐着的和站着的不一样时，后一个是坐着的）
const DO := {
	"站着": "cf_stand", "坐着": "cf_rest", "走": "cf_walk", "说话": "cf_talk/cf_stalk", "听": "cf_listen/cf_rest", "抱胳膊": "cf_cross/cf_watch", "看手机": "cf_phone/cf_sphone", "撑着台面": "cf_lean", "擦台面": "cf_wipe", "写白板": "cf_board",
	"喝水": "cf_drink", "扫地": "cf_sweep", "打字": "cf_type", "紧张地打": "cf_game", "往后靠": "cf_watch", "坐沙发": "cf_sofa", "瘫着": "cf_spread", "睡着": "cf_sleep", "打盹": "cf_nap", "吃面": "cf_eat",
	"挥手": "cf_wave1", "欢呼": "cf_cheer1/cf_yes1", "伸懒腰": "cf_stretch1", "握拳": "cf_yes1", "抓头发": "cf_hair", "质问": "cf_rave", "埋头": "cf_shrink", "愣住": "cf_stand/cf_freeze", "鼓掌": "cf_clap", "举手机拍": "cf_film/cf_seatfilm",
	"台阶上看手机": "cf_steps", "拿话筒": "cf_mic", "戴耳机": "cf_phones1", "撞一下": "cf_bump1", "递东西": "cf_give1", "递护腕": "cf_give1", "递面": "cf_give1", "端着面": "cf_stand", "点头": "cf_listen/cf_rest",
}
## 手里拿的东西不跟动作走的时候
const HAND := {"递护腕": "band", "递面": "cf_eat", "端着面": "cf_eat"}
const FACE := {"平常": 0.0, "眯眼": 1.0, "闭眼": 2.0, "生气": 3.0, "笑": 4.0, "疼": 5.0, "惊讶": 6.0, "晕": 7.0}
const MOUTH := {"笑": "smile", "生气": "sad", "疼": "sad", "惊讶": "open", "强笑": "smile", "难过": "sad"}
## 说话的方式
const HOW := ["大声", "小声", "慢", "画外", "快", "难过", "强笑"]
## 网咖里的位置：剧本里的叫法 → toy/cafe/layout.gd
const CAFE := {"十七号机": "me", "训练桌1": "me", "训练桌2": "gym1", "训练桌3": "gym2", "训练桌4": "gym3", "后排1": "row0", "后排2": "row1", "后排3": "row2", "后排4": "row3", "吧台凳1": "bar0", "吧台凳2": "bar1", "吧台凳3": "bar2", "沙发左": "sofa0", "沙发右": "sofa1",
	"柜台里": "counter", "柜台里2": "counter2", "电视前": "tv", "电视前2": "tv2", "白板旁": "board", "门口": "door", "门口2": "door2", "地垫": "mat", "冰柜前": "fridge", "过道": "hall", "过道2": "hall2", "过道3": "hall3", "吧台旁": "bar", "吧台旁2": "bar3", "桌右": "island", "桌左": "island2"}
## 剧本里才用的站位：[x, z, 朝向]
const CAFE_STAND := {"看电视1": [1.55, -1.95, 155.0], "看电视2": [2.25, -2.00, 172.0], "看电视3": [2.95, -1.75, 190.0], "看电视4": [0.85, -1.75, 140.0], "看电视5": [3.05, -0.85, 192.0], "看电视6": [2.20, -1.05, 176.0], "机器旁": [-0.02, 1.98, -118.0], "机器后": [-0.95, 2.35, 175.0], "机器左": [-1.75, 1.95, 120.0],
	"桌前": [0.30, 2.35, 0.0], "桌前左": [-0.35, 2.55, 170.0], "桌前右": [1.55, 2.35, 205.0], "门外": [0.2, 6.0, 180.0], "桌前中": [0.35, 3.05, 180.0], "白板前": [1.95, -0.62, 150.0], "白板前2": [2.60, -0.35, 190.0]}

static func of(who: String) -> Dictionary:
	if WHO.has(who):
		return WHO[who]
	for k in ["观众", "客人", "社员", "金桥"]:
		if who.begins_with(k):
			return WHO.get(k, WHO["客人"])
	return {}
