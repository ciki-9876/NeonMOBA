extends RefCounted
## Offline semantics only. "direct" means an implementation exists at the cited entry,
## not that the generic effect interpreter can execute an arbitrary new combination.
## Each group = axis, support, implementation or closest boundary, observation, term labels.
const GROUPS := [
	["attribute", "direct", "hero.gd#recalc", "Hero.ST 与实际面板差值", {
		"hp":"最大生命", "hpr":"生命回复", "mana":"法力上限", "mpr":"法力回复", "atk":"攻击力",
		"as":"攻速", "def":"物理防御", "res":"法术防御", "ms":"移动速度", "range":"普攻距离",
		"pspd":"普攻弹速", "vision":"视野", "ls":"普攻吸血", "pow":"技能强度", "cdr":"主动冷却缩减"}],
	["damage", "direct", "game/match.gd#damage", "by_atk / by_w / by_q / by_e / by_r / by_item 与 taken_*", {
		"phys":"物理伤害", "magic":"魔法伤害", "pure":"跳过双防的伤害", "spell":"技能类伤害", "dot":"持续伤害",
		"expose":"易伤", "armor_break":"削减物防", "magic_pen":"法术穿透", "grievous":"压低治疗与护盾",
		"thorns":"普攻反伤", "burn":"按伤害点燃", "spell_vamp":"技能吸血", "guard":"分摊伤害", "opener":"高血目标技能增伤"}],
	["attack", "direct", "hero.gd#attack_hit", "atk_fired / atk_hit / by_atk / by_item", {
		"attack":"普通攻击", "melee":"近战扇扫", "ranged":"远程普攻弹", "crit":"普攻暴击", "execute":"低血增伤",
		"arc":"弹跳连锁", "pierce":"贯穿", "wide_arc":"扩大挥砍角", "frenzy":"连击叠攻速", "giant":"目标生命比例追伤",
		"follow_up":"附加打击", "overheal":"溢出转盾", "spellblade":"施法后强化下一击", "far_bonus":"远弹增伤"}],
	["delivery", "direct", "kit_data.gd#_do", "shot_fired / shot_hit / tele_hit，空间参数见 operations", {
		"shot":"技能弹道", "line":"直线", "circle":"圆形区域", "delay":"延迟落点", "zone":"持续区域",
		"pulse":"周期结算", "follow":"随身区域", "dash":"冲刺", "pull":"牵引", "charge":"蓄力",
		"self":"自身", "target":"单个目标", "ally":"锁定友方", "enemies":"范围敌人", "allies":"范围友军",
		"all_allies":"以施法者为中心的友军", "pos":"指定位置", "multi":"多名不同目标"}],
	["control", "direct", "unit.gd#tick_status", "状态剩余秒与 e_root，受韧性影响的状态按实际秒记录", {
		"stun":"眩晕", "root":"定身", "taunt":"嘲讽", "silence":"沉默", "slow":"减速", "tenacity":"韧性",
		"banish":"放逐并停手", "invuln":"无敌", "cleanse":"普通驱散", "strong_cleanse":"强驱散含眩晕",
		"unslow":"仅解减速", "haste":"临时加速", "dr":"减伤", "regen":"限时回复", "barrier":"合并护盾"}],
	["support", "direct", "game/match.gd#heal", "heal_done / e_heal / e_shield / e_mana，盾新增与实际吸收分开", {
		"heal":"治疗", "heal_splash":"治疗传递", "heal_amp":"支援增幅", "heal_guard":"支援附带保护"}],
	["resource", "direct", "hero.gd#_item_cast", "mana / cds / rush_t / spell_shield_cd，E 内冷单列", {
		"refund":"主动剩余冷却返还", "r_refresh":"大招重置基础技能", "r_rush":"大招后攻速与强度窗口",
		"shard":"右键特化", "scepter":"大招特化", "w_amp":"右键增幅", "r_amp":"大招增幅",
		"w_cd":"右键冷却缩减", "r_cd":"大招冷却缩减", "mana_pow":"法力转技能强度"}],
	["defense", "direct", "hero.gd#_tick_items", "伤害分型、护盾冷却、回复和阵亡前交战时长", {
		"spell_shield":"受技能前起盾", "adapt":"受技能叠法防", "absorb":"技能伤害转回复", "lifeline":"濒危一次急救",
		"regen_ooc":"脱战增回复", "hp_pct":"百分比生命", "heart":"最大生命转回复", "reap":"击倒或助攻回血",
		"slow_res":"减速幅度抵抗", "charge_fast":"加快蓄力", "charge_move":"蓄力少减速", "chase":"朝可见目标加速"}],
	["team", "direct", "game/match.gd#_apply_auras", "覆盖人数与有效覆盖秒需在样本中采集", {
		"aura":"友方光环", "as_aura":"敌方攻速压制", "slow_aura":"近身移速压制", "immolate":"近身周期伤害",
		"cc_long":"延长控制", "cc_expose":"控制附加易伤"}],
	["event", "direct", "hero.gd#_finish_cast", "按施法与有效普攻分开，未命中不能计作命中", {
		"cast":"施法成功", "basic_hit":"普攻实伤", "takedown":"击倒或助攻", "hurt":"受伤", "cast_r":"施放大招",
		"cast_w":"施放右键", "cast_q":"施放 Q", "control":"施加控制", "skill_hit":"技能命中处理"}],
	["event", "direct", "kit_data.gd#_note", "LISTEN 订阅与 e_proc，按效果组或同一施法去重", {
		"damage":"技能扣血", "shield":"新增盾量", "critical_heal":"低血实疗", "break":"破盾", "dispelled":"成功驱散",
		"travelling":"冲刺落点实移", "same_cast":"同次施法", "distinct":"不同英雄", "linked":"友方链接",
		"near":"距离内", "far":"距离外", "low":"低血门槛", "high":"高血门槛", "moving":"移动换位",
		"not_rooted":"当前未定身", "survive":"破盾后存活", "contested":"同区敌友交战", "other_ally":"另有队友"}],
	["passive", "direct", "game/passive.gd#_resolve", "e_armed / e_proc / e_mana / e_surf", {
		"mana_restore":"法力恢复", "seed":"位置火种", "detonate":"引爆", "internal_cd":"独立内置冷却"}],
	["custom", "direct", "kit_drift.gd#_chain", "charged / by_e / cds.q", {"charged":"感电", "blink":"闪烁"}],
	["custom", "direct", "kit_blade.gd#_execute", "mark / by_e / cds.w", {"mark":"血印", "missing_hp":"按已损生命追伤", "slashes":"连续跳斩"}],
	["opportunity", "direct", "game/match.gd#item_path", "槽位、可达下一步与增量金币，分支互斥", {"slot":"装备槽", "branch":"同族分支", "gold":"金币"}],
	["event", "wire", "kit_data.gd#tick_world", "逐区记录上一拍成员集合，分别测首次入场、离场和再入", {"zone_enter":"精确入区", "zone_leave":"精确离区"}],
	["event", "wire", "game/match.gd#damage", "记录吸收量与前后值，区别到期，不能推断盾层归属", {"absorb_amount":"逐击格挡量", "overkill":"有效伤害与溢出分离"}],
	["event", "wire", "hero.gd#interrupt", "保存取消前的施法者与剩余前摇，区分主动取消和敌方打断", {"interrupt_cast":"打断归因"}],
	["event", "wire", "game/match.gd#_update_vis", "按观察队伍跟踪刚失去或恢复视野的时间，不泄露隐藏坐标", {"sight_transition":"视野切换"}],
	["event", "wire", "hero.gd#_do_dash", "按位移起终点与碰撞截断位置测量，区分主动和强制", {"wall_stop":"触墙截停奖励"}],
	["condition", "wire", "game/match.gd#foes_in_arc", "以命中前朝向和来向点积区分正背面，并约束连续判定", {"directional_block":"正面格挡", "back_hit":"背击判定"}],
	["decision", "wire", "game/rounds.gd#_end_quarter", "窗口实伤、资源差、目标进度与交战样本量", {"recent_pressure":"长局近期压力", "objective_fit":"地图目标适配"}],
	["defense", "engine", "unit.gd#add_barrier", "需定义按来源的吸收顺序、过期、并存和回放", {"shield_layers":"独立盾层"}],
	["delivery", "engine", "game/match.gd#_update_bolts", "需统一普攻弹、技能弹、光束和延迟区的归属及碰撞", {"reflect_projectile":"通用反射飞行物"}],
	["resource", "engine", "hero.gd#recalc", "需新增资源生命周期、呈现、AI 和回放协议", {"second_resource":"独立第二资源池"}],
]

## More specific entry points for terms whose implementation differs from the group default.
const ROUTES := {
	"hero.gd#_fire_attack":"attack melee ranged",
	"hero.gd#attack_hit":"basic_hit armor_break crit execute overheal",
	"hero.gd#_item_hit":"frenzy giant spellblade",
	"hero.gd#_update_charge":"charge charge_fast",
	"hero.gd#_control":"charge_move", "hero.gd#move_speed":"slow_res chase",
	"hero.gd#hp_regen":"regen_ooc", "hero.gd#recalc":"mana_pow hp_pct heart",
	"hero.gd#_sync_skill_mods":"shard scepter", "hero.gd#skill_amp":"w_amp r_amp",
	"hero.gd#skill_cd":"w_cd r_cd", "hero.gd#on_takedown":"reap refund takedown",
	"hero.gd#cc_mult":"cc_long", "hero.gd#note_cc":"cc_expose control",
	"hero.gd#support_mult":"heal_amp", "hero.gd#_tick_items":"immolate",
	"game/match.gd#_apply_auras":"as_aura slow_aura aura", "game/match.gd#item_chain":"arc",
	"game/match.gd#damage":"skill_hit hurt break spell_shield adapt absorb lifeline",
	"game/match.gd#on_support":"heal_guard", "game/match.gd#_splash_heal":"heal_splash",
	"unit.gd#add_barrier":"barrier", "unit.gd#cleanse":"cleanse strong_cleanse",
	"kit_data.gd#_after_dash":"travelling", "kit_data.gd#_do":"damage shield critical_heal dispelled",
	"kit_data.gd#tick_world":"pulse", "kit_drift.gd#_cast_blink":"blink",
	"game/passive.gd#_resolve":"seed detonate same_cast distinct linked near far low contested unslow",
	"game/passive.gd#attack":"moving not_rooted follow_up", "game/passive.gd#tick":"survive",
	"game/passive.gd#_mana":"mana_restore", "game/passive.gd#_proc":"internal_cd",
}

## rule → supplies, dependencies, affected by, useful attributes, runtime metrics, opportunity cost.
## Dependency lists index possible links. The gates and ordering live in E.description + the cited hook.
const RULES := {
	"oath": ["heal", "barrier other_ally linked near control", "grievous", "pow cdr hp", "e_armed e_heal", "Q 留给队友，不能冲出接应距离"],
	"haul": ["spell phys barrier follow_up", "pull basic_hit travelling", "def barrier grievous", "pow range as", "e_armed by_e e_shield", "钩到后须留在普攻距离并等拉完"],
	"relay": ["heal heal_splash", "critical_heal near", "grievous", "pow mana cdr", "e_heal", "低血才有传递且需要第二名伤员"],
	"guide": ["barrier", "root near other_ally", "grievous", "pow cdr", "e_shield", "星链先手与留作自保冲突，原强盾不覆盖"],
	"freeze": ["root control", "slow not_rooted basic_hit", "cleanse tenacity barrier", "range as ms", "e_root", "须贴身，已有定身不能续"],
	"rekindle": ["seed detonate spell magic", "charge damage near delay", "res barrier", "pow mana cdr", "e_armed by_e", "预先蓄力并让下一落点留在火种附近"],
	"surf": ["haste unslow", "damage zone pulse near", "root barrier", "cdr mana", "e_surf", "漩涡需要兼顾伤害和接应位置"],
	"induction": ["barrier mana_restore", "dash travelling stun", "grievous", "pow cdr", "e_mana e_shield", "长冲后暴露在敌方阵形，短冲无回收"],
	"sight": ["barrier as", "far damage shot", "barrier grievous", "atk as range", "e_shield", "远处命中后须靠近才能用掉攻速窗口"],
	"duet": ["heal mana_restore", "other_ally linked silence basic_hit near", "cleanse grievous barrier", "pow as range", "e_armed e_mana e_heal", "沉默持续时间内本人也要冒险普攻"],
	"shelter": ["heal unslow", "control shield other_ally same_cast", "grievous", "hp pow cdr", "e_heal", "同一次控敌且保护伤员，单纯前压无收益"],
	"crossfire": ["spell phys follow_up multi", "same_cast damage distinct", "def barrier", "pow atk cdr", "by_e", "需要找线或等对手聚集，单体重复不计"],
	"rescue": ["heal mana_restore", "dispelled", "grievous", "pow cdr", "e_heal e_mana", "提前交救援可能错过实际驱散"],
	"fault": ["spell phys root control circle", "shield break survive", "tenacity cleanse def", "hp pow def res", "e_armed by_e e_root", "盾过厚、过期或被击倒都不反震"],
	"strafe": ["spell phys follow_up", "moving basic_hit", "root def barrier", "atk ms range", "by_e", "换靶重算，翻滚追伤会消耗逃生机会"],
	"rally": ["mana_restore unslow", "pulse zone contested other_ally", "", "cdr mana", "e_mana", "须守旗交战并至少两名友方到位"],
}

## Hand-written skills only. Conditional effects can appear among offers.
const CUSTOM := {
	"drift": {
		"w":["spell magic line pierce charged charge", "atk pow", "需蓄力，墙体阻挡"],
		"q":["spell magic blink circle stun control detonate", "pow", "闪烁进场消耗逃生，只有感电才额外晕"],
		"e":["as arc spell magic refund", "as pow", "第四次或施法后下一击，感电增强，连锁击倒返 Q"],
		"r":["spell magic circle zone dot pull charged stun control", "pow", "持续牵引后才坍缩"]},
	"blade": {
		"w":["spell phys dash line mark", "atk pow", "位移用于接近就少了退路"],
		"q":["follow_up ls haste", "atk as", "限时限次强化普攻"],
		"e":["phys detonate missing_hp refund", "as range", "消耗血印，返 W 冷却，非技能强度倍率"],
		"r":["spell phys slashes invuln mark detonate", "atk pow", "跳斩落点依赖附近目标"]},
}

## special field → provides, requires, counters, concrete settlement function.
## The raw parameter, rank, note, price, branch and base stats come from ItemsDB.
const SPECIAL := {
	"armor_break":["armor_break","basic_hit","def","hero.gd#attack_hit"],
	"crit":["crit","attack","","hero.gd#attack_hit"],
	"pierce":["pierce","ranged","","game/match.gd#_update_bolts"],
	"arc_deg":["wide_arc","melee","","hero.gd#melee_arc"],
	"execute":["execute","attack low","","hero.gd#attack_hit"],
	"expose_hit":["expose","basic_hit","","hero.gd#_item_hit"],
	"arc":["arc magic","basic_hit","","game/match.gd#item_chain"],
	"frenzy":["frenzy as","basic_hit","","hero.gd#_item_hit"],
	"giant":["giant magic","basic_hit","hp","hero.gd#_item_hit"],
	"chill":["slow","basic_hit","ms","hero.gd#_item_hit"],
	"spell_vamp":["spell_vamp","spell","","game/match.gd#damage"],
	"low_ls":["ls","low attack","","hero.gd#attack_hit"],
	"overheal":["overheal barrier","ls basic_hit","","hero.gd#attack_hit"],
	"reap":["reap heal","takedown","","hero.gd#on_takedown"],
	"far_bonus":["far_bonus","ranged far","","hero.gd#attack_hit"],
	"charge_fast":["charge_fast","charge","","hero.gd#_update_charge"],
	"atk_grievous":["grievous","basic_hit","heal barrier","hero.gd#_item_hit"],
	"charge_move":["charge_move","charge","","hero.gd#_control"],
	"charge_dr":["dr","cast","","hero.gd#dmg_taken_mult"],
	"opener":["opener","high spell","","game/match.gd#damage"],
	"burn":["burn dot","spell","","game/match.gd#damage"],
	"magic_pen":["magic_pen","magic","res","game/match.gd#damage"],
	"grievous":["grievous","skill_hit","heal barrier","game/match.gd#damage"],
	"spellblade":["spellblade follow_up magic","cast basic_hit","","hero.gd#_item_cast"],
	"mana_pow":["mana_pow pow","mana","","hero.gd#recalc"],
	"refund":["refund","takedown","","hero.gd#on_takedown"],
	"heal_amp":["heal_amp","heal barrier","","hero.gd#support_mult"],
	"aura":["aura","near","","game/match.gd#_apply_auras"],
	"heal_splash":["heal_splash","heal other_ally","","game/match.gd#_splash_heal"],
	"heal_guard":["heal_guard dr unslow","other_ally heal barrier","slow","game/match.gd#on_support"],
	"shard":["shard","cast_w","","hero.gd#_sync_skill_mods"],
	"r_cd":["r_cd","cast_r","","hero.gd#skill_cd"],
	"w_cd":["w_cd","cast_w","","hero.gd#skill_cd"],
	"w_amp":["w_amp","cast_w","","hero.gd#skill_amp"],
	"scepter":["scepter","cast_r","","hero.gd#_sync_skill_mods"],
	"r_rush":["r_rush pow as","cast_r","","hero.gd#_item_cast"],
	"r_amp":["r_amp","cast_r","","hero.gd#skill_amp"],
	"r_refresh":["r_refresh refund","cast_r","","hero.gd#_item_cast"],
	"thorns":["thorns magic","hurt","attack","game/match.gd#damage"],
	"tenacity":["tenacity","","stun root silence slow taunt","unit.gd#tick_status"],
	"as_aura":["as_aura","near","attack as","game/match.gd#_apply_auras"],
	"last_dr":["dr","low","","hero.gd#dmg_taken_mult"],
	"spell_shield":["spell_shield barrier","skill_hit","spell","game/match.gd#damage"],
	"shield_cd":["internal_cd","spell_shield","","hero.gd#_tick_items"],
	"adapt":["adapt res","skill_hit","magic","game/match.gd#damage"],
	"absorb":["absorb regen","hurt","spell","game/match.gd#damage"],
	"regen_ooc":["regen_ooc hpr","","","hero.gd#hp_regen"],
	"hp_pct":["hp_pct hp","","","hero.gd#recalc"],
	"heart":["heart hpr","hp","","hero.gd#recalc"],
	"lifeline":["lifeline regen","low survive","","game/match.gd#damage"],
	"guard_ally":["guard","near other_ally","","game/match.gd#_apply_auras"],
	"cc_long":["cc_long","control slow","","hero.gd#cc_mult"],
	"immolate":["immolate magic pulse","near","","hero.gd#_tick_items"],
	"cc_expose":["cc_expose expose","control","","hero.gd#note_cc"],
	"slow_aura":["slow_aura","near","ms","game/match.gd#_apply_auras"],
	"hurt_haste":["haste","hurt","","hero.gd#move_speed"],
	"slow_res":["slow_res","","slow slow_aura","hero.gd#move_speed"],
	"chase":["chase haste","moving","","hero.gd#move_speed"],
	"cast_haste":["haste","cast","","hero.gd#_item_cast"],
}
