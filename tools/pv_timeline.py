#!/usr/bin/env python3
"""把 sim/pv_journey.gd 的记录换算成新玩家的时间线：python3 tools/pv_timeline.py log.jsonl [一张图的平均秒数]
阅读按每秒 6.5 个字、每次点击 0.6 秒估算；对局用真实时长。"""
import json,sys
rows=[json.loads(l) for l in open(sys.argv[1])]
CPS=6.5      # reading, chars / s (about 390 / min)
AVG_MAP=float(sys.argv[2]) if len(sys.argv)>2 else 200
t=0; out=[]; cat={}
def add(sec,kind,txt):
    global t
    out.append((t,sec,kind,txt)); t+=sec; cat[kind]=cat.get(kind,0)+sec
for r in rows:
    k=r['k']
    if k=='scene':
        s=r['chars']/CPS+0.6*r['clicks']+4*r['choices']+r['choice_chars']/CPS
        add(s,'剧情','%s（%d 字，%d 次点击%s）'%(r['title'],r['chars'],r['clicks'],'，有选择' if r['choices'] else ''))
    elif k=='match':
        if r['id']=='m1_dummy': add(75,'对战','木桩教学')
        else:
            s=r['t'] if r.get('t',-1)>0 else AVG_MAP
            add(s+5,'对战','%s %s'%(r['id'],r.get('score','')))
    elif k=='decide':
        s={'tutorial_ban':10,'tutorial_pick':8,'veto':8,'lineup':10,'hero_ban':9,'hero_pick':12}.get(r['id'],8)
        add(s,'禁选','%s（%d 选 1）'%(r['id'],r['options']))
    elif k=='versus': add(4,'禁选','对阵页')
    elif k=='result': add(10 if r['id']=='map' else 14,'结算','%s %s'%(r['id'],r.get('score','')))
    elif k=='screen': 
        if r['id']=='pick4': add(45,'经营','选第四人（%d 字）'%r['chars'])
        elif r['id'] in('main_menu',): add(10,'经营','主菜单')
        elif r['id']=='room': add(6,'经营','基地房间')
        elif r['id']=='desktop': add(8,'经营','电脑桌面')
        else: add(12,'经营','第一次看 '+r['id']+'（%d 字）'%r['chars'])
    elif k=='week': add(20,'经营','安排一周：'+r['week'])
    elif k=='click': add(2,'经营',r['id'])
    elif k=='message': add(r['chars']/CPS+5,'剧情','消息 '+r['title'])
for a,s,kd,tx in out:
    if s>=6: print('%5.1f 分 +%4ds  %s  %s'%(a/60,s,kd,tx))
print('合计 %.1f 分'%(t/60)); print({k:round(v/60,1) for k,v in cat.items()})
