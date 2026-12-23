"""The Ruin's Gallery, built in 3D to the live world's own plan and baked for light that moves (docs/world-mediums-design.md, "The
Ruin, painted by light").

    python gallery.py <out dir> [draft] [geo | only=<light>,<light>..] [crop=l,t,r,b]      then  python pack.py <out dir>

What a stone IS (its colour, which way it faces, how high it stands, where it is wet) goes in one set of pictures, and what each LIGHT
does goes in another, one grey layer to a light, so the game can flicker, light or put out each by itself. Walls, doors, columns, falls,
torches, sconces, carvings and the Procession's stones all stand where the world's spec has them: move one there and bake again."""
import sys, os, json, time; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from stonework import *
T0=time.time(); OUT=sys.argv[1]; os.makedirs(OUT,exist_ok=True)
SPEC=json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)),'../../tests/world_fixtures/ruin.json')))
VIEW=(432,60,1520,836); ROOM=(512,192,1440,768)          # world px: what the picture shows, and the room's own floor
MX,MY=(VIEW[0]+VIEW[2])/2,(VIEW[1]+VIEW[3])/2; LC,LS=UP.y,UP.z; PX=28.
at=lambda x,y:((x-MX)/PX,-(y-MY)/PX/LC)                  # a place in the world, in the room's units
TEX=84 if FULL else 28; UX,UV=(VIEW[2]-VIEW[0])/PX,(VIEW[3]-VIEW[1])/PX
s.render.resolution_x=round(UX*TEX); s.render.resolution_y=round(UV*TEX)
CROP=[float(q) for a in sys.argv if a.startswith('crop=') for q in a[5:].split(',')]      # to look closely at a part (0..1)
if CROP: r_=s.render; r_.use_border=r_.use_crop_to_border=True; r_.border_min_x,r_.border_max_y,r_.border_max_x,r_.border_min_y=CROP[0],1-CROP[1],CROP[2],1-CROP[3]
trees=[(t[2],*at(t[0],t[1])) for t in SPEC['trees'] if ROOM[0]-8<t[0]<ROOM[2]+8 and ROOM[1]<t[1]<ROOM[3]+8]
of=lambda *k:[(x,y) for n,x,y in trees if n in k]
WX,NY=at(ROOM[0],ROOM[1]); EX,SY=at(ROOM[2],ROOM[3]); DN,DS=at(0,416)[1],at(0,512)[1]; GW,GE=at(1136,0)[0],at(1264,0)[0]
# ---- the floor: courses of worn slabs, the Procession's paired stones let into it, standing water, grit and moss in the joints
W,H=41.,42.; YT=20.; nx,ny=(2300,2356) if FULL else (1200,1229); X,Y=np.meshgrid(np.linspace(-W/2,W/2,nx),np.linspace(YT,YT-H,ny)); px=W/nx
def fbm(f,o,seed,g=.55):
    r=np.random.default_rng(seed); t=np.zeros((ny,nx)); a=1
    for i in range(o):
        n=max(2,int(f*2**i)); q=r.random((n+3,int(n*W/H)+3)); t+=a*(nd.zoom(q,(ny/(n+1),nx/(q.shape[1]-2)),order=3)[:ny,:nx]-.5); a*=g
    return t/t.std()
n1,n2,wob=fbm(6,7,1),fbm(26,6,2),fbm(13,4,3); XX,YY=X+wob*.035,Y+np.roll(wob,200,1)*.04
def near(x0,x1,y0,y1): i0,i1=np.searchsorted(X[0],(x0,x1)); j0,j1=np.searchsorted(-Y[:,0],(-y1,-y0)); return slice(j0,j1),slice(i0,i1)
gap=np.full((ny,nx),9.); idx=np.zeros((ny,nx),int); P=[]; yy=YT-H-1
while yy<YT+1:
    hh=rng.choice((.7,.95,1.3,1.7,1.95))*rng.uniform(.92,1.08); xx=-22.+rng.random()
    while xx<21.5:
        ww=rng.choice((.7,1.1,1.6,2.3,2.9))*rng.uniform(.9,1.1); w_=near(xx-.6,xx+ww+.6,yy-.6,yy+hh+.6); U,V=XX[w_],YY[w_]
        if U.size:
            q=(U>=xx)&(U<xx+ww)&(V>=yy)&(V<yy+hh); a,b=np.abs(U-xx-ww/2)-ww/2,np.abs(V-yy-hh/2)-hh/2; rc=.10
            sd=np.hypot(np.maximum(a+rc,0),np.maximum(b+rc,0))+np.minimum(np.maximum(a+rc,b+rc),0)-rc
            gap[w_]=np.where(q,-sd,gap[w_]); idx[w_]=np.where(q,len(P),idx[w_]); P.append((xx+ww/2,yy+hh/2))
        xx+=ww
    yy+=hh
P=np.array(P); T=nr.uniform(-1,1,(len(P),5))
h=ss(0,.09,gap+n2*.012)*.10+T[idx,0]*.022+T[idx,1]*.030*(X-P[idx,0])+T[idx,2]*.034*(Y-P[idx,1])+n1*.010+n2*.0045
gone=np.array([T[k,4]>.80 and not (abs(P[k,1]-(at(0,480)[1]))<2.6 and abs(P[k,0])<15) for k in range(len(P))])[idx]&(gap>.02)      # and some slabs are gone: earth and grit
h=np.where(gone,h-.11*ss(.02,.12,gap)+.03*n2*ss(.02,.1,gap),h)
br=(T[idx,3]>.35); h-=br*np.exp(-(np.abs((X-P[idx,0])*.8+(Y-P[idx,1])*T[idx,4]*1.4+wob*.09)/.016))*.06     # some slabs have cracked right across
# the Procession: two lanes of paired stones, a foot and a paw worn into each, with a cut line running down either side
PR=SPEC['ru_life']['procession']; pale=np.zeros((ny,nx)); keep=ss(-2.2,-1.1,n1+.4)
(x0,ya),(x1,yb)=at(PR['from_x'],PR['lanes'][0]),at(PR['to_x'],PR['lanes'][1])
for e in (ya+1.02,yb-1.02,(ya+yb)/2):
    w_=near(x0-1,x1+1,e-.4,e+.4); h[w_]-=keep[w_]*.045*(np.exp(-((YY[w_]-e+.06)/.026)**2)+np.exp(-((YY[w_]-e-.06)/.026)**2))
def dent(cx,cy,rx,ry,dp): w_=near(cx-rx*3,cx+rx*3,cy-ry*3,cy+ry*3); e=((X[w_]-cx)/rx)**2+((Y[w_]-cy)/ry)**2; h[w_]-=dp*np.exp(-e**2); pale[w_]*=1-.45*np.exp(-e**2)
for i in range(int((PR['to_x']-PR['from_x'])/PR['step'])+1):
    for lane,cy in enumerate((ya,yb)):
        cx=x0+i*PR['step']/PX; rx,ry=.535,.575; w_=near(cx-1,cx+1,cy-1,cy+1); a,b=np.abs(XX[w_]-cx)-rx,np.abs(YY[w_]-cy)-ry; rc=.12; j,k,l=nr.uniform(-1,1,3)
        sd=np.hypot(np.maximum(a+rc,0),np.maximum(b+rc,0))+np.minimum(np.maximum(a+rc,b+rc),0)-rc; q=ss(.045,-.05,sd)
        h[w_]=h[w_]*(1-ss(.12,.02,sd))+(q*(.135+.012*j+.03*k*(X[w_]-cx)+.03*l*(Y[w_]-cy))+(n2[w_]*.004+n1[w_]*.006))*ss(.12,.02,sd)-.05*np.exp(-((sd+.14)/.022)**2)
        gap[w_]=np.where(sd<.06,np.abs(sd),gap[w_]); pale[w_]=np.maximum(pale[w_],q)
        f=-.21; dent(cx+f,cy+.05,.085,.17,.05); dent(cx+f,cy-.22,.070,.075,.045)                                   # a foot
        g=.21; dent(cx+g,cy-.09,.115,.105,.05); [dent(cx+g+.16*math.sin(a_),cy-.05+.21*math.cos(a_),.042,.058,.045) for a_ in (-.95,-.32,.32,.95)]     # and a paw
low=nd.gaussian_filter(fbm(5,3,21),4); low-=1.4*np.exp(-((Y-(ya+yb)/2)/2.2)**2)*(np.abs(X)<15); level=.050+.075*ss(.2,1.3,low); level[low<.18]=-9; level[(np.abs(X)>16.3)|(Y>NY-.3)]=-9
wet=ss(-.004,.006,level-h); h=np.maximum(h,level)
grit=np.maximum(ss(.4,1.5,fbm(8,6,31)),gone*.95)
for n,x,y in trees:      # the floor round what fell is all broken small
    r=dict(ru_heap=2.9,ru_block=1.6,ru_slab=2.4,ru_wallfall=2.5,ru_drums=2.2,ru_rubble=1.3).get(n,0)
    if r: w_=near(x-2*r,x+2*r,y-2*r,y+2*r); grit[w_]=np.maximum(grit[w_],np.exp(-(((X[w_]-x)/r)**2+((Y[w_]-y)/r/1.2)**2)**2)*np.clip(.6+.35*n2[w_],0,1))
mossm=np.clip(ss(.07,.0,gap)*ss(-.6,.6,fbm(9,5,9))+ss(.45,1.5,fbm(6,7,12)),0,1)*(1-wet)*(1-.7*pale)*.8
h+=mossm*(.02+.016*np.abs(n2))*.9
tone=(1+T[idx,1]*.13)[...,None]; col=np.stack([.168+.022*n1+.02*n2,.212+.022*n1+.02*n2,.190+.018*n1+.018*n2],-1)*tone
col=col*(1-pale[...,None])+np.stack([.285+.02*n1+.02*n2,.315+.02*n1+.02*n2,.27+.018*n1+.018*n2],-1)*pale[...,None]
col=col*(1-ss(.05,.0,gap)[...,None]*.75); col=col*(1-.35*grit[...,None])+np.array([.10,.085,.06])*.35*grit[...,None]
g_=np.stack([.066+.022*n2,.118+.032*n2,.042+.01*n2],-1); col=col*(1-mossm[...,None])+g_*mossm[...,None]; col=col*(1-.62*wet[...,None]); col=np.clip(col,.006,1)
i=np.arange(nx*ny).reshape(ny,nx); fl=np_mesh(np.stack([X,Y,h-.06],-1).reshape(-1,3),np.stack([i[:-1,:-1],i[1:,:-1],i[1:,1:],i[:-1,1:]],-1).reshape(-1,4),None)
for nm,d in (('col',col),('wet',np.repeat(wet[...,None],3,2))): fl.data.color_attributes.new(nm,'FLOAT_COLOR','POINT').data.foreach_set('color',np.concatenate([d,np.ones((ny,nx,1))],-1).astype('f').ravel())
fl.data.materials.append(rich('000000','000000',None,attr='col',wet='wet',scale=1.5,bump=.35,rough=.7,dirt=.5))
hz=lambda x,y: float(h[min(max(int((YT-y)/px),0),ny-1),min(max(int((x+W/2)/px),0),nx-1)])-.06
print('FLOOR',round(time.time()-T0),flush=True)
# ---- what lies on it
def clear(x,y,r=0): return WX+r<x<EX-r and SY+r<y<NY-r
def pebbles(cx_,cy_,sx,sy,n,lo=.03,hi=.12):
    for _ in range(n):
        x,y,q=rng.gauss(cx_,sx),rng.gauss(cy_,sy),rng.uniform(lo,hi)*rng.random()**.5
        if clear(x,y,.1): hewn((x,y,hz(x,y)+q*.35),(q,q*rng.uniform(.6,1),q*.6),rng.choice((ST,DK,PA)),(rng.random(),rng.random(),rng.random()*6),n=3)
def tumbled(x,y,z,a,b,c,tilt=.22,m=None): hewn((x,y,z),(a,b,c),m or rng.choice((ST,ST,PA,DK)),(rng.gauss(0,tilt),rng.gauss(0,tilt),rng.random()*3),chip=.10)
def heap(x,y):              # a great mound of tumbled blocks, highest at the back
    for lift,n,rx,ry in ((.36,11,1.55,1.9),(1.02,7,1.05,1.2),(1.66,4,.62,.7),(2.2,1,.1,.1)):
        for k in range(n):
            a=k*6.283/n+rng.uniform(-.3,.3); q=rng.uniform(.62,1.) if n>1 else 0; b_=rng.uniform(.42,.74)
            tumbled(x+math.cos(a)*rx*q,y+.35*(lift>.5)+math.sin(a)*ry*q,lift+rng.uniform(-.08,.08),b_,b_*rng.uniform(.6,.9),rng.uniform(.28,.42))
    pebbles(x,y,1.3,1.6,46,.05,.19)
def block(x,y):             # one whole squared stone, and what broke off it
    hewn((x,y+.1,.52),(.86,.74,.56),PA if rng.random()<.5 else ST,(rng.gauss(0,.05),rng.gauss(0,.06),rng.uniform(-.35,.35)),chip=.09)
    for _ in range(3): a=rng.random()*6.28; tumbled(x+math.cos(a)*1.05,y+math.sin(a)*1.2,.16,.24,.19,.15,.4)
    pebbles(x,y-.5,.8,.8,20,.04,.13)
def rubble(x,y):
    for _ in range(5): tumbled(x+rng.gauss(0,.35),y+rng.gauss(0,.42),.17+.1*rng.random(),rng.uniform(.2,.38),rng.uniform(.17,.28),rng.uniform(.13,.22),.35)
    pebbles(x,y,.6,.7,18,.04,.13)
def drums(x,y):             # a column down, come apart into its drums
    for k,(dx,dy,t,l) in enumerate(((-1.05,.35,8,.82),(.05,.0,-6,.80),(1.12,-.45,-24,.72))):
        M=Matrix.Rotation(math.radians(t),4,'Z')@Matrix.Rotation(math.radians(90),4,'Y')
        lathe((x+dx-l/2*math.cos(math.radians(t)),y+dy-l/2*math.sin(math.radians(t)),.42),l,lambda z,a:.44-.035*np.abs(np.sin(a*9))**.6*ss(.02,.05,z)*ss(.98,.95,z)-.44*(ss(.012,.0,z)+ss(.988,1.,z)),PA if k==1 else ST,nz=70,na=140,M=M)
    hewn((x+1.75,y-1.05,.33),(.5,.5,.17),PA,(.35,.1,.6),chip=.10); pebbles(x,y,1.2,.9,30,.04,.15)
def fallen_vault(x,y):      # a coffered square of the vault, face up, one end propped on a block
    M=Matrix.Translation((x,y,.62))@Euler((-.10,.20,.16)).to_matrix().to_4x4()
    def cut(c,hs,m): o=hewn(c,hs,m,chip=.06); o.matrix_world=M
    cut((0,0,-.06),(1.52,1.66,.13),DK)
    for u in (-1.42,-.48,.48,1.42): cut((u,0,.13),(.17,1.72,.13),PA)
    for v in (-1.58,-.53,.53,1.58): cut((0,v,.14),(1.55,.17,.13),ST)
    for u in (-.95,0,.95):
        for v in (-1.05,0,1.05): o=lathe((u,v,.06),.09,lambda t,a:.23*(1-t**2)*(1+.18*np.cos(a*6)),PA,nz=20,na=48); o.matrix_world=M
    tumbled(x-1.0,y+.5,.32,.6,.5,.34,.1); tumbled(x-1.6,y-1.1,.2,.36,.3,.2); pebbles(x,y-.6,1.5,1.4,44,.04,.15)
def wallfall(x,y):          # a length of wall lying on its back, still in its courses
    M=Matrix.Translation((x,y,.32))@Euler((.05,-.05,-.12)).to_matrix().to_4x4(); v=-1.5
    while v<1.5:
        d=rng.uniform(.46,.62); u=-1.62+rng.uniform(0,.35)
        while u<1.55:
            w=rng.uniform(.55,1.1); w=min(w,1.75-u)
            if w>.2 and not (abs(u)>1.0 and abs(v)>1.1 and rng.random()<.6): o=hewn((u+w/2,v+d/2,rng.uniform(-.03,.05)+(.14 if rng.random()<.12 else 0)),(w/2-.015,d/2-.015,.27),rng.choice((ST,ST,DK,PA))); o.matrix_world=M
            u+=w
        v+=d
    pebbles(x,y,1.6,1.5,46,.04,.16)
for x,y in of('ru_heap'): heap(x,y)
for x,y in of('ru_block'): block(x,y)
for x,y in of('ru_rubble'): rubble(x,y)
for x,y in of('ru_drums'): drums(x,y)
for x,y in of('ru_slab'): fallen_vault(x,y)
for x,y in of('ru_wallfall'): wallfall(x,y)
pebbles(0,-2,12,9,420,.02,.085)
for _ in range(64):         # along the foot of every wall, what has crumbled off it
    k=rng.random(); x,y=(rng.uniform(WX,EX),SY+rng.uniform(.2,1.0)) if k<.4 else (rng.choice((WX+rng.uniform(.2,.9),EX-rng.uniform(.2,.9))),rng.uniform(SY,NY)) if k<.85 else (rng.uniform(WX,GW-1),NY-rng.uniform(.2,.6))
    if DS-.3<y<DN+.3: continue
    q=rng.uniform(.10,.30); tumbled(x,y,q*.6,q,q*rng.uniform(.6,1),q*rng.uniform(.5,.8),.35); pebbles(x,y,.4,.5,6,.03,.09)
sunx,suny=at(1165,452); it=[]
for _ in range(420):
    x,y=(rng.gauss(sunx,2.6),rng.gauss(suny,3.0)) if rng.random()<.6 else (rng.uniform(WX,EX),rng.uniform(SY,NY)); a=rng.random()*6.28
    if clear(x,y,.3): it.append(((x,y,hz(x,y)+.03),(math.cos(a),math.sin(a),rng.uniform(-.1,.3)),(rng.gauss(0,.3),rng.gauss(0,.3),1),rng.uniform(.09,.17)))
leaves(it,DRY)
def fern(x,y,k=9,L=.75):
    it=[]; z=hz(x,y)
    for j in range(k):
        a=j*6.28/k+rng.uniform(-.3,.3); l=L*rng.uniform(.7,1.1); up=rng.uniform(.75,1.2)
        for q in range(2,17):
            t=q/16; rr=l*t*.8; p=Vector((x+math.cos(a)*rr,y+math.sin(a)*rr,z+l*(up*t-.95*t*t))); d=Vector((math.cos(a),math.sin(a),up-1.9*t)).normalized(); sd=Vector((-math.sin(a),math.cos(a),0))
            for s_ in (-1,1): it.append((p,sd*s_+d*.45,Vector((0,0,1)),.24*l*(1-t)**.7+.02))
    leaves(it,FE)
def tuft(x,y,n=16):
    it=[]; z=hz(x,y)
    for _ in range(n): a=rng.random()*6.28; q=rng.random()*.16; it.append(((x+q*math.cos(a),y+q*math.sin(a),z),(math.cos(a)*.35,math.sin(a)*.35,1),(math.cos(a),math.sin(a),.2),rng.uniform(.22,.46)))
    leaves(it,FE)
for x,y in of('vale_fern_a','vale_fern_b','vale_fern_c'): fern(x,y,10)
for x,y in of('vale_grass_a','vale_grass_b','vale_grass_c'): tuft(x,y); tuft(x+.25,y-.2,9)
CAP=rich('b98a55','8d5f35',None,scale=5,bump=.2)
for x,y in of('vale_mushrooms_tan'):
    for _ in range(6): u,v,q=x+rng.gauss(0,.22),y+rng.gauss(0,.22),rng.uniform(.06,.12); prim('cyl',PA,(u,v,q*1.2),s=(q*.3,q*.3,q*1.3),n=12); prim('ball',CAP,(u,v,q*2.4),s=(q,q,q*.6),n=20)
for x,y,k in ((WX+.7,NY-1.2,11),(WX+.8,-6.5,10),(EX-.8,-6.8,10),(EX-.7,NY-3.6,9),(GW-.7,NY-.7,8),(-10.2,SY+.9,9),(2.6,SY+.8,10),(EX-1.2,SY+1.1,11),(WX+1,SY+1.2,10),(at(816,590)[0]+.9,at(816,590)[1]-.3,7),(at(1136,380)[0]-.9,at(1136,380)[1]+.4,8)): fern(x,y,k)
p=next(q for q in SPEC['props'] if q['id']=='gal_roots')['position']; rx_,ry_=at(*p)      # roots breaking through the floor
for k in range(9):
    a=k*.7+rng.uniform(-.2,.2); d=Vector((math.cos(a),math.sin(a)*1.2,0)); q=Vector((rx_,ry_,.05)); pts=[q.copy()]; L=rng.randint(9,15)
    for j in range(L): d=(d+Vector((rng.gauss(0,.22),rng.gauss(0,.22),0))).normalized(); q=q+d*.17; pts.append(Vector((q.x,q.y,.10+.16*math.sin(j*.9+k)*(1-j/L)+.04)))
    rope(BARK,pts,[.15*(1-j/(L+2))+.02 for j in range(L+1)])
print('FALLS',round(time.time()-T0),flush=True)
# ---- the north wall, course on course: pilasters where the plan has them, a way through to the Warren, and two deep niches
pil=[at(x,0)[0] for x in (608,896,1104,1360)]; NICHE=[at(x,0)[0] for x in (744,1008)]; TOP=5.6
def stretch(a,b): courses(a,b,.42,TOP,NY+.42,.42,ST); u=a; 
def footing(a,b):
    while a<b-.05: w=min(rng.uniform(.6,1.0),b-a); hewn((a+w/2,NY+.30,.2),(w/2-.01,.52,.24),PA); a+=w
hewn(((WX+GW)/2-1.2,NY+3.0,3),((GW-WX)/2+1.1,.2,3.4),DK,n=4,chip=0); hewn(((EX+GE)/2+1.2,NY+3.0,3),((EX-GE)/2+1.1,.2,3.4),DK,n=4,chip=0)
cuts=[WX-2.4]+[e for x in NICHE for e in (x-1.12,x+1.12)]+[GW,GE,EX+2.4]
for a,b in zip(cuts[::2],cuts[1::2]): stretch(a,b); footing(a,b)
for k,x in enumerate(pil):
    courses(x-.60,x+.60,.42,TOP,NY-.38,.46,ST); [hewn((x+q,NY-.44,.2),(.34,.56,.24),PA) for q in (-.36,.36)]
    hewn((x,NY-.88,2.35),(.42,.08,.42),PA,chip=.02); bpy.ops.mesh.primitive_torus_add(major_radius=.30,minor_radius=.032,location=(x,NY-.97,2.35),rotation=(math.pi/2,0,0)); bpy.context.object.data.materials.append(PA); bpy.context.object.data.shade_smooth()
    if k%2: prim('ball',PA,(x,NY-.96,2.28),s=(.10,.05,.08)); [prim('ball',PA,(x+.11*math.sin(a),NY-.96,2.31+.155*math.cos(a)),s=(.033,.04,.046)) for a in (-.95,-.32,.32,.95)]
    else: prim('ball',PA,(x,NY-.96,2.26),s=(.078,.05,.082)); [limb(PA,(x+.065*math.sin(a),NY-.97,2.31),(x+.185*math.sin(a),NY-.97,2.31+.185*math.cos(a)),.022,.017) for a in (-1.2,-.4,-.05,.3,.62)]
for x in NICHE:
    courses(x-1.3,x+1.3,0,5.2,NY+1.85,.3,DK); courses(x-1.14,x+1.14,4.2,TOP,NY+.46,.44,ST)
    for k in range(9): a=math.pi*k/8; hewn((x+math.cos(a)*1.20,NY+.30,2.85+math.sin(a)*1.20),(.24,.60,.30),PA if k==4 else ST,(0,math.pi/2-a,0))
    hewn((x,NY+.60,.18),(1.12,.80,.24),PA); hewn((x,NY+.85,.50),(.95,.62,.14),PA)
keeper(NICHE[0]-.42,NY+.86,.62,1.52,math.radians(9),1); critter('wolf',tm((NICHE[0]+.52,NY+.80,.62),math.radians(24),1.5),{'default':PA},'idle',1)
keeper(NICHE[1]-.40,NY+.86,.62,1.52,math.radians(5),4); critter('cat',tm((NICHE[1]+.52,NY+.72,.62),math.radians(24),1.45),{'default':PA},'idle',1)
# the way to the Warren: a thick arch, its passage going back into the dark
for sx,e in ((-1,GW),(1,GE)):
    for y in (NY+.6,NY+1.75,NY+2.8): courses(e+(sx*.55)-.55,e+(sx*.55)+.55,0,TOP if y<NY+1 else 3.4,y,.55,DK if y>NY+1 else ST)
    hewn((e+sx*.32,NY-.10,.24),(.42,.36,.28),PA)
mid,half=(GW+GE)/2,(GE-GW)/2
for k in range(13): a=math.pi*k/12; hewn((mid+math.cos(a)*(half+.20),NY+.20,3.0+math.sin(a)*1.45),(.30,.62,.37),PA if k==6 else ST,(0,math.pi/2-a,0))
courses(mid-half,mid+half,4.75,TOP,NY+.42,.42,ST)
# ---- the carvings, cut deep into panels on the wall
def panel(x,z,w,h_,y=NY-.03):
    hewn((x,y+.02,z),(w,.05,h_),DK,chip=.0)
    for q in (-1,1): hewn((x,y-.08,z+q*h_),(w+.10,.11,.10),PA,chip=.03); hewn((x+q*w,y-.08,z),(.10,.11,h_),PA,chip=.03)
def cut(o,x,z,k,face=0,y=NY-.06): o.matrix_world=Matrix.Translation((x,y,z))@Matrix.Diagonal((1,.30,1,1))@Matrix.Rotation(math.radians(face),4,'Z')@Matrix.Scale(k,4)
SM={k:PA for k in ('skin','hair','top','legs','shoe','eye')}; I=Matrix.Identity(4)
pr=lambda i:next(q for q in SPEC['props'] if q['id']==i)['position']
x=at(*pr('gal_carving_hands'))[0]; panel(x,2.15,1.02,.98)       # rows of carved companions, and places where a hundred hands once touched
for k,(a,q) in enumerate((('fox',.95),('rabbit',.85))): cut(critter(a,I,{'default':PA},'trot' if a=='fox' else 'hop',2),x-.48+k*.98,2.42,.82,90)
for k in range(4): cut(critter(('cat','wolf','cat','wolf')[k],I,{'default':PA},'idle',1),x-.72+k*.48,1.86,.44,90)
for k in range(5): hx,hz_=x-.78+k*.39,1.42+.05*(k%2); prim('ball',PA,(hx,NY-.09,hz_),s=(.075,.045,.08)); [limb(PA,(hx+.05*math.sin(a),NY-.10,hz_+.05),(hx+.14*math.sin(a),NY-.10,hz_+.05+.14*math.cos(a)),.018,.013) for a in (-1.1,-.4,-.05,.3,.6)]
x=at(*pr('gal_carving_rite'))[0]+.06; panel(x,2.1,1.06,.86)       # the Rite of Two: pairs and their companions walking the hall
for row,(z,k) in enumerate(((2.22,.72),(1.36,.72))):
    for j in range(3): cut(person(I,SM,step=.8 if j%2 else -.8),x-.70+j*.62,z,k,90)
    cut(critter(('fox','cat')[row],I,{'default':PA},'trot' if row==0 else 'walk',3),x+.88-.0*row-.12,z,.42,90)
hewn((x,NY-.10,2.16),(1.02,.10,.035),PA,chip=0)
# ---- the fires: two torches, three sconces, each an iron hand out of the wall
FL=[];LT=[]; IRON=rich('3a3f3f','23282a','6a4630',.30,scale=4,bump=.5,rough=.5,metal=.55); COAL=rich('2a1c14','120c08',None)
def torch(x,z=1.62):
    limb(IRON,(x,NY+.05,z+.15),(x,NY-.34,z-.02),.045,.04); hewn((x,NY-.04,z+.15),(.13,.06,.20),IRON,chip=0)
    limb(BARK,(x,NY-.34,z-.42),(x,NY-.40,z+.52),.055,.085); lathe((x,NY-.40,z+.34),.24,lambda t,a:.10+.06*t+.008*np.cos(a*10),IRON,nz=20,na=40)
    prim('ball',COAL,(x,NY-.40,z+.58),s=(.12,.12,.07)); FL.append([x,NY-.40,z+.64,.30,len(LT)]); LT.append(((x,NY-.62,z+1.0),90,.10))
def sconce(x,z=1.72):
    hewn((x,NY-.05,z-.02),(.15,.06,.30),IRON,chip=0); pts=[Vector((x,NY-.08,z-.18)),Vector((x,NY-.26,z-.24)),Vector((x,NY-.40,z-.12)),Vector((x,NY-.40,z+.02))]; rope(IRON,pts,[.04]*4)
    lathe((x,NY-.40,z),.26,lambda t,a:.06+.19*np.sqrt(t)+.012*np.cos(a*8)*(t>.75)-.10*(t>.985),IRON,nz=36,na=64); prim('ball',COAL,(x,NY-.40,z+.23),s=(.17,.17,.05))
    FL.append([x,NY-.40,z+.26,.26,len(LT)]); LT.append(((x,NY-.62,z+.62),90,.10))
for i in ('gal_torch_a','gal_torch_b'): torch(at(*pr(i))[0])
sc={q['id']:q for q in SPEC['ru_life']['sconces']}; SCONCES=['ru_sc_gal_sw','ru_sc_gal_n','ru_sc_gal_ne']
for i in SCONCES: sconce(at(*sc[i]['at'])[0])
x=at(*pr('gal_carving_rite'))[0]; LT.append(((x-.25,NY-1.5,2.3),50,.25))       # the glow on the Rite, once it has been walked
print('WALL',round(time.time()-T0),flush=True)
# ---- the west and east walls, low and broken down by their doors, and a low one across the front
def side(sx,y0,y1,hs):
    e=WX if sx<0 else EX; y=y0; n=max(1,round((y1-y0)/1.9)); d=(y1-y0)/n
    for k in range(n):
        h_=np.interp((k+.5)/n,(0,1),hs)+rng.uniform(-.12,.12)
        for q in range(2): hewn((e+sx*(.56+1.12*q),y+d*(k+.5),h_/2-.1),(.57,d/2-.015,h_/2+.1),DK if q else ST,n=9)
        hewn((e+sx*rng.uniform(.5,1.4),y+d*(k+.5)+rng.uniform(-.2,.2),h_+.10),(rng.uniform(.4,.7),rng.uniform(.35,.7),.16),rng.choice((ST,PA)),(rng.gauss(0,.08),rng.gauss(0,.08),rng.gauss(0,.2)))
for sx in (-1,1):
    side(sx,DN,NY+1,(1.0,3.6)); side(sx,SY-.9,DS,(.75,.95)); e=WX if sx<0 else EX
    for y in (DN+.30,DS-.30): hewn((e+sx*.45,y,.70 if y<0 else .82),(.52,.34,.86 if y<0 else .98),PA)      # the doors' jambs
    for k in range(3): tumbled(e-sx*rng.uniform(.4,1.2),(DN if k%2 else DS)+rng.uniform(-.9,.9)+(1.1 if k%2 else -1.1),.16,.3,.24,.18)
x=WX
while x<EX: w=rng.uniform(.5,1.05); hewn((x+w,SY-.62,.10+rng.uniform(-.10,.14)),(w,.62,.34),ST); x+=2*w
# ---- the colonnade
cols=of('ru_pillar'); front=sorted(q for q in cols if q[1]<0)
for k,(x,y) in enumerate(sorted(q for q in cols if q[1]>0)): pillar(x,y,seed=k+1,bite=(.05,0,.03,.0,.04)[k])
for k,(x,y) in enumerate(front):
    if k%2==0: pillar(x,y,seed=k+6,bite=(.03,0,.05,0,.02)[k]); continue
    H_,sd=(1.5,8) if k==1 else (.95,9)       # two of the near ones have long since broken off
    def rad(z,a):
        nn=np.vectorize(lambda t:N.noise((math.cos(t)*1.5+sd,math.sin(t)*1.5,sd)))(a[0]); r=.40-.05*z-.03*np.abs(np.sin(a*9))**.6*(z>.14)+.10*np.exp(-((z-.07)/.05)**4); return r*np.clip((1-z)/(.05+.12*np.abs(nn))[None,:],0,1)**.35
    lathe((x,y,.28),H_,rad,ST,nz=150,na=180); hewn((x,y,.14),(.66,.66,.22),PA)
# ---- ivy down the wall and round two pillars
it=[]
for x in pil:
    for _ in range(5): ivy(it,(x+rng.uniform(-.55,.55),NY-.86,5.5),(rng.uniform(-.2,.2),0,-1),rng.randint(8,26))
for x in [WX+.3,at(650,0)[0],at(850,0)[0],at(1060,0)[0],at(1290,0)[0],at(1430,0)[0]]+NICHE:
    for _ in range(3): ivy(it,(x+rng.uniform(-.7,.7),NY-.06,5.5),(0,0,-1),rng.randint(4,15))
for (x,y),n in ((sorted(cols)[0],70),(at(1296,380),58),(front[2],48)):
    for k in range(n): a=k*.21; q=.44; it.append(((x+q*math.cos(a),y+q*math.sin(a),.4+k*.036),(-math.sin(a),math.cos(a),rng.uniform(-.6,.2)),(math.cos(a),math.sin(a),.4),.19*rng.uniform(.7,1.2)))
for sx in (-1,1):             # and over the tops of the low walls
    e=WX if sx<0 else EX
    for _ in range(26):
        y=rng.uniform(SY,NY-1); 
        if DS-.6<y<DN+.6: continue
        hh=(np.interp(y,(DN,NY+1),(1.0,3.6)) if y>0 else .85)+.22; x=e+sx*rng.uniform(.0,1.2)
        for _ in range(26): it.append(((x+rng.gauss(0,.35),y+rng.gauss(0,.55),hh+rng.uniform(-.05,.12)),(rng.gauss(0,1),rng.gauss(0,1),-.2),(rng.gauss(0,.4),rng.gauss(0,.4)-.2,1),.19*rng.uniform(.6,1.25)))
for _ in range(16):
    x=rng.uniform(WX,EX)
    for _ in range(30): it.append(((x+rng.gauss(0,.6),SY-.55+rng.gauss(0,.3),.52+rng.uniform(-.05,.15)),(rng.gauss(0,1),rng.gauss(0,1),-.2),(rng.gauss(0,.4),rng.gauss(0,.4)-.2,1),.19*rng.uniform(.6,1.25)))
leaves(it,IV)
# ---- one shaft of grey day where the vault came down, cut up by what is left of it
A=Vector((sunx+9.5,suny+15,20)); B=Vector((sunx,suny,0)); ax=(B-A).normalized(); sx_=ax.cross(Vector((0,0,1))).normalized(); sy_=sx_.cross(ax); hid=[]
for i in range(42):
    a=(i*6.283/18+rng.uniform(-.1,.1)) if i<18 else rng.uniform(0,6.28); q=A.lerp(B,.52); r=2.9+(.45 if i<18 else -.35); p=q+sx_*math.cos(a)*r+sy_*math.sin(a)*r; e=(q-p).normalized()
    if i<18: hid.append(prim('box',DK,p+e*rng.uniform(-.1,.45),(rng.random()*3,)*3,(rng.uniform(.95,1.35),rng.uniform(.8,1.2),.5)))
    else:
        d=(e+sx_*rng.uniform(-.6,.6)+sy_*rng.uniform(-.6,.6)).normalized(); pts=[p]; lv=[]
        for j in range(12):
            pts.append(pts[-1]+d*.24); d=(d+sx_*rng.gauss(0,.25)+sy_*rng.gauss(0,.25)).normalized()
            for _ in range(3): lv.append((pts[-1]+sx_*rng.gauss(0,.13)+sy_*rng.gauss(0,.13),sx_*rng.gauss(0,1)+sy_*rng.gauss(0,1),ax+sx_*rng.gauss(0,.4),rng.uniform(.13,.24)))
        hid+=[rope(BARK,pts,[.05*(1-j/16) for j in range(13)]),leaves(lv,IV)]
for o in hid: o.visible_camera=False
DAY=[light(A,'ffffff',74000,.12,'SPOT',ax.to_track_quat('-Z','Y').to_euler(),spot_size=.40,spot_blend=.05)]
SKY=[light((-9,-16,14),'ffffff',900,7,'AREA',(Vector((0,2,0))-Vector((-9,-16,14))).to_track_quat('-Z','Y').to_euler())]
GROUPS=[('day',DAY,0),('sky',SKY,1.0)]+[(n,[light(p,'ffffff',e,r)],0) for n,(p,e,r) in zip(['gal_torch_a','gal_torch_b']+SCONCES+['rite'],LT)]
ONLY=[a[5:].split(',') for a in sys.argv if a.startswith('only=')]; TAG='_'+ONLY[0][0] if ONLY else ''
world('ffffff',0); bg=bpy.context.scene.world.node_tree.nodes['Background']
vl=bpy.context.view_layer; vl.use_pass_normal=vl.use_pass_position=vl.use_pass_diffuse_color=True
cam(BACK*50,(E_,0,0),ortho=max(UX,UV)); s.render.use_persistent_data=True; print('BUILT',round(time.time()-T0),flush=True)
if 'light' not in sys.argv and not ONLY:
    s.cycles.use_denoising=False; s.cycles.max_bounces=0; s.cycles.samples=12 if FULL else 6; g=exr(OUT+'/geo'); p=g('Position','XYZ'); a=g('Combined','A')[...,0]
    np.savez_compressed(OUT+'/geo.npz',albedo=g('Diffuse Color','RGB').astype('f'),normal=to_cam(g('Normal','XYZ')).astype('f'),pos=p.astype('f'),alpha=a.astype('f'),wet=wet.astype('f'),floor=np.array([W,H,YT])); print('GEO',round(time.time()-T0),flush=True)
FM_=(38.,34.); posts=[[x,y,.42,3.9] for x,y in cols if (x,y) not in (front[1],front[3])]+[[*front[1],.40,1.7],[*front[3],.40,1.15]]
if not ONLY: json.dump(dict(view=VIEW,room=ROOM,unit=28,texel=TEX,lean=47,sun=list(-ax),flames=FL,posts=posts,floor=[*FM_,NY+2.0],shaft=[sunx,suny],lights=[dict(name=n,pos=list(l[0].location)) for n,l,_ in GROUPS]),open(OUT+'/room.json','w'))
if 'geo' in sys.argv: sys.exit()
for m in bpy.data.materials:                   # the same stones, all of one pale grey, to catch each light (and nothing finer than a texel)
    if not m.node_tree: continue
    for q in m.node_tree.nodes:
        if q.type=='TEX_NOISE': q.inputs['Detail'].default_value=min(q.inputs['Detail'].default_value,5)
    if 'Principled BSDF' in m.node_tree.nodes:
        p=m.node_tree.nodes['Principled BSDF']; t=m.node_tree
        for k,v in (('Base Color',(.6,.6,.6,1)),('Roughness',1.),('Metallic',0.),('Subsurface Weight',0.)):
            for l in list(p.inputs[k].links): t.links.remove(l)
            p.inputs[k].default_value=v
if FULL: s.render.resolution_x//=2; s.render.resolution_y//=2       # (light is soft: half as fine will do)
s.cycles.use_denoising=True; s.cycles.max_bounces=2; s.cycles.use_adaptive_sampling=True; s.cycles.adaptive_threshold=.04; s.cycles.adaptive_min_samples=8; s.cycles.samples=32 if FULL else 10
ALL=[l for _,q,_ in GROUPS for l in q]; o={}
def each(tag):
    for n,q,w in GROUPS:
        if ONLY and n not in ONLY[0]: continue
        for l in ALL: l.hide_render=l not in q
        bg.inputs[1].default_value=.09*w; o[tag+n]=exr(OUT+'/l'+TAG)('Combined','RGB').mean(-1).astype('f')/.6; print('LIGHT',tag+n,round(time.time()-T0),flush=True)
each('room_')
if CROP: np.savez_compressed(OUT+f'/light{TAG}.npz',**o); sys.exit()
# the light that reaches someone standing on the floor, looked down on from above: what lights the figures. 10 texels a unit.
for q in bpy.data.objects:
    if q.type in ('MESH','CURVE') and q is not fl: q.visible_camera=False
s.render.resolution_x,s.render.resolution_y=int(FM_[0]*10),int(FM_[1]*10); cam((0,NY+2.0-FM_[1]/2,50),(0,0,0),ortho=max(FM_)); each('floor_')
np.savez_compressed(OUT+f'/light{TAG}.npz',**o); print('BAKED',round(time.time()-T0))
