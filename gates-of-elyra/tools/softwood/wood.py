"""The rest of Dozewood, sewn: what stands or lies about the wood beyond the Hollow Fire (pillow.py). Each maker sews one thing at the
middle of the picture; stand.py takes its picture. Lengths across are game px, heights are units (1 = 23.4 px up the screen)."""
import pillow as P; from pillow import *
V=lambda x=0,y=0,z=0:at(X0+x,Y0+y,z)
N_=dict(fuzzy,length=.024,dens=7000,rad=.0013); SMALL=dict(fuzzy,length=.016,dens=9000,rad=.0011); LEAF=('6bb383','7cc08d','5aa27a','8fcf9b'); MOSS=('86bd7d','9fce8c','bbdf9f','6fae80')
STONE=('9c93b0','b3aac2','8b83a3','c6bed2'); BARK=('7a5a54','6f4f4b','86655c','745650'); CREAM='f6ecd8'; DARK='1a1430'
def toward(p,d,roll=0): return Matrix.Translation(p)@Vector(d).to_track_quat('Z','Y').to_matrix().to_4x4()@turn('Z',roll)
def curve(mat,pts,r,r2=None): tube(mat,[tuple(p) for p in smooth(pts,max(8,len(pts)*6))],r,r2)
def stem(a,b,bend=(0,0,0),r=.020,c='5aa27a'): m=(Vector(a)+Vector(b))/2+Vector(bend); curve(M(c,sheen=.5),[a,m,b],r); return b
def tuft(c,p,r,length=.10,sq=(1,1,1),dens=30000): o=ball(cloth(c),p,r,sq,.04,sub=4); wool(o,dens=dens,length=length,rad=.0012,lift=.8,curl=1.6,jit=.02); return o
def strap(c,pts,w,h,fuzz=N_,n=14,pat=None,mat=None):
    """A long soft roll along a path: short bolsters would show their ends, so this is one skin."""
    Q,d,a,b=frame(smooth(pts,n*2)); m=16; v=[];f=[]; fit=lambda q:np.interp(np.linspace(0,1,len(Q)),np.linspace(0,1,np.size(q)),np.ravel(q)); w,h=fit(w),fit(h)
    for i in range(len(Q)):
        k=(1-(2*i/(len(Q)-1)-1)**8)**.5*.96+.04
        for j in range(m): t=2*math.pi*j/m; v.append(Q[i]+k*(a[i]*w[i]*math.cos(t)+b[i]*h[i]*math.sin(t)))
    for i in range(len(Q)-1):
        for j in range(m): f.append((i*m+j,i*m+(j+1)%m,(i+1)*m+(j+1)%m,(i+1)*m+j))
    f+=[tuple(range(m))[::-1],tuple((len(Q)-1)*m+j for j in range(m))]; o=mesh(v,f,mat or (cloth(c,pat=pat) if pat else cloth(c))); o.data.attributes.new('rest','FLOAT_VECTOR','POINT').data.foreach_set('vector',np.array([[j/m*4,i/3.,0] for i in range(len(Q)) for j in range(m)],'f').ravel())
    if fuzz: wool(o,**fuzz)
    return o
def ringof(n,rx,ry,r,cs,z=.12,sq=1.35,pipe='e4f0d2',skip=None,jit=.1):
    for i in range(n):
        a=i/n*2*math.pi+.2
        if skip and skip(a): continue
        k=rng.uniform(1-jit,1+jit); cushion('round',cs[i%len(cs)],put(V(rx*math.cos(a),ry*math.sin(a),z*k),('Z',rng.random()*360),('X',rng.uniform(4,16))),(r*k,r*k,r*sq*k),pipe=pipe,pr=.009)
def pad(c,rx,ry,z,h,fuzz=None,pat=None,lump=.5,pipe=None,pr=.02,n=30,m=90,p=1.):
    """A flat soft round, truly round (a sewn one that big puckers at the rim)."""
    v=[V(0,0,z+h)];f=[]
    for i in range(1,n+1):
        u=i/n; k=(1-u**8)**.5 if i<n else 0
        for j in range(m): a=j/m*2*math.pi; d=Vector((math.copysign(abs(math.cos(a))**p,math.cos(a))*rx*u,math.copysign(abs(math.sin(a))**p,math.sin(a))*ry*u,0)); v.append(V(0,0,z)+d+Vector((0,0,h*k*(1+lump*.3*MN.noise(Vector((d.x*3,d.y*3,z*9)))))))
    f+=[(0,1+j,1+(j+1)%m) for j in range(m)]+[(1+i*m+j,1+(i+1)*m+j,1+(i+1)*m+(j+1)%m,1+i*m+(j+1)%m) for i in range(n-1) for j in range(m)]
    o=mesh(v,f,cloth(c,pat=pat) if pat else cloth(c)); o.data.attributes.new('rest','FLOAT_VECTOR','POINT').data.foreach_set('vector',np.array([[q[0]*.9,q[1]*.9,0] for q in v],'f').ravel()); wool(o,**(fuzz or dict(flatfuzz,length=.03)))
    if pipe: strap(pipe,[V(0,0,z+pr*.6)+Vector((math.cos(a)*rx,math.sin(a)*ry,0)) for a in np.linspace(0,2*math.pi,60)],pr,pr,n=50,fuzz=None)
    return o
def hedge(rx,ry,n,r,cs,p=.6):
    """Little cushions evenly round a rounded oblong."""
    T=np.linspace(0,2*math.pi,2000); g=lambda c:np.sign(c)*abs(c)**p; Q=np.stack([g(np.cos(T))*rx,g(np.sin(T))*ry],1); l=np.r_[0,np.cumsum(np.hypot(*np.diff(Q,axis=0).T))]
    for i in range(n): k=np.interp(i/n*l[-1],l,np.arange(2000)); q=Q[int(k)]; cushion('round',rng.choice(cs),put(V()+Vector((q[0],q[1],.12)),('Z',rng.random()*360),('X',rng.uniform(5,20))),(r,r,r*1.45),pipe='e4f0d2',pr=.008)
# ---- what lies about
def hammock(front=False,posts=True,w=27,H=1.05,sag=.36):
    """front: only the near edge of it, which goes over whoever lies there."""
    a,b=V(-w,0,H),V(w,0,H)
    if posts:
        for q,l in ((-w,-5),(w,5)): post(V(q,0),H*1.08,.085,'7a5a54',l,pipe='c79f86',pr=.010)
    nx,ny=26,15; vs=[];fs=[]
    z=lambda u:H-.16-sag*(1-(2*u-1)**2)**.8
    for i in range(nx):
        u=i/(nx-1); half=.30*math.sin(math.pi*min(1,max(0,u*.96+.02)))**.55+.02
        for j in range(ny): t=2*j/(ny-1)-1; vs.append(V(-w*.90+u*w*1.8,0,z(u)+.13*t*t)+Vector((0,t*half,0)))
    for i in range(nx-1):
        for j in range(ny-1): q=i*ny+j; fs.append((q,q+ny,q+ny+1,q+1))
    if front: vs2=[q for i in range(nx) for q in vs[i*ny:i*ny+5]]; fs=[(i*5+j,i*5+5+j,i*5+6+j,i*5+j+1) for i in range(nx-1) for j in range(4)]; vs=vs2
    o=mesh(vs,fs,cloth('a48fdc',pat=stripes('d9cdf6',3.2))); o.data.attributes.new('rest','FLOAT_VECTOR','POINT').data.foreach_set('vector',np.array([[q.x*1.4,q.y,0] for q in map(Vector,vs)],'f').ravel()); k=o.modifiers.new('t','SOLIDIFY'); k.thickness=.05; k.offset=0; wool(o,**N_)
    edge=lambda j:[Vector(vs[i*(5 if front else ny)+j]) for i in range(nx)]
    strap('c9b6f4',edge(0),.050,.050)
    if not front:
        strap('c9b6f4',edge(ny-1),.050,.050); cushion('square','fbf3e2',put(V(-w*.56,0,z(.20)+.13),('Y',22)),(.20,.24,.26),pipe='c9b6f4',pr=.010)
        for q in (-1,1):
            e=V(q*w*.90,0,H-.16)
            for d in (-.05,.05): tube(M('efe3cf'),[V(q*w,0,H*.98),e+Vector((0,d,0))],.012)
def nap(): 
    cushion('round','7f6bb0',put(V(0,0,.06)),(.80,.86,.26),pipe=None,fuzz=dict(N_,length=.05)); cushion('round','b9a6ea',put(V(0,-1,.13)),(.60,.62,.26),pipe='e6dcff',pr=.012,button='f6efd8',pat=dots('d9cdf6',4.,.17))
    ringof(13,29,20,.24,MOSS,z=.11,sq=1.2)
def sleepy(k):
    m=put(V(0,0,.25),('Z',(-5,6)[k]),('Y',90)); cushion('bolster',BARK[k],m,(.25,.25,.33),pipe='d9b08f',pat=CORD,pr=.016)
    for e in (-1,1): o=ball(M('f0d3b0',rough=.5),m@Vector((0,0,e*.80)),.07,(1,1,1),0,sub=3)
    for x,c,r in ((-9,'8fc58f',.32),(5,'a9d49a',.36),(15,'7fb988',.22)): cushion('round',c,put(V(x,0,.46),('X',14),('Z',rng.random()*99)),(r,r*.72,r*.7),pipe='e4f0d2',pr=.009)
    cap_at(V((-15,12)[k],6,0),.30)
def cap_at(p,k,c='ea8fb0',h=.42):
    post(p,h*k,.15*k,'fbeedb',pipe='e8cdb0',pr=.008); q=p+Vector((0,0,(h+.08)*k)); cushion('round',c,put(q,('X',4)),(.52*k,.52*k,.66*k),pipe='ffe3ee',pr=.014)
    for a,e,r in ((-1.5,.9,.10),(-2.4,.65,.075),(-.7,.65,.08),(-1.5,.42,.06)): d=Vector((math.cos(a)*math.cos(e),math.sin(a)*math.cos(e),math.sin(e))); cushion('round','fff6ea',toward(q+Vector((d.x*.40,d.y*.40,d.z*.31))*k,(d.x,d.y,d.z*1.6)),(r*k,r*k,r*.7*k),fuzz=SMALL)
def seat():
    """A toadstool made for sitting on: low, wide, soft on top."""
    p=V(); post(p,.40,.24,'fbeedb',pipe='e8cdb0',pr=.010); q=p+Vector((0,0,.46)); cushion('round','e588ab',put(q),(.62,.62,.62),pipe='ffe3ee')
    for i in range(7): a=i/7*6.283+.4; d=Vector((math.cos(a),math.sin(a),0)); cushion('round','fff6ea',toward(q+d*.44+Vector((0,0,.12)),(d.x,d.y,1.3)),(.085,.085,.06),fuzz=SMALL)
def stone(cs=STONE,r=.42,moss=True,letters=False):
    cushion('round',cs[0],put(V(0,0,r*.50),('X',-10),('Z',20)),(r,r*.92,r*1.5),pipe=cs[3],pr=.012,button=None)
    if moss: cushion('round','8fc58f',put(V(-2,2,r*.98),('X',8)),(r*.74,r*.66,r*.55),pipe='e4f0d2',pr=.010); cushion('round','b4dca2',put(V(5,3,r*1.04)),(r*.36,r*.36,r*.4),pipe='e4f0d2',pr=.008)
    if letters:
        for k_,x in enumerate((-.14,-.03,.09)): tube(M('e6e0f0'),[V(x*32,-0,r*.62)+Vector((0,-r*.86,.05*(e+k_%2*.3))) for e in (-1,1)],.012)
def still(): cushion('round','8a93b4',put(V(0,0,.20),('X',-6)),(.42,.36,.60),pipe='dfe4f6',pr=.012); tuft('a9b6cf',V(-3,-5,.36),.03,.02)
def arch():
    """An arch of stuffed roots, grown crooked."""
    A=[V(-25,0,-.05),V(-22,0,.7),V(-18,0,1.35),V(-8,0,1.98),V(4,0,2.05),V(14,0,1.75),V(18,0,1.1),V(17,0,.5),V(20,0,-.05)]; B=[Vector(p)+Vector((.10,.12,-.10)) for p in A]; w=np.interp(np.linspace(0,1,68),[0,.12,.5,.88,1],[.30,.21,.20,.21,.27])
    strap('80605a',A,w,w,n=34,pat=stripes('94726a',3.)); strap('6b4d4b',B,w*.6,w*.6,n=30)
    for i in range(9): u=(i+.5)/9; Q=frame(smooth(A,60))[0]; q=Q[int(u*59)]; tube(M('c79f86'),[Vector(q)+Vector((math.cos(t)*.225*(1 if .15<u<.85 else 0)+(math.cos(t)*.24 if not .15<u<.85 else 0),math.sin(t)*.225,.06*math.sin(t*2))) for t in np.linspace(0,6.3,20)],.012) if u<.2 or u>.8 else None
    for x,z,r,c in ((-10,2.16,.34,'8fc58f'),(1,2.26,.40,'a9d49a'),(11,2.05,.30,'7fb988'),(-19,1.45,.24,'9fce8c')): cushion('round',c,put(V(x,1,z),('X',12),('Z',rng.random()*90)),(r,r*.8,r*.8),pipe='e4f0d2',pr=.010)
    for x,z,l in ((-3,1.86,.62),(6,1.86,.40),(1,1.86,.28)): curve(M('8fcf9b'),[V(x,-2,z),V(x+1,-2,z-l*.5),V(x,-2,z-l)],.013); cushion('petal','c2b0ee' if l>.5 else 'dcd3fa',put(V(x,-2,z-l-.06),('X',90)),(.07,.10,.10),fuzz=SMALL)
    cushion('leaf','6b4d4b',put(V(26,3,.10),('Z',-14),('Y',12)),(.30,.20,.22),pipe=None); cushion('leaf','6b4d4b',put(V(-32,4,.10),('Z',190),('Y',12)),(.30,.20,.22),pipe=None)
    cushion('round','b9e0a8',put(V(-3,3,.03)),(.52,.44,.16),pipe='eef7dc',pr=.010); [P.flower(V(x,y,.05),c,.62) for x,y,c in ((-13,8,'dcd3fa'),(9,9,'c2b0ee'))]
def lantern_log():
    m=put(V(4,-3,.44),('Z',42),('Y',90)); cushion('bolster','7d5b54',m,(.45,.45,.36),pipe='d9b08f',pat=CORD,pr=.022)
    e=m@Matrix.Translation((0,0,-.80)); o=ball(M('4a2f36'),(0,0,0),.40,(1,1,.10),0,sub=4); o.matrix_world=e; strap('e2bd9c',[e@Vector((math.cos(a)*.42,math.sin(a)*.42,-.03)) for a in np.linspace(0,6.284,40)],.075,.075,n=36)
    f=e.translation+Vector((-.10,-.10,-.08)); cushion('drop','ffe2ac',put(f,('Z',-40),('X',82)),(.20,.23,.20),mat=M('ffdca0',glow=2.4,trans=.4),pipe=M('fff0cf',glow=1.4),pr=.010,fuzz=dict(fuzzy,length=.03)); tube(M('d9b48f'),[f+Vector((0,0,.2)),f+Vector((0,0,.36))],.012)
    for x,y,c,r in ((-6,4,'8fc58f',.40),(6,-6,'a9d49a',.44),(16,-15,'7fb988',.28)): cushion('round',c,put(V(x,y,.84),('X',12)),(r,r*.72,r*.7),pipe='e4f0d2',pr=.012)
    cap_at(V(26,9),.34); cap_at(V(33,6),.24,'c9a6ea')
def toadring():
    cushion('round','6fae80',put(V(0,0,.02)),(.95,.90,.14),pipe='cfe8c0',pr=.010,fuzz=dict(N_,length=.05))
    for i in sorted(range(7),key=lambda i:-math.sin(-i/7*6.283+.5)): a=i/7*6.283-.5; cap_at(V(36*math.cos(a),23*math.sin(a)),(.50,.40,.46,.36,.52,.42,.38)[i],('ea8fb0','f0a6c2','e588ab')[i%3])
def sleeper():
    k=V(0,0,0); cushion('round','8b8fae',put(V(0,2,.50),('X',-14)),(1.12,.92,1.55),pipe='c9cbe2',pr=.022); cushion('round','9ca0bf',put(V(-22,5,.34)),(.60,.56,.80),pipe=None); cushion('round','8286a6',put(V(24,5,.30)),(.52,.50,.72),pipe=None)
    for x,z,r,c in ((-13,.98,.50,'8fc58f'),(4,1.06,.58,'a9d49a'),(19,.92,.42,'7fb988'),(-26,.74,.32,'b4dca2')): cushion('round',c,put(V(x,1,z),('X',16),('Z',rng.random()*90)),(r,r*.8,r*.62),pipe='e4f0d2',pr=.014,pat=PAT[1] if x==4 else None)
    face=lambda x,z:Vector(V(x,2,0))+Vector((0,-.86*math.sqrt(max(.05,1-(x/40)**2)),z))
    for x in (-11,5): curve(M('3b3654'),[face(x-4,.60),face(x,.52)+Vector((0,-.02,0)),face(x+4,.60)],.020)
    curve(M('3b3654'),[face(-6,.36),face(-3,.33),face(0,.36)],.014)
    for x in (-17,11): o=ball(cloth('e8a8b8'),face(x,.44)+Vector((0,.03,0)),.075,(1,.4,.7),0,sub=3); wool(o,**N_)
    cap_at(V(36,8),.34,'c9a6ea')
def moonhollow():
    pad('3f5f78',1.40,1.42,.01,.06,fuzz=dict(N_,length=.05)); ringof(26,46,32,.24,('5f9f8f','74b39c','4f9080'),z=.08,sq=1.1)
    for i in range(7): a=i/7*2*math.pi+.45; cushion('round','eef2ff',put(V(40*math.cos(a),26*math.sin(a),.12),('X',-10)),(.17,.16,.26),pipe='ffffff',pr=.008,mat=M('eef2ff',glow=.18,sheen=.6))
def moonstones(): [cushion('round','ffffff',put(V(40*math.cos(a),26*math.sin(a),.12),('X',-10)),(.17,.16,.26),pipe=None,mat=M('f4f7ff',glow=2.2)) for a in [i/7*2*math.pi+.45 for i in range(7)]]
def parcel():
    cushion('square','a48fdc',put(V(0,0,.16),('Z',12)),(.26,.24,.42),pipe='efe6ff',pr=.010,pat=dots('d9cdf6',5.,.2)); cushion('round','8fc58f',put(V(0,2,.03)),(.40,.36,.14),pipe='e4f0d2',pr=.008)
    for r in (0,90): m=put(V(0,0,.17),('Z',12+r)); tube(M('ffd98a',sheen=.4),[m@Vector((x,0,z)) for x,z in ((-.25,-.02),(-.17,.15),(0,.20),(.17,.15),(.25,-.02))],.018)
    for s_ in (-1,1): cushion('petal','ffd98a',put(V(s_*3.4,-1,.40),('Z',s_*62),('X',28)),(.07,.11,.10),fuzz=SMALL)
    P.flower(V(1,-2,.18),'dcd3fa',.62)
def dreamlamp():
    p=V(0,0,.36); cushion('round','fff0cf',put(p,('X',86)),(.27,.36,.46),mat=M('ffe6b8',glow=1.35,trans=.4),pipe=M('fff6e0',glow=1.),pr=.009,fuzz=dict(fuzzy,length=.04)); post(p+Vector((0,0,.34)),.09,.10,'6a5160',pipe='b796a8',pr=.007); post(V(0,0,-.02),.10,.15,'6a5160',pipe='b796a8',pr=.007); curve(M('b796a8'),[p+Vector((-.07,0,.42)),p+Vector((0,0,.56)),p+Vector((.07,0,.42))],.014)
def lamp_(glow,up=False):
    """The paper lamp by itself (its light is added in the game). up: an upside-down night, when they float on their strings."""
    p=V()
    if up: post(p,.16,.13,'6a5160',pipe='b796a8',pr=.010); q=V(0,0,1.5); curve(M('efe3cf'),[V(0,0,.1),V(3,0,.7),V(0,0,1.2)],.012); cushion('round','ffe2ac',put(q,('X',35)),(.31,.31,.44),mat=M('ffdca0',glow=1.5,trans=.4),pipe=M('fff0cf',glow=1.),pr=.012,fuzz=dict(fuzzy,length=.05)); return
    post(p,1.9,.075,'6a5160',pipe='b796a8',pr=.010); bar(p+Vector((-.08,0,1.88)),p+Vector((.52,0,1.92)),.065,'6a5160'); bulb(glow)
def bulb(glow):
    q=V()+Vector((.46,0,1.42)); tube(M('efe3cf'),[q+Vector((0,0,.45)),q],.012); cushion('round','ffe2ac',put(q,('X',35)),(.29,.29,.42),mat=M('ffdca0' if glow>1 else 'd9c4b4',glow=glow,trans=.4),pipe=M('fff0cf' if glow>1 else 'efe0d6',glow=glow*.7),pr=.012,fuzz=dict(fuzzy,length=.05))
def stump():
    p=V(); post(p,.42,.34,'86655c',pipe='c79f86',pat=CORD); cushion('round','f0d3b0',put(p+Vector((0,0,.42))),(.34,.34,.20),pipe='d9b08f',pr=.016,pat=None); tube(M('c79f86'),[p+Vector((math.cos(a)*(.05+.022*a),math.sin(a)*(.05+.022*a),.50)) for a in np.linspace(0,9.5,50)],.010)
    for a in (-2.2,-.9,.2,3.3): cushion('leaf','745650',put(p+Vector((math.cos(a)*.40,math.sin(a)*.38,.08)),('Z',math.degrees(a)),('Y',14)),(.20,.18,.20),pipe=None)
def lily(k):
    for x,y,r,a in ((0,0,.40,20),(17,-7,.28,130),(-15,6,.24,250))[:3 if k else 2]:
        m=put(V(x,y,.03),('Z',a)); cushion('round',LEAF[k],m,(r,r*.95,r*.34),pipe='cfe8c0',pr=.012)
        for j in range(5): tube(M('a9d8b4'),[m@Vector((0,0,r*.16)),m@Vector((math.cos(j*1.256)*r*.72,math.sin(j*1.256)*r*.72,r*.11))],.007)
    if k:
        q=put(V(1,0,.14))
        for ring_,n,t in ((.13,7,48),(.07,5,70)):
            for j in range(n): cushion('petal',('f3c3dc','fbe3f0')[ring_<.1],q@turn('Z',j*360/n+ring_*200)@Matrix.Translation((0,ring_,.05))@turn('X',t),(.07,.11,.09),fuzz=SMALL)
        o=ball(M('ffd766',glow=.3),q@Vector((0,0,.10)),.045,(1,1,1),0,sub=3)
def reeds():
    for x,y,h,l in ((-7,2,1.0,-6),(0,0,1.35,2),(7,3,.85,8)):
        a=V(x,y); b=a+Vector((math.sin(math.radians(l))*h,0,h)); stem(a,b,(.03,0,0),.020,'6bab84'); m=Matrix.Translation(b)@turn('Y',l); cushion('bolster','8a5f55',m,(.07,.07,.075),pipe='c79f86',pr=.007)
    for x,y,h,l in ((-11,3,.7,-24),(-3,4,.9,-10),(4,4,.8,14),(11,4,.6,28)): cushion('leaf','7cc08d' if x>0 else '5aa27a',put(V(x,y,h*.5),('Y',-90+l)),(h*.36,.09,.09),pipe=None,fuzz=N_)
# ---- the two great trees and a small one
def great(kind,cs=None):
    p=V(); k=1.0
    for a in range(9): t=a/9*6.283; strap(BARK[a%4],[p+Vector((math.cos(t)*.62,math.sin(t)*.60,-.02)),p+Vector((math.cos(t)*.36,math.sin(t)*.36,.45)),p+Vector((math.cos(t)*.30,math.sin(t)*.30,1.4)),p+Vector((math.cos(t)*.44,math.sin(t)*.42,2.5))],.20,.17,n=16,pat=stripes('9a776c',2.5) if a%2 else None)
    q=p+Vector((0,0,3.2))
    if kind=='oak':
        L=[(-1.5,.2,-.30,1.0),(1.5,.2,-.25,1.0),(0,.5,.2,1.25),(-1.0,-.35,-.42,.86),(1.05,-.35,-.40,.88),(.05,-.65,-.50,.92),(-.85,.1,.72,.98),(.85,.1,.70,.98),(-1.75,-.1,.35,.66),(1.78,-.1,.36,.66),(0,-.25,.85,.92),(-.42,-.62,.18,.70),(.55,-.60,.20,.68),(-.05,.1,1.55,.86),(-.62,-.1,1.40,.56),(.66,-.05,1.38,.56),(0,-.15,2.05,.50)]
        cs=('4f9372','5a9c7b','6db184','62a77f','7dbd90','8ac58f','a7d49a','c6e4ae')
        for j,(dx,dy,dz,r) in enumerate(L):
            c=cs[min(7,max(0,int((dz+.5)*2.6+rng.uniform(0,1.6))))]; d=Vector((dx*.7,dy-.6,dz*.5+.5)).normalized(); sh='square' if j%5==3 else 'round'; cushion(sh,c,toward(q+Vector((dx,dy,dz)),d,rng.random()*360),(r,r,.95*r),pipe='e4f0d2',button='f6efd8',pat=rng.choice(PAT[:3]) if j%5==3 else None)
    else:
        cs=('8fc7a8','78b59a','a9d6b6','69a78f','b9c4ee','9ad0b0')
        for i in range(80):
            a=i*2.39996; r=(1.0+.62*(i%5)/4); d=Vector((math.cos(a),math.sin(a),0)); L=rng.uniform(1.5,2.5)
            if d.y>.7: continue
            cushion('leaf',rng.choice(cs),Matrix.Translation(q+d*r+Vector((0,0,.10-L*.45-.12*(i%5))))@turn('Z',math.degrees(a))@turn('Y',-84+rng.uniform(-4,4)),(L/2.7,.44,.30),pipe=None)
        for x,y,z,r,c in ((0,0,.25,1.55,'78b59a'),(-.6,-.1,.75,.98,'86c09f'),(.62,-.1,.78,.96,'8fc7a8'),(0,-.3,.60,.9,'9ad0b0'),(0,0,1.28,.78,'a9d8b4'),(.05,0,1.66,.44,'cbeccb')): cushion('round',c,put(q+Vector((x,y,z)),('Z',rng.random()*360)),(r,r,.95*r),pipe='e4f0d2',button='f6efd8' if r<1.2 else None)
# ---- a cottage: a great tree's hollow, all bolsters
CR=1.98; DOOR=.62; CH=2.15
CY=lambda a,r=CR:V(0,0)+Vector((r*math.cos(a),r*.965*math.sin(a),0))
def wall(a0,a1,h,cs,r=CR,w=.275,n=26,z0=0,pat=None,pipe=None,door=True):
    for i in range(n):
        a=a0+(a1-a0)*(i+.5)/n; p=CY(a,r)
        if door and p.y<V().y and abs(p.x-V().x)<DOOR+.10: continue
        hh=h*rng.uniform(.97,1.03); post(p+Vector((0,0,z0)),hh,w,cs[i%len(cs)],0,pat=pat if i%3==0 else None,pipe=pipe,pr=.012)
def rim(a0,a1,h,c,r=CR,w=.17,door=True,n=40):
    A=[a0+(a1-a0)*i/n for i in range(n+1)]; run=[]
    for a in A+[None]:
        if a is not None and not (door and CY(a,r).y<V().y and abs(CY(a,r).x-V().x)<DOOR+.16): run.append(CY(a,r)+Vector((0,0,h))); continue
        if len(run)>2: strap(c,run,w,w*.8,n=max(8,len(run)))
        run=[]
def roots():
    for a in (-2.95,-2.55,-2.12,-1.02,-.60,-.18): strap(BARK[int(abs(a)*9)%4],[CY(a,CR+.05)+Vector((0,0,.55)),CY(a,CR+.26)+Vector((0,0,.22)),CY(a+.06,CR+.58)+Vector((0,0,.03))],[.17,.18,.10],[.17,.16,.08],n=9)
    for a,r in ((-2.75,.24),(-2.32,.20),(-.82,.22),(-.40,.26),(-1.90,.17),(-1.22,.18)): p=CY(a,CR+.42); cushion('round',rng.choice(MOSS),put(p+Vector((0,0,.10)),('X',10)),(r,r,r),pipe='e4f0d2',pr=.009)
def step_(): cushion('round','a9a2c4',put(CY(-math.pi/2,CR+.30)+Vector((0,0,.06))),(.62,.27,.24),pipe='e6e0f0',pr=.014)
WIN=1.16
def window_(x,mat,ring_=True):
    a=-math.acos(x/CR); p=CY(a,CR+.30)+Vector((0,0,WIN)); d=Vector((math.cos(a)*.55,math.sin(a),.10)); m=toward(p,d)
    if mat: o=ball(mat,(0,0,0),.25,(1,1,.10),0,sub=4); o.matrix_world=m
    if ring_:
        strap('d9a878',[m@Vector((math.cos(t)*.29,math.sin(t)*.29,.06)) for t in np.linspace(0,6.284,24)],.065,.065,n=18); [tube(M('d9a878'),[m@Vector((-.25*(1-e),-.25*e,.075)),m@Vector((.25*(1-e),.25*e,.075))],.018) for e in (0,1)]
        b=p+Vector((0,-.10,-.36)); bar(b+Vector((-.30,0,0)),b+Vector((.30,0,0)),.055,'d9a878')
DOOR_PTS=lambda r=0:[CY(-math.pi/2,CR+.18)+Vector((x,0,z)) for x,z in [(-DOOR-r,0),(-DOOR-r,.62)]+[((DOOR+r)*math.cos(t),.72+(DOOR+r)*math.sin(t)) for t in np.linspace(math.pi*.94,.06*math.pi,9)]+[(DOOR+r,.62),(DOOR+r,0)]]
def doorway(mat):
    q=[p+Vector((0,.16,0)) for p in DOOR_PTS(.02)]; mesh(q,[tuple(range(len(q)))],mat,False)
def trunk(lit=False):
    wall(math.pi,2*math.pi,CH,BARK,pat=CORD,pipe=None); wall(0,math.pi,CH,BARK,w=.30,n=20)
    for i in range(3): x=(i-1)*.42; h=.62-.0*abs(i-1); p=CY(-math.acos(x/CR),CR); post(p+Vector((0,0,CH-h)),h,.25,BARK[i],0)          # over the door
    mesh([CY(a,CR-.25)+Vector((0,0,z)) for z in (0,CH) for a in np.linspace(math.pi,2*math.pi,30)],[(i,i+1,i+31,i+30) for i in range(29)],M(DARK,sheen=0))
    doorway(M(DARK,sheen=0)); strap('d9a878',DOOR_PTS(.06),.11,.11,n=26); roots(); step_(); [window_(x,M('2a2246',sheen=0,rough=.4)) for x in (-1.16,1.16)]
    rim(math.pi,2*math.pi,CH+.02,'94726a',w=.20,door=False); q=CY(-math.acos(.70/CR),CR+.20)+Vector((.10,0,.95)); bar(q,q+Vector((.02,-.16,.03)),.035,'d9a878')
def lit():
    [window_(x,M('ffcf86',glow=1.5),False) for x in (-1.16,1.16)]; doorway(M('f0a660',glow=.75))
def tag(): q=CY(-math.acos(.70/CR),CR+.20)+Vector((.12,-.16,.95)); tube(M('efe3cf'),[q,q+Vector((0,-.01,-.14))],.010); cushion('square','ffe9c2',put(q+Vector((0,-.02,-.27)),('X',86),('Z',6)),(.15,.12,.12),pipe='e4a96a',pr=.009); tube(M('8a5f55'),[q+Vector((-.07,-.10,-.27)),q+Vector((.07,-.10,-.26))],.010)
def crown(k):
    cs=(('3f7f6c','4c8f78','5a9f84','6db293','86c5a2','a5d8b4'),('4a8c68','589c74','68ac80','7dbd8f','97cda0','b8dfb4'),('5f9458','6fa563','82b572','99c684','b2d698','cfe6b4'))[k]; q=V(0,0,2.75)
    L=[(-2.15,-.1,-.35,.86),(2.15,-.1,-.32,.86),(-1.35,-1.0,-.42,.92),(1.38,-1.0,-.42,.92),(0,-1.45,-.46,.98),(-.72,-1.25,-.50,.62),(.76,-1.25,-.52,.62),(-1.65,.2,.42,1.10),(1.65,.2,.42,1.10),(0,.5,.7,1.5),(-.85,-.85,.34,.96),(.88,-.85,.34,.96),(0,-1.1,.36,.80),(-1.15,-.1,1.22,.95),(1.15,-.1,1.22,.95),(0,-.45,1.24,1.02),(-2.35,.0,.28,.55),(2.38,.0,.30,.55),(-.62,.1,1.95,.80),(.66,.1,1.95,.80),(0,-.12,2.40,.80),(-.2,-.80,.98,.60),(.10,0,2.92,.46)]
    for j,(dx,dy,dz,r) in enumerate(L):
        c=cs[min(5,max(0,int((dz+.6)*1.75+rng.uniform(-.3,1.0))))]; d=Vector((dx*.5,dy-.5,dz*.4+.6)).normalized(); sh='square' if j%6==4 else 'round'; cushion(sh,c,toward(q+Vector((dx,dy,dz)),d,rng.random()*360),(r,r,.92*r),pipe='e4f0d2',button='f6efd8',pat=(PAT[0],PAT[1],PAT[2])[j%3] if j%6==4 else None)
def back():
    """The room's back half from inside: quilted panels, a cord along the top, a round window."""
    wall(.02,math.pi-.02,CH*.92,('c79c84','d3aa90','bd927c'),r=CR,w=.27,n=17,pipe=None); rim(-.05,math.pi+.05,CH*.92,'94726a',w=.22,door=False); rim(-.05,math.pi+.05,.10,'8a6a62',r=CR-.24,w=.09,door=False)
    p=CY(math.pi/2,CR-.26)+Vector((0,0,1.42)); m=toward(p,(0,-1,.25)); cushion('round','000000',m,(.27,.27,.08),mat=M('6f78c4',glow=.25),fuzz=None); strap('f0d0a8',[m@Vector((math.cos(t)*.31,math.sin(t)*.31,.05)) for t in np.linspace(0,6.284,24)],.065,.065,n=18); [tube(M('f0d0a8'),[m@Vector((-.27*(1-e),-.27*e,.075)),m@Vector((.27*(1-e),.27*e,.075))],.020) for e in (0,1)]
    for i in range(9): a=math.pi*(.13+.74*i/8); b=CY(a,CR-.30)+Vector((0,0,1.78-.07*math.sin(i*math.pi/2)**2)); cushion('tri',('c2b0ee','f0a6c2','a9d6b6','ffc77a')[i%4],toward(b,CY(a,-1)-V(),180 if False else 0)@turn('Z',180),(.095,.11,.07),fuzz=SMALL)      # bunting
def strip():
    wall(math.pi,2*math.pi,.42,BARK,w=.26,n=26); rim(math.pi,2*math.pi,.44,'d9b08f',w=.19); roots(); step_()
def floor():
    pad('8d6a5e',1.96,1.90,.01,.05,pat=stripes('9c786a',2.6)); pad('7f6bb0',.92,.86,.06,.05,pipe='d9cdf0',pr=.035); pad('a48fdc',.60,.56,.10,.03,pat=dots('d9cdf6',3.2,.2),pipe='e6dcff',pr=.024); cushion('square','c9a064',put(V(0,36,.05)),(.46,.24,.10),pipe='f0d8a8',pr=.012,pat=check('ddb97e',4.))
def pit():
    for i in range(9): a=i/9*6.283+.2; cushion(('round','square')[i%2],STONE[i%4],put(V(11.5*math.cos(a),8*math.sin(a),.10),('Z',math.degrees(a)),('Y',rng.uniform(12,28))),(.15,.15,.20),pipe='e6e0f0',pr=.008)
    cushion('round','5a4a5c',put(V(0,0,.03)),(.27,.25,.12),fuzz=N_)
    for a in (.4,2.0): d=Vector((math.cos(a),math.sin(a),0))*.23; bar(V(0,0,.12)-d,V(0,0,.12)+d,.055,'7a5147',pipe='c99f80',pr=.007)
# ---- what a cottage is furnished with (each in the frame NookView cuts it from)
def armchair(c,c2,c3):
    cushion('square',c,put(V(0,-3,.22)),(.42,.36,.44),pipe=c3,pr=.012); cushion('round',c2,put(V(0,-4,.42)),(.36,.32,.28),pipe=c3,pr=.010); cushion('round',c,put(V(0,9,.86),('X',74)),(.47,.46,.40),pipe=c3,pr=.012,button=c3)
    for x in (-13.5,13.5): post(V(x,-3,.0),.44,.11,c,0); m=put(V(x,-3,.50),('X',90)); cushion('bolster',c2,m,(.13,.13,.125),pipe=c3,pr=.009)
def bench():
    cushion('bolster','86655c',put(V(0,0,.42),('Y',90)),(.17,.17,.24),pipe='e2bd9c',pat=CORD,pr=.012); cushion('square','8fc58f',put(V(-1,0,.55)),(.40,.17,.12),pipe='e4f0d2',pr=.009,pat=PAT[0])
    for x in (-12,12): post(V(x,0),.36,.09,'7a5a54')
def paperlamp(): bar(V(-5,2,1.30),V(3,2,1.34),.045,'6a5160'); q=V(2,1,.98); tube(M('efe3cf'),[V(2,1,1.32),q],.010); cushion('round','ffe2ac',put(q,('X',35)),(.19,.19,.30),mat=M('ffdca0',glow=1.5,trans=.4),pipe=M('fff0cf',glow=1.),pr=.009,fuzz=dict(fuzzy,length=.035))
def shelfbar(w,z): bar(V(-w,1,z),V(w,1,z),.055,'8a6557',pipe='d9b48f',pr=.006)
def glass(): m=bpy.data.materials.get('gl') or bpy.data.materials.new('gl'); m.use_nodes=True; p=m.node_tree.nodes['Principled BSDF']; p.inputs['Base Color'].default_value=(.75,.85,1,1); p.inputs['Alpha'].default_value=.22; p.inputs['Roughness'].default_value=.05; return m
def jarlamp(): shelfbar(8,.86); q=V(0,1,1.12); cushion('round','dcffb0',put(q,('X',80)),(.13,.17,.24),mat=M('d6f7a0',glow=1.6),fuzz=SMALL,pipe=None); ball(glass(),q,.21,(1,1,1.2),0,sub=4); post(V(0,1,1.34),.07,.12,'8a6557')
def shelf(): shelfbar(14,.86); q=V(-4,1,1.10); ball(glass(),q,.24,(1,1,1.1),0,sub=4); post(V(-4,1,.90),.05,.22,'d9b48f'); [cushion('square',c,put(V(x,1,1.06),('Y',90+l)),(.15,.12,.07),pipe='f6ecd8',pr=.006,fuzz=SMALL) for x,c,l in ((6,'7a62b8',0),(9,'c25f6a',0),(12,'4f9a90',9))]
def curio(): cushion('round','ffffff',put(V(-4,1,1.08),('X',60)),(.12,.12,.19),pipe='ffffff',pr=.006,fuzz=SMALL)
def pot(k):
    p=V(); post(p,.30,.15,'c9785a',pipe=None); strap('dd906e',[p+Vector((math.cos(t)*.17,math.sin(t)*.17,.30)) for t in np.linspace(0,6.284,16)],.045,.045,n=12)
    if k=='moss': cushion('round','8fc58f',put(V(0,0,.38)),(.20,.20,.34),pipe='e4f0d2',pr=.007); cushion('round','b4dca2',put(V(3,-1,.44)),(.10,.10,.15),pipe=None)
    elif k=='sleepbud': [(stem(V(x*.4,0,.32),V(x,0,h),(0,0,0),.014),cushion('petal','b79af0',put(V(x,0,h+.05),('X',84)),(.075,.11,.13),fuzz=SMALL)) for x,h in ((-4,.72),(1,.90),(5,.66))]; cushion('leaf','6bb383',put(V(-4,-1,.42),('Y',-140)),(.13,.08,.08))
    else: [cushion('leaf',LEAF[j%3],put(V(0,0,.36),('Z',a),('Y',-52))@Matrix.Translation((.21,0,0)),(.17,.11,.10),fuzz=N_) for j,a in enumerate(range(0,360,45))]
def plan(): cushion('square','fff1d2',put(V(0,1,1.10),('X',88)),(.25,.22,.12),pipe='e4c48a',pr=.009,fuzz=SMALL); q=lambda x,z:V(x,1,1.10+z)+Vector((0,-.075,0)); curve(M('7a62b8'),[q(5*math.cos(t),.11*math.sin(t)-.02) for t in np.linspace(0,6.2,14)],.012); [ball(M(c),q(x,z),.022,(1,.5,1),0,sub=2) for x,z,c in ((-2,.0,'ea8fb0'),(2,-.04,'5aa27a'),(0,.17,'e4574e'))]
def rest(front): hammock(front,False,26,1.0,.42)
# ---- things people made
WOODY=lambda:M('c99a66',rough=.55,sheen=.25,bump=(40,.10))
def made(k):
    knit=dict(fuzz=dict(SMALL,length=.022)); W_='f7f5fa'
    def el(c,p,s_,*rot,mat=None): o=ball(mat or cloth(c),(0,0,0),1,s_,.012,sub=4); o.matrix_world=put(p,*rot); return o
    kn=lambda p,s_,*rot:wool(el(W_,p,s_,*rot),**knit['fuzz'])
    if k=='stand': cushion('round','8b83a3',put(V(0,0,.07)),(.34,.28,.26),pipe='c6bed2',pr=.007); return
    if k=='scarf':
        for z,w in ((.12,.20),(.24,.185)): strap(W_,[V()+Vector((math.cos(t)*w,math.sin(t)*w*.8,z)) for t in np.linspace(0,6.284,18)],.068,.058,n=16,**knit)
        strap(W_,[V(5,-4,.24),V(7,-6,.13),V(8,-8,.04)],.075,.03,n=7,**knit); return
    if k=='beanie': kn(V(0,0,.22),(.205,.20,.24)); strap(W_,[V()+Vector((math.cos(t)*.185,math.sin(t)*.18,.12)) for t in np.linspace(0,6.284,18)],.070,.065,n=16,**knit); kn(V(0,0,.52),(.085,.085,.085)); return
    if k=='mittens':
        for x,s_ in ((-5.2,-1),(5.2,1)): kn(V(x,0,.38),(.115,.09,.20)); kn(V(x-s_*3.8,-1,.30),(.05,.05,.10),('Y',-s_*32)); strap(W_,[V(x,0,.14)+Vector((math.cos(t)*.075,math.sin(t)*.065,0)) for t in np.linspace(0,6.284,14)],.050,.060,n=12,**knit)
        return
    if k=='throw': cushion('square',W_,put(V(0,0,.16)),(.32,.25,.34),pipe=W_,pr=.012,pat=check('d9d6e6',3.)); cushion('square',W_,put(V(0,-1,.29)),(.29,.23,.26),pipe=W_,pr=.010,pat=check('d9d6e6',3.)); return
    w=WOODY(); C=lambda p,s_,*rot:el(0,p,s_,*rot,mat=w); E=lambda x,z,y=-6:ball(M('4a2f22'),V(x,0,z)+Vector((0,y/32,0)),.022,(1,1,1),0,sub=2)
    if k in('fox','wolf','cat','rabbit'):
        C(V(0,0,.20),(.155,.15,.21)); C(V(0,-1,.50),(.155,.14,.135)); [E(x,.53,-5.4) for x in (-2.2,2.2)]; C(V(0,-5,.46),(.055,.085,.05)) if k!='cat' else None; C(V(-3,-5,.05),(.05,.07,.05)); C(V(3,-5,.05),(.05,.07,.05))
        L,w_,g={'fox':(.13,.060,16),'wolf':(.12,.050,8),'cat':(.10,.062,20),'rabbit':(.21,.042,7)}[k]
        for s_ in (-1,1): C(V(s_*3.1,0,.61+L*.55),(w_,.035,L),('Y',s_*g))
        if k in('fox','wolf'): C(V(7,2,.24),(.085,.085,.22),('Y',30))
        elif k=='cat': strap(0,[V(4,3,.08),V(8,1,.14),V(8,0,.36)],.042,.042,n=8,fuzz=None,mat=w)
        else: C(V(5,3,.12),(.07,.07,.07))
    elif k=='bird': C(V(1,0,.26),(.235,.15,.165),('Y',14)); C(V(-5,-1,.44),(.115,.11,.11)); C(V(-9.4,-1,.42),(.06,.03,.028)); C(V(2,-5,.29),(.16,.035,.09),('Y',18)); C(V(9,0,.20),(.12,.05,.04),('Y',26)); E(-6,.46,-4.4)
    elif k=='owl': C(V(0,0,.29),(.195,.17,.28)); [C(V(x,-5,.42),(.082,.03,.082)) for x in (-2.8,2.8)]; [E(x,.42,-6) for x in (-2.8,2.8)]; [C(V(x,0,.57),(.035,.035,.085),('Y',x*5)) for x in (-4,4)]; [C(V(x,-1,.26),(.045,.10,.18),('Y',x*-1)) for x in (-6,6)]; C(V(0,-6,.36),(.022,.03,.04))
    elif k=='toadstool': C(V(0,0,.17),(.085,.08,.18)); C(V(0,0,.42),(.26,.24,.15))
    else: C(V(2,1,.20),(.28,.19,.20)); C(V(-5,-3,.18),(.135,.13,.125)); C(V(-5,-2,.33),(.11,.10,.09)); C(V(-3.6,-2,.45),(.055,.055,.10),('Y',30)); C(V(-1.6,-2,.50),(.04,.04,.04)); curve(M('4a2f22'),[V(-7,-7.4,.20),V(-5.8,-7.6,.18),V(-4.6,-7.4,.20)],.010)
# ---- what's in the hands of somebody whittling, knitting or reading (each drawn upright; the game turns and moves them: NookActivityFx)
def hand(k):
    w=WOODY(); pale=M('e6c79a',rough=.6,sheen=.4,bump=(40,.10)); W_='f7f5fa'; knit=dict(SMALL,length=.018)
    def el(p,s_,*rot,mat=w): o=ball(mat,(0,0,0),1,s_,.012,sub=4); o.matrix_world=put(p,*rot); return o
    def curl(p,r,t0=0.,turns=1.6,n=26,flat=0):
        q=[]
        for t in np.linspace(0,1,n): a=t0+t*turns*6.283; e=r*(1-.62*t); q.append(p+Vector((e*math.cos(a),-.05*t,e*math.sin(a))) if not flat else p+Vector((e*math.cos(a),e*math.sin(a),.03+.05*t)))
        strap('e6c79a',q,.050,.016,n=n,fuzz=None,mat=pale)
    if k=='block': cushion('square','c99a66',put(V(0,0,.23),('X',90)),(.20,.25,.26),mat=w,pipe=None,fuzz=None); strap('8a6557',[V(-5.4,-1,.03),V(-5.8,-1,.23),V(-5.4,-1,.42)],.05,.05,n=8,fuzz=None); return
    if k=='rough': el(V(0,0,.17),(.150,.14,.18)); el(V(.4,0,.40),(.115,.11,.105)); el(V(-3.2,-2,.30),(.05,.06,.08),('Y',24)); return
    if k=='knife': bar(V(0,0,.30),V(8,0,.30),.052,'8a5a78',pipe='e6c6d8',pr=.007); strap('f0d8a8',[V(.2,0,.30)+Vector((0,math.cos(t)*.055,math.sin(t)*.055)) for t in np.linspace(0,6.284,12)],.03,.02,n=10); el(V(-4.6,0,.31),(.155,.022,.050),mat=M('dfe6f4',rough=.28,sheen=.3)); return
    if k=='curl': curl(V(0,0,.12),.085); return
    if k=='pile':
        for i in range(11): a=i*2.4; r=1.1*math.sqrt(i); curl(V(r*1.9*math.cos(a),r*1.1*math.sin(a),.02+.05*(i<4)),.060+.012*(i%3),a,1.4,18,flat=i%2)
        return
    if k=='needle': bar(V(0,0,.02),V(0,0,.56),.021,'f0dcae'); el(V(0,0,.60),(.045,.045,.045),mat=M('e98aa8')); return
    if k=='yarn':
        wool(el(V(0,0,.15),(.145,.145,.145),mat=cloth(W_)),**knit)
        for i in range(9): m=put(V(0,0,.15),('Z',i*47),('X',i*61+20)); tube(cloth('e2dfec'),[m@Vector((.150*math.cos(t),.150*math.sin(t),.045*math.sin(3*t+i))) for t in np.linspace(0,6.284,20)],.013)
        return
    if k=='knit':
        for r in range(9): strap(W_ if r%2 else 'e4e1ee',[V(x,-.4*math.cos(x*.3),.03+.052*r) for x in np.linspace(-5,5,9)],.050,.045,n=10,fuzz=knit)
        return
    if k=='cover': [cushion('square',W_,put(V(e*4.1,0,.10),('Y',-e*10)),(.165,.215,.07),pipe='ffffff',pr=.010) for e in (-1,1)]; return
    if k=='pages':
        for e in (-1,1):
            m=put(V(e*3.9,0,.15),('Y',-e*10)); cushion('square','fff3dc',m,(.150,.195,.06),pipe=None,fuzz=None)
            for i in range(4): tube(M('8d7f9a'),[m@Vector((-.085,.10-.066*i,.036)),m@Vector((.05+.04*((i*7)%3)/2,.10-.066*i,.036))],.0075)
        return
    if k=='leaf': m=put(V(3.9,0,.17),('Y',-6)); cushion('square','fff6e4',m,(.150,.195,.022),pipe='f0e0c0',pr=.004,fuzz=None); return
HANDS=('block','rough','knife','curl','pile','needle','yarn','knit','cover','pages','leaf')
# ---- flowers
def petals(q,c,n,r,l,w,tilt=0,th=.10): [cushion('petal',c,q@turn('Z',j*360/n)@Matrix.Translation((0,r,0))@turn('X',tilt),(w*1.75,l*1.08,th),fuzz=SMALL) for j in range(n)]
FACE=lambda p,x=48,z=0:put(p,('X',x),('Z',z))
def stalk(h,x=0,c='5aa27a',leaves=2,lean=0):
    b=stem(V(),V(x,0,h),(lean,0,0),.024,c)
    for j in range(leaves): s_=(-1,1)[j%2]; cushion('leaf',LEAF[j],put(V(x*.3,-1,h*(.22+.16*j)),('Z',s_*-12),('Y',-90+s_*58))@Matrix.Translation((.10,0,0)),(.12,.10,.08),fuzz=SMALL)
    return Vector(b)
def moonflower(k):
    if k=='moonpenny': p=stalk(.72); q=FACE(p); petals(q,'eef2ff',11,.17,.13,.060); cushion('round','cfd8ff',q@Matrix.Translation((0,0,.05)),(.12,.12,.15),pipe='ffffff',pr=.007,fuzz=SMALL)
    elif k=='owl_lantern': stalk(.5); curve(M('5aa27a'),[V(0,0,.45),V(-1,0,.95),V(5,0,1.06),V(9,0,.88)],.022); q=V(9,0,.66); cushion('drop','ffd98a',put(q,('X',84)),(.17,.20,.20),mat=M('ffd98a',glow=.9,trans=.3),pipe='fff3d0',pr=.007,fuzz=SMALL); cushion('round','6bb383',put(q+Vector((0,0,.20))),(.09,.09,.10),fuzz=SMALL)
    elif k=='hushbell':
        curve(M('5aa27a'),[V(-7,0,.0),V(-6,0,.75),V(0,0,1.02),V(10,0,.86)],.020); cushion('leaf','6bb383',put(V(-6,-1,.24),('Y',-32))@Matrix.Translation((.12,0,0)),(.14,.10,.08),fuzz=SMALL)
        for x,z,s_ in ((-2,.80,.9),(4,.74,1.),(10,.62,.85)): cushion('drop','93b4f0',put(V(x,-1,z),('X',84)),(.12*s_,.14*s_,.15*s_),pipe='dfe9ff',pr=.007,fuzz=SMALL); ball(M('fff3c0',glow=.6),V(x,-3,z-.12),.03,(1,1,1),0,sub=2)
    elif k=='silver_yawn': p=stalk(.62); cushion('drop','c4b6ea',put(p+Vector((0,0,.02)),('X',-88)),(.17,.22,.24),fuzz=SMALL); m=put(p+Vector((0,-.02,.22)),('X',30)); cushion('round','e6deff',m,(.23,.23,.13),pipe='ffffff',pr=.009,fuzz=SMALL); cushion('round','7a62b8',m@Matrix.Translation((0,0,.04)),(.13,.13,.08),fuzz=SMALL)
    elif k=='starmoss':
        for x,y,z,r,c in ((-6,0,.12,.24,'3f8f74'),(6,1,.12,.23,'4fa184'),(0,-2,.17,.27,'5fb394')): cushion('round',c,put(V(x,y,z),('X',8)),(r,r,r*1.3),pipe='bff0dc',pr=.007)
        for x,y,z in ((-7,-4,.26),(-1,-6,.32),(5,-5,.28),(8,-2,.24),(-3,0,.36),(-5,0,.62),(2,0,.76),(7,0,.58)): cushion('round','d8ffee',FACE(V(x,y,z),60),(.045,.045,.05),mat=M('d8ffee',glow=1.6),fuzz=None)
    elif k=='dreamthistle': p=stalk(.66); cushion('round','5aa27a',put(p),(.13,.13,.20),pipe='bfe5c8',pr=.007,fuzz=SMALL); [cushion('petal',('a77ae8','c39cf4')[j%2],put(p+Vector((0,-.01*(j%2),.08)),('Y',-72+j*18))@Matrix.Translation((0,0,.12))@turn('X',84),(.045,.13,.07),fuzz=SMALL) for j in range(9)]
    elif k=='lullaby_lily': p=stalk(.62); q=FACE(p+Vector((0,0,.03)),50); petals(q,'cfe6ff',6,.17,.17,.075,-18); [ball(M('ffe08a',glow=.4),q@Vector((math.cos(t)*.05,math.sin(t)*.05,.10)),.025,(1,1,1),0,sub=2) for t in (0,2.1,4.2)]
    elif k=='night_candle':
        stalk(.42)
        for i in range(5): cushion('round',('fff3c0','ffe59a')[i%2],put(V(0,0,.48+i*.135),('Z',i*40)),(.17-.026*i,.17-.026*i,.22-.02*i),mat=M(('fff3c0','ffe59a')[i%2],glow=.35),pipe='fffbe6',pr=.006,fuzz=SMALL)
    elif k=='mothwing':
        p=stalk(.62)
        for s_ in (-1,1): cushion('petal','ecc3d8',p@Vector((0,0,0)) if False else put(p+Vector((s_*.17,-.03,.10)),('X',56),('Z',s_*-64)),(.15,.19,.13),pipe='fff0f8',pr=.007,fuzz=SMALL); cushion('petal','d9a6c6',put(p+Vector((s_*.12,-.05,-.06)),('X',56),('Z',s_*-125)),(.10,.13,.11),pipe='fff0f8',pr=.006,fuzz=SMALL); cushion('round','8f5f9a',put(p+Vector((s_*.18,-.13,.12)),('X',56)),(.05,.05,.05),fuzz=SMALL)
        cushion('bolster','7a5a72',put(p+Vector((0,-.08,.03)),('X',24)),(.035,.035,.05),fuzz=SMALL)
    elif k=='sleepy_eye': p=stalk(.70); q=FACE(p,56); petals(q,'fff6cf',9,.15,.13,.060); cushion('round','ffd766',q@Matrix.Translation((0,0,.03)),(.11,.11,.13),fuzz=SMALL); curve(M('6a4540'),[q@Vector((x,.01-y,.105)) for x,y in ((-.06,0),(0,.035),(.06,0))],.012)
    elif k=='drift_poppy': p=stalk(.66); q=FACE(p+Vector((0,0,.04)),40); [cushion('round',c,q@turn('Z',a)@Matrix.Translation((0,.10,z))@turn('X',-24),(.15,.14,.12),pipe='ffd9cf',pr=.006,fuzz=SMALL) for a,c,z in ((0,'f08a86',0),(90,'e87a7c',.01),(180,'f09a90',.02),(270,'e88482',.01))]; ball(M('3b2a44'),q@Vector((0,0,.09)),.055,(1,1,.8),0,sub=3)
    else:
        p=stalk(.56); 
        for x,z,r in ((-.13,.06,.16),(.13,.06,.16),(0,.18,.18),(0,.02,.15)): cushion('round','ece8ff',put(p+Vector((x,-.02,z)),('X',30)),(r,r,r*1.25),pipe='ffffff',pr=.007,fuzz=SMALL)
def bloom(k,stage):
    """The Night Garden's five, as they grow: sprout, leafy, bud, open, wilted; each with its planter's little tag."""
    tube(M('b58f78'),[V(-8,1,0),V(-8,1,.34)],.022); cushion('square','ffe9c2',put(V(-8,0,.40),('X',80)),(.11,.09,.09),pipe='e4a96a',pr=.006,fuzz=SMALL)
    c,c2={'moonbell':('e8f0ff','b9ccff'),'starcup':('b48cf2','8a62d6'),'lampflower':('ffd073','ff9f3e'),'hushrose':('f2a2bc','d9758f'),'sleepwort':('c8f4e4','8fd8c0')}[k]
    G=lambda h,n:stalk(h,0,'5aa27a',n)
    if stage==0: [cushion('leaf','8fcf9b',put(V(0,0,.12),('Y',-90+s_*48))@Matrix.Translation((.08,0,0)),(.11,.10,.09),fuzz=SMALL) for s_ in (-1,1)]; return
    if stage==1: p=G(.40,2); [cushion('leaf','8fcf9b',put(p,('Y',-90+s_*44))@Matrix.Translation((.08,0,0)),(.10,.09,.08),fuzz=SMALL) for s_ in (-1,1)]; return
    if stage==2: p=G(.60,2); cushion('petal',c,put(p+Vector((0,0,.06)),('X',84)),(.09,.13,.15),fuzz=SMALL); cushion('round','6bb383',put(p-Vector((0,0,.03))),(.09,.09,.10),fuzz=SMALL); return
    if stage==4:
        curve(M('9a8a5e'),[V(0,0,0),V(0,0,.36),V(5,0,.44),V(8,0,.24)],.022); g=[.45*x+.55*y for x,y in zip(hexf(c2),hexf('8a7a72'))]; cushion('petal','000000',put(V(8,-1,.16),('X',84)),(.10,.13,.14),mat=soft(np.array(g),sheen=.6),fuzz=SMALL); cushion('leaf','a99a6a',put(V(0,0,.20),('Y',-150))@Matrix.Translation((.08,0,0)),(.11,.08,.07),fuzz=SMALL); return
    p=G(.66,2); q=FACE(p+Vector((0,0,.03)),46)
    if k=='moonbell': [cushion('drop',c,put(p+Vector((x,-.03,z)),('X',84),('Z',x*70)),(.12,.14,.15),pipe='ffffff',pr=.006,fuzz=SMALL) for x,z in ((-.16,-.02),(.16,-.02),(0,.10))]
    elif k=='starcup': petals(q,c,5,.15,.16,.075,-14); cushion('round','f3e8ff',q@Matrix.Translation((0,0,.05)),(.08,.08,.11),fuzz=SMALL)
    elif k=='lampflower': cushion('round',c,put(p+Vector((0,0,.14)),('X',70)),(.19,.22,.32),mat=M('ffc766',glow=.8,trans=.3),pipe='fff0c8',pr=.008,fuzz=SMALL); petals(put(p+Vector((0,0,-.02))),'6bb383',5,.10,.09,.05,20)
    elif k=='hushrose': petals(q,c2,6,.15,.13,.11,-20); petals(q@Matrix.Translation((0,0,.06)),c,5,.09,.10,.09,-34); cushion('round','fbd0dc',q@Matrix.Translation((0,0,.12)),(.07,.07,.10),fuzz=SMALL)
    else: [(stem(p-Vector((0,0,.14)),p+Vector((x,-.02,z)),(0,0,0),.012),[cushion('round',(c,c2)[(e+int(x*50))%2],put(p+Vector((x+e*.055,-.03,z+.05-abs(e)*.05)),('X',30)),(.055,.055,.09),fuzz=SMALL) for e in (-1,0,1)]) for x,z in ((-.20,.06),(-.09,.20),(.06,.24),(.18,.10),(0,.05))]
def herb(k):
    if k=='drowsy_blossom': [(stem(V(x*.3,0),V(x,0,h),(0,0,0),.018),petals(FACE(V(x,0,h),44),'dccfff',5,.105,.105,.075,-10),cushion('round','ffe08a',FACE(V(x,-1,h+.02),44),(.05,.05,.07),fuzz=SMALL)) for x,h in ((-5,.46),(5,.36))]
    elif k=='moss_mint':
        for x,h in ((-4,.52),(5,.38)):
            stem(V(x*.4,0),V(x,0,h),(0,0,0),.018,'4f9a78')
            for i in range(3): [cushion('round',('7fd0a4','9ae0b8')[i%2],put(V(x+s_*3.4*(1-.2*i),-1,.14+i*h*.30),('Y',s_*24)),(.11-.018*i,.09-.014*i,.08),pipe=None,fuzz=SMALL) for s_ in (-1,1)]
            cushion('round','b8f0cc',put(V(x,-1,h)),(.07,.07,.10),fuzz=SMALL)
    else: [(stem(V(x*.3,0),V(x,0,h),(0,0,0),.018),cushion('petal','a67fe0',put(V(x,0,h+.08),('X',84),('Z',x*2)),(.095,.15,.17),fuzz=SMALL),[cushion('petal','6bb383',put(V(x+s_*2,-1,h),('X',84),('Z',-s_*24)),(.05,.09,.07),fuzz=SMALL) for s_ in (-1,1)]) for x,h in ((-5,.40),(4,.52),(10,.26))]
# ---- chimes, the bed without its flowers, the doorway home
def chimeframe():
    a,b=V(-25.5),V(25.5); H=1.8
    for q in (a,b): post(q,H,.080,'8a6557',pipe='d9b48f',pr=.010); cushion('round','8fc58f',put(q+Vector((0,-.06,.05))),(.16,.15,.18),pipe='e4f0d2',pr=.007)
    bar(a+Vector((-.24,0,H)),b+Vector((.24,0,H)),.085,'97705f',pipe='d9b48f',pr=.010); [cushion('round',c,put(V(x,-1,H+.10),('X',10)),(r,r*.8,r*.8),pipe='e4f0d2',pr=.008) for x,r,c in ((-19,.18,'8fc58f'),(-13,.12,'b4dca2'),(21,.16,'7fb988'))]
def chimetube(i): L=.90-.09*i; tube(M('efe3cf'),[V(0,0,0),V(0,0,-.22)],.009); post(V(0,0,-.22-L),L,.088,('a893d6','c2b0ee','8f86d0','d3bff0','9aa6e4','8a76c8')[i],pipe='eee6ff',pr=.009)
def bed():
    c=V(0,0,.02); pad('5f3f58',1.50,.78,.01,.08,pat=stripes('74506b',3.),p=.5)
    hedge(1.55,.80,30,.19,('83c08a','6fae80','9bd09a','b4dca2'),.5)
def portal(part):
    """The way home: a ring of cushions round a doorway 26 px across and 40 high; part: 'frame', or the beads in it that light up."""
    pts=[(-.48,0),(-.48,.35),(-.48,.75)]+[(.48*math.cos(t),1.02+.62*math.sin(t)) for t in np.linspace(math.pi*.94,.06*math.pi,8)]+[(.48,.75),(.48,.35),(.48,0)]; k=1.22
    for i,(x,z) in enumerate(pts):
        n=Vector((x,-.35,(z-.9)*.7)); q=V()+Vector((x*k,0,z*k+.10))
        if part=='frame': cushion(('round','square')[i%2],STONE[i%4],toward(q,(0,-1,.25),math.degrees(math.atan2(x,z-.8))),(.27,.27,.40),pipe='efe8fb',pr=.012)
        else: cushion('round','ffffff',toward(q+Vector((0,-.17,.05)),(0,-1,.25)),(.060,.060,.05),mat=M('ffffff',glow=1.2),fuzz=None)
    if part=='frame':
        for x,z,r,c in ((-24,.14,.24,'8fc58f'),(23,.12,.26,'a9d49a'),(-15,1.96,.20,'9fce8c'),(4,2.24,.22,'8fc58f')): cushion('round',c,put(V(x,-1,z),('X',12)),(r,r*.85,r),pipe='e4f0d2',pr=.009)
        P.flower(V(-28,3),'dcd3fa',.62); P.flower(V(28,3),'f0a6c2',.62)
# ---- the Sleepwalker: a vast, gentle, quilted creature in a nightcap, asleep on its feet
def sleepwalker(f=None):
    rest_=f is None; b=0 if rest_ else .05*math.sin(f/4*4*math.pi); z=.86 if rest_ else 1.66+b; C,C2='8d86b4','a49dc8'; sw=lambda q:0 if rest_ else math.sin(f/4*2*math.pi+q)
    big=dict(fuzzy,length=.05,dens=4200)
    o=cushion('round',C,put(V(-8,0,z),('Y',0)),(2.02,1.15,2.35),pipe=None,fuzz=big); cushion('round',C2,put(V(-44,2,z-.05)),(1.05,.98,1.65),pipe=None,fuzz=big); cushion('round',C,put(V(26,0,z+.02)),(1.0,.94,1.55),pipe=None,fuzz=big); tuft('c9c3e6',V(-76,2,z+.25),.24,.09)
    # its blanket: patches sewn together, a scalloped hem
    cs=('5f9f8f','79bb8f','a48fdc','8ecbb8','f0a6c2','6ab3a4','c2b0ee','ffc77a')
    for i in range(7):
        for j in range(3):
            x=-50+i*13.5; t=(j-1.25)*.58; h=(1-((x+9)/66)**2)**.5; cushion('square',cs[(i*3+j*4+(i*j)%3)%8],toward(V(x,0,z)+Vector((0,math.sin(t)*1.12*h*(1 if j else 1.02),math.cos(t)*1.04*h+.03)),((x+9)/90,math.sin(t)*.8,math.cos(t)),rng.uniform(-4,4)),(.33,.40,.24),pipe='fbf3e2',pr=.012,pat=(dots('f6efd8',4.,.17) if (i+j)%4==0 else stripes('f6efd8',5.) if (i+j)%4==2 else None))
    for i in range(9): x=-55+i*11.8; h=(1-((x+9)/68)**2)**.5; cushion('round','fbf3e2',V(x,0,0) and toward(V(x,0,z)+Vector((0,-1.02*h,.34*h)),(0,-1,.35)),(.17,.15,.10),fuzz=N_)
    if rest_:
        for x,y in ((-50,-22),(-22,-28),(18,-28),(42,-22)): cushion('petal',C2,put(V(x,y,.18),('Z',-84)),(.30,.44,.44),fuzz=big)
    else:
        for x,y,q,c in ((-24,7,math.pi*.95,'766f9b'),(38,7,0,'766f9b'),(-48,-12,0,C),(16,-12,math.pi,C)):
            s_=sw(q); L_=max(0,sw(q+math.pi/2))*.16; a=V(x,y,z-.35); b_=V(x+s_*9,y,.16+L_); bar(a,b_,.29,c,fuzz=big); cushion('petal',C2,put(b_+Vector((.08,-.02,-.02)),('Z',90)),(.30,.34,.34),fuzz=big)
    hz=.66 if rest_ else z-.02; H=put(V(60 if rest_ else 64,2,hz),('Z',36),('X',4 if rest_ else 0)); R_=Vector((.70,.63,.62)); o=ball(cloth(C2),(0,0,0),1,tuple(R_),.02,sub=5); o.matrix_world=H; wool(o,**big); on=lambda x,z_,k=1.02:H@Vector((x,-R_.y*k*math.sqrt(max(.02,1-(x/R_.x)**2-(z_/R_.z)**2)),z_))
    o=ball(cloth('e9e2f2'),H@Vector((0,-.54,-.20)),.27,(1.15,.8,.74),.02,sub=4); wool(o,**big); ball(BTN,H@Vector((0,-.75,-.10)),.080,(1.3,.8,.8),0,sub=3); curve(M('3b3654'),[H@Vector((x,-.765+.3*abs(x),-.27+.22*abs(x))) for x in (-.13,-.06,0,.06,.13)],.012)
    for x in (-.30,.30): curve(M('3b3654'),[on(x-.13,.09),on(x-.06,.02),on(x+.06,.02),on(x+.13,.09)],.024); o=ball(cloth('efa9bb'),on(x*1.42,-.12),.095,(1,.5,.7),0,sub=3); wool(o,**N_)
    for s_ in (-1,1): cushion('petal',C,H@Matrix.Translation((s_*.66,.06,-.10))@turn('Y',s_*168)@turn('X',84),(.24,.40,.32),fuzz=big)
    # the nightcap
    cp=[H@Vector(q) for q in ((0,.02,.40),(.02,.05,.78),(.16,.02,1.12),(.48,-.05,1.24),(.76,-.1,1.02))]; w=np.interp(np.linspace(0,1,48),[0,.35,.7,1],[.50,.36,.20,.07]); strap('93b4f0',cp,w,w,n=24,pat=stripes('fbf6ff',1.2)); strap('fbf6ff',[H@Vector((math.cos(t)*.50,math.sin(t)*.47+.02,.38)) for t in np.linspace(0,6.284,26)],.13,.12,n=22); tuft('fff3c0',cp[-1]+Vector((.05,0,-.08)),.15,.07)
def whale():
    """The lantern-whale: paper-coloured cloth lit from inside, ribs of cord."""
    G=lambda c,g:M(c,glow=g,trans=.35,sheen=.6); X=[-2.9,-2.3,-1.5,-.6,.4,1.3,2.0,2.5]; W=[.16,.26,.56,.86,1.04,1.06,.98,.86]; Z=[.42,.26,.06,-.02,-.04,-.02,.0,.02]; O=V(0,0,1.7); at_=lambda x,a,k=1.:O+Vector((x,-math.cos(a)*np.interp(x,X,W)*k,np.interp(x,X,Z)+math.sin(a)*np.interp(x,X,W)*k*.92)); wf=dict(fuzzy,length=.04,dens=4200)
    strap(0,[O+Vector((x,0,q)) for x,q in zip(X,Z)],W,[w*.92 for w in W],n=40,mat=G('ffdf9f',.55),fuzz=wf)
    for i in range(10): x=-2.2+i*.42; tube(M('d9945a',glow=.15),[at_(x,a,1.015) for a in np.linspace(-1.5,1.5,24)],.022) if x<1.2 else None
    for a in np.linspace(-1.25,-.45,5): tube(M('c9b6f4',glow=.25),[at_(x,a,1.02) for x in np.linspace(-.6,2.3,24)],.020)
    for s_,a in ((1,30),(-1,-26)): cushion('leaf',0,put(O+Vector((-3.0,0,.44)),('Y',180+a))@Matrix.Translation((.42,0,0)),(.52,.42,.36),mat=G('ffd28a',.7),pipe='fff6e0',pr=.018)
    cushion('leaf',0,put(at_(.75,-.55,1.05),('Z',-150),('Y',34))@Matrix.Translation((.34,0,0)),(.46,.34,.30),mat=G('ffd28a',.7),pipe='fff6e0',pr=.016)
    e=lambda x,a:at_(x,a,1.03); curve(M('5a3a30'),[e(1.52,.10),e(1.62,.0),e(1.76,.0),e(1.86,.10)],.030); curve(M('8a5a46'),[e(1.75,-.36),e(2.05,-.40),e(2.35,-.28)],.022); o=ball(G('ffb0a0',.5),e(1.55,-.24),.10,(1,.4,.7),0,sub=3)
    for x,l,c in ((-1.0,.34,'ffe2ac'),(-.1,.52,'dfe4ff'),(.8,.36,'ffe2ac')): a=at_(x,-1.35); tube(M('8a665c'),[a,a+Vector((0,0,-l))],.014); cushion('round',c,put(a+Vector((0,0,-l-.16)),('X',60)),(.18,.18,.28),mat=G(c,1.3),pipe='fff6e0',pr=.010,fuzz=SMALL)
def dreamscene(k):
    """What a dream picture shows, small: the place itself."""
    {'crooked_arch':arch,'lantern_log':lantern_log,'moon_hollow':moonhollow,'sleeper_stone':sleeper,'toadstool_ring':toadring}.get(k,lambda:None)()
    if k=='three_stones': [cushion('round',c,put(V(x,y,.24),('X',-6)),(r,r*.86,r*1.4),pipe='dfe4f6',pr=.014) for x,y,r,c in ((-24,-8,.52,'8a93b4'),(26,-10,.56,'9aa3c4'),(4,30,.48,'7f88aa'))]
