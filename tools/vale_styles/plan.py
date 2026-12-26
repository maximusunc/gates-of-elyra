"""The whole Vale from above, as a plan to agree before it's built: python plan.py [size] [samples] -> plan.npz, plan_marks.json; then looks.py plan, then plan_names.py.
The middle of it is the very hollow in hollow.py; everything round that is placed here, in world px (as the game counts them) or in the scene's own units."""
import sys,os,json,math,random
Q,SAM=(sys.argv[1:]+['.5','6'])[:2]; HERE=os.path.dirname(os.path.abspath(__file__)); WPX,HPX=1560,1200; PXU=17.6; PYU=17.6*math.sin(math.radians(36))
u=lambda wx,wy:(wx/PXU,-wy/PYU)
src=open(os.path.join(HERE,'hollow.py')).read()
def r(a,b,n=1):
    global src; assert src.count(a)==n,(src.count(a),a[:70]); src=src.replace(a,b)
def line(start,new):   # swap one whole line
    global src; L=src.split('\n'); i=[j for j,l in enumerate(L) if l.startswith(start)]; assert len(i)==1,(len(i),start); L[i[0]]=new; src='\n'.join(L)
line("PATHS=","""def G(x,y):
    q=min(1,max(0,(math.hypot(x,y*.588)-9)/17)); q=q*q*(3-2*q); k=1-.19*q; v=Vector((x/13,y/20,0)); return x*k+2.3*q*nz.noise(v+Vector((0,0,4))),y*k+3.6*q*nz.noise(v+Vector((0,0,9)))
PATHS=[np.array([G(*q) for q in curve(p)]) for p in(
 [(1.3,3.2),(1.1,1.6),(.3,-.4),(-.9,-2.6),(-1.6,-5),(-2.4,-12),(-7,-24),(-12,-36),(-14,-46)],           # the Gateway, the crossing, south to the Meadow
 [(.6,.2),(2.6,-.9),(5.2,-1.2),(8,-.6),(14,1),(22,6),(30,22),(34,42)],                                  # over the bridge to the Overlook
 [(.5,.0),(-1.6,.5),(-3.6,.9),(-5.6,1.4)],                                                              # the round door
 [(-3.8,.8),(-7.6,-.4),(-14,-3),(-24,-5),(-35,-4)],                                                     # west to the Hollow
 [(-35,-4),(-40,14),(-37,32),(-32,45),(-20,52),(-6,50),(4,52),(16,50),(26,46),(34,42)],                 # the round walk: north
 [(34,42),(42,26),(44,8),(41,-10),(36,-22),(26,-23),(16,-26),(8,-33),(-2,-42),(-14,-46),(-26,-42),(-36,-28),(-38,-14),(-35,-4)])]   # and south""")
line("BROOK=","BROOK=curve([(5,62),(6,56),(8,46),(13,36),(14,26),(11,16),(9.6,9),(7.6,5.2),(6.1,2.6),(5.3,.2),(5.2,-2.0),(4.2,-4.2),(4.3,-7),(5,-14),(4.6,-20),(10,-28),(18,-36),(26,-40)]); BROOK=np.array([G(*q) for q in BROOK])\nPOOLS=[(36,-40,12,14.5),(27,-37,6,8),(44,-46,7,9),(5,-14,3.4,4.0),(-42,-9,3.2,3.4),(5,61,1.7,2.2)]; POOLS=[(*G(a,b),c*.86,d*.86) for a,b,c,d in POOLS]")
r("b=dist(BROOK,x,y); p=","b=np.minimum.reduce([dist(BROOK,x,y)]+[np.maximum(0,(np.hypot((x-a)/c,(y-b_)/d)-1)*min(c,d)*1.1+.6+.5*np.sin(np.arctan2(y-b_,x-a)*3+a)*(c>4)) for a,b_,c,d in POOLS]); p=")
r('z=z*np.clip((p-.2)/1.2,.25,1)','z=z*np.clip((p-.2)/1.2,.25,1)*np.clip((b-.7)/2.6,0,1)'); r('p=np.minimum.reduce([dist(P,x,y) for P in PATHS])','p=np.minimum.reduce([dist(P,x,y) for P in PATHS])*.86')
r("GN,GM=360,380","GN,GM=620,700"); r("np.linspace(-20,20,GN)","np.linspace(-60,60,GN)",2); r("np.linspace(-18,24,GM)","np.linspace(-86,84,GM)",2)
r("(5.2,0,-.42),(0,0,0),(9,26,.02)","(0,0,-.42),(0,0,0),(60,86,.02)")
r("if TALL:   # the wood goes on","if 0:   # the wood goes on"); r("if TALL:\n    for i in range(46)","if 0:\n    for i in range(46)")
line("crown(-9.0,-6.6","")
r("ok=(p>.50+N.random(n)*.4)","ok=(np.abs(x)<56)&(p>.50+N.random(n)*.4)"); r("n=230000 if not TALL else 620000","n=230000 if not TALL else 900000"); r("(N.uniform(-18,18,n),N.uniform(-16,16,n))","(N.uniform(-55,55,n),N.uniform(-74,74,n))"); r("fibres(P,D_,ln,.012","fibres(P,D_,ln*1.7,.026")
r("ortho=16.6 if not TALL else TALL*1688/780","ortho=WPX/PXU"); r("Vector((0,-30*math.cos(EL),30*math.sin(EL)))+up*(1.35 if not TALL else .4)","Vector((0,-120*math.cos(EL),120*math.sin(EL)))"); r("clip_end=200","clip_end=400"); r("int(1688*float(Q_))","int(2400*float(Q_))"); r("int(780*float(Q_))","int(2400*HPX/WPX*float(Q_))")
r("range(13 if not TALL else 34)","range(170)"); r("rg.uniform(-9,9)*(1.8 if TALL else 1),rg.uniform(-7,5)*(1.9 if TALL else 1)","rg.uniform(-58,58),rg.uniform(-78,78)")
PLAN='''
SC=bpy.context.collection
def place(c,f,to=None):   # build a place where it was drawn, then set it down where the warp puts it
    X,Y=to or G(*c); D=Matrix.Translation((X-c[0],Y-c[1],H(X,Y)-H(*c)))
    for o in made(f): o.matrix_world=D@o.matrix_world
def meet(A,B): d=np.hypot(A[:,None,0]-B[None,:,0],A[:,None,1]-B[None,:,1]); return tuple(A[np.unravel_index(d.argmin(),d.shape)[0]])
px=lambda x,y:(x*PXU,-y*PYU)
def made(f):   # build something once at the origin, to be copied
    a=set(bpy.data.objects); f(); bpy.context.view_layer.update(); return [o for o in bpy.data.objects if o not in a]
def put(parts,x,y,sc=1.,rz=0.,z=None):
    M=Matrix.Translation((x,y,H(x,y)-.05 if z is None else z))@Matrix.Rotation(rz,4,'Z')@Matrix.Scale(sc,4)@Matrix.Translation((-AT[0],-AT[1],-AT[2]))
    for o in parts: q=o.copy(); q.matrix_world=M@o.matrix_world; SC.objects.link(q)
AT=(0.,-84.,0.); AT=(AT[0],AT[1],H(AT[0],AT[1]))
ax_,ay_,az_=AT
def stem(r_,h,c='trunk',lean=0,roots=6):
    pts=[(ax_+lean*t*t,ay_,az_-.2+h*t) for t in np.linspace(0,1,8)]; tag(rope(mat(c),pts,[r_*(1.25-.55*t if t>.12 else 1.6-3*t) for t in np.linspace(0,1,8)]),'trunk')
    for i in range(roots): a=i*6.28/roots+.4; L_=r_*2.2; tag(rope(mat(c),[(ax_+math.cos(a)*L_*t,ay_+math.sin(a)*L_*t,az_+.55*r_*(1-t)**2) for t in np.linspace(.2,1,5)],[r_*(.5-.42*t) for t in np.linspace(0,1,5)]),'trunk')
GM_=['34613a','4b7c40','699648','8bad52','abc062']; G4=['24503a','2f6142','42794a','5c9055','7ea661']
def fir():
    stem(.26,1.6); PP=[];NN=[]
    for i in range(7): z0=.9+i*.78; R_=1.75*(1-i/7.6); m=int(900*R_); a=N.uniform(0,6.28,m); q=np.sqrt(N.random(m)); PP.append(np.stack([ax_+np.cos(a)*q*R_,ay_+np.sin(a)*q*R_,az_+z0+(1-q)*.95+.05*np.sin(a*9)],1)); NN.append(np.stack([np.cos(a)*.7,np.sin(a)*.7,np.ones(m)*.8],1))
    P,nn=np.concatenate(PP),np.concatenate(NN); d=N.random(len(P)); leaves(P[d<.6],nn[d<.6],G4[:3],.13,'leaf',.3); leaves(P[d>=.6],nn[d>=.6],G4[2:],.13,'leaf',.3)
def round_(r_,h,C_,R_,sd,fl=.6): return lambda:(stem(r_,h),crown(ax_,ay_,az_+h+.9,R_,C_,.13,.75,fl,sd,28))
T=dict(oak=[made(round_(.5,4.3,G1,2.8,501)),made(round_(.5,4.5,G1,2.5,502,.7)),made(round_(.45,4.2,GM_,2.5,503)),made(round_(.45,4.4,GM_,2.7,504,.55))],gold=[made(round_(.4,4.0,G3,2.1,505,.7))],blossom=[made(round_(.2,2.2,BL,1.5,506,.7))],
 birch=[made(lambda s_=s_:(stem(.13,4.6,'bark',l_,3),crown(ax_+l_,ay_,az_+4.5,1.25,G3 if s_%2 else G2,.10,.8,1.05,s_,18))) for s_,l_ in((507,.15),(508,-.15),(510,.1))],fir=[made(fir),made(fir)],
 bush=[made(lambda C_=C_,s_=s_:crown(ax_,ay_,az_+.35,.75,C_,.09,1.,.7,s_,12)) for C_,s_ in((G1,511),(G2,512))],willow=[made(round_(.35,2.6,G2,2.3,513,.8))])
R2=random.Random(5); PTS=np.concatenate(PATHS)*np.array([PXU,-PYU]); BR=BROOK*np.array([PXU,-PYU])
GLADES=[(-10,0,310,120)]+[(*px(*G(x,y)),c,d) for x,y,c,d in((-36,-4,140,80),(-32,45,130,80),(4.5,56,100,50),(35.5,47,140,82),(36,-40,215,155),(-14,-46.5,220,105),(20,6,105,52),(5,-14.5,105,60))]
got=[]
def free(wx,wy,gap,tall=112,wide=40,edge=False):
    if any((wx-a)**2+((wy-b)*1.25)**2<gap*gap for a,b in got): return False
    if (np.hypot(PTS[:,0]-wx,PTS[:,1]-wy)<34).any() or (np.hypot(BR[:,0]-wx,BR[:,1]-wy)<30).any(): return False
    q=PTS[(np.abs(PTS[:,0]-wx)<wide)&(PTS[:,1]<wy)&(PTS[:,1]>wy-tall)]
    if len(q) and R2.random()<.93: return False          # nothing tall stands on the near side of a path
    return all(((wx-a)/(c+18))**2+((wy-b)/(d+14))**2>1 and not(abs(wx-a)<c*.9 and wy>b and wy-tall<b+d*.62) for a,b,c,d in GLADES)
n_=0
for i in range(9000):
    wx,wy=R2.uniform(-840,840),R2.uniform(-610,715); e=max(abs(wx)/650,abs(wy)/495); f=nz.noise(Vector((wx/210,wy/210,7)))+.5*nz.noise(Vector((wx/90,wy/90,3)))
    if e<1 and f<-.10+.12*(1-e): continue
    if not free(wx,wy,56 if e>1 else 66): continue
    got.append((wx,wy)); x,y=u(wx,wy); d_=math.hypot(wx-GLADES[2][0],(wy-GLADES[2][1])*1.3)
    k='birch' if d_<330 and R2.random()<.8 else 'fir' if wy<-350 and R2.random()<.75 or R2.random()<.06 else 'willow' if math.hypot(wx-GLADES[5][0],wy-GLADES[5][1])<330 and R2.random()<.6 else 'gold' if R2.random()<.035 else 'oak'
    put(R2.choice(T[k]),x,y,R2.uniform(.88,1.18),R2.uniform(0,6.28)); n_+=1
for x,y in((-29,42),(-36,49),(-27,50),(-39,42)): put(R2.choice(T['birch']),*G(x,y),1.,R2.uniform(0,6))
for x,y in((-24,-52),(-3,-40),(28,51),(-45,2),(20,13)): put(T['blossom'][0],*G(x,y),1.1,R2.uniform(0,6))
put(T['oak'][0],*G(-44,7),1.75); put(T['oak'][2],*G(42,57),1.6)          # the great trees of the Hollow and the Overlook
for i in range(420):
    wx,wy=R2.uniform(-760,760),R2.uniform(-580,580)
    if (np.hypot(PTS[:,0]-wx,PTS[:,1]-wy)<26).any() or (np.hypot(BR[:,0]-wx,BR[:,1]-wy)<24).any() or any(((wx-a)/(c*.8))**2+((wy-b)/(d*.8))**2<1 for a,b,c,d in GLADES): continue
    x,y=u(wx,wy); fern(x,y,R2.uniform(.6,1.0)) if i%3 else put(R2.choice(T['bush']),x,y,R2.uniform(.7,1.3),R2.uniform(0,6))
def lots(cx,cy,sx,sy,n,cols,m=16):
    for i in range(n): x,y=u(cx+R2.gauss(0,sx),cy+R2.gauss(0,sy)); drift(x,y,m,1.0,R2.choice(cols),.10,.3)
for x,y,sx,sy,n,c in((-14,-45,100,45,30,['f8f2e4','f0b8b4','f3cf78','b9a5dc','ec9a8a']),(-31,45,75,42,24,['8f96dc','a8a4e4','b9a5dc']),(35,46,65,32,9,['f8f2e4','f3cf78']),(-36,-5,66,32,8,['f8f2e4','b9a5dc']),(20,6,50,25,6,['f0b8b4','f8f2e4']),(25,-28,75,45,7,['f3cf78','f8f2e4'])): lots(*px(*G(x,y)),sx,sy,n,c)
def shroom(x,y,s_): z=H(x,y); cyl('f0e4cc',x,y,z,.05*s_,.2*s_,kind='plant'); ball('cf5a42',x,y,z+.21*s_,.15*s_,(1,1,.65),'flower',12)
place((-28.5,42.5),lambda:[shroom(-28.5+1.7*math.cos(i*.571),42.5+2.0*math.sin(i*.571),1.9) for i in range(11)])
def stone(x,y,r_,h=1.): z=H(x,y); tag(lump(prim('ball',mat(R2.choice(['stone','stone2'])),(x,y,z+r_*.3*h),s=(r_,r_*.8,r_*h)),.16*r_,1.3/r_,int(x*9)),'stone'); ball('moss',x-.05,y+.05,z+r_*(.3+.86*h),r_*.6,(1.1,1,.35),'plant',12)
place((35.5,48),lambda:[stone(35.5+5.0*math.cos(.35+i*.9),49+6.0*math.sin(.35+i*.9),.42,1.9) for i in range(7)])                     # the old standing stones
def pillar(): z=H(38.2,49.5); tag(prim('cyl',mat('stone2'),(38.2,49.5,z+1.05),(0,.16,0),(.42,.42,1.15)),'stone'); box('stone',38.2,49.5,z,1.4,1.2,.28)     # the leaning pillar
place((35.5,48),pillar)
def bench(x,y): z=H(x,y); [box('wood',x,y+q,z+.42,1.7,.22,.09,kind='wood') for q in(-.15,.12)]; box('wood',x,y+.32,z+.75,1.7,.08,.3,kind='wood'); [box('6a4a34',x+q,y,z,.12,.5,.45,kind='wood') for q in(-.65,.65)]
place((35.5,48),lambda:bench(33.2,47.6))
def biglog(x,y,rz,l,r_):
    M=Matrix.Translation((x,y,H(x,y)+r_*.75))@Matrix.Rotation(rz,4,'Z')@Matrix.Rotation(math.pi/2,4,'Y')
    for c_,q,s_,t in(('trunk',0,r_,l/2),('c9a27a',l/2,r_*.86,.03),('2a1c18',l/2+.02,r_*.62,.03)): o=prim('cyl',mat(c_)); o.matrix_world=M@Matrix.Translation((0,0,q))@Matrix.Diagonal((s_,s_,t,1)); tag(o,'wood')
    for i in range(16): q=R2.uniform(-.45,.45)*l; ball('moss',x+q*math.cos(rz),y+q*math.sin(rz)+.1,H(x,y)+r_*1.6,R2.uniform(.15,.32),(1.5,1,.45),'plant',10)
place((-37.5,2),lambda:biglog(-37.5,2.0,-.35,4.0,.62))
def basin(): z=H(-19,-41); cyl('stone',-19,-41,z,.34,.75,kind='stone'); cyl('stone2',-19,-41,z+.7,.8,.24,kind='stone'); cyl('7fb8b4',-19,-41,z+.93,.66,.03,kind='water')
place((-19,-41),basin)
def fallen_(): tag(lump(prim('ball',mat('stone'),(-8.5,-51,H(-8.5,-51)+.2),(0,0,.4),(1.5,1.0,.55)),.14,1.2,4),'stone'); ball('moss',-8.8,-50.8,H(-8.5,-51)+.62,.9,(1.3,.9,.3),'plant',14)
place((-8.5,-51),fallen_)
def rocks():
    for i in range(14): a=R2.uniform(-.2,3.4); stone(5+2.6*math.cos(a),61.6+2.6*math.sin(a),R2.uniform(.4,.85),R2.uniform(.8,1.5))              
place((5,61.6),rocks)
place((18,4.8),lambda:stone(18,4.8,.55,1.7)); [place((x,y),lambda x=x,y=y,r_=r_:stone(x,y,r_)) for x,y,r_ in((42,-3,.5),(-29,-11,.6),(24,-18,.5))]   # the first is the humming stone
def berries(): crown(23.5,11.5,H(23.5,11.5)+.6,1.05,G1,.09,1.1,.75,520,16); [ball('d2453e',23.5+R2.gauss(0,.6),11.5-.75-R2.random()*.25,H(23.5,11.5)+.5+R2.gauss(0,.35),.09,kind='flower',n=8) for i in range(34)]   # the berry bush
place((23.5,11.5),berries)
def mound(): z=H(14.5,-3.2); ball('7a5a40',14.5,-3.2,z,.8,(1.3,.9,.45),'trunk',16); [ball('8d6b4c',14.5+R2.gauss(0,.6),-3.2+R2.gauss(0,.4),z+.2,.14,kind='trunk',n=8) for i in range(12)]
place((14.5,-3.2),mound)
def post(x,y,h): z=H(x,y); cyl('6a4a34',x,y,z,.07,h); return z
z=post(2.35,1.0,1.5); [tag(prim('box',mat('b98a58'),(2.35+q*.28,.93,z+1.3-.28*i),(0,.05*q,0),(.45,.04,.11),bevel=.03),'wood') for i,q in enumerate((1,-1))]
z=post(1.0,-12.4,1.1); tag(limb(mat('b98a58'),(1.0,-12.5,z+.1),(1.9,-12.6,z+2.3),.035,.015),'wood')
z=H(-5.0,-9.8); [tag(limb(mat('ffd9a0',emit=2.2),(-5.0,-9.8,z),(-5.0+q*.35,-9.8,z+h),.16,.03),'glow',0) for q,h in((0,1.0),(-1,.6),(1,.7))]; light((-5,-10.1,z+.8),'ffc080',40,.3)
for i in range(40):
    a=R2.uniform(0,6.28); q=R2.uniform(.45,.86); x,y=G(36,-40); x+=10.3*q*math.cos(a); y+=12.5*q*math.sin(a)
    if R2.random()<.6: cyl('6f9a52',x,y,-.40,R2.uniform(.3,.5),.02,kind='plant'); R2.random()<.3 and ball('f6dce0',x,y,-.32,.14,kind='flower',n=8)
def fb(): [box(R2.choice(['wood','9a7450','84603f']),-1.0+i*.29,0,H(0,0)+.10+.14*math.sin(math.pi*(i+.5)/8)+.45,.27,1.3,.08,b=.02,kind='wood') for i in range(8)]   # a footbridge where the walk crosses the brook in the north
def ss(): [tag(lump(prim('ball',mat('stone2'),(1.3-2.6*i/4,.55-1.1*i/4,H(0,0)+.30),s=(.42,.34,.16)),.04,2,i),'stone') for i in range(5)]                                              # stepping stones where it crosses in the south
place((0,0),fb,meet(PATHS[4],BROOK)); place((0,0),ss,meet(PATHS[5],BROOK))
'''
i=src.index("# ---- you, your fox, a rabbit"); j=src.index("# ---- low sun from behind"); src=src[:i]+PLAN+src[i:j]+"""
put_=[('rabbit',-34,-1,.6,wr),('rabbit',-20,-38,2.2,wr),('fox',31,41,-.6,fur),('cat',-30,43,.8,coat('e0b27a','b98650','f8ecd8','b98650')),('bird',26,-24,.9,coat('6fa3b8','4a7f9c','f6ead2','c08a40')),('rabbit',18,9,1.,coat('8a6a52','6f5240','f0e2cc')),('cat',10,49,-.8,coat('4f4a50','3a363c','ece4d8','ece4d8'))]
[beast(k,*G(x,y),rz,1.9,m,'idle',1) for k,x,y,rz,m in put_]
json.dump(dict(size=[WPX,HPX],at={n:px(*(G(x,y) if g else (x,y))) for n,x,y,g in(('hollow',-36,-4,1),('birch',-31,45,1),('spring',5,60,1),('overlook',35.5,48,1),('lake',36,-40,1),('meadow',-14,-46,1),('ring',-28.5,42.5,1),('pillar',38.2,49.5,1),('bench',33.2,47.6,1),('basin',-19,-41,1),('fallen',-8.5,-51,1),('log',-37.5,2,1),('humming',18,4.8,1),('berry',23.5,11.5,1),('mound',14.5,-3.2,1),('rod',1,-12.4,0),('light',-5,-9.8,0),('sign',2.35,1,0),('door',-5.7,2,0),('hearth',-3.75,-1.5,0),('gate',1.35,4,0),('bridge',5.2,-1.2,0),('pool',5,-14,0),('wake',-.35,-2.1,0),('stillpool',-42,-9,1),('sleep',26,-23,1))},foot=px(*meet(PATHS[4],BROOK)),step=px(*meet(PATHS[5],BROOK))),open('plan_marks.json','w'))
"""+src[j:]
r("OUT='phone_%g'%TALL","OUT='plan'")
__file__=os.path.join(HERE,'hollow.py'); sys.argv=['hollow.py',Q,SAM,'tall=85']; exec(compile(src,'plan-src','exec'))
