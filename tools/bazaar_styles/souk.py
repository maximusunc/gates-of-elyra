import sys,os
LOOK=sys.argv[1]; A=sys.argv[2:]; sys.argv=['x','line']+A
HERE=os.path.dirname(os.path.abspath(__file__)); src=open(os.path.join(HERE,'scene.py')).read().split('# ---------- ground')[0]
exec(src.replace('__file__',repr(os.path.join(HERE,'scene.py'))).replace('T=tm((x,y,z),rz,sc); person','T=tl((x,y,z),rz,sc); person').replace('def folk','def tl(l,rz=0,s=1): return Matrix.Translation(l)@Matrix.Rotation(math.radians(-15),4,"X")@Matrix.Rotation(rz,4,"Z")@Matrix.Scale(s,4)\ndef folk'))
NIGHT=LOOK=='dusk'
g=random.Random(12)
# ---- pieces
def at(objs,M): return group(objs,M)
def rug(M,w,d,c,fr=True):
    """lies on the ground, its long side along x; stand it up with M"""
    a,b,e,f_=c; o=[box(F(a),0,0,0,w,d,.03,b=.005),box(F(b),0,0,.012,w-.16,d-.16,.03,b=.005),box(F(a),0,0,.024,w-.26,d-.26,.03,b=.005),box(F(e),0,0,.034,w-.56,d-.56,.03,b=.005)]
    n=max(1,int((w-.5)/.52)); 
    for i in range(n):
        x=(i-(n-1)/2)*.52; o+=[box(F(b),x,0,.05,.30,.30,.03,rot=(0,0,math.pi/4),b=.005),box(F(f_),x,0,.062,.16,.16,.03,rot=(0,0,math.pi/4),b=.005)]
    for i in range(int(w/.34)): 
        for q in(-1,1): o.append(box(F(f_),(i-(int(w/.34)-1)/2)*.34,q*(d/2-.15),.036,.09,.09,.025,rot=(0,0,math.pi/4),b=.003))
    if fr:
        for i in range(int(d/.17)):
            for q in(-1,1): o.append(box(F('f3e3bf'),q*(w/2+.05),(i-(int(d/.17)-1)/2)*.17,0,.12,.06,.02,b=.003))
    return at(o,M)
def hung(x,y,z,w,h_,c): return rug(tm((x,y,z-h_/2))@Matrix.Rotation(math.pi/2,4,'X')@Matrix.Rotation(math.pi/2,4,'Z'),h_,w,c)
def moon(x,y,z,c,kind=0,r=.17,drop=.4):   # mosaic lamps
    br=M_('c9943a','metal'); rope(M_('4a3524','metal'),[(x,y,z+drop+r),(x,y,z+r)],[.012,.012]); m=G(c)
    if kind==0: ball(m,x,y,z,r,(1,1,.95)); [ball(C(['c43f2f','2f6fa8','f6e6b0'][k%3]),x+r*.93*math.cos(k*.785),y+r*.93*math.sin(k*.785),z+(.04 if k%2 else -.05),.035) for k in range(8)]
    if kind==1: turn(m,x,y,z-r*1.3,[(.02,0),(r*.55,r*.55),(r*1.05,r*1.3),(r*.9,r*1.9),(r*.3,r*2.5)],10)
    if kind==2: turn(m,x,y,z-r*1.1,[(r*.6,0),(r*.9,r*.3),(r*.9,r*1.5),(r*.35,r*2.2)],6)
    if kind==3: turn(m,x,y,z-r*1.6,[(.02,0),(r*.5,r*.9),(r*.75,r*1.7),(r*.4,r*2.5),(r*.15,r*3.0)],12)
    cyl(br,x,y,z+r*.85,r*.5,.06,.5); ball(br,x,y,z-r*(1.05 if kind==0 else 1.35 if kind!=3 else 1.65),.03)
def spice(x,y,c,r=.30,h_=.42,z=0,sack='d9c39a'):
    turn(F(sack),x,y,z,[(r*.85,0),(r*1.05,h_*.5),(r*.92,h_*.9),(r*1.08,h_),(r*1.05,h_*1.08)]); turn(C(c),x,y,z+h_*.95,[(r*.95,0),(r*.62,r*.5),(r*.25,r*.95),(.01,r*1.12)])
def plate(x,y,z,c,c2,r=.2,face=True):
    rot=(math.pi/2-.25,0,0) if face else (0,0,0); M=tm((x,y,z))@Euler(rot).to_matrix().to_4x4()
    o=[cyl(C(c),0,0,0,r,.03),cyl(C('f6ecd2'),0,0,.012,r*.78,.03),cyl(C(c2),0,0,.024,r*.5,.03),cyl(C('f6ecd2'),0,0,.036,r*.2,.03)]+[ball(C(c),r*.64*math.cos(k*.785),r*.64*math.sin(k*.785),.043,r*.09) for k in range(8)]; at(o,M)
def teapot(x,y,z,s_=1,c='c9943a'):
    m=M_(c,'metal'); turn(m,x,y,z,[(.09*s_,0),(.17*s_,.10*s_),(.15*s_,.22*s_),(.06*s_,.30*s_),(.07*s_,.33*s_),(.01,.42*s_)]); rope(m,[(x+.14*s_,y,z+.10*s_),(x+.24*s_,y,z+.17*s_),(x+.29*s_,y,z+.30*s_)],[.03*s_,.022*s_,.015*s_]); rope(m,[(x-.13*s_,y,z+.24*s_),(x-.24*s_,y,z+.22*s_),(x-.24*s_,y,z+.10*s_),(x-.15*s_,y,z+.07*s_)],[.015*s_]*4)
def robe(x,y,z,rz,sc,c,c2=None,open_=False):
    o=[turn(F(c),0,0,.07,[(.20,0),(.185,.12),(.155,.30),(.125,.42)])]
    if c2: o+=[turn(F(c2),0,0,.065,[(.205,0),(.20,.045)]),turn(F(c2),0,0,.40,[(.150,0),(.150,.05)])]+([box(F(c2),0,-.155,.09,.05,.05,.34,rot=(-.18,0,0),b=.005)] if open_ else [])
    at(o,tl((x,y,z),rz,sc))
def scarf(x,y,z,rz,sc,c): at([ball(F(c),0,.045,.83,.25,(1,.92,1.0)),ball(F(c),0,.09,.64,.19,(1.05,.75,.9)),ball(F(c),0,-.02,.62,.17,(1.05,.95,.45))],tl((x,y,z),rz,sc))
def fez(x,y,z,rz,sc,c): at([cyl(F(c),0,.03,.96,.14,.17,.8),limb(F('2a1a1c'),(0,.03,1.13),(.13,.05,1.06),.012,.012)[0]],tl((x,y,z),rz,sc))
def turb(x,y,z,rz,sc,c,c2='e8b23a'): at([ball(F(c),0,.03,.91,.25,(1.05,1.0,.62)),ball(F(c),0,.02,1.02,.19,(1.05,1.,.72)),ball(M_(c2,'metal'),0,-.20,.97,.042)],tl((x,y,z),rz,sc))
# ---- the lane: worn flags, a tiled runner up its middle
box(M_('d9b48c','stone'),0,-1,-.2,44,24,.16); yy=2.3
pal=['ecd0a6','e6c698','efd7b0','e2bf90']
while yy>-9:
    h=g.uniform(.6,.85); x=-13+g.random()
    while x<13:
        w=g.uniform(.7,1.5); box(M_(g.choice(pal),'stone'),x+w/2,yy-h/2,-.14,w-.035,h-.035,.14,b=.03); x+=w
    yy-=h
# ---- the arcade: shops cut into it
BAY=[(-6.75,4.0,'e3a06c',4.45),(-2.55,4.2,'f0cf9a',4.25),(1.75,4.2,'d98b6a',4.6),(6.1,4.3,'eebf86',4.35),(10.4,4.3,'d98b6a',4.55),(-10.85,4.2,'f0cf9a',4.3)]; FY=2.75; HW=1.66
def archz(t,sp=1.85,ap=3.36,R=1.42): t=min(1,abs(t)); return sp+(ap-sp)*math.sqrt(max(0,R*R-(t+R-1)**2))/math.sqrt(R*R-(R-1)**2)
TI=['1f5f9a','2f9a98','f3e6c4','e8a62e']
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
    box(M_('e8c79a','stone'),cx,5.9,top-.1,w+.06,6.4,.1,b=.01)
    for i in range(int(w/.5)):
        X=cx-w/2+(i+.5)*w/int(w/.5); box(m,X,FY,top,.30,.30,.20,b=.02); prim('cyl',m,(X,FY,top+.20),(math.pi/2,0,0),(.15,.15,.15),n=20)
    # inside
    ic=['6b4668','7a4450','4b5a7a','5a4f6e','7a4450','4b5a7a'][bi]; box(M_(ic,'cloth'),cx,4.75,0,w,.1,3.4); [box(M_(ic,'cloth'),cx+q*(hw+.05),3.8,0,.1,1.9,3.3) for q in(-1,1)]
    box(W('a8703f'),cx,3.7,0,2*hw,2.0,.2)
def counter(cx,cl,cf,y=2.35,w=2.9):
    box(W('9a6236'),cx,y,0,w,.56,.70); box(F(cl),cx,y-.02,.70,w+.14,.66,.05,b=.02); box(F(cl),cx,y-.345,.36,w+.12,.03,.36,b=.005); 
    n=int(w/.42); [prim('box',F(cf),(cx-w/2+(i+.5)*w/n,y-.365,.55),(0,math.pi/4,0),(.085,.01,.085),smooth=False) for i in range(n)]; box(F(cf),cx,y-.35,.33,w+.12,.03,.07,b=.005)
def shelves(cx,zs=(.95,1.5)): [box(W('b57a45'),cx,4.5,zz,3.1,.36,.06) for zz in zs]
def drape(cx,c,c2):   # curtains tied back at the arch
    for q in(-1,1):
        sheet_(F(c),lambda u,v,q=q:(cx+q*(1.60-(.62*(1-v)**2+.06)*u-.03*math.sin(u*14)),2.98+.05*math.sin(u*14),2.55-1.15*v-.35*u*(1-v)),16,10,.03); ball(M_(c2,'metal'),cx+q*1.52,2.92,1.38,.07)
def sit(x,y,rz,sc,skin,hair,top,cush): # sat cross-legged on a cushion
    ball(F(cush),x,y,.10,.34,(1,1,.42)); T=tl((x,y,-.12),rz,sc); person(T,dict(skin=C(skin),hair=C(hair),top=F(top),legs=F(top),shoe=C(skin),eye=C('20160f')),0,0,(1,(.20,-.10,.47),(.10,-.24,.42))); at([ball(F(top),0,-.05,.30,.23,(1.25,1.0,.55))],T)
# 1 spices and tea
x=BAY[0][0]; drape(x,'b8352a','e8b23a'); shelves(x); counter(x,'2f7f86','f3e0b0')
SP=['d8452a','e8a21e','7a9a3a','b0521f','f0c94a','8a3a5a','c9702a','5f8f6a']
for r_,zz in enumerate((1.01,1.56)):
    for k in range(9): (pot if (k+r_)%2 else pot)(x-1.35+k*.34,4.45,zz,['f3e6c4','2f9a98','d8452a','1f5f9a','e8a62e'][(k*2+r_)%5],.34,.12,(k+r_)%3)
for k in range(4): spice(x-1.2+k*.46,2.35,SP[k],.17,.12,.75,'b57a45')
at([cyl(M_('c9943a','metal'),0,0,0,.10,.04),cyl(M_('c9943a','metal'),0,0,0,.02,.5),box(M_('c9943a','metal'),0,0,.48,.52,.03,.03)]+[cyl(M_('c9943a','metal'),q*.24,0,.18,.11,.03) for q in(-1,1)],tm((x+1.0,2.35,.75)))
for k,(dx,dy) in enumerate([(-1.75,1.55),(-1.1,1.62),(-.42,1.55),(.28,1.62),(-1.45,1.0),(-.75,1.02),(-.05,1.0)]): spice(x+dx,dy,SP[k],.29,.40)
for k in range(9): rope(F('d8452a' if k%2 else 'c43020'),[(x+.55+.13*(k%5),2.62,2.50-.05*(k%3)),(x+.55+.13*(k%5)+.02,2.60,2.2-.05*(k%3))],[.045,.012])
[ [ball(C('f3ead2'),x-1.0+.02*j,2.6,2.42-.13*j,.075) for j in range(4)] ]
folk(x+.15,3.3,.2,.1,1.5,'a86f48','2b1c16','e8d3ae','4a3a4a','3a261c',beard='2b1c16',arm=(1,(.22,-.12,.52),(.14,-.27,.60))); turb(x+.15,3.3,.2,.1,1.5,'2f7f86')
# 2 lamps and brass
x=BAY[1][0]; shelves(x,(.95,)); counter(x,'8f2540','e8b23a')
LC=['ffc95e','ff8a5a','7fe0d0','ffd98a','e79aff','8fb8ff','ffb04a','ff7f9a']
k=0
for yy,zz,n in((4.2,1.95,6),(3.1,2.1,5)):
    for i in range(n):
        t=(i-(n-1)/2)*(.50 if n==6 else .58); moon(x+t,yy,zz+.42*(1-abs(t)/1.5)+.12*(i%2),LC[k%8],k%4,.20 if yy>4 else .215,.6); k+=1
for i in range(6): (teapot(x-1.25+i*.5,4.42,1.01,.95) if i%2 else plate(x-1.25+i*.5,4.5,1.24,'c9943a','d8452a',.2))
teapot(x-1.05,2.35,.75,1.05); teapot(x-.55,2.38,.75,.8,'d9d2c4'); [cyl(M_('c9943a','metal'),x-.2+.16*q,2.25,.75,.055,.09,1.2) for q in range(3)]
for i in range(3): kx=x+.55+i*.36; at([cyl(M_('c9943a','metal'),0,0,0,.09,.04),turn(G(LC[(i*3)%8]),0,0,.04,[(.06,0),(.12,.10),(.10,.2),(.03,.28)],8)],tm((kx,2.35,.75)))
folk(x+.12,3.42,.2,-.15,1.46,'f0c9a4','6a3320','2f9a98','2f9a98','5a3a28',arm=(-1,(-.24,-.10,.55),(-.24,-.26,.66))); scarf(x+.12,3.42,.2,-.15,1.46,'e8a62e')
for i,(dx,dy,s_) in enumerate(((-1.55,1.65,1.6),(-1.0,1.5,1.2),(1.35,1.6,1.5))): teapot(x+dx,dy,.0,s_*1.15)
plate(x+.82,1.75,.30,'c9943a','2f6fa8',.32); 
# 3 rugs and things for the home: gone for tea
x=BAY[2][0]; counter(x,'3f6f4a','f3e0b0',w=2.9); shelves(x,(1.5,))
RG=[('9c2f35','f0c98a','2a5a78','e8a62e'),('27597a','f3e0b0','9c2f35','e8a62e'),('c9772c','f6e6c4','6b2f45','2f9a98'),('3f6f4a','f3dfa8','a83a3a','f0c98a')]
for k in range(3): hung(x-1.05+k*1.05,4.62-.0*k,1.45,.92,1.15,RG[(k+1)%4]) if False else None
for k in range(6): cyl(F(RG[k%4][0]),x-1.35+k*.27,4.15,.2,.12,1.15+.12*(k%2)); [cyl(F(RG[k%4][1]),x-1.35+k*.27,4.15,.2+z_,.125,.07) for z_ in(.25,.85)]
for k in range(5): 
    for j in range(2+(k%2)): ball(F([ '2f9a98','e8a62e','b8352a','8a5a9a','f0e0b8'][(k+j*2)%5]),x+.45+k*.0+.42*(k%3),3.7+.45*(k//3),.34+.20*j,.24,(1,.9,.45))
for k in range(8): pot(x-1.35+k*.38,4.45,1.56,['2f9a98','f3e6c4','1f5f9a','d8452a','e8a62e'][k%5],.34,.13,k%3)
moon(x-.9,3.2,2.12,'ffc95e',1,.17,.5); moon(x+.95,3.2,2.12,'ff8a5a',3,.15,.5)
box(M_('2f3a40','paper'),x-.35,2.18,.76,1.36,.05,.62,rot=(-.2,0,0)); box(W('9a6236'),x-.35,2.20,.73,1.48,.05,.72,rot=(-.2,0,0))
t=sign('BACK SOON',x-.35,2.09,1.16,.225,'f6ecd2'); t.rotation_euler=(math.radians(78),0,0); t=sign('gone for tea',x-.35,2.13,.93,.17,'f0c94a'); t.rotation_euler=(math.radians(78),0,0)
pot(x+.7,2.35,.75,'1f5f9a',.42,.15,0); pot(x+1.1,2.35,.75,'e8a62e',.3,.13,1)
hung(BAY[2][0]-2.1,FY-.32,2.75,.80,1.75,RG[1]); hung(BAY[2][0]+2.13,FY-.32,2.75,.80,1.75,RG[2])
rug(tm((x-1.1,1.42,.0),.0),1.5,.75,RG[0]); [rug(tm((x-1.12+.03*k,1.44,.06+.07*k),.03*k),1.4-.05*k,.70,RG[(k+1)%4]) for k in range(4)]
cyl(M_('c9943a','metal'),x+1.0,1.45,.42,.42,.04); [limb(W('7a4a2a'),(x+1.0+.28*a,1.45+.2*b,0),(x+1.0-.2*a,1.45-.15*b,.42),.03,.03) for a,b in((1,1),(-1,1),(1,-1),(-1,-1))]; teapot(x+.95,1.5,.46,.75); [cyl(C('f3e6c4'),x+1.22,1.35+.2*q,.46,.05,.08,1.2) for q in(0,1)]
# 4 rods and tools
x=BAY[3][0]; counter(x,'5a3f7a','f0c94a'); shelves(x); drape(x,'2f7f86','c9943a')
for k in range(6):
    xx=x-1.3+k*.22; rope(W(['c79a55','6e4a2a','d8a860','8a3f35','4f6f5a','c79a55'][k]),[(xx,3.95,.25),(xx+.08,4.1,1.4),(xx+.24,4.05,2.4)],[.04,.03,.014]); cyl(M_('c9943a','metal'),xx+.02,3.92,.6,.07,.06,rot=(0,math.pi/2,0))
for k in range(5): xx=x+.05+k*.32; ball(C(['d8452a','2f9a98','e8a62e'][k%3]),xx,4.42,1.12,.11); ball(C('f6ecd2'),xx,4.40,1.17,.10); (cyl(M_('c9943a','metal'),xx,4.45,1.56,.09,.22,.7) if k%2 else pot(xx,4.45,1.56,'2f9a98',.28,.11,1))
prim('cyl',M_('c9943a','metal'),(x-.75,2.3,.86),(0,math.pi/2,.5),(.065,.065,.2)); prim('cyl',C('8a3f35'),(x-.45,2.46,.86),(0,math.pi/2,.5),(.09,.09,.16))
cyl(M_('c9943a','metal'),x+.0,2.3,.75,.16,.06); cyl(M_('f6ecd2','paper'),x+.0,2.3,.81,.13,.012); 
turn(M_('5fa08a','metal'),x+.65,2.35,.75,[(.16,0),(.16,.24),(.10,.28),(.10,.31)]); limb(M_('5fa08a','metal'),(x+.78,2.35,.85),(x+1.05,2.35,1.08),.03,.025)
ball(M_('8fd0e0','glass'),x-1.2,2.35,.95,.17); cyl(W('7a4a2a'),x-1.2,2.35,.75,.14,.08)
folk(x+.35,3.3,.2,.15,1.48,'7a4a30','cfc6b8','8a3f35','3f4f5a','2a1c14',apron='e8d3ae',beard='cfc6b8',arm=(1,(.24,-.08,.50),(.20,-.24,.47))); fez(x+.35,3.3,.2,.15,1.48,'b8352a')
for i in range(3): box(W('b57a45'),x-1.25+i*.75,1.6,0,.62,.55,.38); [ball(C(['d8452a','e8a62e','2f9a98'][i]),x-1.25+i*.75-.2+.2*(j%3),1.48+.2*(j//3),.42,.10) for j in range(6)]
# roofs: small domes, washing, a cat
for X,z_,c,r in((-5.6,4.45,'2f9a98',.62),(3.2,4.6,'1f6f9a',.66),(-1.7,4.25,'e8c08a',.5),(7.2,4.35,'2f9a98',.55)): cyl(M_('f3dfb6','stone'),X,3.6,z_,r*1.0,.22); turn(C(c),X,3.6,z_+.2,[(r*.92,0),(r*1.0,r*.35),(r*.8,r*.8),(r*.35,r*1.15),(.02,r*1.4)]); ball(M_('e8b23a','metal'),X,3.6,z_+.2+r*1.45,.07)
kit={q:C(v) for q,v in dict(coat='6a6470',default='6a6470',cream='f3ead6',saddle='544f5c',sock='f3ead6',nose='d98a86',eyes='20160f').items()}
critter('cat',tm((.9,3.25,4.6),1.2,1.7),kit,'walk',3)
# ---- people in the lane
def who(x,y,rz,sc,skin,hair,top,skirt=None,c2=None,head=None,hc=None,op=False,**k):
    folk(x,y,0,rz,sc,skin,hair,top,k.pop('legs','5a4636'),k.pop('shoe','5a3a28'),**k)
    if skirt: robe(x,y,0,rz,sc,skirt,c2,op)
    if head: dict(turb=turb,scarf=scarf,fez=fez)[head](x,y,0,rz,sc,hc)
who(-5.55,.05,math.pi+.35,1.42,'e8bd96','4a2a1c','2a5a9a','2a5a9a','f0c94a','scarf','f3e0b8')
who(-3.35,.72,math.pi-.2,1.44,'8a5a3c','20160f','e8a62e','e8a62e','8f2540','turb','f3e6c4')
who(-2.35,.55,math.pi+.35,1.12,'8a5a3c','20160f','c8553d',legs='3f6f73')
who(5.4,.62,math.pi-.15,1.44,'f0c9a4','d9a040','8a5a9a','8a5a9a','f3e0b8',bun=True)
who(4.0,-.95,1.15,1.44,'c98f66','6a3a20','d8703a','d8703a','f3e0b8','scarf','2f9a98',step=.3,carry='basket')
who(-3.9,-1.55,.85,1.46,'d9a57c','4a2a1c','3f6f4a','e8d3ae','3f6f4a','fez','b8352a',carry='cup',arm=(1,(.18,-.12,.52),(.05,-.24,.55)),beard='6a4a34')
who(2.25,-.35,-1.2,1.44,'7a4a30','20160f','f0e0b8','f0e0b8','1f5f9a','turb','1f5f9a',step=.3,op=True)
who(6.6,-.75,-.9,1.44,'e8bd96','20160f','2a5a9a','2a5a9a','e8a62e','scarf','e8a62e',step=.2)
who(-7.55,-.75,.9,1.40,'7a4a30','20160f','b8352a','b8352a','f0c94a','turb','e8a62e',step=.2)
who(1.05,.25,math.pi-.5,1.38,'d9a57c','4a2a1c','c8553d','c8553d','f3e0b8','fez','3f6f4a')
for k,(X,Y) in enumerate(((-.62,1.5),(-.35,1.1),(3.85,1.5),(4.1,1.05))): turn(W('c08a4a'),X,Y,0,[(.20,0),(.29,.16),(.27,.30),(.30,.34)],20); [ball(C([['e8a62e','f0b840'],['8a3a5a','6a2f50'],['7a9a3a','94ad4a'],['d8452a','c43020']][k][j%2]),X+.15*math.cos(j*1.05)*(j<6),Y+.15*math.sin(j*1.05)*(j<6),.36+.07*(j==6),.085) for j in range(7)]
folk(-.05,-1.35,0,.25,1.46,'e3b48c','5a3420','2f9a98','3f3a6a','7a4a2a',step=.55)
fur={'coat':C('e0722a'),'default':C('e0722a'),'cream':C('f8ecd6'),'saddle':C('c25a20'),'sock':C('3a2218'),'nose':C('20160f'),'eyes':C('20160f')}
critter('fox',tm((1.35,-1.6,0),-.75,2.0),fur,'trot',3)
# ---- the fountain, tiled
fx,fy=-5.9,-1.95
def octa(m,r,z,h_): prim('cyl',m,(fx,fy,z+h_/2),(0,0,math.pi/8),(r,r,h_/2),smooth=False,n=8)
octa(M_('f3dfb6','stone'),1.42,0,.42); octa(C('1f5f9a'),1.30,.38,.06); octa(C('5cc4c4'),1.14,.41,.05)
for k in range(8):
    a=k*math.pi/4; 
    for j in(-.36,0,.36): p_=Vector((fx,fy,.21))+Vector((math.cos(a),math.sin(a),0))*1.325+Vector((-math.sin(a),math.cos(a),0))*j; prim('box',C(TI[1] if j else TI[0]),p_,(math.pi/4 if False else 0,0,a),(.015,.13,.13),smooth=False); 
turn(M_('f3dfb6','stone'),fx,fy,.4,[(.28,0),(.15,.25),(.15,.55),(.55,.72),(.60,.80),(.48,.80),(.10,.74),(.10,1.0),(.02,1.08)],16); cyl(C('5cc4c4'),fx,fy,1.13,.5,.04)
# ---- floor-sellers' carpets on the near side
rug(tm((3.3,-3.05,0)),3.3,1.5,RG[0])
for k in range(5): plate(2.2+k*.5,-2.72,.09,['1f5f9a','2f9a98','d8452a','e8a62e','1f5f9a'][k],['e8a62e','d8452a','1f5f9a','2f9a98','d8452a'][k],.22,False)
for k in range(5): pot(2.15+k*.46,-3.3,.06,['2f9a98','f3e6c4','1f5f9a','d8452a','e8a62e'][k],.42,.16,k%3)
sit(5.35,-2.75,-1.35,1.46,'c98f66','cfc6b8','8f2540','2f9a98'); turb(5.35,-2.75,-.12,-1.35,1.46,'f3e6c4','d8452a')
rug(tm((-2.0,-3.35,0)),2.7,1.2,RG[1])
for k in range(3): 
    for j in range(2): ball(F(['e8a62e','b8352a','8a5a9a','2f9a98','f0e0b8','3f6f4a'][k+3*j]),-2.75+k*.75,-3.35+.0*j,.20+.22*j,.30,(1,.9,.42))
for X,Y in((7.6,-1.5),(-8.0,-.2)): 
    turn(C('1f5f9a'),X,Y,0,[(.28,0),(.42,.35),(.36,.6),(.44,.66)]); cyl(C('6a4a34'),X,Y,.55,.38,.06); limb(W('8a5a34'),(X,Y,.6),(X+.05,Y,1.35),.06,.05)
    for k in range(22): ball(C(['5f9a4a','4c8542','74ad54'][k%3]),X+.52*math.cos(k*2.4)*math.sqrt((k+1)/22),Y+.42*math.sin(k*2.4)*math.sqrt((k+1)/22),1.75+.38*(1-(k/22)**2)-.1*(k%2),.26,n=12)
    for k in range(7): ball(C('f0912a'),X+.6*math.cos(k*2.1)*.8,Y-.42-.1*(k%2),1.5+.55*(k%4)/4,.085)
# the orange-juice barrow
def barrow(X,Y):
    box(W('2f7f86'),X,Y,.45,1.5,.75,.30); box(W('f0c98a'),X,Y,.75,1.62,.86,.05); [prim('cyl',W('b57a45'),(X+q*.0-.45,Y-.42*q,.34),(math.pi/2,0,0),(.34,.34,.04)) for q in(1,)]; prim('cyl',W('f0c98a'),(X-.45,Y-.47,.34),(math.pi/2,0,0),(.10,.10,.03)); limb(W('7a4a2a'),(X+.6,Y-.3,.45),(X+.6,Y-.3,0),.04,.04)
    for l in range(3):
        for i in range(5-l):
            for j in range(max(1,3-l)): ball(C('f0912a'),X-.1+(i-(4-l)/2)*.2,Y+(j-(max(1,3-l)-1)/2)*.2,.88+.15*l,.105)
barrow(7.3,-3.25)
# strings of lamps across
def strung(a,b,sag,n,f):
    P=lambda t:Vector(a).lerp(Vector(b),t)-Vector((0,0,sag*4*t*(1-t))); rope(C('4a3524'),[P(i/40) for i in range(41)],[.012]*41); [f(P((i+.5)/n),i) for i in range(n)]
strung((-4.65,2.5,3.15),(-.4,2.5,3.15),.16,0,lambda p,i:0)
for a,b,n in((-8.8,-4.65,6),(-4.65,-.4,6),(-.4,3.9,6),(3.9,8.4,6)): strung((a,2.35,4.0),(b,2.35,4.0),.22,n,lambda p,i:moon(p.x,p.y,p.z-.20,LC[(i*3+n)%8],i%4,.10,.06))
strung((-9.5,-1.0,3.2),(-3.6,-4.2,1.0),.3,6,lambda p,i:moon(p.x,p.y,p.z-.24,LC[i%8],i%4,.12,.1)) if False else None
# ---- the slatted roof: never seen, only its light
if not NIGHT:
    rr=random.Random(3)
    for a,b in((-9.6,-1.2),(1.2,9.6)):
        X=a
        while X<b: o=box(W('8a5a34'),X+2.6+rr.uniform(-.04,.04),-4.75,6.2,.17,5.3,.03,rot=(0,0,-.05),b=0); o.visible_camera=False; X+=.47
# ---- light, camera
o=cam((0,-30*math.cos(EL),30*math.sin(EL)),(math.pi/2-EL,0,0),ortho=17.8); up=Vector((0,math.sin(EL),math.cos(EL))); o.location+=up*1.72
world('ffffff',0)
if NIGHT:
    for cx,*_ in BAY: light((cx-.7,3.35,2.6),'ffffff',62,.25); light((cx+.7,3.35,2.6),'ffffff',62,.25); light((cx,.2,2.3),'ffffff',46,.3)
    for i in range(5): light((-7+i*3.5,-2.6,2.2),'ffffff',34,.3)
else:
    light((0,0,0),'ffffff',3.14,.002,'SUN',(math.radians(36),0,math.radians(-28)))
    for cx,*_ in BAY: light((cx-.6,3.3,2.5),'ffffff',36,.03); light((cx+.6,3.3,2.5),'ffffff',36,.03)
s.view_settings.view_transform='Standard'; s.cycles.use_denoising=False; s.cycles.max_bounces=0; s.cycles.diffuse_bounces=0
vl=bpy.context.view_layer; vl.use_pass_normal=vl.use_pass_diffuse_color=vl.use_pass_z=vl.use_pass_diffuse_direct=vl.use_pass_emit=True
for ob in bpy.data.objects:
    if ob.type=='LIGHT' and ob.data.type!='SUN': ob.data.use_shadow=True
get=exr('souk_'+LOOK); np.savez('souk_%s.npz'%LOOK,col=get('Diffuse Color','RGB'),n=get('Normal','XYZ'),d=get('Diffuse Direct','RGB'),emit=get('Emission','RGB'),z=get('Depth','Z'))
