"""Everything that stands in Dozewood, sewn and stuffed, each thing by itself: how it looks by the wood's own light, and which way each bit
of it faces (the lamps and the fire are added in the game: assets/pillow_light.gdshader). Three texels a game px.

    stand.py <out dir> [samples] [part/parts]          ONLY=round_a,log_n to make a few"""
import sys,os,json; A=sys.argv[1:]; OUTD=A[0]; SPP_=A[1] if len(A)>1 else '24'; PART=[int(x) for x in A[2].split('/')] if len(A)>2 else [0,1]
sys.argv=[sys.argv[0],OUTD,'600',SPP_,'250,782,200']; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__))); import pillow as P; from pillow import *; import base
DEN=3; P.height=lambda X,Y:np.zeros(np.shape(X)); base.seen=lambda Q,m=.4:np.ones(len(Q),bool); s.render.film_transparent=True; O_=(X0,Y0); cam=s.camera; cam.data.sensor_fit='HORIZONTAL'
def lights(): R.world('b3aae0',.80); return R.light((0,0,9),'ece2f4',3.0,.35,'SUN',rot=(math.radians(-12),math.radians(-38),0))
SUN=lights(); fl=mesh([(-20,-20,0),(20,-20,0),(20,20,0),(-20,20,0)],[(0,1,2,3)],M('4a7a74')); fl.visible_camera=False; KEEP={cam,SUN,fl}
from stand_normal import NRM as nrm_; NRM=nrm_()
new=lambda:[o for o in bpy.data.objects if o not in KEEP]
def clear():
    for o in new(): bpy.data.objects.remove(o)
    for h in list(bpy.data.hair_curves): bpy.data.hair_curves.remove(h)
    for c_ in list(bpy.data.curves):
        if not c_.users: bpy.data.curves.remove(c_)
    TUBES.clear(); WOOL.clear()
def finish(wool_=None,tubes_=None):
    """Grow the wool and make the cords asked for (all of them, or some), and say which objects those are."""
    b=set(bpy.data.objects); W_,T_=list(WOOL),dict(TUBES)
    if wool_ is not None: WOOL[:]=wool_; TUBES.clear(); TUBES.update(tubes_)
    bpy.context.view_layer.update(); tubes()
    if WOOL: fibres()
    WOOL[:]=W_; TUBES.clear(); TUBES.update(T_); return [o for o in bpy.data.objects if o not in b]
def frame_up(objs,pad=.10):
    bpy.context.view_layer.update(); Q=np.array([o.matrix_world@Vector(c) for o in objs if o.type in ('MESH','CURVE') for c in o.bound_box]); u=np.abs(Q[:,0]).max()+pad; v=Q@np.array(UP); lo,hi=v.min()-pad,v.max()+pad
    w=2*math.ceil(u*PX); h=math.ceil((hi-lo)*PX); s.render.resolution_x=w*DEN; s.render.resolution_y=h*DEN; cam.data.ortho_scale=w/PX; cam.location=UP*(lo+h/PX/2)+BACK*30; cam.rotation_euler=(math.pi/2-PHI,0,0); return -lo*PX
def shoot(name,hide=(),hold=(),plain=False):
    """hide: not in the picture, though their shadows are; hold: they cut a hole in it."""
    s.render.image_settings.media_type='IMAGE'; s.render.image_settings.file_format='PNG'; s.render.image_settings.color_mode='RGBA'; vl=bpy.context.view_layer
    for o in hide: o.visible_camera=False
    for o in hold: o.is_holdout=True
    s.view_settings.view_transform='AgX'; s.view_settings.look='AgX - Medium High Contrast'; s.cycles.samples=int(SPP_); s.cycles.use_denoising=True; vl.material_override=None; s.render.filepath=f'{OUTD}/{name}.png'; bpy.ops.render.render(write_still=True)
    if not plain:
        hair=[o for o in bpy.data.objects if o.type=='CURVES']
        for o in hair: o.hide_render=True
        s.view_settings.view_transform='Raw'; s.view_settings.look='None'; s.cycles.samples=4; s.cycles.use_denoising=False; vl.material_override=NRM; s.render.filepath=f'{OUTD}/{name}_n.png'; bpy.ops.render.render(write_still=True); vl.material_override=None
        for o in hair: o.hide_render=False
    for o in hide: o.visible_camera=True
    for o in hold: o.is_holdout=False
FEET=json.load(open(OUTD+'/feet.json')) if os.path.exists(OUTD+'/feet.json') else {}
def one(name,fn,**k): fn(); more=finish(); FEET[name]=frame_up(new()); shoot(name,**k)
def a_tree(name,kind):
    P.tree(*O_,kind); trunk=[o for o in bpy.data.objects if o not in KEEP]; tr=WOOL[0][0]; cord=M('b58f78',sheen=.6); a=[tr]+finish([w for w in WOOL if w[0] is tr],{cord:TUBES[cord]}); b=[o for o in trunk if o is not tr]; b+=finish([w for w in WOOL if w[0] is not tr],{k:v for k,v in TUBES.items() if k is not cord})
    FEET[name]=frame_up(new()); shoot(name+'_trunk',hide=b); shoot(name+'_canopy',hide=a)
FIRE=('e2503a','ee7630','f08434','f8ad3e','ffd970','ffe08a')
def fire(name,frame_=None,n=12):
    P.fire(); bpy.context.view_layer.update(); objs=new(); flames=[o for o in objs if o.name.startswith('drop')]; fw=[w for w in WOOL if w[0] in flames]; glow_=[m for m in TUBES if m.name.startswith('soft') and m.node_tree.nodes['Principled BSDF'].inputs['Emission Strength'].default_value>.1]
    if frame_ is None:
        rest=[w for w in WOOL if w[0] not in flames]; keep_={k:v for k,v in TUBES.items() if k not in glow_}
        puffs=[o for o in objs if o.name.startswith('b') and not o.name.startswith('bolster') and o.matrix_world.translation.z>1.5 and o.matrix_world.translation.x>.2]; rest=[w for w in rest if w[0] not in puffs]
        for o in flames+puffs: bpy.data.objects.remove(o)
        finish(rest,keep_); p=Vector((0,0,0)); L=[R.light((0,-.15,.75),'ff9a45',150,.28),R.light((0,-.9,1.1),'ffb066',50,.3)]; FEET[name]=frame_up(new()); shoot(name,plain=True); return
    TUBES.clear(); f=frame_/n*2*math.pi; pip=[]; WOOL[:]=[]; W2=[]
    for i,o in enumerate(flames):                       # each sways and stretches on its own beat, from its foot
        q=i*1.9; m=o.matrix_world.copy(); foot=Vector((m.translation.x,m.translation.y,.12)); k=1+.13*math.sin(f+q)+.06*math.sin(2*f+q*2.3); T=Matrix.Translation(foot)@turn('Y',9*math.sin(f+q*1.3)+4*math.sin(2*f+q))@Matrix.Diagonal((1-.35*(k-1),1,k,1))@Matrix.Translation(-foot); o.matrix_world=T@m
        P_=SEWN['drop_v'][SEWN['drop_rim']]; w=np.array(T@m); P_=P_@w[:3,:3].T+w[:3,3]; g=(.30,.42,.42,.75,1.2,1.2)[i]; pip.append((M('ffd9a0',glow=g*1.2),np.concatenate([P_,P_[:2]])))
    for m_i,pts in pip: tube(m_i,pts,.010)
    rest=[o for o in objs if o not in flames]
    for o in rest: o.hide_render=False
    finish(fw,dict(TUBES)); bpy.context.view_layer.update(); FEET[name]=FEET.get('fire_pit') or 0; frame_up(objs); u=frame_up(objs); FEET[name]=u; shoot(name,hold=rest,plain=True)
def rug(): cushion('round','8d7aa8',put(Vector((0,-(791-Y0)/PX/LS,.035))),(2.25,2.0,.24),pipe='d9cdf0',fuzz=dict(P.flatfuzz,length=.03),pr=.030)
def fire_rug(name):
    P.fire(); up=[o for o in new() if not o.name.startswith('drop')]
    for o in new():
        if o.name.startswith('drop'): bpy.data.objects.remove(o)
    WOOL.clear(); TUBES.clear(); rug(); finish(); L=[R.light((0,-.15,.75),'ff9a45',150,.28),R.light((0,-.9,1.1),'ffb066',50,.3)]; r=[o for o in new() if o not in up]; FEET[name]=frame_up(r); shoot(name,hide=up,plain=True)
def garden():
    X,Y=P.X0,P.Y0; o=P.at; P.at=lambda x,y,z=0:o(x-366+X0,y-779+Y0,z); P.garden(); P.at=o
def chimes(): o=P.at; P.at=lambda x,y,z=0:o(x-172+X0,y-764+Y0,z); P.chimes(); P.at=o
def flowers(cs): 
    for i,c in enumerate(cs): P.flower(Vector(((i-.5*(len(cs)-1))*.34,-.12*(i%2),0)),c,.95-.12*(i%2))
def lamp(): P.lamp(*O_)
def bush(cs):
    for x,y,z,r,c in ((-.42,0,.26,.40,cs[0]),(.40,.05,.24,.38,cs[1]),(0,.05,.50,.44,cs[2]),(.05,-.22,.20,.30,cs[1])): cushion('round',c,put(Vector((x,y,z)),('Z',rng.random()*360),('X',rng.uniform(4,20))),(r,r,r*1.15),pipe='e4f0d2')
def puff(): o=ball(M('f6f2ff',glow=.05),(0,0,.2),.15,(1.1,.9,.9),.2,sub=3); wool(o,dens=30000,length=.09,rad=.0010,lift=.7,curl=2.6,jit=.02)
def a_puff(n): puff(); finish(); FEET[n]=frame_up(new(),.22); shoot(n)
def log(rz): P.log(*O_,rz)
JOBS=[(f'round_{c}',lambda n:a_tree(n,'round')) for c in 'abc']+[(f'oak_{c}',lambda n:a_tree(n,'oak')) for c in 'ab']+[(f'willow_{c}',lambda n:a_tree(n,'willow')) for c in 'ab']
JOBS+=[('fern_a',lambda n:one(n,lambda:P.fern(*O_))),('fern_b',lambda n:one(n,lambda:P.fern(*O_))),('mound_a',lambda n:one(n,lambda:P.mound(*O_))),('mound_b',lambda n:one(n,lambda:P.mound(*O_))),('cap',lambda n:one(n,lambda:P.cap(*O_))),('cap_s',lambda n:one(n,lambda:P.cap(*O_,.55))),
 ('log_back',lambda n:one(n,lambda:log(0))),('log_sw',lambda n:one(n,lambda:log(-14))),('log_se',lambda n:one(n,lambda:log(14))),('garden',lambda n:one(n,garden)),('chimes',lambda n:one(n,chimes)),
 ('flower_a',lambda n:one(n,lambda:flowers(['c2b0ee','dcd3fa']))),('flower_b',lambda n:one(n,lambda:flowers(['f0a6c2']))),('flower_c',lambda n:one(n,lambda:flowers(['ffc77a','dcd3fa','c2b0ee']))),('bush_a',lambda n:one(n,lambda:bush(('5fa581','79bb8f','9bd0a0')))),('bush_b',lambda n:one(n,lambda:bush(('4f9a90','6ab3a4','8ecbb8')))),
 ('fire_pit',lambda n:fire(n)),('fire_rug',fire_rug),('puff',a_puff)]+[(f'flame_{i:02d}',lambda n,i=i:fire(n,i)) for i in range(12)]
# ---- the rest of the wood (wood.py)
import wood as WD
def cell(name,fn,w,h,fx,fy,over=None,above=None):
    """A picture cut to a frame of its own: w x h px with the thing's foot at (fx,fy) in it. over: what stands in front of it, or behind it, and
    isn't in the picture; above: what throws its shadow on it."""
    hold=[]
    if over: over(); WOOL.clear(); TUBES.clear(); hold=new()
    fn(); finish(); WOOL.clear(); TUBES.clear(); b=set(new()); hide=[]
    if above: above(); WOOL.clear(); TUBES.clear(); hide=[o for o in new() if o not in b]
    s.render.resolution_x=w*DEN; s.render.resolution_y=h*DEN; big=max(w,h); cam.data.sensor_fit='HORIZONTAL'; cam.data.ortho_scale=w/PX; cam.location=UP*((h/2-(h-fy))/PX)+BACK*30+Vector(((w/2-fx)/PX,0,0)); cam.rotation_euler=(math.pi/2-PHI,0,0); FEET[name]=h-fy; shoot(name,hide=hide,hold=hold)
C=lambda f,*a,**k:(lambda n:one(n,lambda:f(*a,**k))); F=lambda f,w,h,x,y,*a,**k:(lambda n:cell(n,lambda:f(*a),w,h,x,y,**k))
def a_great(n,kind):
    WD.great(kind); objs=new(); t=[o for o in objs if o.name[:1]=='m' and not o.name.startswith('mesh')]; W_=[w for w in WOOL if w[0] in t]; a=t+finish(W_,{}); b=[o for o in objs if o not in t]+finish([w for w in WOOL if w[0] not in t],dict(TUBES)); FEET[n]=frame_up(new()); shoot(n+'_trunk',hide=b); shoot(n+'_canopy',hide=a)
def pondthree(n): cell(n,lambda:WD.dreamscene('three_stones'),84,84,42,56)
KN=('fox','cat','rabbit','bird','wolf','owl','toadstool','sleepwalker'); GF=('moonbell','starcup','lampflower','hushrose','sleepwort'); MF=('moonpenny','owl_lantern','hushbell','silver_yawn','starmoss','dreamthistle','lullaby_lily','night_candle','mothwing','sleepy_eye','drift_poppy','pillowcap')
JOBS+=[('great_oak',lambda n:a_great(n,'oak')),('great_willow',lambda n:a_great(n,'willow')),('hammock',C(WD.hammock)),('hammock_front',C(WD.hammock,True,False)),('nap',C(WD.nap)),('sleepy_a',C(WD.sleepy,0)),('sleepy_b',C(WD.sleepy,1)),('seat',C(WD.seat)),
 ('stone_a',C(WD.stone)),('stone_b',C(WD.stone,WD.STONE[1:]+WD.STONE[:1],.38)),('stone_old',C(WD.stone,WD.STONE,.50,True,True)),('still',C(WD.still)),('arch',C(WD.arch)),('lantern_log',C(WD.lantern_log)),('toadring',C(WD.toadring)),('sleeper',C(WD.sleeper)),('moonhollow',C(WD.moonhollow)),('moonstones',lambda n:cell(n,WD.moonstones,108,64,54,36)),
 ('parcel',C(WD.parcel)),('dreamlamp',C(WD.dreamlamp)),('lamp',C(WD.lamp_,.22)),('lamp_lit',lambda n:one(n,lambda:WD.bulb(1.5))),('lamp_up',C(WD.lamp_,1.5,True)),('stump',C(WD.stump)),('lily_a',C(WD.lily,0)),('lily_b',C(WD.lily,1)),('reeds',C(WD.reeds)),('bed',C(WD.bed)),('floor',C(WD.floor)),('pit',C(WD.pit)),
 ('chimeframe',C(WD.chimeframe)),('portal_frame',F(WD.portal,64,80,32,71,'frame')),('portal_ring',F(WD.portal,64,80,32,71,'ring'))]
JOBS+=[('herb_'+k,C(WD.herb,k)) for k in('drowsy_blossom','moss_mint','sleepbud')]+[(f'chimetube_{i}',F(WD.chimetube,8,36,4,1,i)) for i in range(6)]
JOBS+=[('cot_trunk',F(WD.trunk,176,204,88,150,above=lambda:WD.crown(1)))]+[(f'cot_crown_{"abc"[k]}',F(WD.crown,176,204,88,150,k)) for k in range(3)]+[('cot_lit',F(WD.lit,176,204,88,150,over=WD.trunk)),('cot_tag',F(WD.tag,176,204,88,150)),('cot_back',F(WD.back,176,204,88,150)),('cot_strip',F(WD.strip,176,204,88,150))]
JOBS+=[('nook_'+n,F(f,64,52,32,48,*a)) for n,f,a in (('armchair_lilac',WD.armchair,('a48fdc','c2b0ee','efe6ff')),('armchair_moss',WD.armchair,('6fae80','9bd09a','e4f0d2')),('armchair_amber',WD.armchair,('e0913f','ffc77a','fff0d0')),('bench',WD.bench,()),('lamp_paper',WD.paperlamp,()),('lamp_jar',WD.jarlamp,()),('shelf',WD.shelf,()),('curio',WD.curio,()),('pot_moss',WD.pot,('moss',)),('pot_sleepbud',WD.pot,('sleepbud',)),('pot_fern',WD.pot,('fern',)),('hammock',WD.rest,(False,)),('hammock_front',WD.rest,(True,)),('plan',WD.plan,()))]
JOBS+=[('made_'+k,F(WD.made,24,28,12,24,k)) for k in ('stand','scarf','beanie','mittens','throw')+KN]+[('moonf_'+k,F(WD.moonflower,26,36,13,31,k)) for k in MF]+[(f'bloom_{k}_{i}',F(WD.bloom,24,30,13,27,k,i)) for k in GF for i in range(5)]
HANDJOBS=[('hand_'+k,F(WD.hand,24,28,12,24,k)) for k in WD.HANDS]
JOBS+=[(f'walker_{i}',F(WD.sleepwalker,220,160,104,136,i)) for i in range(4)]+[('walker_4',F(WD.sleepwalker,220,160,104,136)),('whale',C(WD.whale)),('three_stones',pondthree)]
JOBS+=HANDJOBS          # (last, so nothing else changes: each is sewn from its own number in this list)
if __name__=='__main__':
    want=os.environ.get('ONLY')
    for j,(name,fn) in enumerate(JOBS):
        if want and name not in want.split(','): continue
        if not want and (j%PART[1]!=PART[0]): continue
        if name in ('garden','chimes','cap'): continue        # (the test view's; the wood has bed, chimeframe and seat)
        clear(); base.rng.seed(j*7+3); base.nr=np.random.default_rng(j); fn(name); json.dump({name:float(FEET[name])},open(f'{OUTD}/{name}.foot.json','w')); say(name,FEET[name])
