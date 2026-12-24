#!/usr/bin/env python3
"""汇总 sim/pv_combat.gd 的输出：python3 tools/pv_combat_an.py a.jsonl [b.jsonl ...]"""
import json,sys,statistics as st
rows=[]
for f in sys.argv[1:]:
    for l in open(f):
        rows.append(json.loads(l))
print('maps',len(rows))
def pct(a,b): return 100.0*a/max(1,b)
R=[r for m in rows for r in m['rounds']]
print('rounds/map %.2f  map time median %.0f mean %.0f'%(sum(len(m['rounds']) for m in rows)/len(rows), st.median(m['time'] for m in rows), st.mean(m['time'] for m in rows)))
live=[r['live'] for r in R]; fight=[r['fight'] for r in R]; con=[r['contact'] for r in R if r['contact']>=0]
print('live median %.1f  contact median %.1f  first kill median %.1f  fight secs median %.1f'%(st.median(live),st.median(con),st.median([r['kill1'] for r in R if r['kill1']>=0]),st.median(fight)))
tot=sum(m['time'] for m in rows); buy=10*len(R); post=4*len(R)
print('time share: buy %.0f%%  post %.0f%%  live %.0f%%  of which fight %.0f%% (share of whole map %.0f%%)'%(pct(buy,tot),pct(post,tot),pct(sum(live),tot),pct(sum(fight),sum(live)),pct(sum(fight),tot)))
GOAL=('占领核心','推到终点')
print('objective %.0f%% wipe %.0f%% time %.0f%%'%(pct(sum(r['reason'] in GOAL for r in R),len(R)),pct(sum(r['reason']=='全歼' for r in R),len(R)),pct(sum(r['reason']=='时间到' for r in R),len(R))))
k=[len(r['kills']) for r in R]; print('kills/round mean %.2f  zero-kill rounds %.0f%%'%(st.mean(k),pct(sum(x==0 for x in k),len(k))))
u=[r['ults'] for r in R]; print('ults per round %.2f  casts per round %.1f'%(st.mean(u),st.mean(r['casts'] for r in R)))
wn=[r for r in R if r['winner']>=0]
beh=sum(1 for r in wn if r['behind'][r['winner']]<=-1); beh2=sum(1 for r in wn if r['behind'][r['winner']]<=-2)
print('winner was behind in numbers at some time: >=1 %.0f%%  >=2 %.0f%%'%(pct(beh,len(wn)),pct(beh2,len(wn))))
print('lead swings in a round: %s'%{i:round(pct(sum(r['swing']==i for r in R),len(R))) for i in range(4)})
print('first blood side wins the round %.0f%%'%pct(sum(1 for r in wn if r['kills'] and r['kills'][0][1]==r['winner']),sum(1 for r in wn if r['kills'])))
print('winner alive at end: %s'%{i:round(pct(sum(r['alive'][r['winner']]==i for r in wn),len(wn))) for i in range(4)})
print('loser capture >=50%%: %.0f%%'%pct(sum(1 for r in wn if r['cap_max'][1-r['winner']]>=0.5),len(wn)))
print('both sides >=20%% of the way: %.0f%%'%pct(sum(1 for r in R if min(r['cap_max'])>=0.2),len(R)))
lw=sum(m['score'][0]>m['score'][1] for m in rows); print('left wins %.1f%% of maps, %.1f%% of rounds'%(pct(lw,len(rows)),pct(sum(r['winner']==0 for r in wn),len(wn))))
# map level
seq=[]
def winner(m): return 0 if m['score'][0]>m['score'][1] else 1
n7=sum(1 for m in rows if sum(m['score'])==7); n4=sum(1 for m in rows if min(m['score'])==0)
print('4:0 %.0f%%  4:1 %.0f%% 4:2 %.0f%% 4:3 %.0f%%'%tuple(pct(sum(1 for m in rows if min(m['score'])==i),len(rows)) for i in range(4)))
cb2=0; n02=0; w1=0;c1=0; nx=0; same=0
for m in rows:
    s=[0,0]; w=winner(m); was=False
    prev=None
    for r in m['rounds']:
        if r['winner']<0: continue
        if prev is not None:
            nx+=1; same+= (r['winner']==prev)
        prev=r['winner']; s[r['winner']]+=1
        if s in([0,2],[2,0]): was=0 if s==[2,0] else 1
    fr=[r['winner'] for r in m['rounds'] if r['winner']>=0]
    w1+=1; c1+= fr[0]==w
    if len(fr)>=2 and fr[0]==fr[1]:
        n02+=1; cb2+= fr[0]!=w
print('first round winner takes the map %.0f%%   after 2:0, the trailing side comes back %.0f%% (n=%d)   round winner repeats %.0f%%'%(pct(c1,w1),pct(cb2,n02),n02,pct(same,nx)))
# per hero seat
H=[h for m in rows for h in m['heroes']]
for role in ['tank','carry','support']:
    hs=[h for h in H if h['role']==role]
    L=sum(h['live']+h['dead'] for h in hs)
    print(role,'alive share %.0f%%  dead %.0f%%  acting(1s window) %.0f%% of live phase; enemy within 600: %.0f%%; casts/map %.1f; k/d %.2f'%(pct(sum(h['live'] for h in hs),L),pct(sum(h['dead'] for h in hs),L),pct(sum(h['act'] for h in hs),L),pct(sum(h['near'] for h in hs),L),st.mean(h['casts'] for h in hs),sum(h['k'] for h in hs)/max(1,sum(h['d'] for h in hs))))
for mp in ['core_pillars','core_ring','core_gate','core_open','cart_street']:
    rr=[r for m in rows if m['map']==mp for r in m['rounds']]
    if rr: print(mp,'n',len([1 for m in rows if m['map']==mp]),'contact %.1f live %.1f fight %.1f capture %.0f%% kills %.2f'%(st.median([r['contact'] for r in rr if r['contact']>=0]),st.median(r['live'] for r in rr),st.median(r['fight'] for r in rr),pct(sum(r['reason'] in GOAL for r in rr),len(rr)),st.mean(len(r['kills']) for r in rr)))
