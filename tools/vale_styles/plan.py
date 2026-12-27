"""The whole Vale from above, as a plan to agree before it's built: python plan.py [size] [samples] [wake|asleep|busy] -> plan.npz, plan_marks.json; then looks.py plan, then plan_names.py.
The middle of it is the very hollow in hollow.py; everything round that is placed here, in world px (as the game counts them) or in the scene's own units."""
import sys,os,json,math,random
Q,SAM=(sys.argv[1:]+['.5','6'])[:2]; VIEW=(sys.argv[3:]+[''])[0]; ASLEEP=VIEW=='asleep'; HERE=os.path.dirname(os.path.abspath(__file__)); WPX,HPX=2200,1700; PXU=17.6; PYU=17.6*math.sin(math.radians(36))
u=lambda wx,wy:(wx/PXU,-wy/PYU)
src=open(os.path.join(HERE,'hollow.py')).read()
def r(a,b,n=1):
    global src; assert src.count(a)==n,(src.count(a),a[:70]); src=src.replace(a,b)
def line(start,new):   # swap one whole line
    global src; L=src.split('\n'); i=[j for j,l in enumerate(L) if l.startswith(start)]; assert len(i)==1,(len(i),start); L[i[0]]=new; src='\n'.join(L)
line("PATHS=","""def G(x,y):
    q=min(1,max(0,(math.hypot(x,y*.588)-16)/16)); q=q*q*(3-2*q); k=1+.10*q; v=Vector((x/13,y/20,0)); return x*k+2.3*q*nz.noise(v+Vector((0,0,4))),y*k+3.6*q*nz.noise(v+Vector((0,0,9)))
PATHS=[np.array([G(*q) for q in curve(p)]) for p in(
 [(.6,8.2),(.5,5),(.2,1),(-.6,-3),(-1.6,-8),(-3,-15),(-7,-25),(-12,-36),(-14,-46)],           # the Gateway, the crossing, south to the Meadow
 [(.3,.4),(4,-.8),(8,-1.3),(11.5,-1.2),(15,-.6),(20,2),(25,8),(31,23),(34,42)],                                  # over the bridge to the Overlook
 [(0,-.5),(-4,.2),(-8,1.6),(-11.3,3.6)],                                                              # the round door
 [(-8,1.6),(-14,-1.5),(-20,-4),(-27,-5),(-35,-4)],
 [(-24,22),(-20,15),(-17.5,7),(-16,1),(-14,-1.5)],                    # the one small path from the waking glade
                                                     # west to the Hollow
 [(-35,-4),(-40,14),(-37,32),(-32,45),(-20,52),(-6,50),(4,52),(16,50),(26,46),(34,42)],                 # the round walk: north
 [(34,42),(42,26),(44,8),(41,-10),(36,-22),(26,-23),(16,-26),(8,-33),(-2,-42),(-14,-46),(-26,-42),(-36,-28),(-38,-14),(-35,-4)])]   # and south""")
line("BROOK=","BROOK=curve([(5,62),(6,56),(8,46),(13,36),(15.5,26),(16,18),(15,12),(13.4,7),(12.2,3),(11.5,.2),(11.4,-2.4),(10.4,-5.5),(9.8,-9),(9.5,-16),(9,-23),(12,-29.5),(18,-36),(26,-40)]); BROOK=np.array([G(*q) for q in BROOK])\nPOOLS=[(36,-40,12,14.5),(27,-37,6,8),(44,-46,7,9),(9.5,-16,4.4,5.0),(-42,-9,3.2,3.4),(5,61,1.7,2.2)]; POOLS=[(*G(a,b),c*.86,d*.86) for a,b,c,d in POOLS]\nEYE=G(-24,22.4) if VIEW=='wake' else (-.6,4.8)")
r("b=dist(BROOK,x,y); p=","b=np.minimum.reduce([dist(BROOK,x,y)]+[np.maximum(0,(np.hypot((x-a)/c,(y-b_)/d)-1)*min(c,d)*1.1+.6+.5*np.sin(np.arctan2(y-b_,x-a)*3+a)*(c>4)) for a,b_,c,d in POOLS]); p=")
r('z=z*np.clip((p-.2)/1.2,.25,1)','z=z*np.clip((p-.2)/1.2,.25,1)*np.clip((b-.7)/2.6,0,1)'); r('p=np.minimum.reduce([dist(P,x,y) for P in PATHS])','p=np.minimum.reduce([dist(P,x,y) for P in PATHS])*.86')
r("GN,GM=360,380","GN,GM=680,760"); r("np.linspace(-20,20,GN)","np.linspace(-72,72,GN)",2); r("np.linspace(-18,24,GM)","np.linspace(-100,98,GM)",2)
r("(5.2,0,-.42),(0,0,0),(9,26,.02)","(0,0,-.42),(0,0,0),(74,100,.02)")
r("if TALL:   # the wood goes on","if 0:   # the wood goes on"); r("if TALL:\n    for i in range(46)","if 0:\n    for i in range(46)")
line("crown(-9.0,-6.6","")
r("ok=(p>.50+N.random(n)*.4)","ok=(np.abs(x)<70)&(p>.50+N.random(n)*.4)"); r("n=230000 if not TALL else 620000","n=230000 if not TALL else 1200000 if not VIEW else 520000"); r("(N.uniform(-18,18,n),N.uniform(-16,16,n))","(N.uniform(-66,66,n),N.uniform(-86,86,n)) if not VIEW else (EYE[0]+N.uniform(-14.5,14.5,n),EYE[1]+N.uniform(-13,14,n))"); r("fibres(P,D_,ln,.012","fibres(P,D_,ln*(1 if VIEW else 1.7),.012 if VIEW else .026")
r("ortho=16.6 if not TALL else TALL*1688/780","ortho=WPX/PXU if not VIEW else 12*1688/780"); r("Vector((0,-30*math.cos(EL),30*math.sin(EL)))+up*(1.35 if not TALL else .4)","Vector((0,-120*math.cos(EL),120*math.sin(EL))) if not VIEW else Vector((EYE[0],EYE[1],H(*EYE)))+Vector((0,-30*math.cos(EL),30*math.sin(EL)))+up*.4"); r("clip_end=200","clip_end=400"); r("int(1688*float(Q_))","int((1688 if VIEW else 2400)*float(Q_))"); r("int(780*float(Q_))","int((780 if VIEW else 2400*HPX/WPX)*float(Q_))")
r("range(13 if not TALL else 34)","range(260)"); r("rg.uniform(-9,9)*(1.8 if TALL else 1),rg.uniform(-7,5)*(1.9 if TALL else 1)","rg.uniform(-70,70),rg.uniform(-94,94)")
r("OX,OY=-5.7,3.0","OX,OY=-11.5,6.0"); r("GX,GY=1.35,4.0","GX,GY=.6,9.0"); r("FX,FY=-3.75,-1.5","FX,FY=-8.4,-5.0"); r("bx,by=5.2,-1.2","bx,by=11.5,-1.2")
line("trunk(7.6,4.0","trunk(15.6,5.2,.55,4.2,lean=-.3); crown(15.2,5.6,5.0,2.7,G2,.105,1,.58,2,40)"); r("bark(7.6,4.0","bark(15.6,5.2")
r("(-9.4,7.2,.5,4.5,G1,2.7),(-2.6,8.2,.45,4.6,G2,2.4),(1.5,9.4,.5,4.8,G1,2.8),(4.7,8.0,.36,4.4,G3,2.0),(9.6,9.0,.5,4.6,G1,2.8),(-6.2,10.6,.5,4.8,G2,2.8),(-10.6,1.0,.5,4,G1,2.3),(10.6,-1.6,.42,4.0,G1,2.1)","(-15.6,11,.5,4.5,G1,2.7),(-5,14.6,.45,4.6,G1,2.4),(1.2,15.6,.5,4.8,G1,2.8),(6.6,14,.36,4.4,G3,2.0),(-9.5,17,.5,4.8,G1,2.8)")
r("(-1.6,5.6,.12),(-1.0,6.2,-.1)","(-4.4,10.8,.12),(-3.7,11.6,-.1)"); line("trunk(4.0,4.4","trunk(4.6,10.0,.16,1.9,lean=.2,roots=4); crown(4.8,10.0,2.5,1.25,BL,.085,1.1,.7,40,24)")
r("(-3.1,4.0,.62),(3.4,3.1,.5),(-8.0,-.4,.75),(6.9,1.4,.6),(-2.7,2.9,.4),(7.4,-3.6,.6)","(-7.2,9.4,.62),(3.9,8.4,.5),(-14.9,2.4,.7),(13.6,2.4,.6),(-3.2,9.0,.4),(14.2,-5,.6)")
r("(-7.4,1.4,2.7),(-4.0,1.3,3.0),(-3.2,2.2,2.3)","(-13.2,4.4,2.7),(-9.8,4.3,3.0),(-9.0,5.2,2.3)"); r("Vector((-3.6,3.0,3.5)),Vector((0.0,4.0,3.35))","Vector((-9.4,6.0,3.5)),Vector((-2.6,9.4,3.35))")
r("(-1.9,2.3,.33),(3.0,1.7,.3),(6.5,-.1,.33),(4.0,-2.7,.26),(6.2,-3.4,.34),(5.0,1.6,.2),(5.6,-3.0,.18),(4.7,-5.2,.3),(-7.4,-3.0,.38),(2.2,-4.6,.26)","(-6.4,7.2,.33),(13.0,.2,.33),(10.0,-3.2,.26),(12.4,-3.6,.34),(11,2.4,.2),(9.2,-7.4,.3),(-13.4,-4.5,.38),(5.4,-9.6,.26)")
r("(-4.4,1.4,1),(-4.15,1.2,.7),(-4.6,1.15,.6),(6.6,2.6,.9),(6.9,2.4,.6),(-7.2,1.6,.8)","(-9.9,4.2,1),(-9.65,4.0,.7),(-10.1,3.95,.6),(-13,4.3,.8)")
line("seat(FX-1.5","for a_,c_ in((.3,'c9705a'),(1.35,None),(2.4,'7f98a8'),(3.5,'e0b05c'),(4.6,'c9705a'),(5.5,None)): seat(FX+2.1*math.cos(a_),FY+2.5*math.sin(a_),a_+1.57,c_)")
r("(-1.0,-5.0,20,.9,'f8f2e4'),(2.4,-2.6,18,.7,'f8f2e4'),(-6.3,-4.4,22,.9,'b9a5dc'),(2.6,1.0,14,.5,'f0b8b4'),(-2.9,2.0,16,.6,'b9a5dc'),(-6.9,.6,14,.6,'f8f2e4'),(7.2,-2.2,18,.7,'f3cf78'),(6.9,-5.2,18,.8,'f8f2e4'),(1.0,-6.4,18,.9,'f0b8b4'),(-4.6,-5.6,14,.7,'f3cf78'),(-.3,3.4,12,.5,'f3cf78')","(3.4,-7.5,20,1.1,'f8f2e4'),(-4.6,-9.6,20,1.1,'b9a5dc'),(4.6,7.4,14,.6,'f0b8b4'),(-7.6,6.6,16,.7,'b9a5dc'),(-14.4,3.4,14,.7,'f8f2e4'),(14.2,-3.2,18,.8,'f3cf78'),(6.4,-4.2,14,.8,'f8f2e4'),(2.4,-12,18,.9,'f0b8b4'),(-12.4,-7.6,14,.8,'f3cf78'),(-1.8,8.2,12,.5,'f3cf78')")
r("abs(x)>3.5 or y>3","abs(x)>13 or y>9")
PLAN='''
SC=bpy.context.collection
near=lambda x,y:not VIEW or (abs(x-EYE[0])<22 and -22<y-EYE[1]<30)      # a close view only builds what's round it
fern_,drift_=fern,drift
def fern(x,y,h): near(x,y) and fern_(x,y,h)
def drift(x,y,*a): near(x,y) and drift_(x,y,*a)
def place(c,f,to=None):   # build a place where it was drawn, then set it down where the warp puts it
    X,Y=to or G(*c)
    if not near(X,Y): return
    D=Matrix.Translation((X-c[0],Y-c[1],H(X,Y)-H(*c)))
    for o in made(f): o.matrix_world=D@o.matrix_world
def meet(A,B): d=np.hypot(A[:,None,0]-B[None,:,0],A[:,None,1]-B[None,:,1]); return tuple(A[np.unravel_index(d.argmin(),d.shape)[0]])
px=lambda x,y:(x*PXU,-y*PYU)
def made(f):   # build something once at the origin, to be copied
    a=set(bpy.data.objects); f(); bpy.context.view_layer.update(); return [o for o in bpy.data.objects if o not in a]
def put(parts,x,y,sc=1.,rz=0.,z=None):
    if not near(x,y): return
    M=Matrix.Translation((x,y,H(x,y)-.05 if z is None else z))@Matrix.Rotation(rz,4,'Z')@Matrix.Scale(sc,4)@Matrix.Translation((-AT[0],-AT[1],-AT[2]))
    for o in parts: q=o.copy(); q.matrix_world=M@o.matrix_world; SC.objects.link(q)
AT=(0.,-97.,0.); AT=(AT[0],AT[1],H(AT[0],AT[1]))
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
GLADES=[(-10,-5,345,150)]+[(*px(*G(x,y)),c,d) for x,y,c,d in((-24,24,150,88),(-32,45,150,90),(4.5,56,110,52),(35.5,47,165,92),(36,-40,240,172),(-14,-46.5,250,118),(-36,-4,155,86),(21.5,7,110,55),(9.5,-16,115,64))]
got=[]
def free(wx,wy,gap,tall=112,wide=40,edge=False):
    if any((wx-a)**2+((wy-b)*1.25)**2<gap*gap for a,b in got): return False
    if (np.hypot(PTS[:,0]-wx,PTS[:,1]-wy)<34).any() or (np.hypot(BR[:,0]-wx,BR[:,1]-wy)<30).any(): return False
    q=PTS[(np.abs(PTS[:,0]-wx)<wide)&(PTS[:,1]<wy)&(PTS[:,1]>wy-tall)]
    if len(q) and R2.random()<.93: return False          # nothing tall stands on the near side of a path
    return all(((wx-a)/(c+18))**2+((wy-b)/(d+14))**2>1 and not(abs(wx-a)<c*.9 and wy>b and wy-tall<b+d*.62) for a,b,c,d in GLADES)
n_=0
for i in range(15000):
    wx,wy=R2.uniform(-1160,1160),R2.uniform(-860,970); e=max(abs(wx)/930,abs(wy)/710); w_=math.hypot((wx-GLADES[1][0])/265,(wy-GLADES[1][1]-20)/175); f=nz.noise(Vector((wx/210,wy/210,7)))+.5*nz.noise(Vector((wx/90,wy/90,3)))
    if e<1 and f<-.10+.12*(1-e) and not .62<w_<1: continue
    if not free(wx,wy,56 if e>1 else 66): continue
    got.append((wx,wy)); x,y=u(wx,wy); d_=math.hypot(wx-GLADES[2][0],(wy-GLADES[2][1])*1.3)
    k='birch' if d_<330 and R2.random()<.8 else 'fir' if wy<-500 and R2.random()<.75 or R2.random()<.06 else 'willow' if math.hypot(wx-GLADES[5][0],wy-GLADES[5][1])<330 and R2.random()<.6 else 'gold' if R2.random()<.035 else 'oak'
    put(R2.choice(T[k]),x,y,R2.uniform(.88,1.18),R2.uniform(0,6.28)); n_+=1
for x,y in((-29,42),(-36,49),(-27,50),(-39,42)): put(R2.choice(T['birch']),*G(x,y),1.,R2.uniform(0,6))
for x,y in((-24,-52),(-3,-40),(28,51),(-45,2),(-29,27)): put(T['blossom'][0],*G(x,y),1.1,R2.uniform(0,6))
put(T['oak'][0],*G(-44,7),1.75); put(T['oak'][2],*G(42,57),1.6)          # the great trees of the Hollow and the Overlook
for i in range(700):
    wx,wy=R2.uniform(-1080,1080),R2.uniform(-830,830)
    if (np.hypot(PTS[:,0]-wx,PTS[:,1]-wy)<26).any() or (np.hypot(BR[:,0]-wx,BR[:,1]-wy)<24).any() or any(((wx-a)/(c*.8))**2+((wy-b)/(d*.8))**2<1 for a,b,c,d in GLADES): continue
    x,y=u(wx,wy); fern(x,y,R2.uniform(.6,1.0)) if i%3 else put(R2.choice(T['bush']),x,y,R2.uniform(.7,1.3),R2.uniform(0,6))
def lots(cx,cy,sx,sy,n,cols,m=16):
    for i in range(n): x,y=u(cx+R2.gauss(0,sx),cy+R2.gauss(0,sy)); drift(x,y,m,1.0,R2.choice(cols),.10,.3)
for x,y,sx,sy,n,c in((-14,-45,100,45,30,['f8f2e4','f0b8b4','f3cf78','b9a5dc','ec9a8a']),(-31,45,75,42,24,['8f96dc','a8a4e4','b9a5dc']),(35,46,65,32,9,['f8f2e4','f3cf78']),(-36,-5,66,32,8,['f8f2e4','b9a5dc']),(21.5,7,50,25,6,['f0b8b4','f8f2e4']),(-24,24,90,45,16,['f8f2e4','b9a5dc','f0b8b4']),(25,-28,75,45,7,['f3cf78','f8f2e4'])): lots(*px(*G(x,y)),sx,sy,n,c)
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
place((18.6,5.4),lambda:stone(18.6,5.4,.55,1.7)); [place((x,y),lambda x=x,y=y,r_=r_:stone(x,y,r_)) for x,y,r_ in((42,-3,.5),(-29,-11,.6),(24,-18,.5))]   # the first is the humming stone
def berries(): crown(26.8,8.4,H(26.8,8.4)+.6,1.05,G1,.09,1.1,.75,520,16); [ball('d2453e',26.8+R2.gauss(0,.6),8.4-.75-R2.random()*.25,H(26.8,8.4)+.5+R2.gauss(0,.35),.09,kind='flower',n=8) for i in range(34)]   # the berry bush
place((26.8,8.4),berries)
def mound(): z=H(17.6,-3.2); ball('7a5a40',17.6,-3.2,z,.8,(1.3,.9,.45),'trunk',16); [ball('8d6b4c',17.6+R2.gauss(0,.6),-3.2+R2.gauss(0,.4),z+.2,.14,kind='trunk',n=8) for i in range(12)]
place((17.6,-3.2),mound)
def post(x,y,h): z=H(x,y); cyl('6a4a34',x,y,z,.07,h); return z
z=post(3.0,1.2,1.5); [tag(prim('box',mat('b98a58'),(3.0+q*.28,1.13,z+1.3-.28*i),(0,.05*q,0),(.45,.04,.11),bevel=.03),'wood') for i,q in enumerate((1,-1))]
z=post(4.3,-14.2,1.1); tag(limb(mat('b98a58'),(4.3,-14.3,z+.1),(5.2,-14.4,z+2.3),.035,.015),'wood')
CX,CY=G(-20.6,25.5); z=H(CX,CY); [tag(limb(mat('ffd9a0',emit=2.2),(CX,CY,z),(CX+q*.35,CY,z+h),.16,.03),'glow',0) for q,h in((0,1.0),(-1,.6),(1,.7))]; light((CX,CY-.3,z+.8),'ffc080',40,.3)
for i in range(40):
    a=R2.uniform(0,6.28); q=R2.uniform(.45,.86); x,y=G(36,-40); x+=10.3*q*math.cos(a); y+=12.5*q*math.sin(a)
    if R2.random()<.6: cyl('6f9a52',x,y,-.40,R2.uniform(.3,.5),.02,kind='plant'); R2.random()<.3 and ball('f6dce0',x,y,-.32,.14,kind='flower',n=8)
def fb(): [box(R2.choice(['wood','9a7450','84603f']),-1.0+i*.29,0,H(0,0)+.10+.14*math.sin(math.pi*(i+.5)/8)+.45,.27,1.3,.08,b=.02,kind='wood') for i in range(8)]   # a footbridge where the walk crosses the brook in the north
def ss(): [tag(lump(prim('ball',mat('stone2'),(1.3-2.6*i/4,.55-1.1*i/4,H(0,0)+.30),s=(.42,.34,.16)),.04,2,i),'stone') for i in range(5)]                                              # stepping stones where it crosses in the south
place((0,0),fb,meet(PATHS[5],BROOK)); place((0,0),ss,meet(PATHS[6],BROOK))
if ASLEEP:   # the arch and the door, grown right over until your companion is found
    def curtain(cx,cy,z0,w,h,n,sd,thick=.16,top=lambda x:0.):
        q=np.random.default_rng(sd); PP=[]
        for i in range(n):
            x0=q.uniform(-w,w); h_=h+top(x0); L_=h_*q.uniform(.35,1.); m=int(120*L_); t=q.random(m); PP.append(np.stack([cx+x0+.09*np.sin(t*8+i)+q.normal(size=m)*.09,cy-q.random(m)*thick,z0+h_-t*L_],1)); tag(rope(mat('4f4a32'),[(cx+x0+.09*math.sin(a*8+i),cy,z0+h_-a*L_) for a in np.linspace(0,1,9)],[.022]*9),'plant')
        P=np.concatenate(PP); leaves(P,np.tile([0,-1,.5],(len(P),1)).astype(float),['2f5a34','3f7038','4f8040','6c9648','8fae58'],.085,'plant',.62)
    g0=H(GX,GY); arch=lambda x:math.sqrt(max(0,1.25-x*x))-1.1; curtain(GX,GY-.42,g0+.25,.98,2.75,27,1,.14,arch)
    for x0,h_,n in((-1.62,2.0,5),(1.66,1.7,5),(-1.2,2.5,3),(1.2,2.4,3)): curtain(GX+x0,GY-.55,g0+.1,.20,h_,n,int(x0*50)+90)
    for i in range(85): a=R2.uniform(-.05,3.2); q=R2.uniform(1.15,1.62); ball('moss',GX+q*math.cos(a),GY-R2.uniform(.0,.42),g0+1.96+q*math.sin(a),R2.uniform(.10,.24),(1.2,1.,.65),'plant',10)
    for i in range(16): x0=R2.uniform(-2.5,2.5); fern(GX+x0,GY-R2.uniform(.9,1.5)-.25*abs(x0)*R2.random(),R2.uniform(.5,1.0))
    for x0,b_,h_,w_ in((-1.45,.9,2.5,.10),(1.5,-.75,2.9,.12),(-.75,-.35,3.1,.07),(.55,.5,2.6,.06)): tag(rope(mat('6a5240'),[(GX+x0+b_*t**1.6+.13*math.sin(t*7+x0*3),GY-.60-.10*math.sin(t*3),g0+.05+h_*t) for t in np.linspace(0,1,16)],[w_*(1.25-t) for t in np.linspace(0,1,16)]),'trunk')     # old roots climbing it
    z=H(OX,OY-1); curtain(OX+.15,OY-1.42,z,.85,2.05,26,4,.2); [fern(OX+.1+q,OY-1.9-abs(q)*.1,.7) for q in(-.8,-.2,.45,1.)]
print('trees',n_)
'''
i=src.index("# ---- you, your fox, a rabbit"); j=src.index("# ---- low sun from behind"); MID=src[i:j]; L_=[l for l in MID.split('\n') if not l.startswith('else: beast') and not l.startswith('if FIND') and not l.startswith('    beast(')]; L_=['k=0' if l.startswith('x,y=-.35') else l for l in L_]; src=src[:i]+PLAN+'\n'.join(L_)+"""
HU=['c9604a','5f86a8','d9a441','7a9a5a','a878a8','e0c9a0','4f7f7a','c87f9a']; HA=['6f4630','2f2622','c98f4a','8a8078','a4553a','e3c98a']; SK=['f0c6a4','c98f68','8a5a3f','e8b48e','5f3d2c']
def folk(x,y,rz,i,st=.3): M=Matrix.Translation((x,y,H(x,y)+.02))@Matrix.Rotation(rz,4,'Z')@Matrix.Scale(1.5,4); e=person(M,dict(skin=mat(SK[i%5]),hair=mat(HA[i%6]),top=mat(HU[i%8]),legs=mat(['4a5f72','5a4a3f','6b6f5a'][i%3]),shoe=mat('5f4030'),eye=mat('20160f')),st,0); grp(e)
CO=[('fox',fur),('rabbit',wr),('cat',coat('e0b27a','b98650','f8ecd8','b98650')),('bird',coat('6fa3b8','4a7f9c','f6ead2','c08a40')),('wolf',coat('9a9aa2','6f7280','ece6da','5a5c68')),('cat',coat('4f4a50','3a363c','ece4d8','ece4d8')),('rabbit',coat('8a6a52','6f5240','f0e2cc'))]
SP=[(-3.2,5.4),(-1.2,3.2),(2.4,4.6),(4.8,3.2),(-5.6,3.4),(1.6,-1.2),(6.4,1.2),(-2.6,-2.6),(3.4,-4.2),(-4.9,-3.0),(-11.2,-3.4),(-10.9,-7.2),(-6.0,-7.4),(7.6,-2.6),(-1.0,-7.0),(-13.0,1.2),(8.8,5.4),(5.6,-7.2),(-8.4,.4),(12.9,-1.2),(1.0,6.6),(-6.6,-10.8)]
for i,(x,y) in enumerate(SP if VIEW in('','busy') else []): folk(x,y,R2.uniform(-1.2,1.2),i,R2.choice([0,.35])); k,m=CO[i*3%7]; beast(k,x+R2.choice([-1,1])*R2.uniform(.9,1.2),y-R2.uniform(.2,.9),R2.uniform(-1.2,1.2),1.9 if k!='wolf' else 2.1,m,'idle',1)
WX,WY=G(-24,22.6) if VIEW!='asleep' else (-.4,.6); folk(WX,WY,.2,0,.3 if ASLEEP else 0); ASLEEP and beast('fox',1.0,.2,.5,2.0,fur,'trot',3)
put_=[('rabbit',-34,-1,.6,wr),('rabbit',-20,-38,2.2,wr),('fox',31,41,-.6,fur),('cat',-30,43,.8,coat('e0b27a','b98650','f8ecd8','b98650')),('bird',26,-24,.9,coat('6fa3b8','4a7f9c','f6ead2','c08a40')),('rabbit',-28,24,1.,CO[6][1]),('cat',-20,27,-.6,CO[2][1]),('fox',-26.6,18.6,.7,fur),('bird',-22,18.4,.5,CO[3][1]),('wolf',-29,19.5,.9,CO[4][1]),('cat',-24.5,28.4,.3,CO[5][1]),('cat',10,49,-.8,coat('4f4a50','3a363c','ece4d8','ece4d8'))]
[beast(k,*G(x,y),rz,1.9,m,'idle',1) for k,x,y,rz,m in put_]
json.dump(dict(size=[WPX,HPX],at={n:px(*(G(x,y) if g else (x,y))) for n,x,y,g in(('hollow',-36,-4,1),('birch',-31,45,1),('spring',5,60,1),('overlook',35.5,48,1),('lake',36,-40,1),('meadow',-14,-46,1),('ring',-28.5,42.5,1),('pillar',38.2,49.5,1),('bench',33.2,47.6,1),('basin',-19,-41,1),('fallen',-8.5,-51,1),('log',-37.5,2,1),('humming',18.6,5.4,1),('berry',26.8,8.4,1),('mound',17.6,-3.2,1),('rod',4.3,-14.2,0),('light',-20.6,25.5,1),('sign',3,1.2,0),('door',-11.4,4.9,0),('hearth',-8.4,-5,0),('gate',.6,9,0),('bridge',11.5,-1.2,0),('pool',9.5,-16,0),('wake',-24,22.6,1),('stillpool',-42,-9,1))},foot=px(*meet(PATHS[5],BROOK)),step=px(*meet(PATHS[6],BROOK))),open('plan_marks.json','w'))
"""+src[j:]
r("OUT='phone_%g'%TALL","OUT='plan' if not VIEW else 'phone_'+VIEW")
if ASLEEP: r(".42 if EVE else .70",".10"); r("light((GX,GY-.9,z0+1.2),'ffc890',60,.6)","None")
__file__=os.path.join(HERE,'hollow.py'); sys.argv=['hollow.py',Q,SAM,'tall=85']; exec(compile(src,'plan-src','exec'))
