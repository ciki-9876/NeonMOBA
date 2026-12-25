#!/usr/bin/env python3
"""NeonMOBA — item database (single source of truth). Design: docs/design/装备分叉升级.md
Writes:  items_db.gd       GDScript constants for the game (do not edit by hand)
         the tables of docs/design/装备分叉升级.md (between the marks <!-- items --> and <!-- plans -->, plans from game/builds.gd)
Usage:   python3 tools/gen_items.py [project_root]      prints every item with the worth of its stats against its price
The pictures: tools/icon_specs.py says what is on them, tools/render_art.sh icons2 makes them.

13 families. Every family is one tree and costs the same:
    level 1 --> level 2 (a or b) --> level 3 (2a: a or b, 2b: c or d) --> level 4 (one step, no choice)
so a level 1 item ends as one of four level 4 items. Node ids: blade1, blade2a, blade2b, blade3a..d, blade4a..d.
A hero carries one item of a family, six families at most.

Stats are secondary stats only: hp hpr mana mpr atk as(%) def res ms range pspd vision ls(%) pow(%) cdr(%)
"""
import json, os, re, sys

ROOT = sys.argv[1] if len(sys.argv) > 1 else '.'
STEP = [500, 800, 1400, 2200]            # what each level costs; together 500 / 1300 / 2700 / 4900
# gold per point of each stat: what the numbers below are checked against
PRICE = {'hp': 4, 'atk': 50, 'as': 25, 'def': 22, 'res': 22, 'pow': 40, 'cdr': 90, 'ms': 10, 'hpr': 100,
         'mana': 3, 'mpr': 150, 'ls': 70, 'range': 6, 'pspd': 1, 'vision': 2}
KINDS = {'dmg': '攻击', 'pow': '技能', 'def': '防御', 'mob': '机动'}

tune = open(os.path.join(ROOT, 'game', 'tuning.gd')).read()
AS_M = float(re.search(r'ATTACK_SPEED_MULT := ([\d.]+)', tune).group(1))      # texts show attack speed after the global factor
def n(v):
    return ('%.2f' % v).rstrip('0').rstrip('.')
def pc(v):
    return n(v * 100) + '%'

# what every special says on the card (one place, so numbers and words cannot drift apart)
NOTE = {
    'armor_break': lambda v: f'普攻命中使目标物理防御 -{n(v[0])}，持续 {n(v[1])} 秒',
    'expose_hit': lambda v: f'普攻命中使目标受到的所有伤害 +{pc(v[0])}，持续 {n(v[1])} 秒',
    'pierce': lambda v: f'远程普攻穿透 {v} 个目标',
    'arc_deg': lambda v: f'近战挥砍角度 +{n(v)}°',
    'crit': lambda v: f'普攻有 {pc(v[0])} 几率造成 {pc(v[1])} 伤害',
    'execute': lambda v: f'对生命低于 {pc(v[0])} 的对手，普攻伤害 +{pc(v[1])}',
    'arc': lambda v: f'每第 {v[0]} 次普攻命中释放连锁电弧，弹跳 {v[1]} 次，每次 {n(v[2])} 法术伤害',
    'giant': lambda v: f'每第 {v[0]} 次普攻命中，额外造成目标最大生命 {pc(v[1])} 的法术伤害',
    'frenzy': lambda v: f'普攻命中叠加攻速，每层 +{n(v[0] * AS_M)}%，最多 {v[1]} 层，5 秒没命中就消失',
    'chill': lambda v: f'普攻命中使目标减速 {pc(v[0])}，持续 {n(v[1])} 秒',
    'low_ls': lambda v: f'生命低于 {pc(v)} 时吸血翻倍',
    'overheal': lambda v: f'吸血溢出的部分变成护盾，最多为最大生命的 {pc(v)}',
    'spell_vamp': lambda v: f'技能伤害的 {pc(v)} 转为生命',
    'reap': lambda v: f'击倒或助攻后回复 {pc(v)} 最大生命',
    'far_bonus': lambda v: f'远程普攻飞过攻击距离后伤害 +{pc(v)}',
    'atk_grievous': lambda v: f'普攻命中使目标受到的治疗和护盾 -{pc(v[0])}，持续 {n(v[1])} 秒',
    'charge_fast': lambda v: f'蓄力时间 -{pc(v)}',
    'charge_move': lambda v: f'蓄力时的移速惩罚减少 {pc(1 - v)}',
    'charge_dr': lambda v: f'蓄力和施法时受到的伤害 -{pc(v)}',
    'opener': lambda v: f'对生命高于 {pc(v[0])} 的对手，技能伤害 +{pc(v[1])}',
    'magic_pen': lambda v: f'法术伤害无视目标 {pc(v)} 的法术防御',
    'burn': lambda v: f'技能命中后点燃目标，3 秒内再造成这次伤害的 {pc(v)}',
    'grievous': lambda v: f'技能命中使目标受到的治疗和护盾 -{pc(v[0])}，持续 {n(v[1])} 秒',
    'spellblade': lambda v: f'放技能后，下一次普攻附加 {pc(v)} 攻击力的法术伤害（每 1.5 秒一次）',
    'mana_pow': lambda v: f'每 100 点最大法力，技能强度 +{n(v * 100)}%',
    'refund': lambda v: '击倒或助攻后，右键、Q、E 的剩余冷却' + ('清零，大招剩余冷却 -20%' if v >= 1 else f' -{pc(v)}'),
    'heal_amp': lambda v: f'你施加的治疗和护盾 +{pc(v)}',
    'heal_splash': lambda v: f'治疗队友时，离他最近的另一名队友也得到 {pc(v)}',
    'heal_guard': lambda v: f'被你治疗或加盾的队友解除减速，受到的伤害 -{pc(v[0])}，持续 {n(v[1])} 秒',
    'aura': lambda v: '光环：700 范围内全队' + '、'.join(
        {'as': f'攻速 +{n(x * AS_M)}%', 'ms': f'移速 +{pc(x)}', 'def': f'物理防御 +{n(x)}', 'res': f'法术防御 +{n(x)}'}[k] for k, x in v.items()),
    'thorns': lambda v: f'把受到的普攻伤害的 {pc(v)} 反弹给攻击者（按减免前计算，法术伤害）',
    'as_aura': lambda v: f'{n(v[1])} 范围内对手的攻击间隔 +{pc(v[0])}',
    'tenacity': lambda v: f'受到的控制时间 -{pc(v)}',
    'last_dr': lambda v: f'生命低于 {pc(v[0])} 时，受到的伤害 -{pc(v[1])}',
    'spell_shield': lambda v: f'受到技能伤害时先获得 {n(v)} 点护盾',
    'shield_cd': lambda v: f'每 {n(v)} 秒一次',
    'adapt': lambda v: f'每次被技能打中，法术防御 +{n(v[0])}，持续 6 秒，最多 {v[1]} 层',
    'absorb': lambda v: f'受到技能伤害后，2 秒内回复其中的 {pc(v)}',
    'regen_ooc': lambda v: f'脱离战斗 3 秒后，生命回复变成 {n(v)} 倍',
    'heart': lambda v: f'每秒回复 {n(v)}% 最大生命',
    'lifeline': lambda v: f'生命低于 {pc(v[0])} 时，3 秒内回复 {pc(v[1])} 最大生命（每条命一次）',
    'hp_pct': lambda v: f'最大生命 +{pc(v)}',
    'guard_ally': lambda v: f'600 范围内队友受到的伤害 -{pc(v)}，减掉的一半由你承担',
    'hurt_haste': lambda v: f'受到伤害后 {n(v[1])} 秒内移速 +{pc(v[0])}',
    'slow_res': lambda v: f'减速效果 -{pc(v)}',
    'chase': lambda v: f'朝看得见的对手移动时，移速 +{pc(v)}',
    'cast_haste': lambda v: f'放技能后 {n(v[1])} 秒内移速 +{pc(v[0])}',
    'cc_long': lambda v: f'你施加的控制和减速时间 +{pc(v)}',
    'cc_expose': lambda v: f'被你控制的对手受到的伤害 +{pc(v[0])}，持续 {n(v[1])} 秒',
    'immolate': lambda v: f'每秒对 {n(v[1])} 范围内的对手造成 {n(v[0])} 法术伤害',
    'slow_aura': lambda v: f'{n(v[1])} 范围内对手的移速 -{pc(v[0])}',
    'shard': lambda v: '强化英雄的右键',
    'scepter': lambda v: '强化英雄的大招',
    'w_cd': lambda v: f'右键冷却 -{pc(v)}',
    'w_amp': lambda v: f'右键的伤害、治疗和护盾 +{pc(v)}',
    'r_cd': lambda v: f'大招冷却 -{pc(v)}',
    'r_amp': lambda v: f'大招的伤害、治疗和护盾 +{pc(v)}',
    'r_rush': lambda v: f'放大招后 {n(v[0])} 秒内，技能强度 +{pc(v[1])}、攻速 +{n(v[1] * 100 * AS_M)}%',
    'r_refresh': lambda v: '放大招时，右键、Q、E 的冷却清零',
}
# the order of the sentences on a card = the order in the dictionary of the node; a shield and its clock are one sentence

F = []
def fam(id, name, kind, who, tree):
    """tree: {'1': (name, stats, special), '2a': ..., ...}"""
    F.append((id, name, kind, who, tree))

# ============================================================ 攻击
fam('blade', '脉冲刃', 'dmg', '靠普攻吃饭的人', {
    '1': ('脉冲刃', {'atk': 10}, {}),
    '2a': ('破甲刃', {'atk': 19}, {'armor_break': [12.0, 4.0]}),
    '2b': ('锋锐刃', {'atk': 19}, {'crit': [0.20, 1.5]}),
    '3a': ('碎甲刃', {'atk': 34}, {'armor_break': [22.0, 4.0]}),
    '3b': ('贯穿刃', {'atk': 34}, {'pierce': 1, 'arc_deg': 20.0, 'armor_break': [12.0, 4.0]}),
    '3c': ('处决刃', {'atk': 34}, {'crit': [0.20, 1.6], 'execute': [0.35, 0.20]}),
    '3d': ('狂暴刃', {'atk': 34}, {'crit': [0.26, 1.8]}),
    '4a': ('裂甲王刃', {'atk': 56}, {'armor_break': [34.0, 4.0], 'expose_hit': [0.08, 3.0]}),
    '4b': ('贯星', {'atk': 58}, {'pierce': 2, 'arc_deg': 35.0, 'armor_break': [18.0, 4.0]}),
    '4c': ('终结者', {'atk': 56}, {'crit': [0.25, 1.7], 'execute': [0.40, 0.35]}),
    '4d': ('歼灭者', {'atk': 56, 'as': 10}, {'crit': [0.32, 2.1]}),
})
fam('chip', '超频芯片', 'dmg', '攻速快、需要叠普攻效果的人', {
    '1': ('超频芯片', {'as': 23}, {}),
    '2a': ('电弧线圈', {'as': 42}, {'arc': [5, 3, 45.0]}),
    '2b': ('狂热芯片', {'as': 42}, {'frenzy': [3.5, 5]}),
    '3a': ('连锁线圈', {'as': 68}, {'arc': [4, 4, 60.0]}),
    '3b': ('猎巨芯片', {'as': 68}, {'giant': [4, 0.025]}),
    '3c': ('过热芯片', {'as': 68}, {'frenzy': [5.0, 7]}),
    '3d': ('寒流芯片', {'as': 68}, {'chill': [0.25, 0.8]}),
    '4a': ('风暴核心', {'as': 108}, {'arc': [3, 5, 80.0]}),
    '4b': ('屠龙芯片', {'as': 104}, {'giant': [3, 0.032]}),
    '4c': ('永动引擎', {'as': 98, 'ms': 15}, {'frenzy': [6.0, 9]}),
    '4d': ('绝对寒流', {'as': 104}, {'chill': [0.36, 1.0]}),
})
fam('leech', '汲能爪', 'dmg', '要边打边回血的人；技能型选下面那条', {
    '1': ('汲能爪', {'ls': 7}, {}),
    '2a': ('嗜血爪', {'atk': 10, 'ls': 10}, {}),
    '2b': ('噬魂环', {'pow': 13, 'hp': 100}, {'spell_vamp': 0.07}),
    '3a': ('狂血爪', {'atk': 25, 'ls': 14}, {'low_ls': 0.35}),
    '3b': ('血盾爪', {'atk': 22, 'ls': 14, 'hp': 60}, {'overheal': 0.12}),
    '3c': ('汲魂环', {'pow': 28, 'hp': 200}, {'spell_vamp': 0.13}),
    '3d': ('收割环', {'pow': 28, 'hp': 200}, {'spell_vamp': 0.07, 'reap': 0.20}),
    '4a': ('嗜血狂刃', {'atk': 48, 'ls': 20}, {'low_ls': 0.4}),
    '4b': ('不死血铠', {'atk': 42, 'ls': 20, 'hp': 150}, {'overheal': 0.24}),
    '4c': ('灵魂熔炉', {'pow': 50, 'hp': 380}, {'spell_vamp': 0.20}),
    '4d': ('死神之环', {'pow': 50, 'hp': 380}, {'spell_vamp': 0.10, 'reap': 0.35}),
})
fam('scope', '瞄准镜', 'dmg', '远程射手；下面那条给会蓄力的英雄', {
    '1': ('瞄准镜', {'range': 40, 'pspd': 100, 'vision': 80}, {}),
    '2a': ('远射镜', {'range': 60, 'pspd': 200, 'vision': 100, 'atk': 9}, {'far_bonus': 0.1}),
    '2b': ('蓄能镜', {'atk': 7, 'pow': 9, 'vision': 120}, {'charge_fast': 0.15}),
    '3a': ('狙击镜', {'range': 95, 'pspd': 300, 'vision': 180, 'atk': 19}, {'far_bonus': 0.18}),
    '3b': ('腐蚀镜', {'range': 60, 'pspd': 200, 'vision': 100, 'atk': 22}, {'atk_grievous': [0.30, 3.0]}),
    '3c': ('速充镜', {'atk': 14, 'pow': 18, 'vision': 160}, {'charge_fast': 0.28}),
    '3d': ('稳定镜', {'atk': 11, 'pow': 14, 'hp': 120, 'vision': 160}, {'charge_fast': 0.12, 'charge_move': 0.4, 'charge_dr': 0.15}),
    '4a': ('天穹之眼', {'range': 145, 'pspd': 400, 'vision': 260, 'atk': 38}, {'far_bonus': 0.3}),
    '4b': ('瘟疫之眼', {'range': 80, 'pspd': 300, 'vision': 160, 'atk': 46}, {'atk_grievous': [0.45, 4.0]}),
    '4c': ('瞬充之眼', {'atk': 28, 'pow': 36, 'vision': 240}, {'charge_fast': 0.42}),
    '4d': ('磐石之眼', {'atk': 22, 'pow': 28, 'hp': 260, 'vision': 240}, {'charge_fast': 0.18, 'charge_move': 0.1, 'charge_dr': 0.28}),
})
# ============================================================ 技能
fam('core', '逻辑核心', 'pow', '靠技能打伤害的人', {
    '1': ('逻辑核心', {'pow': 12}, {}),
    '2a': ('聚焦核心', {'pow': 23}, {'opener': [0.70, 0.08]}),
    '2b': ('侵蚀核心', {'pow': 23}, {'burn': 0.08}),
    '3a': ('爆裂核心', {'pow': 43}, {'opener': [0.65, 0.16]}),
    '3b': ('穿透核心', {'pow': 43}, {'magic_pen': 0.18}),
    '3c': ('灼烧核心', {'pow': 43}, {'burn': 0.16}),
    '3d': ('重创核心', {'pow': 43}, {'grievous': [0.35, 3.0]}),
    '4a': ('超新星', {'pow': 74}, {'opener': [0.55, 0.26]}),
    '4b': ('虚空之眼', {'pow': 72}, {'magic_pen': 0.36}),
    '4c': ('永燃之核', {'pow': 72}, {'burn': 0.28}),
    '4d': ('凋零之核', {'pow': 72}, {'grievous': [0.50, 4.0], 'burn': 0.08}),
})
fam('loop', '循环回路', 'pow', '想多放几次技能的人', {
    '1': ('循环回路', {'cdr': 3, 'mana': 80}, {}),
    '2a': ('冷却回路', {'cdr': 8, 'mana': 100}, {}),
    '2b': ('法力回路', {'mana': 180, 'mpr': 1.5, 'pow': 6}, {}),
    '3a': ('极速回路', {'cdr': 16, 'mana': 150, 'pow': 6}, {}),
    '3b': ('共鸣回路', {'cdr': 9, 'mana': 120, 'atk': 14}, {'spellblade': 1.8}),
    '3c': ('蓄能回路', {'mana': 320, 'mpr': 2, 'pow': 14}, {'mana_pow': 0.012}),
    '3d': ('回响回路', {'mana': 200, 'mpr': 2, 'pow': 16, 'cdr': 5}, {'refund': 0.4}),
    '4a': ('奇点回路', {'cdr': 27, 'mana': 220, 'pow': 16}, {}),
    '4b': ('剑魔回路', {'cdr': 14, 'mana': 180, 'atk': 32}, {'spellblade': 3.2}),
    '4c': ('永恒之泉', {'mana': 550, 'mpr': 3, 'pow': 30}, {'mana_pow': 0.018}),
    '4d': ('余音回路', {'mana': 300, 'mpr': 3, 'pow': 32, 'cdr': 9}, {'refund': 1.0}),
})
fam('beacon', '支援信标', 'pow', '辅助；下面那条谁都能带，给全队加成', {
    '1': ('支援信标', {'mpr': 1, 'hpr': 2, 'mana': 50}, {}),
    '2a': ('治疗信标', {'mpr': 1.5, 'hpr': 2, 'pow': 13}, {'heal_amp': 0.08}),
    '2b': ('战鼓信标', {'hp': 170, 'mpr': 1.5}, {'aura': {'as': 5.0}}),
    '3a': ('涌动信标', {'mpr': 2, 'hpr': 3, 'pow': 28}, {'heal_amp': 0.14, 'heal_splash': 0.25}),
    '3b': ('净化信标', {'mpr': 2, 'hpr': 3, 'pow': 28}, {'heal_amp': 0.14, 'heal_guard': [0.16, 2.5]}),
    '3c': ('冲锋战鼓', {'hp': 320, 'mpr': 2, 'cdr': 4}, {'aura': {'as': 9.0, 'ms': 0.04}}),
    '3d': ('守护战鼓', {'hp': 320, 'mpr': 2, 'cdr': 4}, {'aura': {'def': 11.0, 'res': 11.0}}),
    '4a': ('生命之泉', {'mpr': 3, 'hpr': 5, 'pow': 52}, {'heal_amp': 0.24, 'heal_splash': 0.4}),
    '4b': ('圣洁之光', {'mpr': 3, 'hpr': 5, 'pow': 52}, {'heal_amp': 0.24, 'heal_guard': [0.26, 3.0]}),
    '4c': ('凯旋战鼓', {'hp': 520, 'mpr': 3, 'cdr': 9}, {'aura': {'as': 16.0, 'ms': 0.07}}),
    '4d': ('壁垒战鼓', {'hp': 520, 'mpr': 3, 'cdr': 9}, {'aura': {'def': 20.0, 'res': 20.0}}),
})
fam('hero', '英雄芯片', 'pow', '每个英雄都合适：强化自己的右键或大招', {
    '1': ('英雄芯片', {'hp': 55, 'pow': 7}, {}),
    '2a': ('右键特化', {'hp': 80, 'pow': 7}, {'shard': True}),
    '2b': ('大招预载', {'hp': 130, 'pow': 11}, {'r_cd': 0.10}),
    '3a': ('右键连发', {'hp': 220, 'pow': 18}, {'shard': True, 'w_cd': 0.15}),
    '3b': ('右键重击', {'hp': 220, 'pow': 18}, {'shard': True, 'w_amp': 0.15}),
    '3c': ('大招特化', {'hp': 170, 'pow': 13}, {'scepter': True}),
    '3d': ('大招连携', {'hp': 220, 'pow': 20}, {'r_cd': 0.18, 'r_rush': [5.0, 0.12]}),
    '4a': ('疾速协议', {'hp': 420, 'pow': 38}, {'shard': True, 'w_cd': 0.28}),
    '4b': ('重装协议', {'hp': 420, 'pow': 38}, {'shard': True, 'w_amp': 0.30}),
    '4c': ('终极协议', {'hp': 380, 'pow': 32}, {'scepter': True, 'r_amp': 0.18}),
    '4d': ('连携协议', {'hp': 420, 'pow': 38}, {'r_cd': 0.26, 'r_rush': [6.0, 0.22], 'r_refresh': True}),
})
# ============================================================ 防御
fam('plate', '纳米装甲', 'def', '对面普攻多的时候', {
    '1': ('纳米装甲', {'def': 15, 'hp': 45}, {}),
    '2a': ('反应装甲', {'def': 28, 'hp': 110}, {'thorns': 0.16}),
    '2b': ('坚韧装甲', {'def': 28, 'hp': 110}, {'tenacity': 0.12}),
    '3a': ('荆棘装甲', {'def': 50, 'hp': 230}, {'thorns': 0.26}),
    '3b': ('寒霜装甲', {'def': 50, 'hp': 230}, {'as_aura': [0.12, 600.0]}),
    '3c': ('不屈装甲', {'def': 48, 'hp': 240}, {'tenacity': 0.24}),
    '3d': ('坚守装甲', {'def': 48, 'hp': 240}, {'last_dr': [0.40, 0.14]}),
    '4a': ('荆棘王甲', {'def': 80, 'hp': 430}, {'thorns': 0.44}),
    '4b': ('永冻之心', {'def': 80, 'hp': 430}, {'as_aura': [0.22, 700.0]}),
    '4c': ('不动如山', {'def': 76, 'res': 14, 'hp': 380}, {'tenacity': 0.38}),
    '4d': ('最后堡垒', {'def': 76, 'hp': 460}, {'last_dr': [0.45, 0.26]}),
})
fam('coat', '相位涂层', 'def', '对面技能伤害高的时候', {
    '1': ('相位涂层', {'res': 15, 'hp': 45}, {}),
    '2a': ('屏障涂层', {'res': 28, 'hp': 110}, {'spell_shield': 90.0, 'shield_cd': 24.0}),
    '2b': ('适应涂层', {'res': 28, 'hp': 110}, {'adapt': [5.0, 3]}),
    '3a': ('屏障发生器', {'res': 48, 'hp': 230}, {'spell_shield': 160.0, 'shield_cd': 18.0}),
    '3b': ('吸能屏障', {'res': 48, 'hp': 230}, {'absorb': 0.16}),
    '3c': ('进化涂层', {'res': 48, 'hp': 230}, {'adapt': [8.0, 5]}),
    '3d': ('庇护涂层', {'res': 48, 'hp': 230}, {'aura': {'res': 14.0}}),
    '4a': ('神盾发生器', {'res': 78, 'hp': 430}, {'spell_shield': 260.0, 'shield_cd': 12.0}),
    '4b': ('噬法之铠', {'res': 78, 'hp': 430}, {'absorb': 0.30}),
    '4c': ('完美适应', {'res': 78, 'hp': 430}, {'adapt': [11.0, 7]}),
    '4d': ('圣域涂层', {'res': 78, 'hp': 430}, {'aura': {'res': 26.0}}),
})
fam('cell', '能量电池', 'def', '想更耐打的人', {
    '1': ('能量电池', {'hp': 125}, {}),
    '2a': ('再生电池', {'hp': 200, 'hpr': 3}, {'regen_ooc': 1.5}),
    '2b': ('强化电池', {'hp': 270}, {'hp_pct': 0.02}),
    '3a': ('永续电池', {'hp': 400, 'hpr': 4}, {'heart': 0.6}),
    '3b': ('急救电池', {'hp': 400, 'hpr': 4}, {'lifeline': [0.30, 0.18]}),
    '3c': ('巨型电池', {'hp': 500}, {'hp_pct': 0.05}),
    '3d': ('守护电池', {'hp': 500}, {'guard_ally': 0.12}),
    '4a': ('不灭心核', {'hp': 760, 'hpr': 7}, {'heart': 1.2}),
    '4b': ('凤凰心核', {'hp': 760, 'hpr': 7}, {'lifeline': [0.35, 0.36]}),
    '4c': ('泰坦之心', {'hp': 900}, {'hp_pct': 0.11}),
    '4d': ('守护之心', {'hp': 920}, {'guard_ally': 0.22}),
})
fam('shock', '震荡器', 'def', '爱贴脸、有控制技能的人', {
    '1': ('震荡器', {'hp': 75, 'pow': 5}, {}),
    '2a': ('强磁震荡器', {'hp': 170, 'pow': 9}, {'cc_long': 0.12}),
    '2b': ('灼热器', {'hp': 200, 'def': 5, 'res': 5}, {'immolate': [6.0, 320.0]}),
    '3a': ('重力震荡器', {'hp': 330, 'pow': 18}, {'cc_long': 0.22}),
    '3b': ('弱点震荡器', {'hp': 330, 'pow': 18}, {'cc_expose': [0.10, 3.0]}),
    '3c': ('熔炉', {'hp': 400, 'def': 11, 'res': 11}, {'immolate': [9.0, 340.0]}),
    '3d': ('泥沼力场', {'hp': 400, 'def': 11, 'res': 11}, {'slow_aura': [0.12, 380.0]}),
    '4a': ('地心引力', {'hp': 580, 'pow': 36}, {'cc_long': 0.38}),
    '4b': ('破绽制造者', {'hp': 580, 'pow': 36}, {'cc_expose': [0.18, 4.0]}),
    '4c': ('炼狱熔炉', {'hp': 720, 'def': 20, 'res': 20}, {'immolate': [17.0, 380.0]}),
    '4d': ('流沙力场', {'hp': 720, 'def': 20, 'res': 20}, {'slow_aura': [0.22, 420.0]}),
})
# ============================================================ 机动
fam('boots', '推进靴', 'mob', '人人都用得上', {
    '1': ('推进靴', {'ms': 45}, {}),
    '2a': ('战术靴', {'ms': 52, 'def': 12, 'res': 12}, {'hurt_haste': [0.12, 2.0]}),
    '2b': ('冲锋靴', {'ms': 58, 'as': 10, 'pow': 6}, {}),
    '3a': ('迅捷护靴', {'ms': 64, 'def': 26, 'res': 24, 'hp': 60}, {'hurt_haste': [0.20, 2.0]}),
    '3b': ('稳固护靴', {'ms': 62, 'def': 28, 'res': 28}, {'slow_res': 0.5}),
    '3c': ('猎手靴', {'ms': 72, 'as': 26, 'atk': 10}, {'chase': 0.08}),
    '3d': ('滑步靴', {'ms': 72, 'pow': 24, 'mana': 80}, {'cast_haste': [0.18, 1.5]}),
    '4a': ('幻影护靴', {'ms': 82, 'def': 46, 'res': 42, 'hp': 220}, {'hurt_haste': [0.30, 2.5]}),
    '4b': ('磐石护靴', {'ms': 78, 'def': 48, 'res': 48, 'hp': 160}, {'slow_res': 0.85, 'tenacity': 0.12}),
    '4c': ('风行者', {'ms': 96, 'as': 52, 'atk': 26}, {'chase': 0.14}),
    '4d': ('量子滑靴', {'ms': 92, 'pow': 46, 'mana': 120, 'cdr': 4}, {'cast_haste': [0.32, 2.0]}),
})

PARENT = {'1': '', '2a': '1', '2b': '1', '3a': '2a', '3b': '2a', '3c': '2b', '3d': '2b', '4a': '3a', '4b': '3b', '4c': '3c', '4d': '3d'}
SLOTS = list(PARENT)

def note_of(sp):
    out = []
    for k, v in sp.items():
        t = NOTE[k](v)
        if k == 'shield_cd':
            out[-1] += '（' + t + '）'
        else:
            out.append(t)
    return '；'.join(out)

def gd(v):
    if isinstance(v, bool): return 'true' if v else 'false'
    if isinstance(v, (int, float)): return repr(v)
    if isinstance(v, str): return json.dumps(v, ensure_ascii=False)
    if isinstance(v, (list, tuple)): return '[' + ', '.join(gd(x) for x in v) + ']'
    if isinstance(v, dict): return '{' + ', '.join(f'{json.dumps(k, ensure_ascii=False)}: {gd(x)}' for k, x in v.items()) + '}'
    raise TypeError(v)

out = ['extends RefCounted', '## Generated by tools/gen_items.py — do not edit by hand. Design: docs/design/装备分叉升级.md',
       '## 13 families; each is a tree: level 1 -> 2a | 2b -> (3a | 3b) | (3c | 3d) -> the level 4 of the same letter.',
       '## fam: family, lv: level, from: the node below, to: what it can become, step: price of this level, cost: of all levels so far.', '',
       'const KINDS := ' + gd(KINDS), 'const STEP := ' + gd(STEP), '']
fams = {i: {'name': nm, 'kind': k, 'who': w} for i, nm, k, w, _ in F}
out += ['const FAMS := ' + gd(fams), 'const FAM_ORDER := ' + gd([f[0] for f in F]),
        '## the nodes of a tree, as suffixes of the family name', 'const NODES := ' + gd(SLOTS), '']
order, db, warn = [], [], []
seen = {}
for fid, fname, kind, who, tree in F:
    assert list(tree) == SLOTS, fid
    for sl in SLOTS:
        nm, stats, special = tree[sl]
        lv = int(sl[0])
        cost = sum(STEP[:lv])
        for k in stats: assert k in PRICE, (fid, sl, k)
        assert nm not in seen, (nm, seen.get(nm)); seen[nm] = fid + sl
        worth = sum(PRICE[k] * v for k, v in stats.items())
        frac = worth / cost
        lo, hi = {1: (0.92, 1.06), 2: (0.62, 1.0), 3: (0.62, 0.98), 4: (0.55, 0.92)}[lv]
        if not lo <= frac <= hi: warn.append((fid + sl, nm, int(worth), cost, round(frac, 2)))
        node = {'name': nm, 'fam': fid, 'lv': lv, 'kind': kind, 'from': fid + PARENT[sl] if PARENT[sl] else '',
                'to': [fid + s for s in SLOTS if PARENT[s] == sl], 'step': STEP[lv - 1], 'cost': cost,
                'stats': stats, 'special': special, 'note': note_of(special)}
        order.append(fid + sl); db.append((fid + sl, node, frac))
out += ['const ORDER := ' + gd(order), '', 'const DB := {']
out += [f'\t"{i}": {gd(nd)},' for i, nd, _ in db] + ['}']
open(os.path.join(ROOT, 'items_db.gd'), 'w').write('\n'.join(out) + '\n')
print('families', len(F), 'nodes', len(db))
if '-v' in sys.argv or True:
    for i, nd, fr in db:
        print(f"  {i:<9} {nd['name']:<6} {nd['cost']:>5}  属性占价格 {fr:4.0%}  {nd['stats']}  {nd['note']}")
for w in warn: print('CHECK', w)


# ============================================================ the tables of the design document
def shown(k, v):
    nm = {'atk': '攻击', 'as': '攻速', 'def': '物防', 'res': '法防', 'ms': '移速', 'hp': '生命', 'mana': '法力', 'hpr': '回血', 'mpr': '回蓝', 'ls': '吸血',
          'pow': '技能强度', 'cdr': '冷却缩减', 'range': '攻击距离', 'pspd': '弹速', 'vision': '视野'}[k]
    if k == 'atk': v = v * 0.5
    if k == 'as': v = v * AS_M
    return f"{nm} +{n(v)}{'%' if k in ('as', 'ls', 'pow', 'cdr') else ''}"

def cell(node):
    bits = [' '.join(shown(k, v) for k, v in node['stats'].items())]
    if node['note']: bits.append(node['note'])
    return '；'.join(bits)

def doc():
    path = os.path.join(ROOT, 'docs', 'design', '装备分叉升级.md')
    if not os.path.exists(path): return
    D = {i: nd for i, nd, _ in db}
    t = []
    for fid, fname, kind, who, tree in F:
        t += ['', f'#### {fname}（{KINDS[kind]}）· 适合：{who}', '', f"1 级：{cell(D[fid + '1'])}", '', '| 2 级 | 3 级 | 4 级（满级） |', '|---|---|---|']
        for two, threes in (('2a', '3a 3b'), ('2b', '3c 3d')):
            for j, th in enumerate(threes.split()):
                a, b, c = D[fid + two], D[fid + th], D[fid + '4' + th[1]]
                t.append(f"| {'**' + a['name'] + '**：' + cell(a) if j == 0 else ''} | **{b['name']}**：{cell(b)} | **{c['name']}**：{cell(c)} |")
    src = open(os.path.join(ROOT, 'game', 'builds.gd'), encoding='utf-8').read()
    heroes = dict(re.findall(r'^\t"(\w+)": \{\n\t\t"name": "([^"]+)"', open(os.path.join(ROOT, 'heroes_db.gd'), encoding='utf-8').read(), re.M))
    p = ['', '| 英雄 | 打法 | 想法 | 依次买 |', '|---|---|---|---|']
    for hid, body in re.findall(r'^\t"(\w+)": \[\n(.*?)\],?\n(?=\t"|\})', src, re.M | re.S):
        for j, (nm, why, lst) in enumerate(re.findall(r'\{"name": "([^"]+)", "why": "([^"]+)", "list": \[([^\]]+)\]\}', body)):
            p.append(f"| {heroes.get(hid, hid) if j == 0 else ''} | {nm} | {why} | {' → '.join(D[x]['name'] for x in re.findall(r'\"(\w+)\"', lst))} |")
    txt = open(path, encoding='utf-8').read()
    for mark, rows in (('items', t), ('plans', p)):
        txt = re.sub(rf'(<!-- {mark} -->).*?(<!-- /{mark} -->)', lambda m: m[1] + '\n' + '\n'.join(rows).strip('\n') + '\n\n' + m[2], txt, flags=re.S)
    open(path, 'w', encoding='utf-8').write(txt)

doc()
