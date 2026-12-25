"""A draft of the whole Bazaar to look at (plan.py says where things stand): the trial lane's own shops, moved to their places, with quick
stand-ins for the ones it hasn't got. Usage: python plan_model.py <out dir>, then plan_draw.py. Draft quality: nothing here ships."""
import sys,os
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from kit import *
import plan as P
from plan import TERRACES,SHOPS,STAIRS,THINGS,UP,col
OUT=sys.argv[1]; TX=float(os.environ.get('TX','2')); s=start(1,1); g=random.Random(5); FY=2.75; w4=4.25
src=open(os.path.join(os.path.dirname(os.path.abspath(__file__)),'lane.py')).read()
cut=lambda a,b:src[src.index(a):src.index(b)]
_at=at
def at(objs,M): return _at([o for q in objs for o in(q if isinstance(q,list) else [q])],M)
ns=dict(globals()); seen=set()
def move(x,t,y=0,z=0):      # everything made since last time goes to its terrace
    bpy.context.view_layer.update(); T=Matrix.Translation((x,UP[0]*t+y,UP[1]*t+z))
    for o in list(bpy.data.objects):
        if o.name in seen: continue
        seen.add(o.name)
        if o.parent is None: o.matrix_world=T@o.matrix_world
RG=[('9c2f35','f0c98a','2a5a78','e8a62e'),('27597a','f3e0b0','9c2f35','e8a62e'),('c9772c','f6e6c4','6b2f45','2f9a98'),('3f6f4a','f3dfa8','a83a3a','f0c98a')]
BR=lambda:M_('c9943a','metal'); TI=['1f5f9a','2f9a98','f3e6c4','e8a62e']
ns.update(RG=RG,BR=BR,TI=TI)
# ---- floors, with a hole where a flight comes up
pal=['ecd0a6','e6c698','efd7b0','e2bf90']
def flags(x0,x1,y0,y1,holes=()):
    xs=[x0]+[v for h in sorted(holes) for v in h[:2]]+[x1]; [box(M_('d9b48c','stone'),(a+b)/2,(y0+y1)/2,-.2,b-a,y1-y0,.04,b=0) for a,b in zip(xs[::2],xs[1::2])]; [box(M_('d9b48c','stone'),(a+b)/2,(d+y1)/2,-.2,b-a,y1-d,.04,b=0) for a,b,_,d in holes]; y=y1
    while y>y0+.05:
        h=min(g.uniform(.6,.85),y-y0); x=x0
        while x<x1-.05:
            w=min(g.uniform(.8,1.6),x1-x)
            for a,b,c,d in holes:
                if y-h/2<d and y-h/2>c:
                    if a<=x<b-.01: x=b; w=min(w,x1-x)
                    elif x<a<x+w: w=a-x
            if x>=x1-.05: break
            box(M_(g.choice(pal),'stone'),x+w/2,y-h/2,-.14,w-.035,h-.035,.14,b=0); x+=w
        y-=h
STEP=lambda t,c:(col(c)-P.SW,col(c)+P.SW,-9.,P.HEAD-UP[0])
for t,T in enumerate(TERRACES):
    x0=col(T['cols'][0])-w4/2; x1=col(T['cols'][1])+w4/2; so=T['south']; flags(x0,x1,so-.3,FY,[STEP(a,c) for a,c in STAIRS if a==t-1]); move(0,t)
for x0,y0,x1,y1 in P.ALLEY: flags(x0,x1,y0,y1); move(0,1)
# ---- the arcades
COLS=['f0cf9a','e3a06c','f3dcae','d98b6a','eebf86','e3a06c','f0cf9a','d98b6a','eebf86']; have={(t,c):n for t,c,n,_ in SHOPS}
ar=cut("for bi,(cx,w,col,top) in enumerate(BAY):","\nbpy.context.view_layer.update()\nfor o in").replace("box(M_('e8c79a','stone'),cx,7.9,top-.1,w+.06,10.4,.1,b=.01)","pass")
flat=ar[:ar.index("    # roof with")]
INS=['4b5a7a','6b4668','7a4450','4b5a7a','5a4f6e','7a4450','6b4a3f','4f4a78']; ar=ar.replace("][bi]","][bi%8]")
for t,T in enumerate(TERRACES):
    top=4.4 if t<2 else 4.55
    for c in range(T['cols'][0],T['cols'][1]+1):
        X=col(c); k=COLS[(c+2*t)%9]
        if (t,c) in have or (t,c)==P.ARCH:
            n=dict(ns,W=w4,BW=w4,HW=1.66,FY=FY,BAY=[(X,w4,k,top)]); body=ar if t==2 else flat+ar[ar.index("    # inside"):]
            exec("W=lambda c:M_(c,'wood')\n"+body,n)
        elif (t,c) in STAIRS:
            m=M_(k,'stone'); hw=P.SW
            for q in(-1,1): pw=(w4-2*hw)/2; box(m,X+q*(hw+pw/2),FY,0,pw,.36,top,b=.01); box(m,X+q*(hw+.12),4.2,0,.24,2.9,top,b=0); hung(X+q*(hw+pw/2+.05),FY-.3,3.0,.55,1.6,RG[(c+q)%4])
            n_=18; y0=P.FOOT; y1=P.HEAD
            for i in range(n_): h=(i+1)*UP[1]/n_; y=y0+(y1-y0)*i/n_; box(M_('f3dfb6' if i%2 else 'e6c698','stone'),X,(y+y1)/2,0,2*hw,y1-y,h,b=0); box(C(TI[[0,1][i%2]]),X,y-.012,h-.17,2*hw,.02,.12,b=0)
            for q in(-1,1): limb(BR(),(X+q*hw,y0,.95),(X+q*hw,FY-.2,1.0+(FY-y0)*UP[1]/(y1-y0)),.05,.05); limb(BR(),(X+q*hw,y0,0),(X+q*hw,y0,.95),.06,.06)
        else:               # a plain wall
            box(M_(k,'stone'),X,FY,0,w4,.36,top,b=.01); hung(X-.9,FY-.3,2.9,.8,1.9,RG[c%4]); hung(X+.9,FY-.3,2.9,.8,1.9,RG[(c+1)%4])
    move(0,t)
    LC=['ffc95e','ff8a5a','7fe0d0','ffd98a','e79aff','8fb8ff']
    for c in range(T['cols'][0],T['cols'][1]+1): strung((col(c)-w4/2,2.35,4.0),(col(c)+w4/2,2.35,4.0),.22,5,lambda p,j:moon(p.x,p.y,p.z-.20,LC[(j*3+c)%6],j%4,.10,.06))
    move(0,t)
# ---- the trial's shops
D=dict(ns,CX=[0.]*8,N=8,W=lambda c:M_(c,'wood'),FY=FY,g=random.Random(3)); n0=set(o.name for o in bpy.data.objects)
MARK=['# 0 the potter','# 1 spices','# 2 lamps','# 3 rugs','# 4 rods','# 5 the tailor','# 6 the baker','# 7 the maker','# between the shops']
TO=['Potter','Tea and spice','Lamp maker','Weaver','Rods and nets','Tailor','Baker','Music maker']; AT={n:(t,c) for t,c,n,_ in SHOPS}
exec(cut('def counter(','def bench('),D)
exec(cut('def bench(','# 0 the potter'),D)
for i,n in enumerate(TO): exec(cut(MARK[i],MARK[i+1]),D); t,c=AT[n]; move(col(c),t)
counter,shelves,drape,LCs=D['counter'],D['shelves'],D['drape'],D['LC']
# ---- and the rest, roughly
def crate(x,y,cs,h=.38): box(W('b57a45'),x,y,0,.66,.55,h); [ball(C(cs[j%len(cs)]),x-.2+.2*(j%3),y-.12+.2*(j//3),h+.05,.12) for j in range(6)]
def fish(x,y,z,c,s_=1): ball(C(c),x,y,z,.17*s_,(1.5,.6,.55)); prim('box',C(c),(x+.27*s_,y,z),(0,math.pi/4,0),(.08*s_,.02,.08*s_),smooth=False)
def leaf(x,y,z,r,n=9,c=('5f9a4a','4c8542','74ad54')): [ball(C(c[j%3]),x+r*math.cos(j*2.4)*.8,y+r*.6*math.sin(j*2.4),z+.10*(j%3),r*.62,n=12) for j in range(n)]
def fishmonger():
    counter(0,'2f7f86','f6e6c4'); drape(0,'1f5f9a','e8b23a'); shelves(0,(.95,)); [fish(-1.1+.55*k,2.3,.86,['8fb8c8','f0912a','d9d2c4','e8a62e','7fa0c8'][k],1) for k in range(5)]
    [ (rope(F('d9c39a'),[(-1.2+.6*k,2.6,2.6),(-1.2+.6*k,2.6,2.2)],[.012,.012]),fish(-1.2+.6*k,2.6,2.05,['f0912a','8fb8c8','d8703a','a9c4a0','8fb8c8'][k],.9)) for k in range(5)]
    [turn(W('9a6236'),x,1.45,0,[(.30,0),(.36,.3),(.32,.6)]) for x in(-1.4,1.4)]; [fish(x+.1*(j%2),1.35+.12*j,.66+.04*j,['8fb8c8','d9d2c4'][j%2],.8) for x in(-1.45,1.35) for j in range(3)]; crate(0,1.5,['8fb8c8','d9d2c4'],.3)
def tinker():
    counter(0,'8f2540','f0c94a'); shelves(0); [cyl(BR() if k%2 else M_('8a94a0','metal'),-1.25+.42*k,4.45,1.01,.13,.24+.08*(k%3),.8) for k in range(7)]; [cyl(BR(),-1.2+.5*k,4.45,1.56,.15,.1) for k in range(6)]
    for k in range(6): limb(W('8a5a34'),(-1.25+.5*k,3.1,1.75),(-1.25+.5*k,3.1,2.45),.03,.03); box(M_('8a94a0','metal'),-1.25+.5*k,3.1,1.6,[.3,.12,.24][k%3],.06,[.16,.3,.22][k%3])
    moon(-.9,2.35,.98,'ffc95e',1,.18,.1); limb(W('8a5a34'),(-.2,2.2,.8),(.5,2.4,.82),.04,.04); box(M_('8a94a0','metal'),.55,2.4,.76,.2,.3,.08); [cyl(BR(),.9+.2*k,2.3,.75,.08,.06+.05*k) for k in range(3)]
    cyl(M_('4a4f58','metal'),-1.4,1.5,0,.28,.45,.8); box(M_('4a4f58','metal'),-1.4,1.5,.45,.75,.34,.2); [box(M_('8a94a0','metal'),1.0+.2*k,1.5+.1*k,0,.12,.1,.9+.1*k) for k in range(3)]
def carpenter():
    counter(0,'3f6f4a','f0c94a'); shelves(0,(.95,)); [box(W(['c79a55','9a6236','d8a860'][k%3]),-1.3+.3*k,4.2,.2,.2,.1,1.9+.2*(k%3)) for k in range(4)]; [box(W('c79a55'),.6+.5*k,4.4,1.01,.36,.3,.4) for k in range(2)]
    box(W('c79a55'),-.8,2.33,.75,.6,.36,.26); prim('box',C('b8352a'),(-.8,2.33,1.08),(0,math.pi/4,0),(.2,.2,.2),smooth=False); box(W('d8a860'),.2,2.33,.75,.7,.12,.06); [limb(W('d8a860'),(1.+.2*k,2.33,.75),(1.+.2*k,2.33,1.1),.03,.05) for k in range(2)]
    for x,cu in((-1.3,'b8352a'),(1.2,'1f5f9a')): box(W('b57a45'),x,1.5,.35,.6,.5,.08); box(F(cu),x,1.5,.43,.5,.42,.06); box(W('b57a45'),x,1.74,.35,.6,.07,.75); [box(W('8a5a34'),x+a*.25,1.5+b*.2,0,.07,.07,.35) for a in(-1,1) for b in(-1,1)]
    cyl(W('d8a860'),0,1.5,.40,.42,.06); cyl(W('8a5a34'),0,1.5,0,.09,.4)
def glass():
    counter(0,'1f5f9a','f3e0b0'); shelves(0); GC=['7fe0d0','8fb8ff','e79aff','ffb04a','ff7f9a','a8e08a']
    [bottle(-1.3+.33*k,4.45,zz,GC[(k*2+r)%6],.3+.12*(k%3),.11) for r,zz in enumerate((1.01,1.56)) for k in range(9)]
    for k in range(3): [prim('box',M_(GC[(k+a*2+b)%6],'glass'),(-1+k+a*.17,3.1,2.05+b*.17),(0,0,0),(.08,.02,.08),smooth=False) for a in(-1,0,1) for b in(-1,0,1)]
    [turn(M_(GC[k],'glass'),-1.1+.55*k,2.33,.75,[(.10,0),(.17,.12),(.15,.24),(.08,.32),(.11,.37)]) for k in range(5)]; box(M_('8fd0e0','glass'),0,1.5,.3,1.0,.5,.6); box(W('8a5a34'),0,1.5,0,1.1,.6,.3); fish(-.1,1.22,.6,'f0912a',.8)
    [turn(M_(GC[(k*2)%6],'glass'),x,1.5,0,[(.2,0),(.33,.3),(.28,.6),(.12,.8),(.16,.95)]) for k,x in enumerate((-1.4,1.4))]
def hat(x,y,z,k):
    c=['e8a62e','b8352a','2f9a98','8a5a9a','3f6f4a','f3e6c4'][k%6]
    if k%3==0: cyl(F(c),x,y,z,.26,.03); ball(F(c),x,y,z+.05,.16,(1,1,.9))
    elif k%3==1: cyl(F(c),x,y,z,.16,.24,.8)
    else: ball(F(c),x,y,z+.1,.2,(1.05,1,.7)); ball(BR(),x,y-.18,z+.12,.035)
def hatter():
    counter(0,'8a5a9a','f6e6c4'); shelves(0); drape(0,'2f7f86','e8b23a'); [hat(-1.25+.5*k,4.42,zz+.02,k+r*2) for r,zz in enumerate((1.01,1.56)) for k in range(6)]; [(cyl(W('c9a06a'),-1.+.65*k,2.33,.75,.05,.2),hat(-1.+.65*k,2.33,.96,k+3)) for k in range(4)]
    for x,k in((-1.45,0),(-.85,4),(.95,2),(1.5,3)): limb(W('8a5a34'),(x,1.5,0),(x,1.5,.85+.2*(k%2)),.04,.035); cyl(W('8a5a34'),x,1.5,0,.17,.05); hat(x,1.5,.88+.2*(k%2),k)
def toys():
    counter(0,'e8a62e','b8352a'); shelves(0); TC=['b8352a','2f9a98','e8a62e','8a5a9a','1f5f9a']
    [ (ball(F(TC[(k+r)%5]),-1.25+.42*k,4.45,zz+.15,.14) if (k+r)%2 else at([ball(F('c9a06a'),0,0,.13,.13),ball(F('c9a06a'),0,-.03,.33,.11),ball(F('c9a06a'),-.09,0,.43,.05),ball(F('c9a06a'),.09,0,.43,.05)],tm((-1.25+.42*k,4.42,zz)))) for r,zz in enumerate((1.01,1.56)) for k in range(7)]
    for k in range(3): x=-1.+k; prim('box',F(TC[k]),(x,3.1,2.2),(0,math.pi/4,0),(.22,.015,.22),smooth=False); rope(F('f3e6c4'),[(x,3.1,1.95),(x+.08,3.1,1.7),(x-.02,3.1,1.5)],[.015]*3)
    [ball(F(TC[k]),-1.1+.35*k,2.33,.89,.14) for k in range(3)]; box(W('c79a55'),.3,2.33,.75,.5,.2,.14); prim('box',F('f3e6c4'),(.3,2.33,1.1),(0,math.pi/4,0),(.16,.01,.16),smooth=False); [cyl(W(TC[k]),.85+.2*k,2.33,.75,.06,.3-.06*k) for k in range(3)]
    crate(-1.2,1.5,TC); crate(1.2,1.5,TC[::-1]); at([ball(W('d8a860'),0,0,.42,.24,(1.4,.7,.8)),ball(W('d8a860'),-.33,0,.68,.15),box(W('b8352a'),0,0,.0,.9,.16,.06)]+[limb(W('8a5a34'),(q*.2,0,.05),(q*.2,0,.35),.04,.04) for q in(-1,1)],tm((0,1.5,0)))
def odd():
    counter(0,'2a2f5a','e8b23a'); shelves(0); drape(0,'5a3f7a','c9943a'); GC=['7fe0d0','c8d4e0','e79aff','ffd98a']
    [(ball(M_(GC[k%4],'glass'),-1.25+.5*k,4.45,1.17,.15),cyl(W('8a5a34'),-1.25+.5*k,4.45,1.28,.08,.06)) for k in range(6)]; [box(C(['b8352a','2f9a98','8a5a9a','e8a62e'][k%4]),-1.3+.3*k,4.45,1.56,.2,.3,.34+.06*(k%3)) for k in range(9)]
    turn(BR(),-1.0,2.33,.75,[(.14,0),(.05,.1),(.2,.36),(.21,.38)]); ball(M_('8fd0e0','glass'),-.35,2.33,.95,.18); cyl(W('7a4a2a'),-.35,2.33,.75,.15,.08); prim('cyl',M_('c8d4e0','glass'),(.3,2.33,1.05),(math.pi/2-.2,0,0),(.2,.24,.02)); box(BR(),.3,2.36,.75,.2,.16,.1); limb(BR(),(.8,2.3,.95),(1.25,2.3,1.15),.06,.09); cyl(W('7a4a2a'),1.0,2.3,.75,.1,.25)
    box(W('2f7f86'),1.35,1.5,0,.7,.14,1.45); box(W('f0c98a'),1.35,1.42,.12,.5,.03,1.2); ball(BR(),1.52,1.38,.7,.05); limb(W('8a5a34'),(-1.4,1.5,0),(-1.4,1.5,1.0),.04,.03); sheet_(F('b8352a'),lambda u,v:(-1.4+.42*v*math.cos(u*6.28),1.5+.42*v*math.sin(u*6.28),1.25-.32*v*v),18,5,.02); crate(-.4,1.5,GC)
def gardener():
    counter(0,'5f8f4a','f6e6c4'); shelves(0); [(pot(-1.25+.5*k,4.45,zz,['d8703a','2f9a98','1f5f9a'][(k+r)%3],.24,.13,1),leaf(-1.25+.5*k,4.45,zz+.3,.15,5)) for r,zz in enumerate((1.01,1.56)) for k in range(6)]
    for k in range(4): x=-1.1+.55*k; pot(x,2.33,.75,['d8703a','f3e6c4'][k%2],.24,.14,1); leaf(x,2.33,1.05,.15,5); [ball(C(['e8557a','f0c94a','f6ecd2','8a5a9a'][k]),x+.14*math.cos(j*2.1),2.2,1.12+.08*j,.05) for j in range(4)]
    turn(M_('5fa08a','metal'),1.15,2.35,.75,[(.16,0),(.16,.24),(.10,.28),(.10,.31)])
    for k,x in enumerate((-1.5,-.8,.8,1.5)): pot(x,1.5,0,['1f5f9a','d8703a','2f9a98','d8703a'][k],.45,.27,1); leaf(x,1.5,.62+.15*(k%2),.28); [ball(C(['e8557a','f0912a','f6ecd2','f0c94a'][k]),x+.27*math.cos(j*1.9),1.28,.62+.14*(j%4),.065) for j in range(7)]
for n,f in {'Fishmonger':fishmonger,'Tinker':tinker,'Carpenter':carpenter,'Glass-blower':glass,'Hatter':hatter,'Toy maker':toys,'Odd things':odd,'Gardener':gardener}.items(): f(); t,c=AT[n]; move(col(c),t)
# ---- keepers, and people about
SK=['e8b48c','c98f66','8a5a3c','f0c8a4','a86f48']; RO=['b8352a','2f7f86','e8a62e','5a3f7a','3f6f4a','c9772c','1f5f9a','8f2540']
for i,(t,c,n,_) in enumerate(SHOPS):
    if n!='Weaver': who(0,3.3,(-.2,.15,0)[i%3],1.46,SK[i%5],['2a1a1c','cfc6b8','6a3a22'][i%3],RO[(i*3+1)%8],RO[(i*3+1)%8],None,['turb','scarf','fez',None][i%4],RO[(i*5+2)%8]); move(col(c),t)
for i,(t,x,y,r) in enumerate([(0,-7.5,.2,3.1),(0,-15.,.2,2.9),(0,-2.7,-3.0,1.6),(0,-1.3,-3.0,-1.6),(0,3.2,.1,3.1),(0,9.0,-1.6,.4),(0,-11.,-7.8,1.2),(0,5.2,-6.2,-1.),(0,-8.5,3.6,3.1),
  (1,-16,-2.2,1.2),(1,-10.8,.2,3.1),(1,-5.4,-1.2,-1.3),(1,3.9,.2,3.0),(1,6.4,-2.3,1.3),(1,11.2,.1,3.1),(1,13.6,-2.6,-.6),(2,-6.4,-.2,3.0),(2,-3.1,-3.2,-1.2),(2,6.1,.1,3.1),(2,9.2,-3.6,.4)]):
    z=1.7 if (t,x)==(0,-8.5) else 0; who(0,0,r,1.46,SK[(i*2)%5],['2a1a1c','cfc6b8','6a3a22'][i%3],RO[i%8],RO[i%8],None,['turb','scarf','fez',None][(i*3)%4],RO[(i+4)%8]); move(x,t,y,z)
# ---- low walls, and what stands about
def low(x0,x1,so,gaps=()):
    xs=[x0]+[v for a,b in sorted(gaps) for v in(a,b)]+[x1]
    for a,b in zip(xs[::2],xs[1::2]):
        m=(a+b)/2; w=b-a; box(M_('eebf86','stone'),m,so-.35,0,w,.4,.72); box(M_('f3dfb6','stone'),m,so-.35,.72,w,.56,.12); box(C(TI[0]),m,so-.56,.22,w,.05,.34,b=.005)
        for i in range(int(w/.475)): X=a+.24+i*.475; prim('box',C(TI[2]),(X,so-.60,.39),(0,math.pi/4,0),(.10,.012,.10),smooth=False)
for t,T in enumerate(TERRACES): low(col(T['cols'][0])-w4/2-(8.6 if t==1 else 0),col(T['cols'][1])+w4/2,T['south'],[(STEP(a,c)[0],STEP(a,c)[1]) for a,c in STAIRS if a==t-1]) if t!=1 else (low(col(-1)-w4/2,col(7)+w4/2,T['south'],[(STEP(a,c)[0],STEP(a,c)[1]) for a,c in STAIRS if a==0]),low(-27.4,col(-1)-w4/2,-3.6)); move(0,t)
for t,a,b,so in((0,col(0)-w4/2,col(6)+w4/2,-10.),(1,col(-1)-w4/2,col(0)-w4/2,-6.9),(1,col(6)+w4/2,col(7)+w4/2,-6.9),(1,-27.4,col(-1)-w4/2,-3.6)): box(M_('c98f62','stone'),(a+b)/2,so-.58,-2.4,b-a,.3,2.4,b=0); move(0,t)      # (what a terrace stands on, where there's no shop under it)
for t,c in STAIRS:          # rails round the well
    for q in(-1,1):
        X=col(c)+q*(P.SW+.12); y0=-6.9; y1=P.HEAD-UP[0]; box(M_('f3dfb6','stone'),X,(y0+y1)/2,0,.24,y1-y0,.62); ball(BR(),X,y1,.75,.13)
    move(0,t+1)
def tree(): 
    turn(C('1f5f9a'),0,0,0,[(.28,0),(.42,.35),(.36,.6),(.44,.66)]); limb(W('8a5a34'),(0,0,.6),(.05,0,1.35),.06,.05); [ball(C(['5f9a4a','4c8542','74ad54'][k%3]),.52*math.cos(k*2.4)*math.sqrt((k+1)/22),.42*math.sin(k*2.4)*math.sqrt((k+1)/22),1.75+.38*(1-(k/22)**2)-.1*(k%2),.26,n=12) for k in range(22)]; [ball(C('f0912a'),.48*math.cos(k*2.1),-.42-.1*(k%2),1.5+.55*(k%4)/4,.085) for k in range(7)]
def fountain():
    def octa(m,r,z,h_): prim('cyl',m,(0,0,z+h_/2),(0,0,math.pi/8),(r,r,h_/2),smooth=False,n=8)
    octa(M_('f3dfb6','stone'),1.62,0,.46); octa(C('1f5f9a'),1.46,.42,.06); octa(C('5cc4c4'),1.3,.45,.05); turn(M_('f3dfb6','stone'),0,0,.4,[(.28,0),(.15,.25),(.15,.55),(.65,.72),(.70,.80),(.48,.80),(.10,.74),(.10,1.0),(.34,1.12),(.36,1.18),(.02,1.3)],16); cyl(C('5cc4c4'),0,0,1.13,.6,.04)
def tea():
    rug(tm((0,0,0)),3.3,2.0,RG[2]); cyl(BR(),0,0,.36,.55,.05,1.06); cyl(W('7a4a2a'),0,0,0,.2,.36); teapot(-.05,.05,.41,1.); [cyl(C(['f3e6c4','2f9a98','d8452a'][k]),.3*math.cos(2.1*k-1),.26*math.sin(2.1*k-1),.41,.06,.09,1.2) for k in range(3)]; [ball(F(['b8352a','2f7f86','e8a62e','8a5a9a'][k]),(-1.15,1.15,-.55,.6)[k],(0,0,.72,.72)[k],.10,.34,(1,1,.4)) for k in range(4)]
def pitch(): rug(tm((0,0,0)),3.0,1.35,RG[1]); [(ball(C(['f3b0c0','8fd0e0','e8a62e','a8e08a'][k]),-1.05+.7*k,0,.18,.15) if k%2 else pot(-1.05+.7*k,0,.05,['2f9a98','d8703a'][k//2],.36,.15,0)) for k in range(4)]; box(M_('2f3a40','paper'),1.7,.1,0,.4,.06,.5,rot=(-.2,0,0))
def nim():
    box(W('b8352a'),0,0,.45,1.7,.8,.3); box(W('f0c98a'),0,0,.75,1.8,.9,.05); [prim('cyl',W('b57a45'),(q*.6,-.44,.34),(math.pi/2,0,0),(.34,.34,.04)) for q in(-1,1)]; [limb(W('8a5a34'),(q*.8,.3,.8),(q*.8,.3,2.1),.04,.04) for q in(-1,1)]
    [sheet_(F('f6ecd2' if k%2 else 'b8352a'),lambda u,v,k=k:(-1.0+.25*k+.25*u,.45-1.0*v,2.2-.35*v*v),2,6,.03) for k in range(8)]; [ball(M_(['8fd0e0','e8a62e','e79aff','c9943a'][k],'glass'),-.6+.4*k,-.1,.92,.13) for k in range(4)]; who(1.35,.1,0,1.42,'e0a66f','8c8c8c','7a5a96','c9603d')
def barrow(): box(W('2f7f86'),0,0,.45,1.5,.75,.30); box(W('f0c98a'),0,0,.75,1.62,.86,.05); prim('cyl',W('b57a45'),(-.45,-.42,.34),(math.pi/2,0,0),(.34,.34,.04)); [ball(C('f0912a'),-.1+(i-(4-l)/2)*.2,(j-(2-l)/2)*.2,.88+.15*l,.105) for l in range(3) for i in range(5-l) for j in range(3-l)]; who(0,.75,0,1.46,'8a5a3c','c98f3a','8f2540',None,None,'turb','e8a62e')
def timber():
    for l in range(3): [prim('cyl',W(['b57a45','9a6236'][(i+l)%2]),(0,-.55+.42*i+.21*l,.2+.36*l),(0,math.pi/2,0),(.2,.2,1.55)) for i in range(4-l)]
    [limb(W('8a5a34'),(q*.6+a*.2,-1.9,0),(q*.6,-1.9,.6),.04,.04) for q in(-1,1) for a in(-1,1)]; box(W('d8a860'),0,-1.9,.6,1.9,.2,.1)
def well(): cyl(M_('f3dfb6','stone'),0,0,0,.72,.62); cyl(C('2a6a80'),0,0,.55,.56,.08); [box(W('8a5a34'),q*.66,0,.4,.1,.1,1.4) for q in(-1,1)]; [prim('box',C(TI[q>0]),(0,q*.3,1.95),(q*-.7,0,0),(.95,.42,.04),smooth=False) for q in(-1,1)]
def vats():
    [(turn(M_('f3dfb6','stone'),-.85+.85*k,-.1*(k%2),0,[(.36,0),(.40,.5),(.36,.55)]),cyl(C(['b8352a','1f5f9a','e8a62e'][k]),-.85+.85*k,-.1*(k%2),.5,.34,.05)) for k in range(3)]; [limb(W('8a5a34'),(q*1.35,.5,0),(q*1.35,.5,1.9),.04,.04) for q in(-1,1)]; [sheet_(F(['b8352a','e8a62e','1f5f9a','8a5a9a'][k]),lambda u,v,k=k:(-1.2+.62*k+.5*u,.5+.04*math.sin(u*8),1.85-1.0*v),6,5,.03) for k in range(4)]
def bench(): box(W('b57a45'),0,0,.38,2.4,.5,.08); [box(W('8a5a34'),q*1.0,0,0,.1,.42,.38) for q in(-1,1)]; [ball(F(['b8352a','2f9a98'][k]),-.5+k,0,.5,.28,(1.1,.8,.3)) for k in(0,1)]
def lookout(): rug(tm((0,0,0)),2.9,1.0,RG[3]); [ball(F(['e8a62e','b8352a','8a5a9a'][k]),-.9+.9*k,0,.2,.34,(1,.9,.45)) for k in range(3)]
def stage(): rug(tm((0,0,0)),3.6,1.8,RG[0]); D['drum'](-1.0,.2,.05,'d8452a',.3,.6); D['drum'](1.1,.3,.05,'2f9a98',.26,.5); ball(F('e8a62e'),0,.1,.15,.36,(1,.9,.4))
for t,n,x,y,hw,hd in THINGS: globals()[n](); move(x,t,y)
def post():
    turn(C('1f5f9a'),0,0,0,[(.22,0),(.24,.10),(.12,.16),(.10,.34)]); limb(W('5a3a28'),(0,0,.2),(0,0,2.0),.05,.04); rope(W('5a3a28'),[(0,0,1.95),(.12,-.02,2.12),(.34,-.04,2.12),(.42,-.05,2.0)],[.035]*4); moon(.42,-.05,1.62,'ffc95e',1,.19,.18)
POSTS=[(0,-18.3,-6.2),(0,-10.4,-5.4),(0,-1.8,-6.4),(0,4.4,-5.6),(0,9.8,-4.8),(0,-4.,-9.6),(0,.7,-9.6),(1,-23.0,-3.2),(1,-17.4,-6.4),(1,-11.6,-6.4),(1,-5.6,-6.4),(1,1.8,-6.4),(1,11.0,-6.4),(1,-2.6,-1.6),(2,-6.4,-6.4),(2,-2.2,-6.4),(2,2.2,-6.4),(2,6.4,-6.4)]
for t,x,y in POSTS: post(); move(x,t,y)
def doorway(w=1.,frame=True):
    m=M_('f3dfb6','stone'); n=28; a_=lambda t:archz(t,1.15*w,2.15*w); hw=.72*w
    for q in(-1,1): box(m,q*(hw+.17),0,0,.34,.42,1.25*w)
    for i in range(n):
        P0,P1=[Vector((t*hw,0,a_(t))) for t in(-1+2*i/n,-1+2*(i+1)/n)]; d=P1-P0; nn=Vector((-d.z,0,d.x)).normalized(); r_=-math.atan2(d.z,d.x); prim('box',m,(P0+P1)/2+nn*.15,(0,r_,0),(d.length*.62,.19,.17),smooth=False); prim('box',C([TI[0],TI[2],TI[1],TI[2]][i%4]),(P0+P1)/2+nn*.13+Vector((0,-.20,0)),(0,r_,0),(d.length*.5,.03,.09),smooth=False)
    for i in range(24): t=-1+2*(i+.5)/24; box(M_('5cc4c4','clay'),t*hw,.1,.03,2*hw/24+.01,.03,a_(t),b=0)
    ball(M_('e8b23a','metal'),0,0,2.62*w,.10)
rug(tm((0,-.1,0)),2.2,1.2,RG[3]); doorway(); move(P.PORTAL[1],0,P.PORTAL[2])
doorway(1.35); move(col(P.ARCH[1]),2,2.55)
# ---- the alley, the houses about, the roofs
wl=lambda x0,y0,x1,y1,h,c='e3a06c':(box(M_(c,'stone'),(x0+x1)/2,(y0+y1)/2,-6,x1-x0,y1-y0,h+6,b=.01),box(M_('e8c79a','stone'),(x0+x1)/2,(y0+y1)/2,h,x1-x0+.04,y1-y0+.04,.06,b=0))
wl(-24.6,1.8,-23.4,12,3.0,'e3a06c'); wl(-30.4,10.4,-24.6,14,3.2,'d98b6a'); wl(-36,-10,-30.2,14,3.4,'eebf86'); wl(-30.2,-10,-27.4,7.2,.8,'f0cf9a'); ball(M_('8fe0f0','glass'),-28.9,9.6,.2,.16); wl(col(7)+w4/2,-8,40,3.2,3.6,'d98b6a'); wl(col(7)+w4/2,3.2,40,14,4.4,'e3a06c'); wl(-27.4,-9,-23.4,-4.3,-.9,'eebf86'); move(0,1)
wl(-23.4,5.2,col(2)-w4/2,14,4.4,'eebf86') ; wl(col(6)+w4/2,5.2,col(7)+w4/2,14,4.4,'f0cf9a'); move(0,1)
wl(-40,-14,col(0)-w4/2,3,3.9,'d98b6a'); wl(col(6)+w4/2,-14,40,3,3.7,'e3a06c'); wl(-40,-16,40,-10.95,-.8,'e3a06c'); move(0,0)
wl(-40,5.2,40,16,4.45,'e8c79a'); [wl(q*(w4*2.5)+min(0,q*30),2.95,q*(w4*2.5)+max(0,q*30),16,3.4,'e3a06c') for q in(-1,1)]; move(0,2)
def dome(x,y,z,c,r): cyl(M_('f3dfb6','stone'),x,y,z,r,.22); turn(C(c),x,y,z+.2,[(r*.92,0),(r*1.0,r*.35),(r*.8,r*.8),(r*.35,r*1.15),(.02,r*1.4)]); ball(M_('e8b23a','metal'),x,y,z+.2+r*1.45,.07)
for t,x,y,z,c,r in((2,-9,3.7,4.5,'2f9a98',.7),(2,-4.4,3.7,4.5,'e8c08a',.6),(2,0,3.9,4.6,'1f6f9a',1.15),(2,4.6,3.7,4.5,'2f9a98',.6),(2,9,3.7,4.5,'e8c08a',.7)): dome(x,y,z,c,r); move(0,t)
for t,x0,x1,y0,y1,z in((2,-33,-11,5,14,3.4),(2,11,30,5,14,3.4),(1,-36,-31,-8,12,3.4),(1,16,30,-7,13,3.7),(0,-34,-20,-13,2,3.8),(0,11.5,30,-13,2,3.7)):      # houses about, roof after roof
    y=y1
    while y>y0:
        x=x0; d=g.uniform(2.4,3.6)
        while x<x1:
            w=min(g.uniform(2.6,4.6),x1-x); h=g.uniform(.1,1.3)
            if w>1: box(M_(g.choice(COLS),'stone'),x+w/2,y-d/2,z,w-.1,d-.1,h,b=0); box(M_('e8c79a','stone'),x+w/2,y-d/2,z+h,w-.02,d-.02,.08,b=0); [box(M_(g.choice(['4b5a7a','7a4450']),'cloth'),x+w*q,y-d+.03,z+h*.25,.4,.08,h*.5,b=0) for q in(.3,.7) if h>.6]
            if w>1 and g.random()<.22: (turn(C(g.choice(['2f9a98','1f6f9a','e8c08a'])),x+w/2,y-d/2,z+h+.08,[(.8,0),(.88,.3),(.7,.7),(.3,1.),(.02,1.2)]))
            x+=w
        y-=d
    move(0,t)
# ---- the light, and the picture
world('ffffff',0); on=lambda:{o.name for o in bpy.data.objects if o.type=='LIGHT'}
light((0,0,0),'ffffff',3.14,.002,'SUN',(math.radians(36),0,math.radians(-28))); IN=[]
for t,c,*_ in SHOPS+[(2,4)]:
    X,Y,Z=col(c),UP[0]*t,UP[1]*t; [light((X+q*.65,Y+3.3,Z+2.5),'ffffff',36,.03) for q in(-1,1)]
DAY=on()
for t,c,*_ in SHOPS+[(2,4)]: X,Y,Z=col(c),UP[0]*t,UP[1]*t; light((X-.7,Y+3.35,Z+2.6),'ffffff',62,.25); light((X+.7,Y+3.35,Z+2.6),'ffffff',62,.25); light((X,Y+.2,Z+2.3),'ffffff',46,.3)
for t,x,y in POSTS: light((x+.42,UP[0]*t+y-.35,UP[1]*t+1.7),'ffffff',36,.2)
for t,c in STAIRS: light((col(c),UP[0]*t+2.4,UP[1]*t+3.4),'ffffff',50,.3)
EVE=on()-DAY
s.view_settings.view_transform='Standard'; s.cycles.use_denoising=False; s.cycles.max_bounces=0; s.cycles.diffuse_bounces=0
vl=bpy.context.view_layer; vl.use_pass_normal=vl.use_pass_diffuse_color=vl.use_pass_z=vl.use_pass_diffuse_direct=vl.use_pass_emit=True
VX,VY,VW,VH=-800,-625,1240,800
up=Vector((0,math.sin(EL),math.cos(EL))); fw=Vector((0,-math.cos(EL),math.sin(EL))); cam(Vector(((VX+VW/2)/P.S,0,0))+up*(-(VY+VH/2)/P.S)+fw*80,(math.pi/2-EL,0,0),ortho=VW/P.S); bpy.context.scene.camera.data.clip_end=300
s.render.resolution_x=round(VW*TX); s.render.resolution_y=round(VH*TX); s.render.resolution_percentage=100; out={}
print('objects',len(bpy.data.objects),flush=True)
for look,keep in(('day',DAY),('eve',EVE)):
    for o in bpy.data.objects:
        if o.type=='LIGHT': o.hide_render=o.name not in keep
    s.cycles.samples=int(os.environ.get('Q','8')); get=exr(os.path.join(OUT,'_p_'+look)); out[look]=get('Diffuse Direct','RGB').mean(-1).astype('f')
    if look=='day': out.update(col=get('Diffuse Color','RGB').astype('f'),n=get('Normal','XYZ').astype('f'),emit=get('Emission','RGB').astype('f'),z=get('Depth','Z')[...,0].astype('f'),a=get('Combined','A')[...,0].astype('f'))
np.savez(os.path.join(OUT,'plan.npz'),rect=[VX,VY,VW,VH],tx=TX,**out); print('done')
