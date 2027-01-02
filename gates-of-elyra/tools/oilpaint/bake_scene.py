"""The pictures the GAME's Loftreach is painted from, each from the same 3D set as the sample (scene.py):
bake_scene.py <dir> <width> <samples> <x,y,w> ground | sky | things
  ground   the islands with nothing standing on them, but its shadows lying there
  sky      a stretch of cloud wider than one tile of it, so pack.py can fold it into one that repeats
  things   every tree, prop and kite by itself, at THING px to a game px: <name>.exr, and things.json says where its foot is"""
import sys; WHAT=sys.argv[5]; ONLY=sys.argv[6:]; del sys.argv[5:]
from scene import *
import scene as Z
Z.SAG=.10                                # people walk on it: hardly any sag
THING=3.; CROP_H=2560                    # (the land's whole picture: 3260 x 2560 game px)
def clear(keep):
    for o in list(bpy.data.objects):
        if o not in keep: bpy.data.objects.remove(o)
    Z.IDS.clear()
KINDS=('round','birch','oak','pine','gold','blossom','fruit'); STAND=dict(kite_stake=stake,hammock=hammock,barrel=barrel,sign=sign,pennant=pennant,kite_table=table,boulder=boulder,standing_stone=stone,lamp=lamp,planter=planter,bench=bench,haystack=haystack,perch=perch,vane=vane,windmill=mill)
if WHAT=='ground':
    s.render.resolution_y=round(s.render.resolution_x*CROP_H/CROP[2])
    for i in SKY['islands']: island(i)
    trails(); had=set(bpy.data.objects)
    for t in SPEC['trees']: tree(t[0],t[1],t[2])
    for t in SPEC['landmarks']: tree(*t['position'],t['type'],True)
    for q in SPEC['props']:
        if q['type'][3:] in STAND: STAND[q['type'][3:]](*q['position'])
    for q in SPEC['portals']: gate(*q['position'])
    for o in bpy.data.objects:
        if o not in had: o.visible_camera=False
    light_and_look(); shoot('ref')
elif WHAT=='sky':
    Z.CLOUD_=flat('ffffff',vary=0); r=random.Random(21); x0,x1,y0,y1=CROP[0]-CROP[2]/2-70,CROP[0]+CROP[2]/2+70,CROP[1]-CROP[2]*9/32-50,CROP[1]+CROP[2]*9/32+70
    nx,ny=round((x1-x0)/66),round((y1-y0)/66)
    for j in range(ny):
        for i in range(nx):
            if r.random()<.5: continue
            bank(x0+(i+r.random()*.8)*(x1-x0)/nx,y0+(j+r.random()*.8)*(y1-y0)/ny,-30,62,26,16,.72,1)
    P=[]
    for _ in range(4000):                # the near heaps: thrown down, never two on one spot, so there's blue between them
        p=(r.uniform(x0,x1),r.uniform(y0,y1)); big=r.random()<.6
        if all(math.hypot((p[0]-a)/1.45,p[1]-b)>(98 if big else 78) for a,b,_ in P): P.append((*p,big))
    for x,y,big in P: k=r.uniform(.85,1.1); bank(x,y,-15,(112 if big else 78)*k,(48 if big else 38)*k,46 if big else 30,(1.5 if big else 1.18)*k,0)
    E_=[]
    for _ in range(3000):
        p=(r.uniform(x0,x1),r.uniform(y0,y1)); q=r.uniform(42,84)
        if all(math.hypot(p[0]-a,p[1]-b)>(q+c)*.95 for a,b,c,_ in E_): E_.append((*p,q,r.choice((-1,1))*q*r.uniform(.85,1.1)))
    light_and_look(); json.dump(dict(ids=IDS,crop=CROP,eddies=E_),open(OUT+'/ref.json','w')); s.render.filepath=OUT+'/ref.exr'; bpy.ops.render.render(write_still=True); print('banks',len(P),'eddies',len(E_)); say('DONE sky')
else:
    light_and_look(); keep=set(bpy.data.objects); cam=s.camera; OUTS={}
    def one(name,x,y,w,dy,fn,seed=1):
        """fn stands the thing at x,y; the picture is w wide and its middle is dy above the foot."""
        if ONLY and name not in ONLY: return
        clear(keep); Z.rng.seed(seed); fn(); Z.CROP[:]=[x,y-dy,w]; cam.location=at(x,y-dy)+BACK*40; cam.data.ortho_scale=w/PX; s.render.resolution_x=round(w*(2. if name=='below' else THING)); s.render.resolution_y=round(w*THING*9/16); shoot(name); OUTS[name]=dict(foot=[x,y])
    for n,w,up,many in(('round',190,46,3),('birch',240,62,2),('oak',200,44,2),('pine',220,48,2),('gold',190,42,2),('blossom',190,42,2),('fruit',190,44,1)):
        for k in range(many): one('%s_%d'%(n,k),300,800,w,up,lambda:tree(300,800,n),seed=sum(map(ord,n))*3+k if n not in('round','birch') else dict(round=11,birch=21)[n]+k)
    for n in('great_apple','great_oak'): one(n,300,800,330,82,lambda:tree(300,800,n,True),seed=len(n)+40)
    for n,w,up,fn in(('hammock',100,12,hammock),('barrel',64,8,barrel),('sign',84,16,sign),('stake',60,8,stake),('pennant',140,30,pennant),('table',90,8,table),('stone',80,14,stone),('lamp',96,20,lamp),('planter',72,8,planter),('bench',80,8,bench),('haystack',90,12,haystack),
            ('perch',100,22,perch),('vane',110,23,vane),('mill',250,40,mill),('nest',76,5,nest),('lost_kite',90,6,lost_kite),('post',64,12,post),('stump',56,4,stump),('gate',140,30,gate)): one(n,300,800,w,up,lambda:fn(300,800),seed=5)
    for k in range(3): one('boulder_%d'%k,300,800,80,6,lambda:boulder(300,800,(1.,.82,1.12)[k]),seed=31+k)
    one('tuft',300,800,64,5,lambda:puff(300,800,((0,0,.16,.22),(-.24,0,.10,.17),(.26,0,.11,.18),(.06,-.1,.30,.14),(-.1,-.16,.08,.14))))
    for k,(n,w_,h_) in enumerate((('puff_0',5,2),('puff_1',8,2),('puff_2',2,2))):
        def heap():
            r_=random.Random(60+k); wd=(1.45,2.1,.42)[k]; L=[]
            for _ in range((26,40,11)[k]): t=max(-1,min(1,r_.gauss(0,.5))); f=(1-abs(t)**1.8)**.5; L.append((t*wd,r_.uniform(-.3,.3)*f,r_.uniform(-.25,.55)*f*(.9 if k<2 else .7),r_.uniform(.24,.42)*(.55+.5*f)*(1 if k<2 else .8)))
            puff(300,800,L)
        one(n,300,800,(150,200,76)[k],0,heap)
    for n,c,f in(('bush_a',('4f9a3c','3f8a4a'),None),('bush_b',('6db648','8fbf3a'),None),('bush_bloom',('4f9a3c','3f8a4a'),('f0a0b8','fff4e2'))): one('understory_'+n,300,800,60,6,lambda:bush(300,800,c,f))
    for n in('grass','flower','straw','bramble'):
        for c in(0,1): one('tuft_'+n+('_cut' if c else ''),300,800,44,6,lambda:blades(300,800,n,c))
    for n in Z.KITES:
        for q in('main','accent'): one('kite_%s_%s'%(n,q),300,800,76,0,lambda:kite_part(300,800,n,q))
    one('bow',300,800,24,0,lambda:white_bow(300,800)); one('sail',300,800,230,0,lambda:sail(300,800)); one('arrow',300,800,48,0,lambda:arrow(300,800)); one('fray',300,800,64,12,lambda:fray(300,800))
    for k in range(3): one('paper_%d'%k,300,800,80,0,lambda:paper(300,800,(0,.5,1)[k])); one('fly_%d'%k,300,800,40,0,lambda:fly(300,800,(.28,.68,1)[k]))
    for b_ in SKY['bridges']: m_=[(p+q)/2 for p,q in zip(b_['a'],b_['b'])]; one('bridge_'+b_['id'],*m_,max(abs(b_['a'][0]-b_['b'][0])+110,(abs(b_['a'][1]-b_['b'][1])+130)*16/9),8,lambda:bridge(b_))
    one('below',300,800,640,0,lambda:country(300,800))
    had=json.load(open(OUT+'/things.json')) if os.path.exists(OUT+'/things.json') else {}; json.dump({**had,**OUTS},open(OUT+'/things.json','w'))
