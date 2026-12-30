"""The Hollow Fire as felt (a sample). felt.py <out dir> [width] [samples] [x,y,width in game px]; FR=0..31: one picture of the short film."""
import sys; sys.path.insert(0,__import__('os').path.dirname(__file__)); from base import *
F=dict(moss='5c9474',moss2='4a8070',moss3='83b079',teal='417a74',lime='a5c784',bark='6b4f4a',bark2='553d40',stone='8d8796',stone2='a59fae',stone3='6f6a7c',cream='efe3cf',lilac='a893d6',lilac2='7f6bb8',plum='4a2f45',pink='d98aa6',red='cf5b52',orange='e8782f',amber='f5a93a',yellow='ffd766',thread='d8d2b8',threadl='c9b6ee',dark='2c2b3a')
fm=lambda k,**q:M(F.get(k,k),bump=(26,.5),**q)
TH,TL,TD=M(F['thread'],sheen=.2),M(F['threadl'],sheen=.2),M('9fb58f',sheen=.2)
std=dict(dens=5200,length=.062,rad=.0027,lift=.40,curl=1.2)
near=lambda p,mx=1.6,my=3.4:abs(at(p[0],p[1]).x-VC.x)<VW/2+mx and -VW*9/32/LS-my<at(p[0],p[1]).y-VC.y<VW*9/32/LS+1.2
# ---- the ground: one big sheet, and mossy shapes cut from others laid over it and sewn down
def ground():
    q=[Vector((x,y,0)) for x,y in ((-14,-11),(14,-11),(14,11),(-14,11))]; g_=28; o=mesh([VC+Vector((-14+i,-11+j*.8,0)) for j in range(g_+1) for i in range(g_+1)],[(j*(g_+1)+i,j*(g_+1)+i+1,(j+1)*(g_+1)+i+1,(j+1)*(g_+1)+i) for j in range(g_) for i in range(g_)],fm('moss')); wool(o,**{**std,'dens':3600,'length':.085,'jit':.17},fleck=('c4d8a0',.03),cap=1300000)
    for (x,y,r,c,sx,sy,th) in ((150,700,2.3,'moss3',1.25,.9,TH),(60,850,2.1,'moss2',1.2,1.,TL),(420,860,2.7,'moss2',1.2,.95,TL),(420,690,1.8,'moss3',1.3,.8,TH),(255,800,2.35,'teal',1.15,.98,TH),(190,945,1.6,'moss3',1.3,.8,TH),(20,730,1.3,'lime',1.1,.9,TD),(500,770,1.1,'lime',1.3,.8,TD)):
        p=blob2(r,0,.16,sx=sx,sy=sy); m=put(at(x,y,.03 if c!='teal' else .055)); o=wool(sheet(fm(c),p,m,.055),**std,fleck=('c8d3a4',.02)); blanket(th,p,m,.23,.13,.03)
    p=blob2(1.25,0,.10); m=put(at(250,792,.095)); wool(sheet(fm('7d6a78'),p,m,.05),**std); blanket(TH,p,m,.2,.11,.03)      # worn round the fire
    for _ in range(150):                             # snippets of wool and French knots
        x,y=rng.uniform(0,520),rng.uniform(620,930)
        if math.hypot(x-250,(y-790)*1.3)<60: continue
        c=rng.choice(('lilac','pink','lime','cream','amber','lime','moss3')); a=at(x,y,.07)
        if rng.random()<.5: tube(M(F[c]),[a+Vector((math.cos(t*2.6+x),math.sin(t*2.6+x),.3))*.035 for t in range(6)],.016)
        else: b=rng.random()*6.28; tube(M(F[c]),[a,a+Vector((math.cos(b)*.07,math.sin(b)*.07,.02)),a+Vector((math.cos(b+.7)*.13,math.sin(b+.7)*.13,0))],.012)
def tuft(x,y,c,n=9,h=.3):
    for i in range(n): a=rng.random()*6.28; q=at(x,y,.05); d=Vector((math.cos(a),math.sin(a),0)); tube(M(c),[q+d*.02,q+d*.05+Vector((0,0,h*.6)),q+d*.05+d*h*.45+Vector((0,0,h*rng.uniform(.7,1.05)))],.017,.010)
def fern(x,y,c='5f9a63'):
    for j in range(7):
        a=math.radians(rng.uniform(-15,15)+j*360/7); l=rng.uniform(.62,.85); n=26; pts=[]
        for i in range(n+1): t=i/n; w=.16*math.sin(math.pi*min(1,t*1.05))**.7*(.62+.38*abs(math.sin(t*math.pi*5.5))); pts.append((t*l,w))
        pts+=[(q[0],-q[1]) for q in pts[::-1][1:-1]]; m=put(at(x,y,.10),('Z',math.degrees(a)),('Y',-48+rng.uniform(-8,8))); wool(sheet(fm(c),pts,m,.035,.014),**{**std,'length':.06}); tube(TD,[m@Vector((t*l,0,.025)) for t in np.linspace(0,.92,8)],.011)
def trunk(p,h,r,lean=0,c=('bark','bark2')):
    """A core wound round and round with wool."""
    P=smooth([p+Vector((0,0,-.05)),p+Vector((lean*.3,0,h*.5)),p+Vector((lean,0,h))],int(h/(r*.24))); n=len(P); pts=[]
    for i in range(n*14): t=i/(n*14); q=P[min(n-1,int(t*n))]*(1-(t*n)%1)+P[min(n-1,int(t*n)+1)]*((t*n)%1); rr=r*(1.5-1.5*t*6 if t<.08 else 1)*(1+.05*math.sin(t*40)) if t>=.08 else r*(1.55-t/.08*.55); a=i/14*2*math.pi; pts.append((q[0]+math.cos(a)*rr,q[1]+math.sin(a)*rr,q[2]))
    m=M(F[c[0]],vary=.25); tube(m,pts,r*.17); R.prim('cyl',M(F[c[1]]),p+Vector((lean*.5,0,h/2)),(0,math.atan2(lean,h),0),(r*.98,r*.98,h/2))
def pom(p,r,c,c2,sq=(1,1,.92)):
    """A pompom: nothing but cut ends of wool."""
    o=ball(fm(c),p,r*.80,sq,.05); wool(o,dens=2600,length=.30*r**.5,rad=.0062,lift=1.15,curl=.22,jit=.22,fleck=(c2,.34),cap=90000)
def felted(p,r,c,sq=(1,1,.9),st=None,seed=None):
    o=ball(fm(c),p,r,sq,.13,seed); wool(o,**{**std,'length':.14,'dens':1900,'lift':.3},fleck=('dbe3b4',.03))
    if st:                      # little seed stitches over it
        for _ in range(int(26*r*r)):
            d=Vector((rng.gauss(0,1),rng.gauss(-.5,1),rng.gauss(.5,1))).normalized(); q=Vector((d.x*sq[0],d.y*sq[1],d.z*sq[2]))*r*1.02; t=d.cross(Vector((rng.gauss(0,1),rng.gauss(0,1),1))).normalized()*.055; tube(st,[p+q*.97-t,p+q*1.02,p+q*.97+t],.013)
def tree(x,y,kind):
    p=at(x,y); k=rng.uniform(.92,1.1)
    if kind=='round': trunk(p,1.35*k,.17,rng.uniform(-.1,.1)); c,c2=rng.choice((('5f9c7a','a6d39a'),('6fa873','c6dc93'),('559587','96cdb9'))); pom(p+Vector((0,0,2.15*k)),1.02*k,c,c2)
    elif kind=='oak':
        trunk(p,1.3*k,.24); c=rng.choice(('5f9a72','6aa570')); q=p+Vector((0,0,2.0*k))
        for dx,dy,dz,r,cc in ((-.72,0,-.12,.66,'4f8a6c'),(.74,.05,-.08,.68,'568f70'),(0,.2,.55,.80,c),(-.28,-.42,.12,.68,'74ad7c'),(.38,-.40,.18,.62,'85ba80'),(.02,-.5,-.3,.5,'66a076')): felted(q+Vector((dx,dy,dz))*k,r*k,cc,st=TH if r<.7 else TD)
    else:                      # a willow: skeins of yarn hung over a cap
        trunk(p,1.7*k,.20,rng.uniform(-.15,.15)); q=p+Vector((0,0,2.05*k)); felted(q,.80*k,'5a8a72',(1.1,1.05,.62)); cs=[M(z,vary=.2) for z in ('83bb9a','6ea78e','9bcba8','5f9886','b0bfe6')]
        for i in range(84):
            a=i*2.39996; e=rng.uniform(.0,.5); d=Vector((math.cos(a),math.sin(a),0)); 
            if d.y>.55: continue
            r0=.9*k; top=q+Vector((d.x*r0*.5,d.y*r0*.5,.42*k)); L=rng.uniform(.75,1.35)*k; w=rng.uniform(-.06,.06); yarn(rng.choice(cs),[top,q+Vector((d.x*r0*1.0,d.y*r0*1.0,.16*k)),q+Vector((d.x*r0*1.16,d.y*r0*1.16,-.3*k)),q+Vector((d.x*r0*1.17+w,d.y*r0*1.17,-.3*k-L*.5)),q+Vector((d.x*r0*1.15+w*2,d.y*r0*1.15,-.3*k-L))],.040,3,4.2)
def flame(p,h,w,c,rz,glow,lean=0):
    n=22; L=[]
    for i in range(n+1): t=i/n; ww=w*(math.sin(math.pi*(t**.62))**.9)*(1-.25*t); L.append((ww+lean*t*t+.05*math.sin(t*7),t*h))
    Rr=[(-w*(math.sin(math.pi*((i/n)**.62))**.9)*(1-.25*i/n)+lean*(i/n)**2+.05*math.sin(i/n*7),i/n*h) for i in range(n+1)]
    m=put(p,('Z',rz),('X',84)); o=sheet(fm(c,glow=glow),L+Rr[::-1][1:-1],m,.05,.02); wool(o,**{**std,'length':.055,'lift':.45})
FR=int(__import__('os').environ.get('FR','-1')); fr_=random.Random(100+FR)
def fire():
    p=at(250,786,.12)
    for i in range(13): a=i/13*6.283; r=.62; ball_=ball(fm(rng.choice(('stone','stone2','stone3','9a8fae'))),p+Vector((math.cos(a)*r,math.sin(a)*r,.08)),rng.uniform(.155,.20),(1.1,1,.78),.12); wool(ball_,**{**std,'length':.07},fleck=('d9d4e2',.08))
    for a,b in ((.4,0),(1.6,.06),(2.7,.1)): d=Vector((math.cos(a),math.sin(a),0))*.42; yarn(M('5a3b34'),[p-d+Vector((0,0,.05)),p+Vector((0,0,.12+b)),p+d+Vector((0,0,.07))],.085,3,2.)
    for q in (((0,.12),1.15,.36,'red',4,.35),((-.2,.02),.85,.26,'orange',22,.5),((.21,.03),.92,.27,'orange',-20,.5),((.02,-.08),.86,.27,'amber',0,.85),((-.09,-.17),.55,.17,'yellow',12,1.3),((.12,-.18),.48,.15,'yellow',-14,1.3)): flame(p+Vector((*q[0],.06)),q[1]*(1+(fr_.uniform(-.14,.12) if FR>=0 else 0)),q[2],q[3],q[4],q[5],(fr_ if FR>=0 else rng).uniform(-.12,.12))
    for i in range(9): a=rng.random()*6.28; q=p+Vector((math.cos(a)*.2*i/4,.0+math.sin(a)*.12,1.1+i*.22)); ball(M(F['amber'],glow=9),q,.022,sub=2)
    st=M('7b5a48',vary=.25)                      # three sticks, a cord, a kettle of dark felt
    t=p+Vector((0,.12,1.92))
    for q in ((-.68,-.10),(.68,-.10),(0,.75)): tube(st,smooth([p+Vector((*q,-.05)),(p+Vector((*q,0))+t)/2+Vector((rng.uniform(-.03,.03),0,0)),t+Vector((-q[0]*.12,0,.12))],9),.040,.030)
    for k in range(4): tube(TH,[t+Vector((math.cos(a)*.075,math.sin(a)*.075,-.05+k*.028)) for a in np.linspace(0,6.3,14)],.017)
    k=p+Vector((0,.05,1.36)); tube(TH,[t,k+Vector((0,0,.24))],.013); o=ball(fm('4a4a63'),k,.20,(1.12,1,.86),.03); wool(o,**{**std,'length':.05}); tube(M('8f8ab0'),[k+Vector((math.cos(a)*.20,0,.10+math.sin(a)*.24)) for a in np.linspace(.1,3.04,16)],.017); ball(fm('6a6890'),k+Vector((0,0,.18)),.055,sub=3); tube(fm('4a4a63'),[k+Vector((.17,-.03,-.02)),k+Vector((.28,-.06,.03)),k+Vector((.33,-.07,.13))],.040,.026)
    w=[];                                        # a wisp of combed wool for its steam
    for j in range(46): u=rng.gauss(0,.022); tube(M('e9e4f6',glow=.10),smooth([k+Vector((.33+u,-.07,.18)),k+Vector((.42+u*2,-.05,.42)),k+Vector((.25+u*2,0,.72)),k+Vector((.40+u*4,.05,1.05)),k+Vector((.30+u*6,.1,1.4))],26),.0042,.0022)
def log(x,y,rz):
    """A roll of felt: the end shows how it was rolled."""
    c=at(x,y,.24); d=Vector((math.cos(math.radians(rz)),math.sin(math.radians(rz)),0)); L=.78; r=.20; o=R.prim('cyl',fm('8a6557'),c,(math.pi/2,0,math.radians(rz)+math.pi/2),(r,r,L)); bpy.context.view_layer.update(); wool(o,**std,fleck=('c79f86',.12)); up=Vector((0,0,1))
    for e in (-1,1):
        q=c+d*L*e; sd=d.cross(up)*1; pts=[q+d*e*.012+(sd*math.cos(a)+up*math.sin(a))*(r*.95*(1-a/30)) for a in np.linspace(0,27,120)]; tube(M('d9b48f'),pts,.021); tube(M('7a564b'),[q_+d*e*.002 for q_ in [q+(sd*math.cos(a+.45)+up*math.sin(a+.45))*(r*.93*(1-a/30)) for a in np.linspace(0,26,110)]],.016)
    for t in (-.45,.1,.5): tube(TH,[c+d*(t+.02*math.sin(a*2))+(d.cross(up)*math.cos(a)+up*math.sin(a))*(r+.012) for a in np.linspace(-.3,3.5,16)],.012)
    p=blob2(.3,0,.25,sx=1.3,sy=.6); m=put(c+Vector((.1,0,r+.0)),('Z',rz)); wool(sheet(fm('moss3'),p,m,.04,.018),**std)
def chimes():
    a,b=at(150,764),at(194,764); wd=M('7b5a48',vary=.25); H=1.75
    for q in (a,b): tube(wd,smooth([q,q+Vector((.02,0,H*.5)),q+Vector((0,0,H+.08))],7),.050,.040)
    tube(wd,smooth([a+Vector((-.22,0,H)),(a+b)/2+Vector((0,0,H+.05)),b+Vector((.22,0,H))],9),.045)
    for q in (a,b):
        for k in range(5): tube(TL,[q+Vector((math.cos(t)*.065,math.sin(t)*.065,H-.06+k*.03)) for t in np.linspace(0,6.3,12)],.015)
    for i in range(6): t=(i+.7)/6.4; q=a.lerp(b,t)+Vector((0,-.02,H-.02)); L=.95-.10*i; sw=rng.uniform(-.05,.05); tube(TH,[q,q+Vector((sw*.4,0,-.26))],.008); o=R.prim('cyl',fm(('lilac','b9a6e6','8f86d0','c9b0e8','9aa0dc','lilac2')[i]),q+Vector((sw,0,-.26-L/2)),(0,sw*.6,0),(.062,.062,L/2)); bpy.context.view_layer.update(); wool(o,**{**std,'length':.05})
def flower(p,c,h=.36):
    tube(M('5f9a63'),[p,p+Vector((.02,0,h*.6)),p+Vector((0,-.03,h))],.017); pts=[(math.cos(a)*(.085+.05*math.cos(5*a)),math.sin(a)*(.085+.05*math.cos(5*a))) for a in np.linspace(0,6.283,50)[:-1]]; m=put(p+Vector((0,-.04,h)),('X',38),('Z',rng.uniform(0,70))); wool(sheet(fm(c),pts,m,.028,.011),**{**std,'length':.035}); ball(M(F['yellow'],glow=.5),m@Vector((0,0,.025)),.030,sub=3)
    for sd in (-1,1): wool(sheet(fm('5f9a63'),[(math.cos(a)*.075,math.sin(a)*.032) for a in np.linspace(0,6.283,20)[:-1]],put(p+Vector((sd*.07,-.01,h*.38)),('Y',-sd*35)),.02,.008),**{**std,'length':.03})
def garden():
    c=at(366,779,.09); pts=[Vector((math.copysign(abs(math.cos(a))**.6,math.cos(a))*1.38,math.copysign(abs(math.sin(a))**.6,math.sin(a))*.60,0)) for a in np.linspace(0,6.283,80)[:-1]]; o=sheet(fm('5a3a4c'),pts,put(c),.12,.04); wool(o,**{**std,'length':.13},fleck=('8d6476',.12))
    for i in range(34): a=i/34*6.283; q=c+Vector((math.copysign(abs(math.cos(a))**.6,math.cos(a))*1.42,math.copysign(abs(math.sin(a))**.6,math.sin(a))*.64,.05)); o=ball(fm(rng.choice(('moss3','6b9f70','5b8f63','lime'))),q,rng.uniform(.10,.13),sub=3); wool(o,**{**std,'length':.07})
    for j,(x,y) in enumerate(SPEC['hangout']['garden']['spots']):
        if j%4==3: tube(M('8fbf7a'),[at(x,y,.12),at(x,y,.26)],.018); continue
        flower(at(x,y,.13),('cfc4f5','b18be0','ffc77a','e79ab8','7fa6e8')[j%5],rng.uniform(.34,.48))
LAMPS=[]
def lamp(x,y,sd=1):
    p=at(x,y); w=M('5a4651',vary=.2); pts=smooth([p,p+Vector((-.03*sd,0,1.0)),p+Vector((0,0,1.75)),p+Vector((.22*sd,0,2.0)),p+Vector((.44*sd,0,1.88))],30); yarn(w,pts,.055,3,5.); q=p+Vector((.45*sd,0,1.46)); tube(TH,[p+Vector((.44*sd,0,1.88)),q+Vector((0,0,.2))],.010)
    o=ball(M('ffdca0',glow=2.4,trans=.5),q,.215,(1,1,1.12),.04); wool(o,**{**std,'length':.09,'lift':.6}); [ball(fm('8a5f6b'),q+Vector((0,0,z)),.075,(1,1,.5),sub=3) for z in (.24,-.24)]; R.light(tuple(q+Vector((0,-.3,-.05))),'ffc27a',16,.2)
def cap(x,y,k=1.):
    p=at(x,y); o=R.prim('cyl',fm('cream'),p+Vector((0,0,.17*k)),(0,0,0),(.13*k,.13*k,.18*k),top=.8); bpy.context.view_layer.update(); wool(o,**{**std,'length':.06}); bm=ball(fm('pink'),p+Vector((0,0,.34*k)),.40*k,(1.08,1.08,.60),.05)
    for v in bm.data.vertices: v.co.z=max(v.co.z,-.04*k)
    wool(bm,**std); pp=p+Vector((0,0,.34*k))
    for a,e,r in ((-1.5,.75,.085),(-2.3,.5,.06),(-.75,.5,.065),(-1.9,1.2,.055),(-.9,1.1,.06),(-1.5,.28,.05)):
        d=Vector((math.cos(a)*math.cos(e),math.sin(a)*math.cos(e),math.sin(e))); q=Vector((d.x*1.08,d.y*1.08,d.z*.62))*.405*k; n=Vector((d.x,d.y,d.z*1.7)).normalized(); m=Matrix.Translation(pp+q)@n.to_track_quat('Z','Y').to_matrix().to_4x4(); wool(sheet(fm('fff4e6'),[(math.cos(t)*r*k,math.sin(t)*r*k) for t in np.linspace(0,6.283,24)[:-1]],m,.02,.008),**{**std,'length':.03})
def mound(x,y,k=1.): o=ball(fm('6c9a62'),at(x,y,.0),.55*k,(1.2,1,.62),.12); wool(o,dens=2600,length=.13,rad=.006,lift=1.,curl=.5,jit=.2,fleck=('b9cc85',.3),cap=60000)
# ---- people and companions, in their own shapes
def figure(blend,meshes,act,fr,M_,cols,over=None,fuzz=std,eyes=()):
    with bpy.data.libraries.load(REPO+'art-src/rig3d/'+blend+'.blend') as (f,t): t.objects=['rig']+meshes; t.actions=[a for a in f.actions if a==act]
    rig=t.objects[0]; a=t.actions[0]; [link(o) for o in t.objects]; rig.animation_data_create(); rig.animation_data.action=a; rig.animation_data.action_slot=a.slots[0]; s.frame_set(fr); bpy.context.view_layer.update(); dg=bpy.context.evaluated_depsgraph_get(); got={}; out=[]
    for o in t.objects[1:]:
        me=bpy.data.meshes.new_from_object(o.evaluated_get(dg)); me.transform(o.matrix_world); names=[m.name.split('.')[1] for m in me.materials]
        for i,n in enumerate(names):
            fs=[q for q in me.polygons if q.material_index==i]
            if fs: got.setdefault(n,(sum((q.center for q in fs),Vector())/len(fs),sum((q.normal for q in fs),Vector()).normalized(),fs and [q.center.copy() for q in fs]))
            me.materials[i]=fm(cols.get(n,cols['*']))
        me.shade_smooth(); out.append((o.name,me))
    for o in t.objects: bpy.data.objects.remove(o)
    for n,me in out: q=link(bpy.data.objects.new(n,me)); q.matrix_world=M_; bpy.context.view_layer.update(); z=dict(fuzz); z.update((over or {}).get(n.split('.')[0].split('_')[0],{})); wool(q,**z)
    return got
BEAD=bead()
def person(p,rz,hair,hc,top,pants,skin,act='sit',fr=0,lift=0,meshes=('top_sweater','bottom_trousers')):
    m=put(p+Vector((0,0,lift)),('Z',rz),('X',-9))@Matrix.Scale(1.14,4); sk=dict(skin=skin,hand=skin,hair=hc,top=top,sleeve=top,band=F['cream'],bottom=pants,shoes='5a3b3a',eye_l=skin,eye_r=skin,nose=skin,mouth=skin,blush_l='e58f86',blush_r='e58f86'); sk['*']=top
    g=figure('player',['kind_person','body','hair_'+hair,*meshes],act,fr,m,sk,{'hair':dict(length=.062,dens=15000,lift=.22,curl=.7,rad=.0026,jit=.22),'kind':dict(length=.026,dens=12000,jit=.05,rad=.0018),'body':dict(length=.03,dens=9000,rad=.002),'top':dict(length=.036,dens=11000,rad=.002,lift=.4),'bottom':dict(length=.034,dens=10000,rad=.002)})
    for e in ('eye_l','eye_r'): c,n,_=g[e]; o=ball(BEAD,m@(c+n*.004),.026,sub=3,lump=0)
    c,n,_=g['mouth']; sd=n.cross(Vector((0,0,1))).normalized(); tube(M('8c3f3a'),[m@(c+n*.012+sd*t+Vector((0,0,-.014+9*t*t))) for t in np.linspace(-.035,.035,7)],.0055)
    if top: pass
def pal(p,rz,act,fr,cols,k=1.):
    m=put(p,('Z',rz))@Matrix.Scale(k,4); g=figure('fox',['body'],act,fr,m,cols,fuzz=dict(dens=12500,length=.042,rad=.0022,lift=.30,curl=.6,jit=.13))
    for sd in (-1,1):
        q=[c for c in g['eyes'][2] if c.x*sd>0]; c=sum(q,Vector())/len(q); ball(BEAD,m@(c+Vector((sd*.006,-.006,.002))),.021*k,sub=3,lump=0)
    ball(BEAD,m@g['nose'][0],.023*k,(1.1,.9,.8),sub=3,lump=0)
if __name__=='__main__':
    ground(); say('GROUND'); fire(); chimes(); garden(); log(250,748,0); log(202,822,-14); log(298,822,14)
    for t in SPEC['trees']:
        if near(t) and tuple(t[:2]) not in ((289,877),): tree(*t)
    for q in SPEC['props']:
        t,(x,y)=q['type'],q['position']
        if not near((x,y)): continue
        if t=='dz_fern_clump': fern(x,y)
        elif t=='dz_hanging_lamp': lamp(x,y)
        elif t=='dz_cap_seat': cap(x,y)
        elif t=='dz_moss_mound': mound(x,y)
    for x,y in ((330,850),(80,790),(120,850),(300,690),(455,740),(160,880),(230,880),(60,720),(410,830),(345,730)): tuft(x,y,rng.choice(('7fae7a','9bbf7c','6a9c86')))
    for x,y,c in ((205,867,'lilac'),(212,872,'cfc4f5'),(156,958,'pink'),(90,820,'lilac'),(320,868,'cfc4f5'),(440,760,'pink')): flower(at(x,y,.06),F.get(c,c),.32)
    cap(100,880,.55); cap(115,888,.38); say('SET')
    person(at(232,752),12,'bob','8a4f2c','d8643a','3f4a78','f0c6a4',lift=.27); person(at(197,826),58,'curly','4a3a6e','7f6bc0','4a4560','b98362',lift=.27); person(at(322,800),-34,'bun','e0b060','4f9aa0','6b4a5e','f3cdb0','walk',2,.09)
    fox=dict(coat='dd7a35',head='dd7a35',brush='dd7a35',saddle='c56528',sock='4a2f33',cream='fbeedb',nose='1a1418',eyes='dd7a35'); fox['*']='dd7a35'; grey=dict(coat='8a90a8',head='8a90a8',brush='8a90a8',saddle='6c7290',sock='4d5170',cream='eef0f6',nose='1a1418',eyes='8a90a8'); grey['*']='8a90a8'
    a_=-FR/32*6.28319; pal(*((at(284,768,.05),38,'idle',2,fox,1.35) if FR<0 else (at(250+54*math.cos(a_),787+30*math.sin(a_),.11),math.degrees(math.atan2(54*math.sin(a_),-44*math.cos(a_))),'trot',FR%8,fox,1.35))); pal(at(232,846,.05),62,'lie',2,grey,1.25); say('PEOPLE')
    if FR>=0: import base; base.nr=np.random.default_rng(FR)
    tubes(); bpy.context.view_layer.update(); fibres(); light_set(); done('felt.png' if FR<0 else 'f%02d.png'%FR)
