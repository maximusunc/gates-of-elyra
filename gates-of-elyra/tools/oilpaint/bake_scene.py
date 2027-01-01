"""The pictures the GAME's Loftreach is painted from, each from the same 3D set as the sample (scene.py):
bake_scene.py <dir> <width> <samples> <x,y,w> ground | sky | things
  ground   the islands with nothing standing on them, but its shadows lying there
  sky      a stretch of cloud wider than one tile of it, so pack.py can fold it into one that repeats
  things   every tree, prop and kite by itself, at THING px to a game px: <name>.exr, and things.json says where its foot is"""
import sys; WHAT=sys.argv[5]; ONLY=sys.argv[6:]; del sys.argv[5:]
from scene import *
import scene as Z
Z.SAG=.10                                # people walk on it: hardly any sag
THING=3.
def clear(keep):
    for o in list(bpy.data.objects):
        if o not in keep: bpy.data.objects.remove(o)
    Z.IDS.clear()
if WHAT=='ground':
    for i in SKY['islands']:
        if i['id'] in('kite','millstone'): island(i)
    trail((29,722),(120,738),(208,778)); trail((520,622),(430,690),(330,742)); trail((-220,653),(-330,640),(-470,600)); had=set(bpy.data.objects)
    for t in SPEC['trees']:
        if -560<t[0]<620 and 430<t[1]<1060: tree(t[0],t[1],t[2] if t[2] in('round','birch') else 'round')
    st=dict(kite_stake=stake,hammock=hammock,barrel=barrel,sign=sign,pennant=pennant,kite_table=table)
    for q in SPEC['props']:
        x,y=q['position']; t=q['type'][3:]
        if 0<x<620 and 430<y<1060 and t in st: st[t](x,y)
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
        clear(keep); Z.rng.seed(seed); fn(); Z.CROP[:]=[x,y-dy,w]; cam.location=at(x,y-dy)+BACK*40; cam.data.ortho_scale=w/PX; s.render.resolution_x=round(w*THING); s.render.resolution_y=round(w*THING*9/16); shoot(name); OUTS[name]=dict(foot=[x,y])
    for k in range(3): one('round_%d'%k,300,800,190,46,lambda:tree(300,800,'round'),seed=11+k)
    for k in range(2): one('birch_%d'%k,300,800,240,62,lambda:tree(300,800,'birch'),seed=21+k)
    one('hammock',100,890,100,12,lambda:hammock(100,890)); one('barrel',177,944,64,8,lambda:barrel(177,944)); one('sign',250,810,84,16,lambda:sign(250,810)); one('stake',150,750,60,8,lambda:stake(150,750)); one('pennant',380,700,140,30,lambda:pennant(380,700)); one('table',316,847,90,8,lambda:table(316,847))
    def face(c,c2):
        thing('kite',0); r=.60; m=Matrix.Translation(at(300,800))@turn('X',90-43)
        V=[m@Vector(q) for q in((0,1.15*r,0),(-.82*r,.25*r,0),(0,-1.25*r,0),(.82*r,.25*r,0),(0,.25*r,.10*r))]; mesh(V,[(0,1,4),(2,3,4)],flat(c),False); mesh(V,[(1,2,4),(3,0,4)],flat(c2),False); tag()
    def bow(c): thing('kite',0); m=Matrix.Translation(at(300,800))@turn('X',90-43); mesh([m@Vector(q) for q in((0,0,0),(-.2,.13,0),(-.2,-.13,0),(.2,.13,0),(.2,-.13,0))],[(0,1,2),(0,4,3)],flat(c),False); tag()
    for k,(c,c2) in enumerate((('ef4f3a','ffd98a'),('8a5cd0','ffc857'),('f07aa8','fff0d6'))): one('kite_%d'%k,300,800,90,0,lambda:face(c,c2)); one('bow_%d'%k,300,800,24,0,lambda:bow(c))
    B_=[b for b in SKY['bridges'] if b['id']=='millstone_kite'][0]; one('bridge',-95,690,340,14,lambda:bridge(B_))
    json.dump(OUTS,open(OUT+'/things.json','w'))
