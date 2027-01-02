"""Where everything in the clay Riverbank is, worked out once from the world's own seed: for what bakes the pictures (bake.py), what packs them (pack.py) and what
writes the world (tools/gen_riverbank_world.py). Nothing here draws. Game px; y grows toward whoever is looking."""
import json,math,os,random
ROOT=os.path.dirname(os.path.abspath(__file__))+'/../../../'; W=json.load(open(ROOT+'server/priv/world_seeds/riverbank.json')); V=lambda k:[tuple(p) for p in W[k]]
X0,X1,Y0,Y1=-168,2608,-236,60                    # the land's picture, a little past the world's edge
TILE=694; TILES=4                                # ...in four, left to right
S_=4.313185307179586                             # (WorldArt's own number for this river's bank)
bank=lambda x:30+7*math.sin(x*.017+S_)+3.5*math.sin(x*.011-S_*1.6)
BROOK=[tuple(p) for p in W['riverbank']['brook']['path']]; BRIDGE=tuple(W['riverbank']['brook']['bridge']); STONES=[tuple(p) for p in W['riverbank']['sun']['stones']]; WASH=[tuple(p) for p in W['riverbank']['current']['wash']['spots']]
def brook(y):
    for (a,b),(c,d) in zip(BROOK,BROOK[1:]):
        if b<=y<=d: return a+(c-a)*(y-b)/(d-b)
    return BROOK[0][0] if y<BROOK[0][1] else BROOK[-1][0]
def line(x,P):
    for (a,b),(c,d) in zip(P,P[1:]):
        if x<=c: return b+(d-b)*max(0,x-a)/(c-a)
    return P[-1][1]
PATH=[tuple(W['paths'][0]['from'])]+[tuple(p['to']) for p in W['paths']]
ease=lambda t:(lambda q:q*q*(3-2*q))(min(1,max(0,t)))
trail=lambda x:line(x,PATH)+5*math.sin(x*.016+.6)+2*math.sin(x*.043)-38*ease((112-x)/150)      # (at its west end it comes down from the portal)
TRAIL=(-44,2560)
TREES=V('trees')
WET=lambda x,y:y>bank(x)+3
ROCKS=[dict(at=(x,y),r=((14,16,13,17) if WET(x,y) else (15,13))[i%(4 if WET(x,y) else 2)],wet=WET(x,y)) for i,(x,y) in enumerate(V('rocks'))]
PICKUPS=[(p['kind'] if 'kind' in p else p.get('item'),p['x'] if 'x' in p else p['position'][0],p['y'] if 'y' in p else p['position'][1]) for p in W['pickups']]
GATE=tuple(W['portals'][0]['position']); ELDER=tuple(W['secret']['position'])
def plants():
    """What grows on the bank: [picture, x, y]. Thick by the trees and the water, and clear of the path, the brook and anything there is to do."""
    g=random.Random(11); out=[]; keep=[(x,y,17) for x,y in TREES]+[(*r['at'],r['r']+9) for r in ROCKS]+[(x,y,20) for _,x,y in PICKUPS]+[(*GATE,30),(*ELDER,28)]+[(x+d,y,24) for x,y in STONES for d in(-16,8)]+[(*w,16) for w in WASH]+[(*W['player_spawn'],14)]
    far=lambda x,y,r,own=():all((x-a)**2+((y-b)*1.25)**2>(c+r)**2 for a,b,c in keep) and all((x-a)**2+((y-b)*1.25)**2>r*r*4 for _,a,b in own)
    def many(n,names,x,ys,r,room=17,wet=False):
        k=0
        for _ in range(n*60):
            if k>=n: return
            a=g.uniform(*x); b=ys(a); q=names(a) if callable(names) else g.choice(names)
            if (not wet and (abs(b-trail(a))<room or b>bank(a)-12)) or abs(a-brook(min(b,36)))<(40 if wet else 24) or not far(a,b,r,out): continue
            out.append([q,round(a,1),round(b,1)]); k+=1
    E_=(X0+14,X1-14)
    many(17,['reed_0','reed_1','reed_2'],E_,lambda a:bank(a)+2,15,wet=True)
    many(8,['lily_big','lily_small','lily_bloom'],E_,lambda a:bank(a)+g.uniform(9,17),9,wet=True)
    for x in(1290,2215,352): many(3,['lily_big','lily_small','lily_bloom'],(x-34,x+34),lambda a:bank(a)+g.uniform(9,19),6,wet=True)
    for x,y,*_ in W['flowers']+[[90,-136],[380,-88],[640,-118],[884,-112],[1040,-98],[1180,-90],[1360,-118],[1480,-92],[1820,-112],[2080,-96],[2180,-128],[2480,-104],[-90,-128],[-70,-30],[560,-16],[1130,-22],[1610,-14],[2070,-14],[2320,-20]]:
        c=['yellow','pink','white','red','violet'] if x<1200 else ['violet','blue','white','blue','pink']; c=c[int(x/137)%5]; many(g.choice((2,3,4)),['flower_'+c,'flower_'+c,'flower_'+c,'flower_white'],(x-26,x+26),lambda a:y+g.uniform(-15,15),5)
    many(62,['tuft_0','tuft_1','tuft_2','tuft_3'],E_,lambda a:g.choice((g.uniform(-222,-120),g.uniform(-120,-66),g.uniform(-30,16))),8)
    many(15,['fern_0','fern_1'],E_,lambda a:g.uniform(-218,-120),13); many(12,['mushroom_0','mushroom_1'],E_,lambda a:g.uniform(-205,-90),8); many(9,['pebble_0','pebble_1'],E_,lambda a:g.choice((g.uniform(-190,-75),g.uniform(-28,8))),9)
    return out
PLANTS=plants()
# ---- the river: rolled ropes that wander, and part round whatever stands in it
FIRST=34.
def parting(x,r):
    w=r['r']*1.12+2; n=(x-r['at'][0])/(1.15*w); return max(0.,w*w*.60*math.exp(-n*n*.62)-9)
IN=sorted([r for r in ROCKS if r['wet']],key=lambda r:r['at'][1])
if __name__=='__main__':
    print(len(PLANTS),'plants'); print({n:sum(p[0]==n for p in PLANTS) for n in sorted({p[0] for p in PLANTS})}); print([(r['at'],r['r'],r['wet'],round(bank(r['at'][0]))) for r in ROCKS]); print(PICKUPS[:3])
