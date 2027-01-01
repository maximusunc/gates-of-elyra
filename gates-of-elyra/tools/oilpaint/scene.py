"""What the painter looks at: the west end of Kite Green, in 3D, to the world's own plan. Nothing here is seen; paint.py paints from it.
scene.py <out dir> [width] [samples] [middle x,y,width in game px] -> <out>/ref.exr (colour, normal, depth, which thing) and ref.json"""
import sys,os; sys.path.insert(0,os.path.join(os.path.dirname(os.path.abspath(__file__)),'../softwood')); sys.argv+=['960','32','120,880,640'][max(0,len(sys.argv)-2):]
from base import *
import base as B
SPEC=json.load(open(REPO+'server/priv/world_seeds/loftreach.json')); SKY=SPEC['sky']; IDS={}; CUR=[None]
def thing(kind,y,**k): i=len(IDS)+1; IDS[i]=dict(kind=kind,y=y,**k); CUR[0]=i; return i
def flat(c,rough=.9,vary=.12): return M(c,sheen=.1,vary=vary,rough=rough)
def tag():                         # whatever was made since the last call belongs to the current thing
    B.tubes(); B.TUBES.clear()
    for o in bpy.context.collection.objects:
        if o.type in('MESH','CURVE') and not o.pass_index: o.pass_index=CUR[0]
def island(i):
    P=[Vector(p) for p in i['poly']]; n=len(P); pts=smooth([(p.x,p.y,0) for p in P+P[:3]],(n+2)*5+1)[:n*5]
    c=sum((Vector(p) for p in pts),Vector())/len(pts); D=6.5; rings=[]
    thing('grass',-9999); v=[tuple(at(p[0],p[1],0)) for p in pts]; mesh(v+[tuple(at(c.x,c.y,0))],[(k,(k+1)%len(v),len(v))[::-1] for k in range(len(v))],flat('6fae3f')); tag()
    thing('rock',-10000); v=[]; f=[]; m=len(pts); K=16
    for j in range(K+1):
        t=j/K; z=-t*D; q=1-.26*t**1.4
        for a,p in enumerate(pts):
            d=Vector((p[0],p[1],0))-c; w=MN.fractal(Vector((p[0]*.012,p[1]*.012,z*.55)),.9,2.,4)*(.2+t)*26; ledge=6*math.sin(z*4.2+a*.12); e=c+d*q+d.normalized()*(w+ledge*(t>.05)-3); v.append(tuple(at(e.x,e.y,z-(.6*MN.noise(Vector((a*.23,7,0)))*t))))
    for j in range(K):
        for a in range(m): b=(a+1)%m; f.append((j*m+a,j*m+b,(j+1)*m+b,(j+1)*m+a)[::-1])
    mesh(v,f,flat('9c7c66',vary=.3)); tag()
def bank(x,y,z,w,h,n,r0,deep):
    """A heap of cloud whose middle shows at x,y (game px on the picture), z units down: big in the middle, small at the ends, drawn out along the wind."""
    thing('cloud',-20000+z*100+y*.01,deep=deep); ux,uy=.93,-.36
    for k in range(n):
        t=rng.gauss(0,.42); t=max(-1,min(1,t)); q=rng.gauss(0,.40); f=(1-abs(t)**1.6); r=r0*(.35+.75*f)*rng.uniform(.65,1.2); X=x+(ux*t*w-uy*q*h*.5); Y=y+(uy*t*w*.55+q*h*(.4+.6*f)); up=f*rng.random()*r0*.8
        ball(CLOUD_,at(X,Y+z*LC*PX,z+up),r,(1.15,1.,.86),.30,sub=4,f=1.7)
    tag()
SAG=.55
CLOUD_=None
def cloud_sea():
    global CLOUD_; CLOUD_=flat('ffffff',vary=0); x0,x1,y0,y1=CROP[0]-CROP[2]/2-60,CROP[0]+CROP[2]/2+60,CROP[1]-CROP[2]*9/32-40,CROP[1]+CROP[2]*9/32+60
    r_=random.Random(8)
    for j in range(6):
        for i in range(5):
            if r_.random()<.42: continue
            x=x0+(i+r_.random()*.8)*(330/5); y=y0+(j+r_.random()*.8)*(y1-y0)/6; bank(x,y,-30,62,26,16,.72,1)      # the far deck
    for x,y,w,h,n,r in ((-160,752,95,40,40,1.25),(-48,806,60,26,24,.95),(-168,900,64,30,24,1.05),(-20,968,88,38,36,1.25),(-150,1034,70,34,26,1.15),(62,1082,70,34,24,1.1),(36,860,46,52,30,1.1),(80,985,60,40,26,1.1)): bank(x,y,-15,w,h,n,r,0)
def trail(a,b,c,w=26):
    P=smooth([(*a,0),(*b,0),(*c,0)],40); d=np.gradient(P[:,:2],axis=0); d/=np.linalg.norm(d,axis=1)[:,None]; nn=np.c_[-d[:,1],d[:,0]]; W_=w*(1-.75*np.linspace(0,1,40)**3)/2; v=[]
    for p,q,h in zip(P,nn,W_): v+=[tuple(at(p[0]+q[0]*h,p[1]+q[1]*h,.03)),tuple(at(p[0]-q[0]*h,p[1]-q[1]*h,.03))]
    thing('trail',-9000); mesh(v,[(2*k,2*k+1,2*k+3,2*k+2) for k in range(39)],flat('d9b27a')); tag()
def trails():
    for i in SKY['islands']:
        P=np.array(i['poly']); c=P.mean(0); R_=max(np.ptp(P[:,0]),np.ptp(P[:,1]))/2
        for b in SKY['bridges']:
            for m in(b['a'],b['b']):
                m=np.array(m); d=c-m; l=np.hypot(*d)
                if b.get('hidden') or l>R_*1.4 or min(np.hypot(*(m-q)) for a_,b_ in zip(P,np.roll(P,-1,0)) for q in(a_+(b_-a_)*np.clip(((m-a_)@(b_-a_))/max(1e-6,(b_-a_)@(b_-a_)),0,1),))>12: continue
                n=np.array([-d[1],d[0]])/l; trail(m-d/l*3,m+d*.34+n*13,m+d*.66+n*3,w=30)
def bridge(b):
    a,e=Vector(b['a']),Vector(b['b']); n=int((e-a).length/9); d=(e-a).normalized(); s_=Vector((-d.y,d.x)); thing('bridge',-9500); sag=lambda t:-SAG*4*t*(1-t)
    for k in range(n+1):
        t=k/n; p=a+(e-a)*t; h=31; q=[p-s_*h-d*3.7,p-s_*h+d*3.7,p+s_*h+d*3.7,p+s_*h-d*3.7]; z=sag(t)+rng.uniform(-.03,.03); v=[at(*x,z) for x in q]+[at(*x,z-.1) for x in q]; mesh(v,[(3,2,1,0),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)],flat(rng.choice(('b07a4c','9a6840','c48f5c','8a5d3c'))),False)
    for sd in(-1,1):
        tube(flat('e6cf9c'),[at(*(a+(e-a)*t+s_*33*sd),.95+sag(t)*1.25) for t in np.linspace(0,1,24)],.055)
        for t in np.linspace(0,1,7): p=a+(e-a)*t+s_*33*sd; tube(flat('e6cf9c'),[at(*p,sag(t)-.05),at(*p,.95+sag(t)*1.25)],.035)
        for p in(a,e): tube(flat('7d5436'),[at(*(p+s_*34*sd),-.3),at(*(p+s_*34*sd),1.25)],.13,.11)
    tag()
LEAF=dict(round=('4f9a3c','6db648','3f8a4a'),birch=('9dbb3e','c0cf52','7fae48'),oak=('4a8a3a','66a344','3a7a48'),pine=('2f7a5a','3f8f68','28705c'),gold=('e0902c','f0b040','c8702a'),blossom=('f0a0b8','f8c4cc','dc86a8'))
LOBES=dict(
    birch=[(0,0,-.35,.62),(.1,0,.35,.60),(.2,0,1.05,.46),(.32,0,1.6,.30),(-.35,-.2,-.1,.42),(.42,-.15,.1,.40),(-.2,-.2,.75,.36),(.46,-.1,.8,.30)],
    round=[(0,0,0,.95),(-.72,-.1,-.12,.62),(.76,-.1,-.02,.66),(.1,-.1,.72,.74),(-.4,-.3,.42,.55),(.6,-.2,.55,.52),(0,-.55,-.22,.6),(-.36,-.5,-.3,.45),(.5,-.5,-.22,.48),(.95,-.1,.32,.34)],
    oak=[(0,0,.05,.92),(-.95,-.1,-.05,.60),(.98,-.1,.02,.62),(-.35,-.1,.62,.62),(.5,-.1,.66,.58),(-1.25,-.2,.18,.36),(1.32,-.15,.24,.36),(-.5,-.5,-.2,.50),(.45,-.5,-.18,.52),(0,-.3,.95,.42)],
    great=[(0,0,0,1.25),(-1.25,-.1,-.25,.86),(1.3,-.1,-.12,.90),(-.55,-.1,.92,.90),(.68,-.1,.98,.84),(.1,-.1,1.6,.72),(-1.75,-.2,.22,.56),(1.85,-.15,.30,.56),(-1.9,-.3,-.45,.48),(1.95,-.3,-.40,.50),(-.65,-.8,-.35,.72),(.62,-.8,-.32,.74),(0,-.9,.3,.66),(1.15,-.4,.62,.52),(-1.15,-.4,.58,.50),(.5,-.2,2.05,.42)])
def tree(x,y,kind,great=False):
    p=at(x,y); sp=dict(fruit='round',great_apple='round',great_oak='oak',gold='round',blossom='round').get(kind,kind); C=LEAF.get(kind,LEAF[sp]); th=dict(round=1.0,birch=1.6,pine=.45,oak=.95)[sp]*(1.75 if great else 1); k=dict(round=1.25,birch=1.,pine=1.,oak=1.25)[sp]*(1.28 if great else 1)*dict(gold=.94,blossom=.92,fruit=.96).get(kind,1); w=(2.7 if great else 1)*dict(oak=1.25,pine=.85).get(sp,1)
    lean=.16*(1 if sp!='pine' else .5); bark=dict(birch='e9e0cf',pine='6b4636',blossom='6a4448').get(kind,'7a4f36')
    thing('trunk',y-.1); tube(flat(bark),smooth([p,p+Vector((.05,0,th*.6)),p+Vector((lean,0,th+1.0*(k if great else 1)))],10),list(np.linspace(.17,.09,10)*(k if sp!='birch' else 1)*w))
    if great:
        for a in(-2.6,-.5,.5,3.5): tube(flat(bark),[p+Vector((math.cos(a)*.75,math.sin(a)*.55,.02)),p+Vector((math.cos(a)*.38,math.sin(a)*.26,.18)),p+Vector((.03,0,.75))],[.09,.17,.26])
        for a in(-1,1): tube(flat(bark),smooth([p+Vector((.05,0,th*.62)),p+Vector((a*.6,-.05,th*.95)),p+Vector((a*1.25,-.1,th+.75))],8),list(np.linspace(.24,.1,8)))
    tag(); i=thing('leaf',y,sp=dict(fruit='round',great_apple='round',great_oak='oak').get(kind,kind),fruit=kind in('fruit','great_apple')); q=p+Vector((.18,0,th+.85*k))
    if sp=='pine':
        for j in range(6):
            z=.80+j*.44; R_=(1.02-.155*j); n=max(1,round(R_*11))
            for a in range(n):
                t=2*math.pi*(a+.5*(j%2))/n+rng.uniform(-.1,.1); r=.30*(1-.09*j); ball(flat(rng.choice(C),vary=.25),p+Vector((math.cos(t)*R_*.72+.02*j,math.sin(t)*R_*.72,z-.10+rng.uniform(-.05,.05))),r,(1.15,1.15,.72),.3,sub=3)
            ball(flat(rng.choice(C),vary=.25),p+Vector((.02*j,0,z+.12)),R_*.66,(1,1,.62),.2,sub=4)
        ball(flat(C[1]),p+Vector((.13,0,3.36)),.17,(.7,.7,1.7),.2,sub=3)
    else:
        for a,b,c,r in LOBES['great' if great else sp]: ball(flat(rng.choice(C),vary=.25),q+Vector(((a+rng.uniform(-.1,.1))*k,b*k,c*k)),r*k,(1.05,.95,.9),.26,sub=4)
    tag()
def stump(x,y): thing('prop',y); p=at(x,y); tube(flat('7a4f36'),[p,p+Vector((.02,0,.10)),p+Vector((.03,0,.34))],[.34,.25,.22]); [tube(flat('7a4f36'),[p+Vector((math.cos(a)*.44,math.sin(a)*.36,.01)),p+Vector((math.cos(a)*.16,math.sin(a)*.12,.14))],[.05,.10]) for a in(-2.7,-1.1,-.2,2.)]; [ball(flat(c,vary=0),p+Vector((.03,0,z)),r,(1,1,.10),0,sub=3) for c,z,r in(('f0cf96',.345,.215),('c89258',.352,.14),('f0cf96',.359,.10),('b57c48',.364,.045))]; tag()
def kite(x,y,ln,col,col2,sz,ang=0,climb=1.):
    a=at(x,y,.75); e=a+Vector((.80,0,.0))*ln/PX*.62+Vector((0,.35,.95))*ln/PX*.78*climb
    thing('string',y+.3); tube(flat('fff6dc'),[a+(e-a)*t+Vector((0,0,-.5*4*t*(1-t)*.6)) for t in np.linspace(0,1,24)],.021); tag()
    thing('kite',9000+y); r=sz/PX*1.55; m=Matrix.Translation(e)@turn('X',90-43)@turn('Z',-32+ang)
    V=[m@Vector(q) for q in((0,1.15*r,0),(-.82*r,.25*r,0),(0,-1.25*r,0),(.82*r,.25*r,0),(0,.25*r,.10*r))]
    mesh(V,[(0,1,4),(2,3,4)],flat(col),False); mesh(V,[(1,2,4),(3,0,4)],flat(col2),False)
    T=[m@Vector((math.sin(t*5)*.28*r*(1+t)+t*1.9*r,-1.25*r-t*3.2*r+.9*t*t*r,0)) for t in np.linspace(0,1,26)]; tube(flat('fff6dc'),T,.02)
    for k in(6,11,16,21,25):
        d=(T[k]-T[k-1]).normalized(); nn=d.cross(BACK).normalized(); mesh([T[k],T[k]+nn*.2*r+d*.13*r,T[k]+nn*.2*r-d*.13*r,T[k]-nn*.2*r+d*.13*r,T[k]-nn*.2*r-d*.13*r],[(0,1,2),(0,4,3)],flat(col2 if k%2 else col),False)
    tag()
def stake(x,y): thing('prop',y); p=at(x,y); tube(flat('8a5c3a'),[p,p+Vector((0,0,.85))],.12,.10); tube(flat('fdf3dc'),[p+Vector((.12*math.cos(t),.12*math.sin(t),.45+t*.008)) for t in np.linspace(0,30,90)],.035); tag()
def hammock(x,y):
    thing('prop',y); a,b=at(x-28,y),at(x+28,y)
    for p,s_ in((a,-1),(b,1)): tube(flat('8a5c3a'),[p,p+Vector((s_*.08,0,1.05))],.10)
    n=15; v=[]; f=[]
    for i in range(n):
        t=i/(n-1); w=.42*math.sin(math.pi*t)**.5+.03
        for j in range(5): u=j/2-1; v.append(tuple(a+(b-a)*t+Vector((0,u*w,.92-.62*4*t*(1-t)*(1-.35*u*u)))))
    for i in range(n-1):
        for j in range(4): f.append((i*5+j,i*5+j+1,(i+1)*5+j+1,(i+1)*5+j))
    for k in range(n-1): mesh([v[q] for q in range(k*5,k*5+10)],[(j,j+1,j+6,j+5) for j in range(4)],flat(('3f78c4','f3ead0')[k%2]))
    tag()
def barrel(x,y): thing('prop',y); p=at(x,y); tube(flat('a4683c'),[p+Vector((0,0,z)) for z in(0,.18,.42,.66,.84)],[.27,.34,.37,.34,.27]); [tube(flat('5a5a66'),[p+Vector((.355*math.cos(a),.355*math.sin(a),z)) for a in np.linspace(0,6.3,24)],.03) for z in(.2,.64)]; tag()
def sign(x,y): thing('prop',y); p=at(x,y); tube(flat('7d5436'),[p,p+Vector((0,0,1.15))],.08); c=[(-.5,.72),(.35,.72),(.58,.93),(.35,1.14),(-.5,1.14)]; mesh([p+Vector((a,-.11,b)) for a,b in c]+[p+Vector((a,-.03,b)) for a,b in c],[(0,1,2,3,4),(9,8,7,6,5)]+[(i,(i+1)%5,(i+1)%5+5,i+5)[::-1] for i in range(5)],flat('d8a968'),False); tag()
def pennant(x,y):
    thing('prop',y); p=at(x,y); tube(flat('f3ead8'),[p,p+Vector((0,0,2.5))],.075); [mesh([p+Vector((.06+a*.52,0,2.4-a*.12)),p+Vector((.06+a*.52,0,1.95-a*.02)),p+Vector((.06+a*.52+.56,-.05,2.14-a*.1))],[(0,1,2)],flat(c),False) for a,c in enumerate(('e8503c','fbf3df','3f8fd0'))]; tag()
def box(c,p,sx,sy,sz): o=R.prim('box',flat(c),p,(0,0,0),(sx,sy,sz)); return o
def table(x,y):
    thing('prop',y); p=at(x,y); box('b5804e',p+Vector((0,0,.62)),.82,.36,.045)
    for a in(-.7,.7):
        for b in(-.26,.26): tube(flat('8a5c3a'),[p+Vector((a,b,0)),p+Vector((a,b,.6))],.05)
    for i,(a,b,c) in enumerate(((-.5,.05,'e8503c'),(-.2,-.1,'f7c944'),(.12,.08,'3f8fd0'),(.42,-.08,'fbf3df'))): mesh([p+Vector((a-.17,b,.68+i*.004)),p+Vector((a,b-.2,.68)),p+Vector((a+.17,b,.68)),p+Vector((a,b+.2,.68))],[(0,1,2,3)],flat(c),False)
    tube(flat('c95a86'),[p+Vector((.62,0,.67)),p+Vector((.62,0,.92))],.10); tag()
def boulder(x,y,k=1.): thing('prop',y); p=at(x,y); [ball(flat(c,vary=.3),p+Vector((a*k,b*k,z*k)),r*k,(1.1,.95,.80),.30,sub=4,f=1.1) for a,b,z,r,c in((0,0,.20,.42,'b3a596'),(.34,-.08,.10,.25,'9c8f8a'),(-.33,-.1,.08,.20,'c2b29c'))]; ball(flat('7fa53f'),p+Vector((-.06*k,.05*k,.44*k)),.24*k,(1.2,1,.35),.4,sub=3); tag()
def stone(x,y): thing('prop',y); p=at(x,y); o=ball(flat('aaa4a4',vary=.3),p+Vector((0,0,.62)),.40,(.80,.42,1.75),.16,sub=4,f=.9); ball(flat('7fa53f'),p+Vector((.05,-.05,.02)),.34,(1.2,.8,.35),.4,sub=3); [tube(flat('5f5a68'),[p+Vector((a,-.185,b)),p+Vector((c,-.185,d))],.022) for a,b,c,d in((-.1,.85,.1,1.0),(.1,.85,-.1,1.0),(0,.62,0,1.02))]; tag()
def lamp(x,y): thing('prop',y); p=at(x,y); tube(flat('4a4f74'),[p,p+Vector((0,0,1.72))],.055,.045); tube(flat('4a4f74'),smooth([p+Vector((0,0,1.62)),p+Vector((.14,-.02,1.86)),p+Vector((.34,-.04,1.72))],9),.035); ball(flat('ffd66a',vary=0),p+Vector((.34,-.04,1.40)),.155,(1,1,1.2),0,sub=3); [tube(flat('4a4f74'),[p+Vector((.34,-.04,z)),p+Vector((.34,-.04,z+.05))],r) for z,r in((1.20,.12),(1.58,.14))]; ball(flat('8a8494'),p,.15,(1,1,.4),.2,sub=3); tag()
def planter(x,y):
    thing('prop',y); p=at(x,y); box('a4683c',p+Vector((0,0,.20)),.46,.24,.20); [box('c48f5c',p+Vector((0,-.25,z)),.49,.015,.07) for z in(.10,.30)]; r_=random.Random(5)
    for k in range(13): a,b=r_.uniform(-.4,.4),r_.uniform(-.17,.17); h=r_.uniform(.10,.30); tube(flat('4f9a3c'),[p+Vector((a,b,.38)),p+Vector((a*1.1,b,.42+h))],.03); ball(flat(r_.choice(('e8503c','fff4e2','f7c944','b58aec')),vary=0),p+Vector((a*1.1,b-.02,.44+h)),.085,(1,1,.8),.3,sub=3)
    tag()
def bench(x,y):
    thing('prop',y); p=at(x,y); [box('b5804e',p+Vector((0,b,.40)),.66,.055,.025) for b in(-.15,-.01,.13)]; [box('c08a56',p+Vector((0,.20,z)),.66,.02,.055) for z in(.62,.78)]
    for a in(-.56,.56): [tube(flat('7d5436'),[p+Vector((a,b,0)),p+Vector((a,b,h))],.045) for b,h in((-.17,.40),(.19,.86))]
    tag()
def haystack(x,y):
    thing('prop',y); p=at(x,y); ball(flat('e6b94e',vary=.3),p+Vector((0,0,.30)),.62,(1,.95,.95),.12,sub=4); ball(flat('f0cb66',vary=.3),p+Vector((.02,0,.66)),.36,(1,1,1.),.15,sub=4); r_=random.Random(3)
    for k in range(70): t=r_.uniform(0,6.28); z=r_.random(); R_=.64*(1-.55*z); q=p+Vector((math.cos(t)*R_,math.sin(t)*R_,.05+z*.85)); tube(flat(r_.choice(('f6dc8a','c9952e','e6b94e'))),[q,q+Vector((math.cos(t)*.12,math.sin(t)*.12,-.20))],.018)
    tag()
def perch(x,y):
    thing('prop',y); p=at(x,y); tube(flat('a4784e'),[p,p+Vector((0,0,1.15))],.06); box('fbf3df',p+Vector((0,0,1.36)),.24,.19,.21); c=[(-.34,1.55),(.34,1.55),(0,1.88)]; mesh([p+Vector((a,-.27,b)) for a,b in c]+[p+Vector((a,.27,b)) for a,b in c],[(0,1,2),(5,4,3),(1,4,5,2),(3,0,2,5),(0,3,4,1)],flat('dd5240'),False); ball(flat('4a2c30'),p+Vector((0,-.20,1.38)),.075,(1,.3,1),0,sub=3); tube(flat('7d5436'),[p+Vector((0,-.2,1.24)),p+Vector((0,-.38,1.24))],.02); tag()
def vane(x,y): thing('prop',y); p=at(x,y); tube(flat('4f5682'),[p,p+Vector((0,0,2.0))],.055,.04); [tube(flat('7a82b0'),[p+Vector((-a,-b,1.52)),p+Vector((a,b,1.52))],.026) for a,b in((.40,0),(0,.40))]; [ball(flat('e9c25a',vary=0),p+Vector((a,b,1.52)),.055,(1,1,1),0,sub=3) for a,b in((.40,0),(-.40,0),(0,.40),(0,-.40))]; ball(flat('e9c25a',vary=0),p+Vector((0,0,2.02)),.075,(1,1,1),0,sub=3); ball(flat('8a8494'),p,.17,(1,1,.4),.2,sub=3); tag()
def mill(x,y):
    thing('prop',y); p=at(x,y); had=set(bpy.data.objects); tube(flat('b8a890',vary=.3),[p,p+Vector((0,0,.34))],[1.22,1.14]); tube(flat('fbf4e2',vary=.2),[p+Vector((0,0,z)) for z in(.3,1.2,2.2,3.0)],[1.06,.94,.80,.70]); tube(flat('b8a890'),[p+Vector((0,0,2.96)),p+Vector((0,0,3.08))],.80)
    tube(flat('d9513c',vary=.3),[p+Vector((0,0,z)) for z in(3.06,3.3,3.62,3.88,4.02)],[.84,.76,.52,.22,.03]); tube(flat('5a4436'),[p+Vector((0,-.6,3.06)),p+Vector((0,-1.02,3.10))],.10)
    c=[(-.24,.32),(.24,.32),(.24,.95),(.12,1.13),(-.12,1.13),(-.24,.95)]; mesh([p+Vector((a,-1.06+b*.085,b)) for a,b in c],[(0,1,2,3,4,5)],flat('8a5c3a'),False); tube(flat('b8a890'),[p+Vector((a*1.18,-1.07+b*.085,b*1.02)) for a,b in c[1:]+c[:1]],.05)
    for a,b in((-.36,1.75),(.36,1.75),(0,2.35)): h=.15; yy=-math.sqrt(max(0,(1.06-b*.125)**2-a*a))-.02; mesh([p+Vector((a+u*h,yy,b+v*h*1.25)) for u,v in((-1,-1),(1,-1),(1,.6),(0,1.2),(-1,.6))],[(0,1,2,3,4)],flat('5f9fd8'),False)
    for o in bpy.data.objects:
        if o not in had: o.matrix_world=Matrix.Translation(p)@Matrix.Diagonal((1,1,1.3,1))@Matrix.Translation(-p)@o.matrix_world
    tag()
def nest(x,y):
    thing('prop',y); p=at(x,y); r_=random.Random(7)
    for k in range(170):
        t=r_.uniform(0,6.28); R_=.50+r_.gauss(0,.06); z=.06+r_.random()*.20; q=lambda u:p+Vector((math.cos(t+u)*R_*(1+.10*u),math.sin(t+u)*R_*(1+.10*u),z+r_.uniform(-.04,.04))); tube(flat(r_.choice(('c9a468','a67c48','e6cf9c','8a6238'))),[q(-.35),q(0),q(.35)],.022)
    ball(flat('7a5638'),p+Vector((0,0,.06)),.46,(1,1,.22),.1,sub=3); ball(flat('e9f3fb',vary=0),p+Vector((0,0,.28)),.20,(1,1,1.22),0,sub=4)
    for a,c in((2.4,'f3e6ff'),(3.3,'ffd98a'),(5.3,'f3a0b8'),(.3,'f3e6ff')): ball(flat(c,vary=0),p+Vector((math.cos(a)*.52,math.sin(a)*.52,.25)),.075,(1,1,.7),.3,sub=3)
    thing('prop',y+.5); q=[p+Vector((-.42,-.24,.34)),p+Vector((0,-.20,.52)),p+Vector((.46,-.10,.74))]; f=smooth(q,9); mesh([f[i]+Vector((0,-.01,s_*.085*math.sin(math.pi*min(1,i/8+.12))**.7)) for i in range(9) for s_ in(-1,1)],[(2*i,2*i+2,2*i+3,2*i+1) for i in range(8)],flat('8fb4e8'),False); tube(flat('fdf9f0'),f,.016); tag()
def lost_kite(x,y):
    thing('prop',y); p=at(x,y,.12); V=[p+Vector(q) for q in((-.42,.30,.55),(.34,.36,.62),(.52,-.38,-.06),(-.30,-.24,-.02),(.02,.02,.34))]; [mesh([V[a],V[b],V[4]],[(0,1,2)],flat(c),False) for a,b,c in((0,1,'ffd98a'),(1,2,'ef4f3a'),(2,3,'ffd98a'),(3,0,'ef4f3a'))]
    T=smooth([V[2],p+Vector((.72,-.50,-.08)),p+Vector((.92,-.34,-.08)),p+Vector((1.08,-.52,-.08))],14); tube(flat('fff6dc'),T,.016)
    for k in(4,8,12): d=Vector((.02,0,0)); q=T[k]; q=Vector(q); mesh([q,q+Vector((-.10,.09,.02)),q+Vector((-.10,-.09,.02)),q+Vector((.10,.09,.02)),q+Vector((.10,-.09,.02))],[(0,1,2),(0,4,3)],flat('ef4f3a' if k%8 else 'f7c944'),False)
    tag()
def puff(x,y,L): thing('puff',y); p=at(x,y); [ball(flat('ffffff',vary=0),p+Vector((a,b,c)),r,(1.1,1,.9),.26,sub=4,f=1.5) for a,b,c,r in L]; tag()
def post(x,y): thing('prop',y); p=at(x,y); tube(flat('7d5436'),[p+Vector((0,0,-.10)),p+Vector((0,0,1.05))],.125,.105); tube(flat('e6cf9c'),[p+Vector((.125*math.cos(t),.125*math.sin(t),.78+t*.006)) for t in np.linspace(0,22,70)],.028); ball(flat('a4784e'),p+Vector((0,0,1.07)),.12,(1,1,.4),.1,sub=3); tag()
def gate(x,y):
    """The way home: a ring of stones with the moss grown over it, and a few flowers."""
    thing('prop',y); p=at(x,y); n=15; r_=random.Random(12); cz=1.30
    for k in range(n):
        t=2*math.pi*(k+.5)/n-math.pi/2; a,b=math.cos(t)*.66,math.sin(t)*.98; ball(flat(r_.choice(('b0a59a','9a9092','c2b6a4','8f8796')),vary=.3),p+Vector((a,0,cz+b)),.185*r_.uniform(.9,1.15)*(1.2 if b<-.6 else 1),(1.05,.85,1.05),.28,sub=4,f=1.6)
    for a in(-.62,.62): ball(flat('9a9092',vary=.3),p+Vector((a,-.06,.15)),.30,(1.15,.9,.75),.28,sub=4)
    for t,r in((1.9,.17),(1.5,.15),(2.4,.14),(.7,.10),(2.9,.12),(-.3,.10)): ball(flat('6f9f3a'),p+Vector((math.cos(t)*.72,-.08,cz+math.sin(t)*1.05)),r,(1.5,1,.7),.4,sub=3)
    for a,b,c in((-.78,.30,'fff4e2'),(-.60,.42,'e8503c'),(.80,.26,'f7c944'),(.66,.40,'fff4e2'),(-.44,2.16,'f3a0b8'),(.1,2.36,'fff4e2')): ball(flat(c,vary=0),p+Vector((a,-.24,b)),.07,(1,1,.8),.3,sub=3)
    tag()
def bush(x,y,cols,bloom=None):
    thing('leaf',y,sp='round'); p=at(x,y); r_=random.Random(4)
    for a,b,c,r in((0,0,.20,.30),(-.28,-.02,.14,.22),(.28,-.03,.15,.24),(.05,-.14,.12,.22),(-.12,.02,.34,.20)): ball(flat(r_.choice(cols),vary=.3),p+Vector((a,b,c)),r,(1.1,.95,.9),.32,sub=4)
    tag()
    if bloom:
        thing('prop',y+.2); [ball(flat(r_.choice(bloom),vary=0),p+Vector((math.cos(t)*.42*q,-.18-.12*(1-q),.16+.34*q*abs(math.sin(t))+.1*(1-q))),.05,(1,1,.8),.3,sub=3) for t,q in((.2,.9),(.7,.8),(1.3,.9),(1.9,.85),(2.5,.8),(3.0,.9),(.9,.4),(2.2,.4),(1.5,.1))]; tag()
def blades(x,y,sort,cut):
    """A tuft for the shears (22 game px square), and what they leave of it."""
    thing('prop',y); p=at(x,y); r_=random.Random(len(sort)*3); C=dict(grass=('4f9a3c','6db648','8fcf58'),flower=('4f9a3c','6db648'),straw=('d9b65c','efd88c','b8923e'),bramble=('74b848','a07a48','92cc5c'))[sort]
    for k in range(20 if sort!='bramble' else 15):
        a=r_.uniform(-.24,.24); ln=(r_.uniform(.34,.62) if sort!='straw' else r_.uniform(.5,.8))*(.34 if cut else 1); lean=a*1.3+r_.uniform(.0,.16); q=p+Vector((a,r_.uniform(-.1,.1),0))
        if sort=='bramble': v=smooth([q,q+Vector((lean*.8,0,ln*.9)),q+Vector((lean*1.9,-.06,ln*(.75 if not cut else 1)))],7)
        else: v=smooth([q,q+Vector((lean*.35,0,ln*.6)),q+Vector((lean,0,ln))],6)
        tube(flat(r_.choice(C)),v,[.026]*(len(v)-2)+[.018,.018 if cut else .006])
        if cut: ball(flat('f2eec0',vary=0),Vector(v[-1]),.03,(1,1,1),0,sub=2)
        elif sort=='flower' and k%2==0: ball(flat(r_.choice(('e8503c','fff4e2','f7c944','b58aec')),vary=0),Vector(v[-1]),.075,(1,1,.8),.3,sub=3)
        elif sort=='straw' and k%2==0: ball(flat('f6e2a0',vary=0),Vector(v[-1])-Vector((0,0,.05)),.035,(1,1,2.6),.2,sub=3)
        elif sort=='bramble':
            for t in(1,2,3,4,5): ball(flat(C[t%2*2] if t!=5 or k%2 else r_.choice(('c8447a','8a5ac0')),vary=.2),Vector(v[t])+Vector((.03*(-1)**t,-.05,0)),.07,(1.2,1,.8),.3,sub=3)
    tag()
def card_(pts,col,M_): mesh([M_@Vector(q) for q in pts],[tuple(range(len(pts)))] if len(pts)<5 else [(0,i,i+1) for i in range(1,len(pts)-1)],flat(col,vary=.25),False)
facing=lambda x,y:Matrix.Translation(at(x,y))@turn('X',90-43)                                  # a thing flat to whoever looks at the picture
KITES=dict(diamond=dict(main=[((0,1.25,0),(.8,0,0),(0,0,.12)),((0,-.95,0),(-.8,0,0),(0,0,.12))],accent=[((.8,0,0),(0,-.95,0),(0,0,.12)),((-.8,0,0),(0,1.25,0),(0,0,.12))]),
    delta=dict(main=[((0,1.15,0),(1.25,-.55,0),(0,-.25,.16)),((0,1.15,0),(0,-.25,.16),(-1.25,-.55,0))],accent=[((0,1.15,.02),(.5625,.385,.02),(0,.31,.14),(-.5625,.385,.02))]),
    swallow=dict(main=[((0,.6,0),(-1.5,.5,0),(-1.1,-.2,0),(0,0,.12)),((0,.6,0),(0,0,.12),(1.1,-.2,0),(1.5,.5,0))],accent=[((0,1.2,.03),(-.22,.58,.03),(0,-.55,.12),(.22,.58,.03)),((0,0,.1),(-.42,-.95,.02),(0,-.55,.1)),((0,0,.1),(0,-.55,.1),(.42,-.95,.02))]),
    moon=dict(main=[[(.95*math.cos(t),.1+.95*math.sin(t),0) for t in np.linspace(0,6.283,33)[:-1]]],accent=[]))
def kite_part(x,y,shape,part):
    thing('kite',0); m=facing(x,y)@Matrix.Scale(.5,4)
    for f in KITES[shape][part]: card_(f,'ffffff',m)
    if shape=='moon' and part=='accent':                                                            # (a bright crescent, the dark of it left the kite's own colour)
        o=[(.32+.62*math.cos(t),.28+.62*math.sin(t),.02) for t in np.linspace(.75,5.5,22)]; i=[(.50+.50*math.cos(t),.38+.50*math.sin(t),.02) for t in np.linspace(.95,5.3,22)]; [card_((o[k],o[k+1],i[k+1],i[k]),'ffffff',m) for k in range(21)]
    tag()
def white_bow(x,y): thing('kite',0); m=facing(x,y); [card_(q,'ffffff',m) for q in(((0,0,0),(-.2,.13,0),(-.2,-.13,0)),((0,0,0),(.2,.13,0),(.2,-.13,0)))]; tag()
def sail(x,y):
    thing('kite',0); m=facing(x,y); u=1/32; card_([(a*u,b*u,0) for a,b in((-1,8),(-1,54),(-13,54),(-11,8))],'fff6e2',m)
    bar=lambda a,b,r,c:tube(flat(c),[m@Vector((a[0]*u,a[1]*u,.03)),m@Vector((b[0]*u,b[1]*u,.03))],r)
    bar((0,0),(0,55),.055,'6b4636'); [bar((0,z),(-11-2*(z-8)/46,z),.022,'9a7048') for z in(9,20,31,42,53)]; bar((-11,8),(-13,54),.02,'9a7048'); tag()
def arrow(x,y): thing('kite',0); m=facing(x,y); u=1/32; tube(flat('e9b93a',vary=0),[m@Vector((-8*u,0,.02)),m@Vector((9*u,0,.02))],.04); card_([(q[0]*u,q[1]*u,.05) for q in((14,0),(7,4.6),(8.5,0),(7,-4.6))],'ffdf7a',m); card_([(q[0]*u,q[1]*u,.04) for q in((-6,0),(-12,5),(-9,0),(-12,-5))],'e0a22e',m); ball(flat('ffe99a',vary=0),m@Vector((0,0,.05)),.06,(1,1,1),0,sub=3); tag()
def paper(x,y,flap):
    thing('kite',0); m=facing(x,y)@Matrix.Scale(.5,4); w=.6+.6*flap; nose,tail=(1.4,0),(-1.2,0)
    card_([(*nose,0),(tail[0]-.48,w*1.6,-.1),(0,0,0)],'c4c4cc',m); card_([(*nose,.02),(0,-.55,.02),(*tail,.02)],'dcdce2',m); card_([(*nose,.04),(tail[0]-.3,w,.16),(tail[0],-.15,.04)],'ffffff',m); tag()
def fly(x,y,wide):
    thing('kite',0); m=facing(x,y)
    for a in(-1,1): [card_([(a*(.03+q[0]*wide),q[1],.02) for q in Q_],c,m) for Q_,c in((((0,.02),(.12,.24),(.30,.27),(.34,.14),(.20,0)),'ffffff'),(((0,0),(.20,-.02),(.25,-.14),(.14,-.24),(.03,-.12)),'dcdce6'))]
    tube(flat('5a4a5a'),[m@Vector((0,.15,.05)),m@Vector((0,-.17,.05))],.03); tag()
def fray(x,y): thing('prop',y); p=at(x,y); [tube(flat(c),smooth([p+Vector((0,0,.92)),p+Vector((a*.5,-.04,.84-abs(a)*.2)),p+Vector((a,-.05,.84-l))],8),[.05,.05,.05,.045,.04,.04,.03,.02]) for a,l,c in((.10,.62,'e6cf9c'),(.26,.44,'f3e2b8'),(-.05,.50,'c9ab70'),(.18,.74,'e6cf9c'))]; tag()
def country(x,y):
    """The world far below: fields, a river, a wood or two, a little town (480 x 320 game px)."""
    from scipy.spatial import Voronoi
    r_=random.Random(12); P=[]
    while len(P)<46:
        q=(r_.uniform(-300,300),r_.uniform(-210,210))
        if all(math.hypot(q[0]-a,q[1]-b)>56 for a,b in P): P.append(q)
    cr=lambda a,b:a[0]*b[1]-a[1]*b[0]; V=Voronoi(np.array(P+[(a*900,b*900) for a in(-1,0,1) for b in(-1,0,1) if a or b])); g=lambda q,z=0:at(x+q[0],y+q[1],z); thing('field',0); mesh([g(q,-.03) for q in((-420,-300),(420,-300),(420,300),(-420,300))],[(0,1,2,3)],flat('6f9a5c'),False)
    for k,(a,b) in enumerate(P):
        R_=[V.vertices[j] for j in V.regions[V.point_region[k]] if j>=0]; c=np.mean(R_,0); col=r_.choice(('8fbf5a','a9cc66','7fae58','d9c268','e6d48c','c99a78','98b86a','b6d07a')); mesh([g(c+(np.array(q)-c)*.93,.0) for q in R_],[tuple(range(len(R_)))],flat(col,vary=.25),False); n_=r_.random()
        for t in np.arange(-40,41,6.5) if n_<.5 else (): d=np.array([math.cos(n_*9),math.sin(n_*9)]); e=np.array([-d[1],d[0]]); a_=[c+d*t+e*u for u in np.linspace(-50,50,26)]; a_=[q for q in a_ if all(cr(np.array(R_[i])-q,np.array(R_[(i+1)%len(R_)])-q)*cr(np.array(R_[0])-c,np.array(R_[1])-c)>0 for i in range(len(R_)))]; len(a_)>3 and tube(flat('fff0b0' if col[0] in 'de' else '5f8f4a'),[g(a_[0]*.95+c*.05,.01),g(a_[-1]*.95+c*.05,.01)],.03)
    tube(flat('5f9fe0'),smooth([g(q,.0) for q in((-320,-70),(-200,-20),(-120,40),(-20,20),(60,-25),(150,-10),(230,20),(330,-10))],60),.26); ball(flat('6fb0ea'),g((105,62),-.05),1.15,(1,.75,.10),.15)
    for cx,cy,n in((-170,92,34),(20,-118,30),(190,-90,20),(-60,120,14)): [ball(flat(r_.choice(('3f7a4a','2f6a4a','5a9a50'))),g((cx+r_.gauss(0,20),cy+r_.gauss(0,13)),.12),.24,(1,1,.9),.3,sub=3) for _ in range(n)]
    for k in range(40): a=r_.uniform(0,6.28); d=r_.random()**.6*30; q=(-66+math.cos(a)*d*1.3,18+math.sin(a)*d); w_=r_.uniform(.09,.16); box('f6ead2',g(q,w_),w_*1.3,w_,w_); box(r_.choice(('d8553c','c8684a','e08a5a')),g(q,w_*2.2),w_*1.45,w_*1.15,w_*.45)
    box('f6ead2',g((-66,14),.4),.10,.10,.4); mesh([g((-66+a*4.4,14+b*4.4),.8) for a,b in((-1,-1),(1,-1),(1,1),(-1,1))]+[g((-66,14),1.35)],[(0,1,4),(1,2,4),(2,3,4),(3,0,4)],flat('7a6aa8'),False); tag()
def figure(blend,meshes,act,fr,m,cols,kind,y):
    with bpy.data.libraries.load(REPO+'art-src/rig3d/'+blend+'.blend') as (f,t): t.objects=['rig']+meshes; t.actions=[a for a in f.actions if a==act]
    rig=t.objects[0]; a=t.actions[0]; [link(o) for o in t.objects]; rig.animation_data_create(); rig.animation_data.action=a; rig.animation_data.action_slot=a.slots[0]; s.frame_set(int(fr),subframe=fr%1); bpy.context.view_layer.update(); dg=bpy.context.evaluated_depsgraph_get(); out=[]; got={}
    for o in t.objects[1:]:
        me=bpy.data.meshes.new_from_object(o.evaluated_get(dg)); me.transform(o.matrix_world)
        for i,q in enumerate(me.materials):
            n=q.name.split('.')[1]; F_=[z for z in me.polygons if z.material_index==i]
            if F_: got.setdefault(n,(sum((z.center for z in F_),Vector())/len(F_),sum((z.normal for z in F_),Vector()).normalized(),[z.center.copy() for z in F_]))
            me.materials[i]=flat(cols.get(n,cols['*']),vary=.05)
        me.shade_smooth(); out.append((o.name.split('.')[0],me))
    for o in t.objects: bpy.data.objects.remove(o)
    print(blend,sorted(got)); G={'body':'legs','kind':'head','hair':'hair','top':'top','bottom':'legs','scarf':'scarf','hat':'hair'}
    for n,me in out: i=thing(kind,y,part=G.get(n.split('_')[0],'fur') if blend=='player' else 'fur'); q=link(bpy.data.objects.new(n,me)); q.matrix_world=m; tag()
    bpy.context.view_layer.update(); return got
def person(x,y,rz,hair,c,act='idle',fr=0,meshes=('top_sweater','bottom_trousers','scarf')):
    m=put(at(x,y,.03),('Z',rz),('X',-9))@Matrix.Scale(1.42,4); g=figure('player',['kind_person','body','hair_'+hair,*meshes],act,fr,m,c,'person',y); thing('eye',y+.5)
    for e in('eye_l','eye_r'): q,n,_=g[e]; ball(bead(),m@(q-n*.004),.034,(.85,.8,1.25),sub=3,lump=0)
    tag()
    for e,c_,z in(('mouth','8c3f3a',.012),): q,n,_=g[e]; sd=n.cross(Vector((0,0,1))).normalized(); thing('mouth',y+.5); tube(flat(c_),[m@(q+n*z+sd*t+Vector((0,0,-.014+9*t*t))) for t in np.linspace(-.038,.038,7)],.008); tag()
def pal(x,y,rz,act,fr,cols,k=1.6):
    m=put(at(x,y,.03),('Z',rz))@Matrix.Scale(k,4); g=figure('fox',['body'],act,fr,m,cols,'pal',y); thing('eye',y+.5)
    E_=sorted(g['eyes'][2],key=lambda c:c.x); mid=(E_[0].x+E_[-1].x)/2        # (it may have turned its head)
    for sd in(-1,1): q=[c for c in E_ if (c.x-mid)*sd>0]; c=sum(q,Vector())/len(q); ball(bead(),m@(c+Vector((sd*.006,-.006,.002))),.0135*k,(1,.9,1.2),sub=3,lump=0)
    ball(bead(),m@g['nose'][0],.0155*k,(1.1,.9,.8),sub=3,lump=0); tag()
YOU=dict(skin='f2c39c',hand='f2c39c',hair='7a3f22',top='e9a62f',sleeve='e9a62f',band='fff0d0',bottom='39508c',shoes='6a3b30',scarf='d8432f',eye_l='f2c39c',eye_r='f2c39c',nose='eeb48c',mouth='f2c39c',blush_l='ee8f7c',blush_r='ee8f7c'); YOU['*']='d8432f'
FOX=dict(coat='f08734',head='f08734',brush='f08734',saddle='dd7430',sock='54322f',cream='fdeed6',nose='1a1418',eyes='f08734'); FOX['*']='f08734'
def place():
    near=lambda x,y,mx=70,up=120:abs(x-CROP[0])<CROP[2]/2+mx and -CROP[2]*9/32-40<y-CROP[1]<CROP[2]*9/32+up
    for i in SKY['islands']:
        if i['id']=='kite': island(i)
    cloud_sea()
    for b in SKY['bridges']:
        if b['id'] in('millstone_kite',): bridge(b)
    trail((29,722),(120,738),(208,778)); trail((520,622),(430,690),(330,742))
    for t in SPEC['trees']:
        if near(*t[:2]) and t[2] in('round','birch') and t[0]>0: tree(*t)
    st={}
    for q in SPEC['props']:
        t=q['type'][3:]; x,y=q['position']
        if near(x,y) and x>0 and t in('kite_stake','hammock','barrel','sign','pennant','kite_table'): dict(kite_stake=stake,hammock=hammock,barrel=barrel,sign=sign,pennant=pennant,kite_table=table)[t](x,y)
def kites(t=0.):
    """t: seconds. They tug and swing on the wind."""
    q=lambda f,p,a:a*(math.sin(t*f+p)*.7+math.sin(t*f*2.3+p*1.7)*.3) if t else 0
    kite(155,806,190,'ef4f3a','ffd98a',13,6+q(1.7,0,9)); kite(220,870,215+q(1.3,1,9),'8a5cd0','ffc857',12,-8+q(2.1,2,13),.72+q(1.6,.5,.06)); kite(386,892,190+q(1.5,3,8),'f07aa8','fff0d6',12,10+q(1.9,1,10),1.+q(1.2,2,.05))
def light_and_look():
    R.world('86b4f5',.95); sun=R.light((0,0,20),'ffe2ae',4.6,.02,'SUN',rot=(math.radians(38),math.radians(-46),0))
    s.view_settings.view_transform='Standard'; vl=s.view_layers[0]; vl.use_pass_normal=vl.use_pass_z=vl.use_pass_object_index=True; s.cycles.filter_width=.8; s.render.film_transparent=True
    s.render.image_settings.media_type='MULTI_LAYER_IMAGE'; s.render.image_settings.file_format='OPEN_EXR_MULTILAYER'; s.render.image_settings.color_depth='32'; pass
def shoot(name):
    json.dump(dict(ids=IDS,crop=CROP),open(OUT+'/'+name+'.json','w')); s.render.filepath=OUT+'/'+name+'.exr'; bpy.context.view_layer.update(); bpy.ops.render.render(write_still=True); say('DONE',name)
if __name__=='__main__': place(); kites(); person(222,925,-14,'bob',YOU); pal(266,938,-52,'sit',2,FOX); light_and_look(); shoot('ref')
