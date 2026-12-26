"""The inside of every shop and what stands in front of it, each built round x=0 (its keeper stands at y 3.3, the counter at 2.35).
terraces.py moves the counter and the goods over to leave the keeper a way out."""
from kit import *
TI=['1f5f9a','2f9a98','f3e6c4','e8a62e']; FY=2.75
RG=[('9c2f35','f0c98a','2a5a78','e8a62e'),('27597a','f3e0b0','9c2f35','e8a62e'),('c9772c','f6e6c4','6b2f45','2f9a98'),('3f6f4a','f3dfa8','a83a3a','f0c98a')]
BR=lambda: M_('c9943a','metal')
def at(objs,M): return group([o for q in objs for o in(q if isinstance(q,list) else [q])],M)      # (one thing, moved as one)
def counter(cx,cl,cf,y=2.35,w=2.9):
    box(W('9a6236'),cx,y,0,w,.56,.70); box(F(cl),cx,y-.02,.70,w+.14,.66,.05,b=.02); box(F(cl),cx,y-.345,.36,w+.12,.03,.36,b=.005); 
    n=int(w/.42); [prim('box',F(cf),(cx-w/2+(i+.5)*w/n,y-.365,.55),(0,math.pi/4,0),(.085,.01,.085),smooth=False) for i in range(n)]; box(F(cf),cx,y-.35,.33,w+.12,.03,.07,b=.005)
def shelves(cx,zs=(.95,1.5)): [box(W('b57a45'),cx,4.5,zz,3.1,.36,.06) for zz in zs]
def drape(cx,c,c2):   # curtains tied back at the arch
    for q in(-1,1):
        sheet_(F(c),lambda u,v,q=q:(cx+q*(1.60-(.62*(1-v)**2+.06)*u-.03*math.sin(u*14)),2.98+.05*math.sin(u*14),2.55-1.15*v-.35*u*(1-v)),16,10,.03); ball(M_(c2,'metal'),cx+q*1.52,2.92,1.38,.07)

def bench(x,y,w,d,h_,c='9a6236'): box(W(c),x,y,0,w,d,h_)
def coat(x,y,z,c,c2):
    o=[sheet_(F(c),lambda u,v:((u-.5)*(.50+.34*v),-.05*math.sin(u*9),-.95*v-.10*abs(u-.5)*2*(1-v)),14,8,.05),box(F(c2),0,-.05,-.98,.09,.06,.95,b=.01),box(F(c2),0,-.02,-1.0,.86,.10,.09,b=.01)]
    for q in(-1,1): o+=limb(F(c),(q*.22,0,-.10),(q*.44,-.02,-.55),.085,.10)+[ball(F(c2),q*.45,-.02,-.58,.10,(1,1,.6))]
    at(o,tm((x,y,z)))
def tray(x,y,z,c,n=9,r=.33):
    cyl(BR(),x,y,z,r,.05,1.08); [ball(C(c[j%len(c)]),x+(j%3-1)*.17,y+(j//3-1)*.15,z+.10,.075,(1,1,.8)) for j in range(n)]
def oud(x,y,z,s_,c='c97a36',r=0):
    at([ball(W(c),0,0,0,.30,(1,.45,1.2)),cyl(W('f0cf9a'),0,-.10,0,.25,.04,rot=(math.pi/2,0,0)),cyl(W('4a2f22'),0,-.13,.02,.075,.03,rot=(math.pi/2,0,0)),box(W('4a2f22'),0,-.06,.30,.075,.05,.62,b=.01),box(W('4a2f22'),0,.04,.90,.085,.16,.07,b=.01)]+[rope(C('f6ecd2'),[(q,-.16,-.22),(q*.7,-.12,.85)],[.006,.006]) for q in(-.03,0,.03)],tm((x,y,z),0,s_)@Matrix.Rotation(r,4,'Y'))
def drum(x,y,z,c,r=.22,h_=.45): turn(C(c),x,y,z,[(r*.75,0),(r*.5,h_*.45),(r*.98,h_*.85),(r,h_)]); cyl(C('f6ecd2'),x,y,z+h_,r*.95,.03); [ball(C('f3e6c4'),x+r*.75*math.cos(j*1.05),y+r*.75*math.sin(j*1.05),z+h_*.72,.03) for j in range(6)]
def potter():
    x=0; counter(x,'c9772c','f6e6c4'); shelves(x); PC=['1f5f9a','f3e6c4','2f9a98','d8703a','e8a62e','8f2540']
    for r_,zz in enumerate((1.01,1.56)):
        for k in range(8): pot(x-1.32+k*.38,4.45,zz,PC[(k*2+r_)%6],.36+.06*(k%2),.15,(k+r_)%3)
    for k in range(5): plate(x-1.2+k*.6,4.58,2.35,PC[k],PC[(k+3)%6],.22)
    cyl(W('7a4a2a'),x-.75,2.3,.75,.24,.07); turn(C('b5653a'),x-.75,2.3,.82,[(.10,0),(.17,.12),(.15,.24),(.08,.32),(.11,.37)])      # (one still on the wheel)
    for k in range(3): pot(x+.05+k*.42,2.33,.75,PC[(k*2+1)%6],[.42,.28,.36][k],.16,k)
    for k,(dx,dy,h_,r) in enumerate(((-1.55,1.6,.95,.33),(-.95,1.55,.70,.28),(-1.2,1.12,.45,.24),(1.3,1.6,1.0,.34),(.72,1.58,.62,.27),(1.05,1.15,.42,.24))): pot(x+dx,dy,0,PC[(k*2)%6],h_,r,[0,2,1,2,0,1][k])
def tea():
    x=0; drape(x,'b8352a','e8b23a'); shelves(x); counter(x,'2f7f86','f3e0b0')
    SP=['d8452a','e8a21e','7a9a3a','b0521f','f0c94a','8a3a5a','c9702a','5f8f6a']
    for r_,zz in enumerate((1.01,1.56)):
        for k in range(9): (pot if (k+r_)%2 else pot)(x-1.35+k*.34,4.45,zz,['f3e6c4','2f9a98','d8452a','1f5f9a','e8a62e'][(k*2+r_)%5],.34,.12,(k+r_)%3)
    for k in range(4): spice(x-1.2+k*.46,2.35,SP[k],.17,.12,.75,'b57a45')
    at([cyl(M_('c9943a','metal'),0,0,0,.10,.04),cyl(M_('c9943a','metal'),0,0,0,.02,.5),box(M_('c9943a','metal'),0,0,.48,.52,.03,.03)]+[cyl(M_('c9943a','metal'),q*.24,0,.18,.11,.03) for q in(-1,1)],tm((x+1.0,2.35,.75)))
    for k,(dx,dy) in enumerate([(-1.75,1.55),(-1.1,1.62),(-.42,1.55),(.28,1.62),(-1.45,1.0),(-.75,1.02),(-.05,1.0)]): spice(x+dx,dy,SP[k],.29,.40)
    for k in range(9): rope(F('d8452a' if k%2 else 'c43020'),[(x+.55+.13*(k%5),2.62,2.50-.05*(k%3)),(x+.55+.13*(k%5)+.02,2.60,2.2-.05*(k%3))],[.045,.012])
    [ [ball(C('f3ead2'),x-1.0+.02*j,2.6,2.42-.13*j,.075) for j in range(4)] ]
def lamps():
    x=0; shelves(x,(.95,)); counter(x,'8f2540','e8b23a')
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
def weaver():
    x=0; counter(x,'3f6f4a','f3e0b0',w=2.9); shelves(x,(1.5,))
    for k in range(6): cyl(F(RG[k%4][0]),x-1.35+k*.27,4.15,.2,.12,1.15+.12*(k%2)); [cyl(F(RG[k%4][1]),x-1.35+k*.27,4.15,.2+z_,.125,.07) for z_ in(.25,.85)]
    for k in range(5): 
        for j in range(2+(k%2)): ball(F([ '2f9a98','e8a62e','b8352a','8a5a9a','f0e0b8'][(k+j*2)%5]),x+.45+k*.0+.42*(k%3),3.7+.45*(k//3),.34+.20*j,.24,(1,.9,.45))
    for k in range(8): pot(x-1.35+k*.38,4.45,1.56,['2f9a98','f3e6c4','1f5f9a','d8452a','e8a62e'][k%5],.34,.13,k%3)
    moon(x-.9,3.2,2.12,'ffc95e',1,.17,.5); moon(x+.95,3.2,2.12,'ff8a5a',3,.15,.5)
    for k in range(5): ball(F(['b8352a','e8a62e','2f9a98','8a5a9a','f3e6c4'][k]),x-1.15+.36*k,2.33,.90,.155)
    at([box(W('c79a55'),0,0,.75,.05,.05,.62),box(W('c79a55'),.5,0,.75,.05,.05,.62),box(W('c79a55'),.25,0,1.33,.56,.05,.05),box(F('b8352a'),.25,.0,.80,.42,.03,.2,b=0),box(F('f0c98a'),.25,.0,1.0,.42,.03,.08,b=0)],tm((x-1.4,3.75,.0)))
    pot(x+.7,2.35,.75,'1f5f9a',.42,.15,0); pot(x+1.1,2.35,.75,'e8a62e',.3,.13,1)
    hung(x-2.1,FY-.32,2.75,.80,1.75,RG[1]); hung(x+2.13,FY-.32,2.75,.80,1.75,RG[2])
    rug(tm((x-1.1,1.42,.0),.0),1.5,.75,RG[0]); [rug(tm((x-1.12+.03*k,1.44,.06+.07*k),.03*k),1.4-.05*k,.70,RG[(k+1)%4]) for k in range(4)]
    cyl(M_('c9943a','metal'),x+1.0,1.45,.42,.42,.04); [limb(W('7a4a2a'),(x+1.0+.28*a,1.45+.2*b,0),(x+1.0-.2*a,1.45-.15*b,.42),.03,.03) for a,b in((1,1),(-1,1),(1,-1),(-1,-1))]; teapot(x+.95,1.5,.46,.75); [cyl(C('f3e6c4'),x+1.22,1.35+.2*q,.46,.05,.08,1.2) for q in(0,1)]
def rods():
    x=0; counter(x,'5a3f7a','f0c94a'); shelves(x); drape(x,'2f7f86','c9943a')
    for k in range(6):
        xx=x-1.3+k*.22; rope(W(['c79a55','6e4a2a','d8a860','8a3f35','4f6f5a','c79a55'][k]),[(xx,3.95,.25),(xx+.08,4.1,1.4),(xx+.24,4.05,2.4)],[.04,.03,.014]); cyl(M_('c9943a','metal'),xx+.02,3.92,.6,.07,.06,rot=(0,math.pi/2,0))
    for k in range(5): xx=x+.05+k*.32; ball(C(['d8452a','2f9a98','e8a62e'][k%3]),xx,4.42,1.12,.11); ball(C('f6ecd2'),xx,4.40,1.17,.10); (cyl(M_('c9943a','metal'),xx,4.45,1.56,.09,.22,.7) if k%2 else pot(xx,4.45,1.56,'2f9a98',.28,.11,1))
    prim('cyl',M_('c9943a','metal'),(x-.75,2.3,.86),(0,math.pi/2,.5),(.065,.065,.2)); prim('cyl',C('8a3f35'),(x-.45,2.46,.86),(0,math.pi/2,.5),(.09,.09,.16))
    cyl(M_('c9943a','metal'),x+.0,2.3,.75,.16,.06); cyl(M_('f6ecd2','paper'),x+.0,2.3,.81,.13,.012); 
    turn(M_('5fa08a','metal'),x+.65,2.35,.75,[(.16,0),(.16,.24),(.10,.28),(.10,.31)]); limb(M_('5fa08a','metal'),(x+.78,2.35,.85),(x+1.05,2.35,1.08),.03,.025)
    ball(M_('8fd0e0','glass'),x-1.2,2.35,.95,.17); cyl(W('7a4a2a'),x-1.2,2.35,.75,.14,.08)
    for i in range(3): box(W('b57a45'),x-1.25+i*.75,1.6,0,.62,.55,.38); [ball(C(['d8452a','e8a62e','2f9a98'][i]),x-1.25+i*.75-.2+.2*(j%3),1.48+.2*(j//3),.42,.10) for j in range(6)]
def tailor():
    x=0; counter(x,'2f6f78','e8a62e'); shelves(x,(1.5,)); drape(x,'8a3a5a','e8b23a')
    rope(W('7a4a2a'),[(x-1.6,3.95,2.32),(x+1.6,3.95,2.32)],[.03,.03])
    for k,(a,b) in enumerate((('b8352a','f0c94a'),('f3e0b0','1f5f9a'),('5a3f7a','e8a62e'))): coat(x-1.0+k*1.0,3.95,2.28,a,b)
    for k in range(6): (cyl(F(['b8352a','1f5f9a','3f6f4a'][k%3]),x-1.3+k*.5,4.45,1.56,.15,.22,.8) if k%2 else (ball(F('f3e6c4' if k else 'e8a62e'),x-1.3+k*.5,4.45,1.68,.22,(1.05,1,.65)),ball(BR(),x-1.3+k*.5,4.24,1.72,.04)))
    for k in range(5): prim('cyl',F(['b8352a','e8a62e','2f9a98','8a5a9a','f3e6c4'][k]),(x-1.2+k*.22,2.33,.87),(math.pi/2,0,0),(.11,.11,.29))
    turn(W('c9a06a'),x+.55,2.33,.75,[(.10,0),(.03,.03),(.03,.18),(.12,.22),(.17,.36),(.15,.5),(.05,.56)]); ball(F('f3e6c4'),x+.55,2.33,1.36,.20,(1.05,1,.6)); ball(BR(),x+.55,2.14,1.38,.04)
    box(W('7a4a2a'),x+1.1,2.33,.75,.34,.26,.10); [cyl(C(['b8352a','f0c94a','2f9a98'][k]),x+1.0+.1*k,2.3,.85,.04,.12) for k in range(3)]
    for q in(-1,1):
        limb(W('8a5a34'),(x+q*1.5,1.5,0),(x+q*1.5,1.5,1.5),.04,.035); cyl(W('8a5a34'),x+q*1.5,1.5,0,.2,.05); ball(F('e8a62e' if q<0 else '1f5f9a'),x+q*1.5,1.5,1.52,.22,(1.05,1,.65)); sheet_(F('8f2540' if q<0 else 'f0c98a'),lambda u,v,q=q:(x+q*1.5+(u-.5)*(.30+.16*v),1.42-.03*math.sin(u*9),1.32-.85*v),10,6,.05)
    for k in range(3): box(W('b57a45'),x-.8+k*.8,1.6,0,.66,.5,.30); [box(F(['b8352a','f3e6c4','2f9a98','e8a62e','8a5a9a','3f6f4a'][(k*2+j)%6]),x-.8+k*.8,1.6,.28+.10*j,.54,.4,.10,b=.04) for j in range(3-(k%2))]
def baker():
    x=0; counter(x,'b8352a','f6e6c4'); shelves(x); LO=['d9924a','c97a36','e8b06a']
    for r_,zz in enumerate((1.01,1.56)):
        for k in range(6): ball(C(LO[(k+r_)%3]),x-1.25+k*.5,4.4,zz+.10,.17,(1.25 if (k+r_)%2 else 1,1,.75))
    for k in range(4): cyl(C(LO[k%3]),x-1.1+k*.73,4.62,2.2,.27,.05,rot=(math.pi/2-.2,0,0)); [ball(C('f6e6c4'),x-1.1+k*.73+.13*math.cos(j*1.26),4.55,2.22+.13*math.sin(j*1.26),.025) for j in range(5)]
    tray(x-1.0,2.33,.75,['f3a0a8','f6ecd2']); tray(x-.25,2.33,.75,['e8a62e','c97a36']); tray(x+.5,2.33,.75,['8fb04a','f6ecd2'])
    for j in range(3): [ball(C('d98a3a'),x+1.15+(i-(2-j)/2)*.17,2.33,.83+.13*j,.09) for i in range(3-j)]
    for k,dx in enumerate((-1.4,-.65,.75,1.45)): turn(W('c08a4a'),x+dx,1.5,0,[(.22,0),(.31,.18),(.29,.34),(.33,.38)],20); [(limb(C(LO[(j+k)%3]),(x+dx-.12+.12*(j%3),1.55-.1*(j//3),.3),(x+dx-.2+.2*(j%3),1.5-.1*(j//3),.85),.065,.06) if k%2 else ball(C(LO[(j+k)%3]),x+dx+.15*math.cos(j*1.26),1.5+.13*math.sin(j*1.26),.42+.05*(j%2),.13,(1.15,1,.8))) for j in range(5)]
def music():
    x=0; counter(x,'5a3f7a','e8a62e'); shelves(x,(.95,)); drape(x,'c9772c','c9943a')
    for k in range(3): oud(x-1.05+k*1.05,4.45,1.62,.95,['c97a36','8a3f35','d8a860'][k],.18-.18*k)
    for k in range(5): drum(x-1.2+k*.6,4.42,1.01,['1f5f9a','d8452a','2f9a98','e8a62e','8a5a9a'][k],.18,.36) if k!=2 else None
    for k in range(5): rope(W(['d8a860','8a3f35','c97a36'][k%3]),[(x-1.15+k*.15,2.1,.80),(x-1.05+k*.15,2.55,.80)],[.03,.03])
    [cyl(BR(),x+.0+.24*k,2.33,.75,.085,.15,.4) for k in range(3)]; drum(x+.95,2.33,.75,'2f9a98',.21,.36)
    drum(x-1.4,1.5,0,'d8452a',.36,.8); drum(x-.75,1.45,0,'1f5f9a',.30,.6); drum(x+1.35,1.5,0,'e8a62e',.34,.72); oud(x+.65,1.6,.42,1.05,'c97a36',-.12); box(W('b57a45'),x+.05,1.55,0,.62,.5,.35); [rope(W(['d8a860','8a3f35'][j%2]),[(x-.15+.1*j,1.55,.3),(x-.20+.12*j,1.6,.95)],[.03,.028]) for j in range(5)]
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
