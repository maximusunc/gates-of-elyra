"""An animal as a pillow doll, in every pose the game has of it (Dozewood): the parts are sewn cushions, moved by the bones of the
animal's own 3D model, so it trots, sits and curls up exactly as that one does.

    pals.py <out dir> <kind> [samples] [part/parts]          ONLY=trot0,sit7 for a few

It is sewn of undyed cloth, once; the game dyes it each coat (assets/pillow_dye.gdshader). So for each picture three are kept: how the
undyed one looks by the wood's own light, which cloth is where (c 0: the main one; 1, 2, 3: red, green, blue), and which way each bit of
it faces, for the lamps and the fire to light. pals_pack.py puts them together into the game's sheets."""
import sys,os,json; A=sys.argv[1:]; OUTD,KIND_=A[0],A[1]; SPP_=A[2] if len(A)>2 else '20'; PART=[int(x) for x in A[3].split('/')] if len(A)>3 else [0,1]
sys.argv=[sys.argv[0],OUTD,'600',SPP_,'250,782,200']; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__))); from pillow import *; import base
CFG=json.load(open(REPO+f'gates-of-elyra/data/rig3d/{KIND_}.json')); DEN=3; DOLL=json.load(open(REPO+'gates-of-elyra/data/rig3d/pillow_dolls.json'))[KIND_]; CW,CH=DOLL['cell']; FOOT=DOLL['foot']
E_=math.radians(CFG['elevation']); base.UP=Vector((0,math.sin(E_),math.cos(E_))); base.BACK=Vector((0,-math.cos(E_),math.sin(E_)))
n_=len(CFG['facings']); s.render.resolution_x=CW*DEN*n_; s.render.resolution_y=CH*DEN; s.render.film_transparent=True; s.view_settings.look='AgX - Medium High Contrast'
base.VW=CW*n_/PX; base.VC=base.UP*((CH/2-FOOT)/PX); cam=s.camera; cam.data.ortho_scale=base.VW; cam.location=base.VC+base.BACK*20; cam.rotation_euler=(math.pi/2-E_,0,0)
base.seen=lambda P,m=.4:np.ones(len(P),bool)
R.world('b3aae0',.80); R.light((0,0,9),'ece2f4',3.0,.35,'SUN',rot=(math.radians(-12),math.radians(-38),0)); 
fl=mesh([(-20,-20,0),(20,-20,0),(20,20,0),(-20,20,0)],[(0,1,2,3)],M('4a7a74')); fl.visible_camera=False
KEEP=set(bpy.data.objects)
with bpy.data.libraries.load(REPO+f'art-src/rig3d/{KIND_}.blend') as (a,b): b.objects=[n for n in a.objects if n=='rig']; b.actions=a.actions
rig=[o for o in bpy.data.objects if o.type=='ARMATURE'][0]; link(rig); rig.hide_render=True; KEEP.add(rig); ACT={a.name:a for a in bpy.data.actions}
def bones(act,fr):
    ad=rig.animation_data or rig.animation_data_create(); a=ACT[act]; ad.action=a
    if hasattr(a,'slots') and len(a.slots): ad.action_slot=a.slots[0]
    for b in rig.pose.bones: b.matrix_basis=Matrix()
    s.frame_set(fr); bpy.context.view_layer.update(); return {b.name:b.matrix@b.bone.matrix_local.inverted() for b in rig.pose.bones}
f_=dict(fuzzy,length=.020,dens=11000,rad=.0011); long_=dict(f_,length=.040,lift=.38,curl=1.6,dens=16000)
UNDYED=.5; CODE=((0,0,0),(1,0,0),(0,1,0),(0,0,1)); C0,C1,C2,C3=[(UNDYED+.0001*i,)*3 for i in range(4)]           # (four materials that look alike)
for c_,q_ in zip((C0,C1,C2,C3),CODE): cloth(c_)['part']=q_
def mark():
    """Say on each thing which cloth it is, for the second picture."""
    for o in bpy.data.objects:
        if o not in KEEP and o.type in ('MESH','CURVE') and o.material_slots: o['part']=[float(x) for x in o.material_slots[0].material.get('part',CODE[0])]
def rope(m,pts,r,c,n=14):
    """A soft tube along some points, a little thinner at its end."""
    P_=smooth([m@Vector(p) if m else Vector(p) for p in pts],n); L=[Vector(q) for q in P_]; k=len(L)
    me=bpy.data.meshes.new('r'); Pn,d,a,b=frame(L); V_=[]; F_=[]; q=16
    for i in range(k):
        w=r*(1-.25*i/(k-1))*(.55 if i in (0,k-1) else 1)
        for j in range(q): f=2*math.pi*j/q; V_.append(tuple(Pn[i]+(a[i]*math.cos(f)+b[i]*math.sin(f))*w))
    for i in range(k-1):
        for j in range(q): F_.append((i*q+j,i*q+(j+1)%q,(i+1)*q+(j+1)%q,(i+1)*q+j))
    F_+=[tuple(range(q))[::-1],tuple((k-1)*q+j for j in range(q))]; me.from_pydata(V_,[],F_); me.materials.append(cloth(c)); me.shade_smooth(); o=link(bpy.data.objects.new('r',me)); wool(o,**f_); return o
def face(H,D,d,k,y=0):
    """Cheeks, eyes and nose on a head at H."""
    for sd,S_ in ((1,'L'),(-1,'R')):
        o=ball(cloth(C1),H@Vector((sd*.076,-.078+y,-.040)),.066*k,(1,.8,.75),0,sub=3); wool(o,**f_)
        op=D['eye.'+S_].to_scale().z
        if op>.45: ball(BTN,H@Vector((sd*.064,-.113,.022)),.021*k,(1,.7,1.1),0,sub=3)
        else: tube(M('2a1c22'),[H@Vector((sd*.064+t*.026,-.121,.018-.010*(1-t*t))) for t in np.linspace(-1,1,7)],.006*k)
    o=ball(cloth(C1),H@Vector((0,-.128+y,-.036)),.055*k,(.9,1.15*d.get('snout',1),.75),0,sub=3); wool(o,**f_); ball(BTN,H@Vector((0,-.190+y-.05*(d.get('snout',1)-1),-.018)),.022*k*d.get('nose',1),(1.15,.8,.85),0,sub=3)
def beast(m,D):
    P=lambda b,p:m@(D[b]@Vector(p)); d=DOLL; z_=m.to_scale().x; g=d['girth']*z_
    a,b_,e=P('hips',d['rump']),P('spine',d['waist']),P('chest',d['breast']); straight=((a-b_).normalized().dot((b_-e).normalized())>.93)
    for p_,k_ in ((a,d.get('seat',1.)),(e,.98)): o=ball(cloth(C0),p_,g*k_,lump=.03,sub=4); wool(o,**f_)
    if straight: bar(a,e,g,C0,fuzz=f_)
    else: bar(a,b_+(b_-a).normalized()*.06,g,C0,fuzz=f_); bar(b_+(b_-e).normalized()*.06,e,g*.97,C0,fuzz=f_)
    for t in d.get('stripes',[]):                                  # cords round its middle
        q=a.lerp(e,t); n=(e-a).normalized(); u=n.cross(Vector((0,0,1))).normalized(); w=u.cross(n); tube(cloth(C3),[q+(u*math.cos(f)+w*math.sin(f))*g*1.005 for f in np.linspace(.15,2.99,18)],.011*z_)
    for sd,S_ in ((1,'L'),(-1,'R')):
        for up,lo,(top,foot) in (('front_leg','front_foot',d['front']),('hind_leg','hind_foot',d['hind'])):
            t=P('chest' if up[0]=='f' else 'hips',(top[0]*sd,*top[1:])); q=P(lo+'.'+S_,(foot[0]*sd,*foot[1:])); q.z=max(q.z,d.get('sole',.030))
            if (t-q).length<.10: q=t+(q-t).normalized()*.10
            bar(t,q,d['leg']*z_,C2,fuzz=f_)
        if 'haunch' in d:                                           # a rabbit's: a cushion of thigh, and a long flat foot
            c_=P('hips',(d['haunch'][0]*sd,*d['haunch'][1:])); cushion('round',C0,Matrix.Translation(c_)@(m@D['hips']).to_3x3().normalized().to_4x4()@turn('Y',90),(d['haunch_r'],d['haunch_r']*1.05,.10),fuzz=f_)
            h_,t_=P('hind_foot.'+S_,(foot[0]*sd,.150,.03)),P('hind_foot.'+S_,(foot[0]*sd,.030,.03)); h_.z=max(h_.z,.03); t_.z=max(t_.z,.03); bar(h_,t_,.034*z_,C2,fuzz=f_)
    k=d['head_k']; H=m@D['head']@Matrix.Translation(d['head'])@Matrix.Scale(k,4)
    if 'bib' in d: cushion('petal',C1,Matrix.Translation(P('chest',d['bib']))@(m@D['chest']).to_3x3().to_4x4()@turn('X',70),d.get('bib_s',(.075,.09,.10)),fuzz=long_)
    T=[P(b,p) for b,p in d['tail']]; w=d['tail_w']
    if d['tail_is']=='brush':
        ax=(T[1]-T[0]); ln=ax.length; M_=Matrix.Translation(T[0]+ax*.56)@ax.to_track_quat('Y','Z').to_matrix().to_4x4(); cushion('drop',C0,M_@turn('Z',180),(w,ln*.58,w*1.7),fuzz=long_)
        ax2=(T[2]-T[1]); cushion('petal',C1,Matrix.Translation(T[1]+ax2*.3)@ax2.to_track_quat('Y','Z').to_matrix().to_4x4(),(w*.56,ax2.length*.9,w*1.1),fuzz=long_)
    elif d['tail_is']=='rope': rope(None,T,w*z_,C0); o=ball(cloth(C3),T[-1],w*1.25*z_,lump=.03,sub=3); wool(o,**f_)
    else: o=ball(cloth(C1),T[0],w*z_,lump=.05,sub=4); wool(o,**dict(long_,length=.030,lift=.7,dens=20000))
    head(H,C0,(1.12,.86,.94),.135,C3)
    for sd,S_ in ((1,'L'),(-1,'R')):
        er=m@D['ear.'+S_]@Matrix.Translation(d['head'])@Matrix.Scale(k,4); E=d['ear']
        if E['is']=='long':
            q=er@Matrix.Translation((sd*.052,.035,.11+E['h']))@turn('X',-14)@turn('Y',sd*9)
            cushion('leaf',C0,q@turn('Y',-90)@turn('X',90),(E['h']/1.35,E['w'],.075),fuzz=f_); cushion('leaf',C1,q@Matrix.Translation((0,-.020,0))@turn('Y',-90)@turn('X',90),(E['h']/1.75,E['w']*.55,.05),fuzz=None)
        else:
            w_,h_=E['w'],E['h']; cushion('drop',C0,er@Matrix.Translation((sd*.085,.01,.122))@turn('Y',sd*16)@turn('X',82),(w_,h_,.075),fuzz=f_); cushion('drop',C1,er@Matrix.Translation((sd*.085,-.020,.114))@turn('Y',sd*16)@turn('X',82),(w_*.55,h_*.61,.045),fuzz=None)
    face(H,D,d,k)
def bird(m,D):
    z_=m.to_scale().x; P=lambda b,p:m@(D[b]@Vector(p)); B=(m@D['hips']).to_3x3().normalized().to_4x4(); c=P('hips',(0,.015,.165))
    o=ball(cloth(C0),(0,0,0),.128*z_,(.98,1.18,.98),.02,sub=5); o.matrix_world=Matrix.Translation(c)@B@turn('X',-14); wool(o,**f_)
    cushion('petal',C1,Matrix.Translation(P('hips',(0,-.075,.150)))@B@turn('X',62),(.115,.115,.17),fuzz=dict(long_,length=.032))
    t=P('tail',(0,.10,.13)); e=P('tail',(0,.25,.10)); ax=e-t
    for r,k in ((-13,.9),(13,.9),(0,1.)): cushion('leaf',C2,Matrix.Translation(t.lerp(e,.45))@ax.to_track_quat('Y','Z').to_matrix().to_4x4()@turn('Z',r)@turn('Z',90),(ax.length*.55*k,.050*z_/.62,.05),fuzz=f_)
    for sd,S_ in ((1,'L'),(-1,'R')):
        if max(D['wing.'+S_].to_scale())>.5 and D['wing.'+S_].to_scale().x>.35:
            a,b_,e=P('wing.'+S_,(sd*.07,-.05,.185)),P('wing.'+S_,(sd*.18,-.05,.195)),P('hand.'+S_,(sd*.37,.03,.195)); w1=(b_-a).normalized(); up=(m@D['wing.'+S_]).to_3x3()@Vector((0,0,1))
            for (p,q),wd,cc in (((a,b_+(b_-a)*.35),.12,C0),((b_-(b_-a)*.15,e),.105,C2)):
                x=(q-p); y=up.cross(x).normalized(); n=x.normalized().cross(y); R_=Matrix((x.normalized(),y,n)).transposed().to_4x4(); cushion('leaf',cc,Matrix.Translation((p+q)/2+y*sd*.03)@R_,(x.length/2.5,wd*z_/.62,.09),fuzz=f_)
        elif 'fold.'+S_ in D:
            q=P('fold.'+S_,(sd*.108,.030,.170)); cushion('drop',C2,Matrix.Translation(q)@(m@D['fold.'+S_]).to_3x3().normalized().to_4x4()@turn('Z',sd*7)@turn('X',-22)@turn('Y',sd*78)@turn('Z',180),(.105,.115,.085),fuzz=f_)
        h_,f0=P('hips',(sd*.045,.0,.08)),P('hind_foot.'+S_,(sd*.045,-.02,.02)); tube(cloth(C3),[h_,f0],.013*z_)
        for r in (-28,0,28): tube(cloth(C3),[f0,f0+(m@D['hind_foot.'+S_]).to_3x3()@(turn('Z',r)@Vector((0,-.055,0)))],.011*z_)
    H=m@D['head']@Matrix.Translation(DOLL['head'])@Matrix.Scale(DOLL['head_k'],4); head(H,C0,(1.,.95,.96),.115,C2); k=DOLL['head_k']
    for sd,S_ in ((1,'L'),(-1,'R')):
        o=ball(cloth(C1),H@Vector((sd*.058,-.072,-.036)),.048*k,(1,.8,.8),0,sub=3); wool(o,**f_); op=D['eye.'+S_].to_scale().z
        if op>.45: ball(BTN,H@Vector((sd*.056,-.093,.022)),.019*k,(1,.7,1.1),0,sub=3)
        else: tube(M('2a1c22'),[H@Vector((sd*.056+t*.022,-.102,.020-.009*(1-t*t))) for t in np.linspace(-1,1,7)],.0055*k)
    cushion('drop',C3,H@Matrix.Translation((0,-.135,-.010))@turn('Z',180)@turn('X',-6),(.034,.044,.05),fuzz=dict(f_,length=.010))
def doll(m,D,settle): (bird if DOLL.get('is')=='bird' else beast)(m,D)
from stand_normal import NRM as nrm_; NRM=nrm_()
def WHICH():
    m=bpy.data.materials.new('w'); m.use_nodes=True; t=m.node_tree; t.nodes.clear(); a,b=[t.nodes.new('ShaderNodeAttribute') for _ in '12']; a.attribute_name=b.attribute_name='part'; b.attribute_type='OBJECT'; q=t.nodes.new('ShaderNodeVectorMath'); q.operation='ADD'; e=t.nodes.new('ShaderNodeEmission'); o=t.nodes.new('ShaderNodeOutputMaterial')
    for x,y in ((a.outputs['Vector'],q.inputs[0]),(b.outputs['Vector'],q.inputs[1]),(q.outputs[0],e.inputs[0]),(e.outputs[0],o.inputs[0])): t.links.new(x,y)
    return m
WHICH=WHICH()
def shoot(name):
    s.render.image_settings.media_type='IMAGE'; s.render.image_settings.file_format='PNG'; s.render.image_settings.color_mode='RGBA'; vl=bpy.context.view_layer
    s.view_settings.view_transform='Standard'; s.view_settings.look='None'; s.cycles.samples=int(SPP_); s.cycles.use_denoising=True; vl.material_override=None; s.render.filepath=f'{OUTD}/{name}.png'; bpy.ops.render.render(write_still=True)
    s.view_settings.view_transform='Raw'; s.view_settings.look='None'; s.cycles.samples=6; s.cycles.use_denoising=False
    for mat,e in ((WHICH,'_p'),(NRM,'_n')): vl.material_override=mat; s.render.filepath=f'{OUTD}/{name}{e}.png'; bpy.ops.render.render(write_still=True)
    vl.material_override=None
JOBS=[('main',i,act,fr) for i,(act,fr) in enumerate((a,k) for a,n in CFG['columns'] for k in range(n))]+[('pose',i,act,fr) for i,(act,fr) in enumerate((a,k) for a,n in CFG['poses']['columns'] for k in range(n))]
if __name__=='__main__':
    want=os.environ.get('ONLY')
    for j,(sheet_,i,act,fr) in enumerate(JOBS):
        if want and f'{act}{fr}' not in want.split(','): continue
        if j%PART[1]!=PART[0] or os.path.exists(f'{OUTD}/{sheet_}_{i:02d}_n.png'): continue
        for o in list(bpy.data.objects):
            if o not in KEEP: bpy.data.objects.remove(o)
        for h in list(bpy.data.hair_curves): bpy.data.hair_curves.remove(h)
        for c_ in list(bpy.data.curves):
            if not c_.users: bpy.data.curves.remove(c_)
        TUBES.clear(); WOOL.clear(); base.nr=np.random.default_rng(3); D=bones(act,fr); settle=act in CFG['poses'].get('settles',[])
        for k,(fc,deg) in enumerate(CFG['facings']):
            deg=CFG['poses'].get('turns',{}).get(act,{}).get(fc,deg) if sheet_=='pose' else deg
            doll(Matrix.Translation(((k+.5-n_/2)*CW/PX,0,0))@Matrix.Rotation(math.radians(deg),4,'Z')@Matrix.Scale(DOLL['k'],4),D,settle)
        bpy.context.view_layer.update()
        if settle:                       # set down on the ground by its own lowest point
            for k in range(n_):
                O=[o for o in bpy.data.objects if o not in KEEP and o.type=='MESH' and abs(o.matrix_world.translation.x-(k+.5-n_/2)*CW/PX)<CW/PX/2]; low=min(min((o.matrix_world@Vector(q)).z for q in o.bound_box) for o in O); up=.012-low
                for o in O: o.matrix_world=Matrix.Translation((0,0,up))@o.matrix_world
                for v in TUBES.values(): v[:]=[([(x,y,z+up) for x,y,z in pts],r) if abs(pts[0][0]-(k+.5-n_/2)*CW/PX)<CW/PX/2 else (pts,r) for pts,r in v]
        tubes(); mark(); bpy.context.view_layer.update(); fibres(); shoot(f'{sheet_}_{i:02d}'); say(sheet_,i,act,fr)
