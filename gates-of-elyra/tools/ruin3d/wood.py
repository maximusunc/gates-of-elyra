"""The wood you come to the Ruin through, and the broken arch in its hill, built in 3D to the world's own plan and baked like the halls
(halls.py says how; docs/world-mediums-design.md, "The Ruin, painted by light").

    python wood.py <out dir> <wood_w|wood|wood_e> [draft] [geo | light | look]      then  python pack.py <out dir> <name>

One scene, taken in three pictures side by side: out here there are no walls to hide a join behind, so they are cut from the same cloth."""
import sys, os, json, time, zlib, base64; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from stonework import *
T0=time.time(); OUT,NAME=sys.argv[1:3]; os.makedirs(OUT,exist_ok=True); say=lambda *a:print(*a,round(time.time()-T0),flush=True)
SPEC=json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)),'../../tests/world_fixtures/ruin.json'))); rng.seed(11); nr=np.random.default_rng(9)
PART=dict(wood_w=(-1200,-400),wood=(-400,400),wood_e=(400,1200))[NAME]; ROOM=(PART[0],1150,PART[1],1824); VIEW=(PART[0]-24,900 if NAME!='wood' else 1030,PART[1]+24,1848)
LC,LS=UP.y,UP.z; PX=28.; MX,MY=(VIEW[0]+VIEW[2])/2,(VIEW[1]+VIEW[3])/2      # the picture's middle; the scene itself is built round (0,1400)
at=lambda x,y:(x/PX,-(y-1400)/PX/LC); OX,OY=at(MX,MY)
TEX=60 if FULL else 28; UX,UV=(VIEW[2]-VIEW[0])/PX,(VIEW[3]-VIEW[1])/PX; s.render.resolution_x=round(UX*TEX/2)*2; s.render.resolution_y=round(UV*TEX/2)*2
ST_=SPEC['stone']; MAT=np.frombuffer(zlib.decompress(base64.b64decode(ST_['mats'])),'u1').reshape(ST_['h'],ST_['w'])
near_px=lambda x,y,m=260:VIEW[0]-m<x<VIEW[2]+m and VIEW[1]-m<y<VIEW[3]+m+120          # only what this picture can see, or what throws a shadow in it
# ---- the ground: leaf mould and grass, a trodden path, and the hill rising behind the arch
x0,y0=at(-1330,1980); x1,y1=at(1330,820); q_=26 if FULL else 14; nx,ny=round((x1-x0)*q_),round((y1-y0)*q_); X,Y=np.meshgrid(np.linspace(x0,x1,nx),np.linspace(y1,y0,ny)); px=(x1-x0)/nx
def fbm(f,o,sd,g=.55):
    r=np.random.default_rng(sd); t=np.zeros((ny,nx)); a=1
    for i in range(o): n=max(2,int(f*2**i)); q=r.random((n+3,int(n*(x1-x0)/(y1-y0))+3)); t+=a*(nd.zoom(q,(ny/(n+1),nx/(q.shape[1]-2)),order=3)[:ny,:nx]-.5); a*=g
    return t/t.std()
n1,n2=fbm(7,6,1),fbm(40,4,2)
def of_mat(*k,soft=.5):
    jx=((X*PX+n1*5-ST_['origin'][0])/16).clip(0,ST_['w']-1).astype(int); jy=((-Y*PX*LC+1400+n2*4-ST_['origin'][1])/16).clip(0,ST_['h']-1).astype(int)
    return nd.gaussian_filter(np.isin(MAT[jy,jx],k).astype('f'),soft/px)
hill=nd.gaussian_filter(of_mat(1,2,3),.9/px); way=((X>at(-96,0)[0]-.3)&(X<at(96,0)[0]+.3)).astype('f'); way=nd.gaussian_filter(way,.25/px); path=ss(.3,.7,of_mat(16)+.1*n2); path=np.maximum(path,way*(Y>at(0,1200)[1])); glade=ss(.35,.65,of_mat(14)+.12*n1)
rise=ss(.25,1.,hill)*(1-way); h=.10*n1+.03*n2+rise*(4.4+.35*n1); h=h*(1-.85*path)-.07*path+.02*n2*path
col=np.stack([.070+.018*n1+.022*n2,.082+.020*n1+.024*n2,.036+.010*n1+.012*n2],-1); gr=np.stack([.062+.014*n1+.02*n2,.128+.026*n1+.034*n2,.040+.010*n1],-1); g=np.clip(glade*.85+rise*.7+.25*ss(0,1.2,n1),0,1)[...,None]; col=col*(1-g)+gr*g
pc=np.stack([.150+.02*n1+.03*n2,.122+.018*n1+.026*n2,.078+.012*n1+.016*n2],-1); col=np.clip(col*(1-path[...,None])+pc*path[...,None],.008,1)
i=np.arange(nx*ny).reshape(ny,nx); fl=np_mesh(np.stack([X,Y,h],-1).reshape(-1,3),np.stack([i[:-1,:-1],i[1:,:-1],i[1:,1:],i[:-1,1:]],-1).reshape(-1,4),None)
fl.data.color_attributes.new('col','FLOAT_COLOR','POINT').data.foreach_set('color',np.concatenate([col,np.ones((ny,nx,1))],-1).astype('f').ravel()); fl.data.materials.append(rich('000000','000000',None,attr='col',scale=2.,bump=.5,rough=.95,dirt=.4))
hz=lambda x,y:float(h[min(max(int((y1-y)/px),0),ny-1),min(max(int((x-x0)/px),0),nx-1)])
def on(x,y): a,b=at(x,y); return a,b,hz(a,b)
say('GROUND')
# ---- what grows here: a few of each, made once and set down many times, turned and sized
GRASS=leafmat('5d8c36','2f5a22',.6); LEAF_=dict(oak=leafmat('3f7030','1c4220'),beech=leafmat('567f34','2a5024'),birch=leafmat('7d9a44','4a6e2c'),fir=leafmat('29513a','143222',.6),haw=leafmat('45702f','23481f')); BIRCH=rich('b9bdb0','7e857a','4a5a36',.2,scale=3,bump=.5); CAPR=rich('b8402c','8a2a1e',None,scale=5,bump=.1); STEM=rich('d8d0b8','b0a78e',None); PETAL={k:leafmat(*v,.6) for k,v in dict(blue=('6f7fd0','4a56a4'),pink=('c58fb8','96608c'),white=('e6e4d4','bcbcae'),gold=('d9b64e','a9812c')).items()}
def once(fn,*a):                  # build a thing at the origin and keep what it is made of
    old=set(bpy.data.objects); fn(*a); new=[o for o in bpy.data.objects if o not in old]; bpy.context.view_layer.update(); got=[(o.data,o.matrix_world.copy()) for o in new if o.data]
    for o in new: bpy.data.objects.remove(o)
    return got
def put(thing,x,y,z=0,k=1.,rz=None,tilt=0):
    M=tm((x,y,z),rng.random()*6.283 if rz is None else rz,k)@Matrix.Rotation(tilt,4,'X')
    for d,m in thing: o=bpy.data.objects.new('i',d); bpy.context.collection.objects.link(o); o.matrix_world=M@m
def tuft(n,l): leaves([((rng.gauss(0,.09),rng.gauss(0,.09),-.03),(math.cos(a)*.45,math.sin(a)*.45,1),(math.cos(a),math.sin(a),.2),l*rng.uniform(.6,1.2)) for a in [rng.random()*6.28 for _ in range(n)]],GRASS,.4)
def fern(k,L):
    it=[]
    for j in range(k):
        a=j*6.28/k+rng.uniform(-.3,.3); l=L*rng.uniform(.7,1.1); up=rng.uniform(.75,1.2); sd=Vector((-math.sin(a),math.cos(a),0))
        for q in range(2,17):
            t=q/16; rr=l*t*.8; p=Vector((math.cos(a)*rr,math.sin(a)*rr,l*(up*t-.95*t*t))); d=Vector((math.cos(a),math.sin(a),up-1.9*t)).normalized()
            for s_ in (-1,1): it.append((p,sd*s_+d*.45,Vector((0,0,1)),.24*l*(1-t)**.7+.02))
    leaves(it,FE)
def ball_of_leaves(it,c,q,n,lo,hi):
    for _ in range(n): d=Vector((rng.gauss(0,1),rng.gauss(0,1),rng.gauss(.3,1))).normalized(); it.append((c+d*q*rng.uniform(.62,1.),(rng.gauss(0,1),rng.gauss(0,1),-.4),d+Vector((0,0,.6)),rng.uniform(lo,hi)))
def bush():
    it=[]
    for _ in range(6): ball_of_leaves(it,Vector((rng.gauss(0,.33),rng.gauss(0,.33),rng.uniform(.25,.6))),rng.uniform(.34,.5),110,.13,.22)
    leaves(it,LEAF_['haw'])
def broad(sort,H_,rad,crown,bark,thick):      # an oak, a beech, a birch, a hawthorn
    pts=[Vector((0,0,-.2))]; d=Vector((rng.gauss(0,.10),rng.gauss(0,.10),1))
    for j in range(8): d=(d+Vector((rng.gauss(0,.12),rng.gauss(0,.12),.12))).normalized(); pts.append(pts[-1]+d*H_/8)
    rope(bark,pts,[thick*(1.7 if j==0 else 1.25 if j==1 else 1.08-j*.07) for j in range(9)]); it=[]
    for j in range(6): a=j*1.05+rng.random()*.6; L=thick*rng.uniform(3,5); rope(bark,[Vector((0,0,.45*thick/.3)),Vector((math.cos(a)*L*.45,math.sin(a)*L*.45,.12)),Vector((math.cos(a)*L,math.sin(a)*L,-.04))],[thick*.6,thick*.42,.03])
    for j in range(crown):
        a=j*2.4; r=rad*math.sqrt((j+.5)/crown)*rng.uniform(.85,1.1); c=pts[-1]+Vector((math.cos(a)*r,math.sin(a)*r,(rad-r)*.62+rng.uniform(-.25,.25))); q0=pts[4+j%5]; rope(bark,[q0,(q0+c)/2+Vector((0,0,.12)),c],[thick*.4,thick*.24,.02]); ball_of_leaves(it,c,rad*rng.uniform(.30,.42),190,.17,.29)
    leaves(it,LEAF_[sort])
def fir(H_):
    rope(BARK,[Vector((0,0,-.2)),Vector((.03,0,H_*.5)),Vector((0,0,H_))],[.24,.13,.02]); it=[]; z=.8
    while z<H_:
        L=(1-z/H_)**.85*H_*.30+.08; n=max(5,int(13*L))
        for j in range(n):
            a=j*6.283/n+z*3+rng.uniform(-.1,.1); d=Vector((math.cos(a),math.sin(a),-.32)); sd=Vector((-math.sin(a),math.cos(a),0))
            for t in np.arange(.15,1.02,.16):
                p=Vector((0,0,z))+d*L*t
                for s_ in (-1,1): it.append((p,d*.8+sd*s_*.75,Vector((0,0,1)),.30*(1.15-t*.55)))
        z+=.30
    leaves(it,LEAF_['fir'])
def shrooms():
    for _ in range(5): u,v,q=rng.gauss(0,.22),rng.gauss(0,.22),rng.uniform(.06,.11); prim('cyl',STEM,(u,v,q*1.2),s=(q*.3,q*.3,q*1.4),n=12); prim('ball',CAPR,(u,v,q*2.6),s=(q,q,q*.6),n=18); [prim('ball',STEM,(u+q*.6*math.cos(a),v+q*.6*math.sin(a),q*3.02),s=(q*.13,)*3,n=6) for a in (0,2,4)]
def bloom(kind,n):
    st_=[]; pt=[]
    for _ in range(n):
        u,v=rng.gauss(0,.32),rng.gauss(0,.32); q=.40*rng.uniform(.7,1.2); a=rng.random()*6.28; k=5 if kind!='blue' else 3; st_+=[((u,v,0),(.15*math.cos(a),.15*math.sin(a),1),(math.cos(a),math.sin(a),.2),q*1.05)]+[((u,v,0),(math.cos(b),math.sin(b),.9),(math.cos(b),math.sin(b),-.6),q*.6) for b in (a+1,a+3,a+5)]
        pt+=[((u+.15*q*math.cos(a),v+.15*q*math.sin(a),q-(0 if kind!='blue' else .06*j)),(math.cos(j*6.283/k+a),math.sin(j*6.283/k+a),.25 if kind!='blue' else -.6),(0,0,1),.12) for j in range(k)]
    leaves(st_,FE); leaves(pt,PETAL[kind])
def foxglove():
    for _ in range(3): u,v=rng.gauss(0,.2),rng.gauss(0,.2); H_=rng.uniform(.8,1.2); rope(FE,[(u,v,0),(u+.03,v,H_*.6),(u+.05,v,H_)],[.02,.016,.008]); leaves([((u+.03,v,H_*(.4+.06*j)),(math.cos(j*2.4),math.sin(j*2.4),-.5),(0,0,1),.17*(1-.06*j)) for j in range(10)],PETAL['pink']); leaves([((u,v,.05),(math.cos(j*1.3),math.sin(j*1.3),.5),(0,0,1),.36) for j in range(5)],FE)
rock=lambda:hewn((0,0,.16),(.42,.34,.26),rng.choice((ST,DK)),(rng.gauss(0,.2),rng.gauss(0,.2),0),chip=.14)
few=lambda n,fn,*a:[once(fn,*a) for _ in range(n)]
KIT=dict(vale_oak=few(3,broad,'oak',3.1,2.15,13,BARK,.30),great_oak=few(2,broad,'oak',4.0,3.0,20,BARK,.50),vale_beech=few(3,broad,'beech',3.5,1.95,12,BARK,.24),vale_birch=few(3,broad,'birch',3.7,1.45,9,BIRCH,.14),vale_hawthorn=few(2,broad,'haw',1.9,1.45,9,BARK,.17),vale_fir=few(2,fir,6.2),
 vale_bush_a=few(3,bush),vale_bush_b=few(3,bush),vale_fern_a=few(3,fern,9,.8),vale_fern_b=few(3,fern,11,.9),vale_fern_c=few(2,fern,8,.65),vale_rock_a=few(4,rock),vale_mushrooms_red=few(3,shrooms),vale_mushrooms_tan=few(2,shrooms),vale_bluebells=few(3,bloom,'blue',12),vale_daisies=few(3,bloom,'white',9),vale_foxglove=few(3,foxglove),
 vale_grass_a=few(3,tuft,22,.5),vale_grass_b=few(3,tuft,18,.42),vale_grass_c=few(3,tuft,26,.55)); TREES=('vale_oak','great_oak','vale_beech','vale_birch','vale_hawthorn','vale_fir')
for t in SPEC['trees']:
    if t[2] in KIT and t[1]>880 and near_px(t[0],t[1]): r_=random.Random(int(t[0]*31+t[1])); rng.seed(r_.random()); put(KIT[t[2]][r_.randrange(len(KIT[t[2]]))],*on(t[0],t[1]),k=r_.uniform(.9,1.12))
rng.seed(3); ys,xs=np.nonzero((glade>.4)&(path<.25)|(rise>.5)); sm=few(5,tuft,12,.26); 
for k in nr.choice(len(ys),16000 if FULL else 5000):
    x,y=float(X[0,xs[k]]),float(Y[ys[k],0]); 
    if near_px(x*PX,-y*PX*LC+1400,30): put(rng.choice(sm),x,y,hz(x,y),rng.uniform(.7,1.3))
ys,xs=np.nonzero(rise>.25)            # and the hill, thick with it
for k in nr.choice(len(ys),9000 if FULL else 3000):
    x,y=float(X[0,xs[k]]),float(Y[ys[k],0]); a,b=x*PX,-y*PX*LC+1400
    if near_px(a,b,120): put(rng.choice(KIT['vale_grass_a']+KIT['vale_grass_b']+sm) if rng.random()<.93 else rng.choice(KIT['vale_fern_a']+KIT['vale_bush_a']),x,y,hz(x,y)+.05,rng.uniform(.8,1.3))
it=[]
for _ in range(26000 if FULL else 7000):          # last year's leaves
    a,b=rng.uniform(-1300,1300),rng.uniform(1120,1950)
    if near_px(a,b,20): x,y,z=on(a,b); w_=rng.random()*6.28; it.append(((x,y,z+.03),(math.cos(w_),math.sin(w_),rng.uniform(-.1,.3)),(rng.gauss(0,.3),rng.gauss(0,.3),1),rng.uniform(.09,.18)))
leaves(it,DRY); say('GROWN')
# ---- the broken arch in the hill's face, and what has fallen from it
fx,fy=at(0,1178)
if NAME=='wood' or True:
    a,b=at(-96,0)[0],at(96,0)[0]
    for q,e in ((-1,a),(1,b)):
        far=e+q*5.6; lo,hi=min(e,far),max(e,far)
        for k in range(4): u=e+q*(1.4*k); courses(min(u,u+q*1.4),max(u,u+q*1.4),0,(6.0,5.6,4.5,3.0)[k]+rng.uniform(-.2,.2),fy+.45,.45,ST)
        courses(min(e,e+q*1.2),max(e,e+q*1.2),0,3.3,fy-.35,.5,PA); hewn((e+q*.6,fy-.42,3.45),(.80,.66,.17),PA,chip=.08); [courses(min(e,e+q*1.1),max(e,e+q*1.1),0,3.4,y,.6,DK) for y in (fy+1.6,fy+2.8,fy+4.)]
    for k in range(15):
        a_=math.pi*k/14
        if k in (3,): continue      # one stone gone out of it
        hewn((fx+math.cos(a_)*(b+.28),fy+.25,3.35+math.sin(a_)*2.0),(.36,.74,.42),PA if k==7 else ST,(0,math.pi/2-a_,0),chip=.07)
    for q in (-1,1): keeper(fx+q*4.35,fy-.45,0,2.1,math.radians(-14*q),3+q); hewn((fx+q*4.35,fy-.42,.1),(.7,.6,.14),PA)
    for k in range(4): hewn((fx,fy+.2+.8*k,.02-.05*k),(b,.42,.12),PA if k%2 else ST,(0,0,rng.gauss(0,.01)),chip=.08)
    it=[]; [ivy(it,(fx+rng.uniform(-8,8),fy-.05,rng.uniform(3.2,5.8)),(0,0,-1),rng.randint(8,28)) for _ in range(46)]; leaves(it,IV)
    for _ in range(26): q=rng.uniform(.25,.6); u=rng.choice((-1,1))*rng.uniform(4,10); hewn((fx+u,fy-rng.uniform(.4,2.2),.1),(q,q*.8,q*.6),rng.choice((ST,PA,DK)),(rng.gauss(0,.3),rng.gauss(0,.3),rng.random()*3),chip=.1)
def stump(x,y,z,H_,sd):
    def rad(t,a):
        nn=np.vectorize(lambda t_:N.noise((math.cos(t_)*1.5+sd,math.sin(t_)*1.5,sd)))(a[0]); r=.42-.05*t-.03*np.abs(np.sin(a*9))**.6*(t>.14)+.10*np.exp(-((t-.07)/.05)**4); return r*np.clip((1-t)/(.05+.12*np.abs(nn))[None,:],0,1)**.35
    lathe((x,y,z+.28),H_,rad,ST,nz=150,na=180); hewn((x,y,z+.12),(.68,.68,.24),PA)
SM={k:PA for k in ('skin','hair','top','legs','shoe','eye')}
for p in SPEC['props']:
    a,b=p['position']
    if b<1150 or not near_px(a,b): continue
    x,y,z=on(a,b); k=p['type']
    if k=='broken_pillar': stump(x,y,z-.1,1.9 if 'a' in p['id'][-1] else 1.3,20)
    elif k=='log':
        pts=[Vector((x-1.05+.21*j,y+.05*math.sin(j*.9)-.12+.03*j,z+.27)) for j in range(11)]; rope(BARK,pts,[.27-.004*j for j in range(11)]); leaves([((x+rng.uniform(-1,1),y+rng.gauss(0,.10),z+.50),(rng.gauss(0,1),rng.gauss(0,1),0),(0,0,1),rng.uniform(.10,.2)) for _ in range(130)],IV)
    elif k=='rubble_pile': [hewn((x+rng.gauss(0,.4),y+rng.gauss(0,.4),z+.18+.12*j),(.34,.27,.22),rng.choice((ST,PA,DK)),(rng.gauss(0,.3),rng.gauss(0,.3),rng.random()*3),chip=.1) for j in range(7)]
    elif k=='mushrooms': [put(rng.choice(KIT['vale_mushrooms_red']),x+.8*math.cos(j*.9),y+.8*math.sin(j*.9),z,.9) for j in range(7)]
    elif k=='wildflowers': [put(KIT[q][0],x+rng.gauss(0,.4),y+rng.gauss(0,.4),z) for q in ('vale_daisies','vale_bluebells','vale_daisies','vale_bluebells')]
    elif k=='roots':
        for j in range(8):
            a_=j*.8; d=Vector((math.cos(a_),math.sin(a_)*1.2,0)); q=Vector((x,y,z)); pts=[q.copy()]
            for m in range(12): d=(d+Vector((rng.gauss(0,.22),rng.gauss(0,.22),0))).normalized(); q=q+d*.17; pts.append(Vector((q.x,q.y,z+.10+.14*math.sin(m*.9+j)*(1-m/12))))
            rope(BARK,pts,[.15*(1-m/14)+.02 for m in range(13)])
    elif k=='carving':            # a fallen lintel, face up in the grass
        M=Matrix.Translation((x,y,z+.18))@Euler((.10,.06,.12)).to_matrix().to_4x4(); o=hewn((0,0,0),(1.25,.62,.22),PA,chip=.09); o.matrix_world=M
        for j in range(3): o=person(Matrix.Identity(4),SM,step=.8); o.matrix_world=M@Matrix.Translation((-.75+.6*j,-.40,.20))@Matrix.Diagonal((1,1,.3,1))@Matrix.Rotation(-math.pi/2,4,'X')@Matrix.Rotation(math.pi/2,4,'Z')@Matrix.Scale(.85,4)
say('BUILT')
ax=Vector((-8,-13,-24)).normalized(); SUN=light((0,0,30),'ffffff',3.2,.012,'SUN',ax.to_track_quat('-Z','Y').to_euler()); SKY=light((OX,OY-14,26),'ffffff',2600,16,'AREA',(Vector((0,14,-26))).to_track_quat('-Z','Y').to_euler())
GROUPS=[('day',[SUN],0),('sky',[SKY],1.)]; HUES=['sun','sky_out']; ALL=[SUN,SKY]
world('ffffff',0); bg=bpy.context.scene.world.node_tree.nodes['Background']; vl=bpy.context.view_layer; vl.use_pass_normal=vl.use_pass_position=vl.use_pass_diffuse_color=True
cam(Vector((OX,OY,0))+BACK*60,(E_,0,0),ortho=max(UX,UV)); s.render.use_persistent_data=True
if 'look' in sys.argv:
    SUN.data.color=(.80,.95,.62); SKY.data.color=(.45,.62,.55); bg.inputs[0].default_value=(.45,.62,.55,1); bg.inputs[1].default_value=.25; s.cycles.samples=5; s.cycles.max_bounces=1; s.render.resolution_percentage=80; s.view_settings.exposure=.6; s.render.image_settings.file_format='JPEG'; s.render.filepath=OUT+'/look.jpg'; bpy.ops.render.render(write_still=True); say('LOOK'); sys.exit()
FM_=(round(UX),round(UV/LC)); TOP_Y=UV/LC/2
if 'light' not in sys.argv:
    s.cycles.use_denoising=False; s.cycles.max_bounces=0; s.cycles.samples=16 if FULL else 6; g=exr(OUT+'/geo'); p=g('Position','XYZ')-np.array([OX,OY,0]); a=g('Combined','A')[...,0]
    np.savez_compressed(OUT+'/geo.npz',albedo=g('Diffuse Color','RGB').astype('f'),normal=to_cam(g('Normal','XYZ')).astype('f'),pos=p.astype('f'),alpha=a.astype('f'),wet=np.zeros((4,4),'f'),floor=np.array([UX,UV/LC,UV/LC/2])); say('GEO')
    json.dump(dict(view=VIEW,room=ROOM,unit=28,texel=TEX,lean=47,sun=list(-ax),flames=[],posts=[],floor=[*FM_,TOP_Y],shafts=[],sky=1.,outside=1,lights=[dict(name=n,pos=[0,0,20],hue=q) for (n,_,_),q in zip(GROUPS,HUES)]),open(OUT+'/room.json','w'))
if 'geo' in sys.argv: sys.exit()
for m in bpy.data.materials:
    if m.node_tree and 'Principled BSDF' in m.node_tree.nodes:
        p=m.node_tree.nodes['Principled BSDF']; t=m.node_tree
        for k,v in (('Base Color',(.6,.6,.6,1)),('Roughness',1.),('Metallic',0.),('Subsurface Weight',0.)):
            for l in list(p.inputs[k].links): t.links.remove(l)
            p.inputs[k].default_value=v
if FULL: s.render.resolution_x//=2; s.render.resolution_y//=2
s.cycles.use_denoising=True; s.cycles.max_bounces=2; s.cycles.use_adaptive_sampling=True; s.cycles.adaptive_threshold=.04; s.cycles.adaptive_min_samples=8; s.cycles.samples=32 if FULL else 10; o={}
def each(tag):
    for n,q,w in GROUPS:
        for l in ALL: l.hide_render=l not in q
        bg.inputs[1].default_value=.25*w; o[tag+n]=exr(OUT+'/l')('Combined','RGB').mean(-1).astype('f')/.6; say('LIGHT',tag+n)
each('room_')
for q in bpy.data.objects:
    if q.type in ('MESH','CURVE') and q is not fl: q.visible_camera=False
s.render.resolution_x,s.render.resolution_y=int(FM_[0]*10),int(FM_[1]*10); cam((OX,OY+TOP_Y-FM_[1]/2,60),(0,0,0),ortho=max(FM_)); each('floor_')
np.savez_compressed(OUT+'/light.npz',**o); say('BAKED')
