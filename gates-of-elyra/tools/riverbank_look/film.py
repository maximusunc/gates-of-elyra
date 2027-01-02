"""The Brook Bridge in clay, moving the way stop-motion does: you and the fox get a new pose 12 times a second, and the river, the leaves and the ducks 6.
  film.py <out dir> <width> <samples> <x,y,w> film <first> <end>   -> f000.png ... (an even picture is whole; an odd one only redraws round whoever moved)"""
import sys; HERE=__file__.rsplit('/',1)[0] if '/' in __file__ else '.'; sys.path.insert(0,HERE)
from scene import *
import scene as SC; from PIL import Image
A_,Z_=int(sys.argv[5]),int(sys.argv[6]); X0_,X1_=CROP[0]-CROP[2]/2-26,CROP[0]+CROP[2]/2+26
ease=lambda t:(lambda q:q*q*(3-2*q))(min(1,max(0,t)))
deck=lambda x,y:.13+(.17-.10*((x-790)/32)**2 if abs(x-790)<36 and y<-28 else 0)
# ---- where you two are
WAY=[(640,-50),(700,-49),(754,-50),(826,-50),(850,-42),(868,-18)]; FAR=np.r_[0,np.cumsum([math.dist(a,b) for a,b in zip(WAY,WAY[1:])])]
def on(d):
    p,q=spot(d-9),spot(d+9); return (*spot(d),math.degrees(math.atan2(q[0]-p[0],q[1]-p[1])))
def spot(d): d=min(max(d,0),FAR[-1]-.01); i=int(np.searchsorted(FAR,d,'right'))-1; u=(d-FAR[i])/(FAR[i+1]-FAR[i]); a,b=WAY[i],WAY[i+1]; return a[0]+(b[0]-a[0])*u,a[1]+(b[1]-a[1])*u
V=50.; T1=FAR[-1]/V+.1
def who(k):
    t=k/12; d=V*max(0,t-.1); x,y,h=on(d); you=dict(x=x,y=y,rz=h,act='walk',fr=(k*1.)%8) if t<T1 else dict(x=x,y=y,rz=max(-8,40-(t-T1)*260),act='idle',fr=(k*.7)%16)
    f=d+46; e=FAR[-1]+8
    if f<FAR[-1]-4: fx,fy,fh=on(f); fox=dict(x=fx,y=fy+4,rz=fh,act='trot',fr=(k*1.)%8)
    else: u=min(1,(f-FAR[-1]+4)/32); fox=dict(x=866+29*u,y=-15+6*u,rz=70 if u<1 else max(-35,70-(f-FAR[-1]-28)*6),act='trot' if u<1 else 'sit',fr=(k*1.)%8 if u<1 else 2)
    return you,fox
STEPS=[(d,on(d)) for d in np.arange(6,FAR[-1]-6,13.5)]
# ---- the river: ropes that go past for ever
R_=random.Random(8) if 'random' in globals() else __import__('random').Random(8); LANES=[]; b=34.
while b<200:
    r=R_.uniform(.085,.135); q=0; L_=[]
    while q<760: ln=R_.uniform(110,260); L_.append(dict(at=q,ln=ln,c=R_.choice(('2f7fb4','2a6fa8','3f97c4','256296','5cb0d2','2f7fb4','3a8cc0')),c2=R_.choice(('7cc4dc','1f5f98','4fa6cf')),dz=R_.uniform(-.03,.03),f=R_.random())); q+=ln+1
    LANES.append((b,r,q,L_,26+14*min(1,(b-34)/60)+R_.uniform(-2,2))); b+=r*PX*1.72
def river(t):
    j=int(t*6+.5); drift=(lambda f:(26+14*.6)*t/PX if f==1 else 0)
    for f,n in SC.DRIFT: n.inputs[1].default_value=(drift(f),0,0) if f==1 else (0,30*t/PX,0)
    SC.TM[0]=t; thing('water',-11000)
    for b,r,tot,L_,v in LANES:
        for i,o in enumerate(L_):
            x=(o['at']-v*t)%tot+X0_-270
            for x in(x,x-tot):
                if x>X1_ or x+o['ln']<X0_: continue
                n=int(o['ln']/5); xs=np.linspace(x,x+o['ln'],n); u=np.linspace(0,1,n); m=xs-x; k_=(xs>X0_-12)&(xs<X1_+12)
                if k_.sum()<3: continue
                rr=r*np.minimum(1,6*np.minimum(u,1-u)+.25)**.5*(1+.10*np.sin(m*.21+b)+.06*np.sin(m*.5)+.03*math.sin(j*2.1+i)); P=[at(q,line(q,b)+1.3*math.sin(q*.045+t*2.2+b*.07),-.25+o['dz']+.03*math.sin(q*.06+b+t*3)) for q in xs]
                xs,rr=xs[k_],rr[k_]; M_=m[k_]; P=[p for p,z in zip(P,k_) if z]
                if o['f']<.11: n4=len(P)*4; S4=smooth(P,n4); mm=np.interp(np.linspace(0,len(P)-1,n4),range(len(P)),M_); [tube(mat(c_,marb=.1,flow=1),[Vector(p)+Vector((0,math.cos(a*.30+z*math.pi)*r*.5,math.sin(a*.30+z*math.pi)*r*.5)) for p,a in zip(S4,mm)],r*.60) for z,c_ in enumerate((o['c'],'eef6f4'))]
                elif o['f']<.22: tube(mat('dff0f0',marb=.5,c2='6fb8d8',flow=1),P,list(rr*.72))
                else: tube(mat(o['c'],marb=.55,c2=o['c2'],flow=1),P,list(rr))
    brook_ropes()
    for rx,ry,r in ROCKS:
        if ry>28 and X0_-30<rx<X1_+30: [tube(mat('f2f8f5',marb=.3,c2='9ad2e2'),[at(rx+math.cos(a)*(r+4+(k+(j%3)/3)*4)*1.05,ry+3+math.sin(a)*(r+4+(k+(j%3)/3)*4)*.62,-.15) for a in np.linspace(-.2+k*.4,math.pi+.2-k*.4,26)],[.062*(1-(k+(j%3)/3)*.36)*math.sin(math.pi*min(1,max(.06,i/25)))**.4 for i in range(26)]) for k in(0,1)]
    for i in range(9):                                 # crests going by
        b=(56,70,84,102,118,64,92,110,128)[i]; x=(i*97.-44*t)%560+X0_-40; tube(mat('f2f8f5'),[at(q,line(q,b),-.11) for q in np.linspace(x-20,x+20,14)],[.055*math.sin(math.pi*max(.05,min(.95,z/13)))**.5 for z in range(14)])
    tag(); dx=-13*t; rock_=lambda p:2.6*math.sin(t*3.2+p)
    duck(806+dx,70+rock_(0)*.5,1.,'a9744a','8a5a38',180+rock_(0)*2); [duck(806+34+i*19+dx+2.4*math.sin(t*5+i*2),70+(3,-3,2)[i]+rock_(i+1)*.6,.52,'f0c64e','f4d468',180+rock_(i*2)*4) for i in range(3)]
# ---- what stays, and what only leans
def made(f): a=set(bpy.data.objects); f(); return [o for o in bpy.data.objects if o not in a]
def still():
    global rock
    ground(); thing('water',-12000); mesh([at(x,y,-.36) for x,y in((380,10),(1210,10),(1210,260),(380,260))],[(0,3,2,1)],mat('1f5f8c'),False); mesh([at(brook(y)+s_*14,y,-.022) for y in np.linspace(-300,20,29) for s_ in(-1,1)],[(2*i,2*i+1,2*i+3,2*i+2) for i in range(28)],mat('1f5f8c'),False); [tube(mat('a87245',marb=.5),[at(brook(y)+s_*13.5+1.2*math.sin(y*.12+s_),y,.02) for y in range(-300,32,4)],.10) for s_ in(-1,1)]; tag()
    bridge(); [rock(*r) for r in ROCKS]; sun_stone(1000,-14)
def leaners():
    L=[made(lambda a=a:tree(*a)) for a in((582,-192,'round',1),(722,-178,'pine'),(862,-205,'round',3),(1002,-176,'pine',0,1.05),(1096,-112,'round',2,.92),(530,-88,'round',0,1.0))]; g=made(small); by={}
    for o in g: by.setdefault(o.pass_index,[]).append(o)
    K=O.IDS; AMP=dict(tuft=.10,flower=.10,reed=.055); return [(l,.030) for l in L]+[(l,AMP[K[i]['kind']]) for i,l in by.items() if K[i]['kind'] in AMP and K[i]['y']!=48]
still(); TREES=leaners(); bpy.context.view_layer.update(); LEAN=[(l,a,[o.matrix_world.copy() for o in l],n*1.7) for n,(l,a) in enumerate(TREES)]; FOOT=link(bpy.data.objects.new('foot',None))      # (an object can't hold a slant itself, only what it hangs from can)
for l,_,m0,_ in LEAN:
    for o,m in zip(l,m0): o.parent=FOOT; o.matrix_basis=m
SC.BF['flow']=2; lights()
if not hasattr(SC,'s'): SC.s=bpy.context.scene
c_=s.cycles; c_.seed=5; s.render.use_persistent_data=True; cam=s.camera; from bpy_extras.object_utils import world_to_camera_view as wcv
def sole(d,i):
    x,y,h=on(d); h=math.radians(h); s_=3.1 if i%2 else -3.1; return (x-math.cos(h)*s_,y+3+math.sin(h)*s_*.7)
def shot(k,wet):
    t=k/12; you,fox=who(k); q=__import__('random').Random(k); new=[]
    def him():
        d=V*max(0,t-.1); P=[(*sole(dd,i),on(dd)[2]-90,.16,.10,('a97848' if sole(dd,i)[1]<-34 else '6b9a42')) for i,(dd,_) in enumerate(STEPS) if dd<d-7 and abs(on(dd)[0]-790)>40]; (prints(P) if P else None)
        for f,w in((lambda:O.person(you['x'],you['y'],you['rz'],'bob',O.YOU,you['act'],you['fr']),you),(lambda:O.pal(fox['x'],fox['y'],fox['rz'],fox['act'],fox['fr'],O.FOX),fox)):
            l=made(f); z=deck(w['x'],w['y'])-.03; p=at(w['x'],w['y'],.03); sq=1+q.uniform(-.018,.018); m=Matrix.Translation(p+Z*z)@turn('Z',q.uniform(-1.5,1.5))@Matrix.Diagonal((1/sq**.5,1/sq**.5,sq,1))@Matrix.Translation(-p); bpy.context.view_layer.update()
            for o in l: o.matrix_world=m@o.matrix_world
    return made(him),you,fox
FIG=[]; WAT=[]; box_=None; s.render.image_settings.media_type='IMAGE'; s.render.image_settings.file_format='PNG'; W,H=s.render.resolution_x,s.render.resolution_y; last=None
def drop(l): [bpy.data.objects.remove(o) for o in l]; l.clear()
def area(*w):
    P=[wcv(s,cam,at(a['x'],a['y'],0)) for a in w]; u=CROP[2]; return (max(0,min(p.x for p in P)-46/u),min(1,max(p.x for p in P)+46/u),max(0,min(p.y for p in P)-26/u*W/H),min(1,max(p.y for p in P)+70/u*W/H))
for k in range(A_,Z_):
    t=k/12; whole=k%2==0 or last is None; drop(FIG)
    if whole:
        t2=(k//2)*2/12; drop(WAT); WAT=made(lambda:river(t2)); q=__import__('random').Random(k//2)
        for l,a,m0,ph in LEAN:
            e=a*(math.sin(t2*1.9+ph*.35)+.35*math.sin(t2*4.3+ph))+q.uniform(-.12,.12)*a; S_=Matrix.Identity(4); S_[0][2]=e
            for o in l: o.matrix_parent_inverse=S_
    FIG,you,fox=shot(k,0); bpy.context.view_layer.update(); s.render.use_border=not whole; now=area(you,fox)
    if not whole: p=area(*pw); a=(min(p[0],now[0]),max(p[1],now[1]),min(p[2],now[2]),max(p[3],now[3])); s.render.border_min_x,s.render.border_max_x,s.render.border_min_y,s.render.border_max_y=a; s.render.use_crop_to_border=False
    f=OUT+'/f%03d.png'%k; s.render.filepath=f if whole else OUT+'/part.png'; bpy.ops.render.render(write_still=True)
    if not whole:
        im=np.asarray(Image.open(OUT+'/part.png').convert('RGB')); o=last.copy(); x0,x1,y0,y1=int(a[0]*W)+3,int(a[1]*W)-3,int((1-a[3])*H)+3,int((1-a[2])*H)-3; o[max(0,y0):y1,max(0,x0):x1]=im[max(0,y0):y1,max(0,x0):x1]; Image.fromarray(o).save(f); last=o
    else: last=np.asarray(Image.open(f).convert('RGB')).copy()
    pw=(you,fox); say('FRAME',k,len(bpy.data.objects))
    for z in (bpy.data.meshes,bpy.data.curves):
        for d in list(z):
            if not d.users: z.remove(d)
