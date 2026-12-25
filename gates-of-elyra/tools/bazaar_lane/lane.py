"""Bakes the Bazaar's lane in the clear-line style (docs/bazaar-revamp-design.md) as layers the game stacks: the ground, the insides
of the shops, their fronts, and each thing that stands in the lane. For each: its flat colours, normals and depth, and the light on it by
day (the sun) and by evening (the lamps). ink.py makes the pictures. Usage, for one layer or several: python lane.py <out dir> <layer> ..."""
import sys,os
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from kit import *
from layout import *
TX=4                       # texels a game px
OUT=sys.argv[1]; WANT=sys.argv[2:]; s=start(1,1); g=random.Random(12)
seen=set()
def tag(name):             # what has been made since the last tag belongs to this layer (None: by how deep into the shop it stands)
    bpy.context.view_layer.update()
    for o in bpy.data.objects:
        if o.name in seen: continue
        seen.add(o.name)
        if o.type in('MESH','CURVE','FONT'):
            if name: o['layer']=name
            else: ys=[(o.matrix_world@Vector(c)).y for c in o.bound_box]; o['layer']='back' if (min(ys)+max(ys))/2>3.28 else 'front'
RG=[('9c2f35','f0c98a','2a5a78','e8a62e'),('27597a','f3e0b0','9c2f35','e8a62e'),('c9772c','f6e6c4','6b2f45','2f9a98'),('3f6f4a','f3dfa8','a83a3a','f0c98a')]
BR=lambda: M_('c9943a','metal')
# ---- the ground: worn flags
box(M_('d9b48c','stone'),0,-3,-.2,48,30,.16); yy=2.3; pal=['ecd0a6','e6c698','efd7b0','e2bf90']
while yy>-12:
    h=g.uniform(.6,.85); x=-21+g.random()
    while x<21: w=g.uniform(.7,1.5); box(M_(g.choice(pal),'stone'),x+w/2,yy-h/2,-.14,w-.035,h-.035,.14,b=.03); x+=w
    yy-=h
for x,y,w,d,k in((5.7,-5.2,3.4,1.5,0),(-.6,-5.4,2.8,1.2,1),(-11.9,-5.1,3.3,2.1,2),(15.2,-3.0,2.2,1.2,3),(-6.2,-.35,2.6,1.1,3),(1.7,-2.6,2.9,1.25,1),(10.6,-2.0,2.7,1.15,0)): rug(tm((x,y,0)),w,d,RG[k])
tag('ground')
# ---- the arcade: shops cut into it
COL=['f0cf9a','e3a06c','f0cf9a','d98b6a','eebf86','e3a06c','f3dcae','d98b6a']; TOP=[4.3,4.5,4.25,4.6,4.35,4.55,4.3,4.5]; HW=1.66
BAY=[(CX[i],W,COL[i],TOP[i]) for i in range(N)]; BW=W; W=lambda c:M_(c,'wood'); TI=['1f5f9a','2f9a98','f3e6c4','e8a62e']
BAY=[(a,BW,c,d) for a,b,c,d in BAY]
for bi,(cx,w,col,top) in enumerate(BAY):
    m=M_(col,'stone'); hw=HW; n=36
    bm=bmesh.new(); up=[]; lo=[]
    xs=[cx-hw+2*hw*i/n for i in range(n+1)]
    for X in xs: lo.append(bm.verts.new((X,FY,archz((X-cx)/hw)))); up.append(bm.verts.new((X,FY,top)))
    for i in range(n): bm.faces.new((lo[i],lo[i+1],up[i+1],up[i]))
    me=bpy.data.meshes.new('f'); bm.to_mesh(me); bm.free(); o=obj(me,m); q=o.modifiers.new('s','SOLIDIFY'); q.thickness=.35; q.offset=-1
    for q in(-1,1): pw=(w-2*hw)/2; box(m,cx+q*(hw+pw/2),FY+.0,0,pw,.36,top,b=.01); box(M_('f3dfb6','stone'),cx+q*(hw+pw/2),FY-.05,1.50,pw+.12,.46,.12,b=.02); box(M_('c98f62','stone'),cx+q*(hw+pw/2),FY-.05,0,pw+.1,.46,.32,b=.02)
    # a rib of tiles round the arch
    for i in range(30):
        t0,t1=-1+2*i/30,-1+2*(i+1)/30; P0,P1=[Vector((cx+t*hw,FY-.21,archz(t))) for t in(t0,t1)]; d=P1-P0; nn=Vector((-d.z,0,d.x)).normalized(); c=(P0+P1)/2+nn*.10
        o=prim('box',C([TI[0],TI[2],TI[1],TI[2]][i%4]),c,(0,-math.atan2(d.z,d.x),0),(d.length*.5,.05,.10),smooth=False)
    # tiled band
    zb=top-.62; box(C(TI[0]),cx,FY-.20,zb,w,.06,.40,b=.005)
    for i in range(int(w/.4)):
        X=cx-w/2+.2+(i+.5)*(w-.4)/int(w/.4); 
        for r_ in(0,math.pi/4): prim('box',C(TI[2]),(X,FY-.245,zb+.2),(0,r_,0),(.105,.012,.105),smooth=False)
        prim('box',C(TI[1] if i%2 else TI[3]),(X,FY-.262,zb+.2),(0,math.pi/4,0),(.06,.012,.06),smooth=False)
    box(M_('f3dfb6','stone'),cx,FY-.08,zb+.42,w+.04,.5,.09,b=.02); box(M_('f3dfb6','stone'),cx,FY-.08,zb-.1,w+.04,.44,.08,b=.02)
    # roof with a parapet
    box(M_('e8c79a','stone'),cx,7.9,top-.1,w+.06,10.4,.1,b=.01)
    for i in range(int(w/.5)):
        X=cx-w/2+(i+.5)*w/int(w/.5); box(m,X,FY,top,.30,.30,.20,b=.02); prim('cyl',m,(X,FY,top+.20),(math.pi/2,0,0),(.15,.15,.15),n=20)
    # inside
    ic=['4b5a7a','6b4668','7a4450','4b5a7a','5a4f6e','7a4450','6b4a3f','4f4a78'][bi]; box(M_(ic,'cloth'),cx,4.75,0,w,.1,3.4); [box(M_(ic,'cloth'),cx+q*(hw+.05),3.8,0,.1,1.9,3.3) for q in(-1,1)]
    box(W('a8703f'),cx,3.7,0,2*hw,2.0,.2)

bpy.context.view_layer.update()
for o in bpy.data.objects:     # (a roof is the front's, however far back it goes)
    if o.type=='MESH' and o.name not in seen and o.location.y>7: o['layer']='front'; seen.add(o.name)
tag(None)
def counter(cx,cl,cf,y=2.35,w=2.9):
    box(W('9a6236'),cx,y,0,w,.56,.70); box(F(cl),cx,y-.02,.70,w+.14,.66,.05,b=.02); box(F(cl),cx,y-.345,.36,w+.12,.03,.36,b=.005); 
    n=int(w/.42); [prim('box',F(cf),(cx-w/2+(i+.5)*w/n,y-.365,.55),(0,math.pi/4,0),(.085,.01,.085),smooth=False) for i in range(n)]; box(F(cf),cx,y-.35,.33,w+.12,.03,.07,b=.005)
def shelves(cx,zs=(.95,1.5)): [box(W('b57a45'),cx,4.5,zz,3.1,.36,.06) for zz in zs]
def drape(cx,c,c2):   # curtains tied back at the arch
    for q in(-1,1):
        sheet_(F(c),lambda u,v,q=q:(cx+q*(1.60-(.62*(1-v)**2+.06)*u-.03*math.sin(u*14)),2.98+.05*math.sin(u*14),2.55-1.15*v-.35*u*(1-v)),16,10,.03); ball(M_(c2,'metal'),cx+q*1.52,2.92,1.38,.07)

def bench(x,y,w,d,h_,c='9a6236'): box(W(c),x,y,0,w,d,h_)
# 0 the potter
x=CX[0]; counter(x,'c9772c','f6e6c4'); shelves(x); PC=['1f5f9a','f3e6c4','2f9a98','d8703a','e8a62e','8f2540']
for r_,zz in enumerate((1.01,1.56)):
    for k in range(8): pot(x-1.32+k*.38,4.45,zz,PC[(k*2+r_)%6],.36+.06*(k%2),.15,(k+r_)%3)
for k in range(5): plate(x-1.2+k*.6,4.58,2.35,PC[k],PC[(k+3)%6],.22)
cyl(W('7a4a2a'),x-.75,2.3,.75,.24,.07); turn(C('b5653a'),x-.75,2.3,.82,[(.10,0),(.17,.12),(.15,.24),(.08,.32),(.11,.37)])      # (one still on the wheel)
for k in range(3): pot(x+.05+k*.42,2.33,.75,PC[(k*2+1)%6],[.42,.28,.36][k],.16,k)
for k,(dx,dy,h_,r) in enumerate(((-1.55,1.6,.95,.33),(-.95,1.55,.70,.28),(-1.2,1.12,.45,.24),(1.3,1.6,1.0,.34),(.72,1.58,.62,.27),(1.05,1.15,.42,.24))): pot(x+dx,dy,0,PC[(k*2)%6],h_,r,[0,2,1,2,0,1][k])
# 1 spices and tea
x=CX[1]; drape(x,'b8352a','e8b23a'); shelves(x); counter(x,'2f7f86','f3e0b0')
SP=['d8452a','e8a21e','7a9a3a','b0521f','f0c94a','8a3a5a','c9702a','5f8f6a']
for r_,zz in enumerate((1.01,1.56)):
    for k in range(9): (pot if (k+r_)%2 else pot)(x-1.35+k*.34,4.45,zz,['f3e6c4','2f9a98','d8452a','1f5f9a','e8a62e'][(k*2+r_)%5],.34,.12,(k+r_)%3)
for k in range(4): spice(x-1.2+k*.46,2.35,SP[k],.17,.12,.75,'b57a45')
at([cyl(M_('c9943a','metal'),0,0,0,.10,.04),cyl(M_('c9943a','metal'),0,0,0,.02,.5),box(M_('c9943a','metal'),0,0,.48,.52,.03,.03)]+[cyl(M_('c9943a','metal'),q*.24,0,.18,.11,.03) for q in(-1,1)],tm((x+1.0,2.35,.75)))
for k,(dx,dy) in enumerate([(-1.75,1.55),(-1.1,1.62),(-.42,1.55),(.28,1.62),(-1.45,1.0),(-.75,1.02),(-.05,1.0)]): spice(x+dx,dy,SP[k],.29,.40)
for k in range(9): rope(F('d8452a' if k%2 else 'c43020'),[(x+.55+.13*(k%5),2.62,2.50-.05*(k%3)),(x+.55+.13*(k%5)+.02,2.60,2.2-.05*(k%3))],[.045,.012])
[ [ball(C('f3ead2'),x-1.0+.02*j,2.6,2.42-.13*j,.075) for j in range(4)] ]
# 2 lamps and brass
x=CX[2]; shelves(x,(.95,)); counter(x,'8f2540','e8b23a')
LC=['ffc95e','ff8a5a','7fe0d0','ffd98a','e79aff','8fb8ff','ffb04a','ff7f9a']
k=0
for yy,zz,n in((4.2,1.95,6),(3.1,2.1,5)):
    for i in range(n):
        t=(i-(n-1)/2)*(.50 if n==6 else .58); moon(x+t,yy,zz+.42*(1-abs(t)/1.5)+.12*(i%2),LC[k%8],k%4,.20 if yy>4 else .215,.6); k+=1
for i in range(6): (teapot(x-1.25+i*.5,4.42,1.01,.95) if i%2 else plate(x-1.25+i*.5,4.5,1.24,'c9943a','d8452a',.2))
teapot(x-1.05,2.35,.75,1.05); teapot(x-.55,2.38,.75,.8,'d9d2c4'); [cyl(M_('c9943a','metal'),x-.2+.16*q,2.25,.75,.055,.09,1.2) for q in range(3)]
for i in range(3): kx=x+.55+i*.36; at([cyl(M_('c9943a','metal'),0,0,0,.09,.04),turn(G(LC[(i*3)%8]),0,0,.04,[(.06,0),(.12,.10),(.10,.2),(.03,.28)],8)],tm((kx,2.35,.75)))
for i,(dx,dy,s_) in enumerate(((-1.55,1.65,1.6),(-1.0,1.5,1.2),(1.35,1.6,1.5))): teapot(x+dx,dy,.0,s_*1.15)
plate(x+.82,1.75,.30,'c9943a','2f6fa8',.32); 
# 3 rugs and cushions: gone for tea
x=CX[3]; counter(x,'3f6f4a','f3e0b0',w=2.9); shelves(x,(1.5,))
RG=[('9c2f35','f0c98a','2a5a78','e8a62e'),('27597a','f3e0b0','9c2f35','e8a62e'),('c9772c','f6e6c4','6b2f45','2f9a98'),('3f6f4a','f3dfa8','a83a3a','f0c98a')]
for k in range(6): cyl(F(RG[k%4][0]),x-1.35+k*.27,4.15,.2,.12,1.15+.12*(k%2)); [cyl(F(RG[k%4][1]),x-1.35+k*.27,4.15,.2+z_,.125,.07) for z_ in(.25,.85)]
for k in range(5): 
    for j in range(2+(k%2)): ball(F([ '2f9a98','e8a62e','b8352a','8a5a9a','f0e0b8'][(k+j*2)%5]),x+.45+k*.0+.42*(k%3),3.7+.45*(k//3),.34+.20*j,.24,(1,.9,.45))
for k in range(8): pot(x-1.35+k*.38,4.45,1.56,['2f9a98','f3e6c4','1f5f9a','d8452a','e8a62e'][k%5],.34,.13,k%3)
moon(x-.9,3.2,2.12,'ffc95e',1,.17,.5); moon(x+.95,3.2,2.12,'ff8a5a',3,.15,.5)
box(M_('2f3a40','paper'),x-.35,2.18,.76,1.36,.05,.62,rot=(-.2,0,0)); box(W('9a6236'),x-.35,2.20,.73,1.48,.05,.72,rot=(-.2,0,0))
t=sign('BACK SOON',x-.35,2.09,1.16,.225,'f6ecd2'); t.rotation_euler=(math.radians(78),0,0); t=sign('gone for tea',x-.35,2.13,.93,.17,'f0c94a'); t.rotation_euler=(math.radians(78),0,0)
pot(x+.7,2.35,.75,'1f5f9a',.42,.15,0); pot(x+1.1,2.35,.75,'e8a62e',.3,.13,1)
hung(x-2.1,FY-.32,2.75,.80,1.75,RG[1]); hung(x+2.13,FY-.32,2.75,.80,1.75,RG[2])
rug(tm((x-1.1,1.42,.0),.0),1.5,.75,RG[0]); [rug(tm((x-1.12+.03*k,1.44,.06+.07*k),.03*k),1.4-.05*k,.70,RG[(k+1)%4]) for k in range(4)]
cyl(M_('c9943a','metal'),x+1.0,1.45,.42,.42,.04); [limb(W('7a4a2a'),(x+1.0+.28*a,1.45+.2*b,0),(x+1.0-.2*a,1.45-.15*b,.42),.03,.03) for a,b in((1,1),(-1,1),(1,-1),(-1,-1))]; teapot(x+.95,1.5,.46,.75); [cyl(C('f3e6c4'),x+1.22,1.35+.2*q,.46,.05,.08,1.2) for q in(0,1)]
# 4 rods and tools
x=CX[4]; counter(x,'5a3f7a','f0c94a'); shelves(x); drape(x,'2f7f86','c9943a')
for k in range(6):
    xx=x-1.3+k*.22; rope(W(['c79a55','6e4a2a','d8a860','8a3f35','4f6f5a','c79a55'][k]),[(xx,3.95,.25),(xx+.08,4.1,1.4),(xx+.24,4.05,2.4)],[.04,.03,.014]); cyl(M_('c9943a','metal'),xx+.02,3.92,.6,.07,.06,rot=(0,math.pi/2,0))
for k in range(5): xx=x+.05+k*.32; ball(C(['d8452a','2f9a98','e8a62e'][k%3]),xx,4.42,1.12,.11); ball(C('f6ecd2'),xx,4.40,1.17,.10); (cyl(M_('c9943a','metal'),xx,4.45,1.56,.09,.22,.7) if k%2 else pot(xx,4.45,1.56,'2f9a98',.28,.11,1))
prim('cyl',M_('c9943a','metal'),(x-.75,2.3,.86),(0,math.pi/2,.5),(.065,.065,.2)); prim('cyl',C('8a3f35'),(x-.45,2.46,.86),(0,math.pi/2,.5),(.09,.09,.16))
cyl(M_('c9943a','metal'),x+.0,2.3,.75,.16,.06); cyl(M_('f6ecd2','paper'),x+.0,2.3,.81,.13,.012); 
turn(M_('5fa08a','metal'),x+.65,2.35,.75,[(.16,0),(.16,.24),(.10,.28),(.10,.31)]); limb(M_('5fa08a','metal'),(x+.78,2.35,.85),(x+1.05,2.35,1.08),.03,.025)
ball(M_('8fd0e0','glass'),x-1.2,2.35,.95,.17); cyl(W('7a4a2a'),x-1.2,2.35,.75,.14,.08)
for i in range(3): box(W('b57a45'),x-1.25+i*.75,1.6,0,.62,.55,.38); [ball(C(['d8452a','e8a62e','2f9a98'][i]),x-1.25+i*.75-.2+.2*(j%3),1.48+.2*(j//3),.42,.10) for j in range(6)]
# 5 the tailor: robes, hats, shawls
x=CX[5]; counter(x,'2f6f78','e8a62e'); shelves(x,(1.5,)); drape(x,'8a3a5a','e8b23a')
def coat(x,y,z,c,c2):
    o=[sheet_(F(c),lambda u,v:((u-.5)*(.50+.34*v),-.05*math.sin(u*9),-.95*v-.10*abs(u-.5)*2*(1-v)),14,8,.05),box(F(c2),0,-.05,-.98,.09,.06,.95,b=.01),box(F(c2),0,-.02,-1.0,.86,.10,.09,b=.01)]
    for q in(-1,1): o+=limb(F(c),(q*.22,0,-.10),(q*.44,-.02,-.55),.085,.10)+[ball(F(c2),q*.45,-.02,-.58,.10,(1,1,.6))]
    at(o,tm((x,y,z)))
rope(W('7a4a2a'),[(x-1.6,3.95,2.32),(x+1.6,3.95,2.32)],[.03,.03])
for k,(a,b) in enumerate((('b8352a','f0c94a'),('f3e0b0','1f5f9a'),('5a3f7a','e8a62e'))): coat(x-1.0+k*1.0,3.95,2.28,a,b)
for k in range(6): (cyl(F(['b8352a','1f5f9a','3f6f4a'][k%3]),x-1.3+k*.5,4.45,1.56,.15,.22,.8) if k%2 else (ball(F('f3e6c4' if k else 'e8a62e'),x-1.3+k*.5,4.45,1.68,.22,(1.05,1,.65)),ball(BR(),x-1.3+k*.5,4.24,1.72,.04)))
for k in range(5): prim('cyl',F(['b8352a','e8a62e','2f9a98','8a5a9a','f3e6c4'][k]),(x-1.2+k*.22,2.33,.87),(math.pi/2,0,0),(.11,.11,.29))
turn(W('c9a06a'),x+.55,2.33,.75,[(.10,0),(.03,.03),(.03,.18),(.12,.22),(.17,.36),(.15,.5),(.05,.56)]); ball(F('f3e6c4'),x+.55,2.33,1.36,.20,(1.05,1,.6)); ball(BR(),x+.55,2.14,1.38,.04)
box(W('7a4a2a'),x+1.1,2.33,.75,.34,.26,.10); [cyl(C(['b8352a','f0c94a','2f9a98'][k]),x+1.0+.1*k,2.3,.85,.04,.12) for k in range(3)]
for q in(-1,1):
    limb(W('8a5a34'),(x+q*1.5,1.5,0),(x+q*1.5,1.5,1.5),.04,.035); cyl(W('8a5a34'),x+q*1.5,1.5,0,.2,.05); ball(F('e8a62e' if q<0 else '1f5f9a'),x+q*1.5,1.5,1.52,.22,(1.05,1,.65)); sheet_(F('8f2540' if q<0 else 'f0c98a'),lambda u,v,q=q:(x+q*1.5+(u-.5)*(.30+.16*v),1.42-.03*math.sin(u*9),1.32-.85*v),10,6,.05)
for k in range(3): box(W('b57a45'),x-.8+k*.8,1.6,0,.66,.5,.30); [box(F(['b8352a','f3e6c4','2f9a98','e8a62e','8a5a9a','3f6f4a'][(k*2+j)%6]),x-.8+k*.8,1.6,.28+.10*j,.54,.4,.10,b=.04) for j in range(3-(k%2))]
# 6 the baker: loaves, flat breads, sweets
x=CX[6]; counter(x,'b8352a','f6e6c4'); shelves(x); LO=['d9924a','c97a36','e8b06a']
for r_,zz in enumerate((1.01,1.56)):
    for k in range(6): ball(C(LO[(k+r_)%3]),x-1.25+k*.5,4.4,zz+.10,.17,(1.25 if (k+r_)%2 else 1,1,.75))
for k in range(4): cyl(C(LO[k%3]),x-1.1+k*.73,4.62,2.2,.27,.05,rot=(math.pi/2-.2,0,0)); [ball(C('f6e6c4'),x-1.1+k*.73+.13*math.cos(j*1.26),4.55,2.22+.13*math.sin(j*1.26),.025) for j in range(5)]
def tray(x,y,z,c,n=9,r=.33):
    cyl(BR(),x,y,z,r,.05,1.08); [ball(C(c[j%len(c)]),x+(j%3-1)*.17,y+(j//3-1)*.15,z+.10,.075,(1,1,.8)) for j in range(n)]
tray(x-1.0,2.33,.75,['f3a0a8','f6ecd2']); tray(x-.25,2.33,.75,['e8a62e','c97a36']); tray(x+.5,2.33,.75,['8fb04a','f6ecd2'])
for j in range(3): [ball(C('d98a3a'),x+1.15+(i-(2-j)/2)*.17,2.33,.83+.13*j,.09) for i in range(3-j)]
for k,dx in enumerate((-1.4,-.65,.75,1.45)): turn(W('c08a4a'),x+dx,1.5,0,[(.22,0),(.31,.18),(.29,.34),(.33,.38)],20); [(limb(C(LO[(j+k)%3]),(x+dx-.12+.12*(j%3),1.55-.1*(j//3),.3),(x+dx-.2+.2*(j%3),1.5-.1*(j//3),.85),.065,.06) if k%2 else ball(C(LO[(j+k)%3]),x+dx+.15*math.cos(j*1.26),1.5+.13*math.sin(j*1.26),.42+.05*(j%2),.13,(1.15,1,.8))) for j in range(5)]
# 7 the maker of music: ouds, drums, flutes, bells
x=CX[7]; counter(x,'5a3f7a','e8a62e'); shelves(x,(.95,)); drape(x,'c9772c','c9943a')
def oud(x,y,z,s_,c='c97a36',r=0):
    at([ball(W(c),0,0,0,.30,(1,.45,1.2)),cyl(W('f0cf9a'),0,-.10,0,.25,.04,rot=(math.pi/2,0,0)),cyl(W('4a2f22'),0,-.13,.02,.075,.03,rot=(math.pi/2,0,0)),box(W('4a2f22'),0,-.06,.30,.075,.05,.62,b=.01),box(W('4a2f22'),0,.04,.90,.085,.16,.07,b=.01)]+[rope(C('f6ecd2'),[(q,-.16,-.22),(q*.7,-.12,.85)],[.006,.006]) for q in(-.03,0,.03)],tm((x,y,z),0,s_)@Matrix.Rotation(r,4,'Y'))
for k in range(3): oud(x-1.05+k*1.05,4.45,1.62,.95,['c97a36','8a3f35','d8a860'][k],.18-.18*k)
def drum(x,y,z,c,r=.22,h_=.45): turn(C(c),x,y,z,[(r*.75,0),(r*.5,h_*.45),(r*.98,h_*.85),(r,h_)]); cyl(C('f6ecd2'),x,y,z+h_,r*.95,.03); [ball(C('f3e6c4'),x+r*.75*math.cos(j*1.05),y+r*.75*math.sin(j*1.05),z+h_*.72,.03) for j in range(6)]
for k in range(5): drum(x-1.2+k*.6,4.42,1.01,['1f5f9a','d8452a','2f9a98','e8a62e','8a5a9a'][k],.18,.36) if k!=2 else None
for k in range(5): rope(W(['d8a860','8a3f35','c97a36'][k%3]),[(x-1.15+k*.15,2.1,.80),(x-1.05+k*.15,2.55,.80)],[.03,.03])
[cyl(BR(),x+.0+.24*k,2.33,.75,.085,.15,.4) for k in range(3)]; drum(x+.95,2.33,.75,'2f9a98',.21,.36)
drum(x-1.4,1.5,0,'d8452a',.36,.8); drum(x-.75,1.45,0,'1f5f9a',.30,.6); drum(x+1.35,1.5,0,'e8a62e',.34,.72); oud(x+.65,1.6,.42,1.05,'c97a36',-.12); box(W('b57a45'),x+.05,1.55,0,.62,.5,.35); [rope(W(['d8a860','8a3f35'][j%2]),[(x-.15+.1*j,1.55,.3),(x-.20+.12*j,1.6,.95)],[.03,.028]) for j in range(5)]
# between the shops: rugs on the columns, baskets
hung(CX[0]-2.05,FY-.32,2.75,.62,1.7,RG[0]); hung(CX[5]+2.13,FY-.32,2.75,.80,1.75,RG[3]); hung(CX[7]+2.05,FY-.32,2.75,.62,1.7,RG[1])
for k,(X,c) in enumerate(((CX[1]+2.1,('e8a62e','f0b840')),(CX[3]+2.25,('7a9a3a','94ad4a')),(CX[4]+2.1,('8a3a5a','6a2f50')),(CX[6]-2.13,('d8452a','c43020')))): turn(W('c08a4a'),X,1.5,0,[(.20,0),(.29,.16),(.27,.30),(.30,.34)],20); [ball(C(c[j%2]),X+.15*math.cos(j*1.05)*(j<6),1.5+.15*math.sin(j*1.05)*(j<6),.36+.07*(j==6),.085) for j in range(7)]
tag(None)
# ---- the roofs, the lamps strung along the fronts, the ends of the lane
for X,z_,c,r in((-13.2,4.5,'2f9a98',.62),(-8.6,4.4,'e8c08a',.5),(-4.6,4.4,'1f6f9a',.66),(.2,4.6,'2f9a98',.55),(4.7,4.45,'e8c08a',.5),(8.4,4.55,'1f6f9a',.64),(13.0,4.4,'2f9a98',.6)): cyl(M_('f3dfb6','stone'),X,3.6,z_,r*1.0,.22); turn(C(c),X,3.6,z_+.2,[(r*.92,0),(r*1.0,r*.35),(r*.8,r*.8),(r*.35,r*1.15),(.02,r*1.4)]); ball(M_('e8b23a','metal'),X,3.6,z_+.2+r*1.45,.07)
kit={q:C(v) for q,v in dict(coat='6a6470',default='6a6470',cream='f3ead6',saddle='544f5c',sock='f3ead6',nose='d98a86',eyes='20160f').items()}
critter('cat',tm((-1.7,3.25,4.6),1.2,1.7),kit,'walk',3)
for i in range(N): strung((CX[i]-BW/2,2.35,4.0),(CX[i]+BW/2,2.35,4.0),.22,6,lambda p,j,i=i:moon(p.x,p.y,p.z-.20,LC[(j*3+i)%8],j%4,.10,.06))
for q in(-1,1):
    m=M_('e3a06c','stone'); X=q*18.6; box(m,X,2.5,0,3.2,25,4.3); box(M_('e8c79a','stone'),X,2.5,4.3,3.24,25,.06); [box(m,X-q*1.42,14-k*.62,4.36,.34,.36,.34,b=.08) for k in range(40)]; box(M_('f3dfb6','stone'),X-q*1.5,2.5,3.9,.3,25,.12)
tag('front')
# ---- the low wall along the south side
box(M_('eebf86','stone'),0,SOUTH-.35,0,40,.4,.72); box(M_('f3dfb6','stone'),0,SOUTH-.35,.72,40,.56,.12); box(C(TI[0]),0,SOUTH-.56,.22,40,.05,.34,b=.005); box(M_('c98f62','stone'),0,SOUTH-.6,-.6,40,.3,.7)
for i in range(84):
    X=-19.8+i*.475; prim('box',C(TI[2]),(X,SOUTH-.60,.39),(0,math.pi/4,0),(.10,.012,.10),smooth=False); prim('box',C(TI[1] if i%2 else TI[3]),(X,SOUTH-.615,.39),(0,math.pi/4,0),(.055,.012,.055),smooth=False)
for k,X in enumerate((-16.3,-7.4,-4.6,1.5,10.6,15.6)):
    pot(X,SOUTH-.35,.84,['1f5f9a','d8703a','2f9a98'][k%3],.42,.24,1); [ball(C(['5f9a4a','4c8542','74ad54'][j%3]),X+.22*math.cos(j*2.4),SOUTH-.35+.16*math.sin(j*2.4),1.36+.14*(j%3),.19) for j in range(9)]; [ball(C(['e8557a','f6ecd2','f0912a'][k%3]),X+.26*math.cos(j*1.9),SOUTH-.55,1.36+.13*(j%4),.06) for j in range(7)]
tag('wall')
# ---- what stands in the lane
for name,x,y,*_ in THINGS:
    if name=='fountain':
        fx,fy=x,y
        def octa(m,r,z,h_): prim('cyl',m,(fx,fy,z+h_/2),(0,0,math.pi/8),(r,r,h_/2),smooth=False,n=8)
        octa(M_('f3dfb6','stone'),1.42,0,.42); octa(C('1f5f9a'),1.30,.38,.06); octa(C('5cc4c4'),1.14,.41,.05)
        for k in range(8):
            a=k*math.pi/4
            for j in(-.36,0,.36): p_=Vector((fx,fy,.21))+Vector((math.cos(a),math.sin(a),0))*1.325+Vector((-math.sin(a),math.cos(a),0))*j; prim('box',C(TI[1] if j else TI[0]),p_,(0,0,a),(.015,.13,.13),smooth=False)
        turn(M_('f3dfb6','stone'),fx,fy,.4,[(.28,0),(.15,.25),(.15,.55),(.55,.72),(.60,.80),(.48,.80),(.10,.74),(.10,1.0),(.02,1.08)],16); cyl(C('5cc4c4'),fx,fy,1.13,.5,.04)
    if name.startswith('tree'):
        turn(C('1f5f9a'),x,y,0,[(.28,0),(.42,.35),(.36,.6),(.44,.66)]); cyl(C('6a4a34'),x,y,.55,.38,.06); limb(W('8a5a34'),(x,y,.6),(x+.05,y,1.35),.06,.05)
        for k in range(22): ball(C(['5f9a4a','4c8542','74ad54'][k%3]),x+.52*math.cos(k*2.4)*math.sqrt((k+1)/22),y+.42*math.sin(k*2.4)*math.sqrt((k+1)/22),1.75+.38*(1-(k/22)**2)-.1*(k%2),.26,n=12)
        for k in range(7): ball(C('f0912a'),x+.6*math.cos(k*2.1)*.8,y-.42-.1*(k%2),1.5+.55*(k%4)/4,.085)
    if name=='barrow':
        box(W('2f7f86'),x,y,.45,1.5,.75,.30); box(W('f0c98a'),x,y,.75,1.62,.86,.05); prim('cyl',W('b57a45'),(x-.45,y-.42,.34),(math.pi/2,0,0),(.34,.34,.04)); prim('cyl',W('f0c98a'),(x-.45,y-.47,.34),(math.pi/2,0,0),(.10,.10,.03)); limb(W('7a4a2a'),(x+.6,y-.3,.45),(x+.6,y-.3,0),.04,.04)
        for l in range(3):
            for i in range(5-l):
                for j in range(max(1,3-l)): ball(C('f0912a'),x-.1+(i-(4-l)/2)*.2,y+(j-(max(1,3-l)-1)/2)*.2,.88+.15*l,.105)
    if name=='carpet_pots':
        for k in range(5): plate(x-1.1+k*.5,y+.35,.09,['1f5f9a','2f9a98','d8452a','e8a62e','1f5f9a'][k],['e8a62e','d8452a','1f5f9a','2f9a98','d8452a'][k],.22,False); pot(x-1.15+k*.46,y-.25,.06,['2f9a98','f3e6c4','1f5f9a','d8452a','e8a62e'][k],.42,.16,k%3)
        sit(x+1.25,y+.05,-.5,1.46,'c98f66','cfc6b8','8f2540','2f9a98'); turb(x+1.25,y+.05,-.12,-.5,1.46,'f3e6c4','d8452a')
    if name=='carpet_cushions':
        for k in range(3):
            for j in range(2): ball(F(['e8a62e','b8352a','8a5a9a','2f9a98','f0e0b8','3f6f4a'][k+3*j]),x-.75+k*.75,y,.20+.22*j,.30,(1,.9,.42))
    if name=='tea':       # a low brass table with cushions round it
        cyl(BR(),x,y,.36,.55,.05,1.06); [limb(W('7a4a2a'),(x+.3*a,y+.22*b,0),(x+.25*a,y+.2*b,.36),.035,.035) for a in(-1,1) for b in(-1,1)]; teapot(x-.05,y+.05,.41,1.0); [cyl(C(['f3e6c4','2f9a98','d8452a'][k]),x+.3*math.cos(2.1*k-1),y+.26*math.sin(2.1*k-1),.41,.06,.09,1.2) for k in range(3)]
        for q in(-1,1): ball(F('b8352a' if q<0 else '2f7f86'),x+q*1.12,y,.10,.36,(1,1,.40))
    tag(name)
for k,(x,y) in enumerate(POSTS):
    turn(C('1f5f9a'),x,y,0,[(.22,0),(.24,.10),(.12,.16),(.10,.34)]); limb(W('5a3a28'),(x,y,.2),(x,y,2.0),.05,.04); rope(W('5a3a28'),[(x,y,1.95),(x+.12,y-.02,2.12),(x+.34,y-.04,2.12),(x+.42,y-.05,2.0)],[.035]*4); ball(BR(),x,y,2.05,.07); moon(x+.42,y-.05,1.62,'ffc95e',1,.19,.18)
    tag('post' if k==0 else 'post_%d'%k)      # (they're all one picture)
# ---- the way out: a tiled doorway of its own, and what shines in it (nothing: the game draws that)
px_,py=PORTAL; m=M_('f3dfb6','stone'); n=28; a_=lambda t:archz(t,1.15,2.15); hw=.72
for q in(-1,1): box(m,px_+q*(hw+.17),py,0,.34,.42,1.25); box(M_('c98f62','stone'),px_+q*(hw+.17),py-.02,0,.44,.52,.28); box(M_('c98f62','stone'),px_+q*(hw+.17),py-.02,1.12,.42,.48,.10)
for i in range(n):
    P0,P1=[Vector((px_+t*hw,py,a_(t))) for t in(-1+2*i/n,-1+2*(i+1)/n)]; d=P1-P0; nn=Vector((-d.z,0,d.x)).normalized(); r_=-math.atan2(d.z,d.x)
    c=(P0+P1)/2+nn*.15; prim('box',m,c,(0,r_,0),(d.length*.62,.19,.17),smooth=False); prim('box',C([TI[0],TI[2],TI[1],TI[2]][i%4]),(P0+P1)/2+nn*.13+Vector((0,-.20,0)),(0,r_,0),(d.length*.5,.03,.09),smooth=False)
ball(M_('e8b23a','metal'),px_,py,2.62,.10)
tag('portal')
# ---- light
world('ffffff',0); sun=[]; lamps=[]
def L(where,p,r,to): light(where,'ffffff',p,r); to.append(bpy.data.objects[-1] if False else [o for o in bpy.data.objects if o.type=='LIGHT'][-1])
def lights():
    k=lambda:{o.name for o in bpy.data.objects if o.type=='LIGHT'}
    light((0,0,0),'ffffff',3.14,.002,'SUN',(math.radians(36),0,math.radians(-28)))
    for cx in CX: light((cx-.6,3.3,2.5),'ffffff',36,.03); light((cx+.6,3.3,2.5),'ffffff',36,.03)
    a=k()
    for cx in CX: light((cx-.7,3.35,2.6),'ffffff',62,.25); light((cx+.7,3.35,2.6),'ffffff',62,.25); light((cx,.2,2.3),'ffffff',46,.3)
    for X,Y in POSTS: light((X+.42,Y-.35,1.7),'ffffff',36,.2)
    for X,Y in((-11.9,-4.2),(15.2,-3.9)): light((X,Y,1.6),'ffffff',24,.3)
    return a,k()-a
DAY,EVE=lights()
s.view_settings.view_transform='Standard'; s.cycles.use_denoising=False; s.cycles.max_bounces=0; s.cycles.diffuse_bounces=0
vl=bpy.context.view_layer; vl.use_pass_normal=vl.use_pass_diffuse_color=vl.use_pass_z=vl.use_pass_diffuse_direct=vl.use_pass_emit=True
def rect_of(layer):
    if layer=='ground': return (VIEW[0],px(0,2.6)[1],VIEW[2],VIEW[3]+VIEW[1]-px(0,2.6)[1])
    q=[px(*(o.matrix_world@Vector(c))) for o in bpy.data.objects if o.get('layer')==layer for c in o.bound_box]; x0,y0=[math.floor(min(p[i] for p in q))-2 for i in(0,1)]; x1,y1=[math.ceil(max(p[i] for p in q))+2 for i in(0,1)]
    x0,y0,x1,y1=max(x0,VIEW[0]),max(y0,VIEW[1]),min(x1,VIEW[0]+VIEW[2]),min(y1,VIEW[1]+VIEW[3])
    if layer=='back': y1=min(y1,px(0,2.4,0)[1])
    return (x0,y0,x1-x0,y1-y0)
def shoot(layer):
    x,y,w,h_=rect_of(layer); mx,my=x+w/2,y+h_/2; out={}
    for o in bpy.data.objects:
        if o.type in('MESH','CURVE','FONT'): o.visible_camera=o.get('layer')==layer
    up=Vector((0,math.sin(EL),math.cos(EL))); fw=Vector((0,-math.cos(EL),math.sin(EL))); c=cam(Vector((mx/S,0,0))+up*(-my/S)+fw*40,(math.pi/2-EL,0,0),ortho=max(w,h_)/S)
    s.render.resolution_x=round(w*TX); s.render.resolution_y=round(h_*TX); s.render.resolution_percentage=100
    for look,on,n_ in(('day',DAY,int(os.environ.get('Q','14'))),('eve',EVE,int(os.environ.get('Q','14')))):
        for o in bpy.data.objects:
            if o.type=='LIGHT': o.hide_render=o.name not in on
        s.cycles.samples=n_; get=exr(os.path.join(OUT,'_%s_%s'%(layer,look))); out[look]=get('Diffuse Direct','RGB').mean(-1).astype('f')
        if look=='day': out.update(col=get('Diffuse Color','RGB').astype('f'),n=get('Normal','XYZ').astype('f'),emit=get('Emission','RGB').astype('f'),z=get('Depth','Z')[...,0].astype('f'),a=get('Combined','A')[...,0].astype('f'))
        os.remove(os.path.join(OUT,'_%s_%s.exr'%(layer,look)))
    np.savez(os.path.join(OUT,layer+'.npz'),rect=[x,y,w,h_],**out); print('LAYER',layer,x,y,w,h_)
for l in WANT: shoot(l)
