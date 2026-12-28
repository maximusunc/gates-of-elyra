"""An animal as a pillow doll, in every pose the game has of it (Dozewood): the parts are sewn cushions, moved by the bones of the
animal's own 3D model, so it trots, sits and curls up exactly as that one does.

    pals.py <out dir> <kind> <coat> [samples] [part/parts]

For each picture two are kept: how it looks by the wood's own light, and which way each bit of it faces, for the lamps and the fire to
light (assets/pillow_light.gdshader). pals_pack.py puts them together into the game's sheets."""
import sys,os,json; A=sys.argv[1:]; OUTD,KIND_,COAT=A[0],A[1],int(A[2]); SPP_=A[3] if len(A)>3 else '20'; PART=[int(x) for x in A[4].split('/')] if len(A)>4 else [0,1]
sys.argv=[sys.argv[0],OUTD,'600',SPP_,'250,782,200']; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__))); from pillow import *; import base
CFG=json.load(open(REPO+f'gates-of-elyra/data/rig3d/{KIND_}.json')); DEN=3; V=CFG['variants'][COAT]; h_=lambda k:V[k].lstrip('#'); DOLL=json.load(open(REPO+'gates-of-elyra/data/rig3d/pillow_dolls.json'))[KIND_]; CW,CH=DOLL['cell']; FOOT=DOLL['foot']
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
def doll(m,D,settle):
    """One of them, standing at m; D: how far each bone has gone from where it rests."""
    P=lambda b,p:m@(D[b]@Vector(p)); d=DOLL; c,cream=h_('base'),h_('cream'); dark=''.join('%02x'%int(.62*int(h_('sock')[i:i+2],16)+.38*int(c[i:i+2],16)) for i in (0,2,4))
    a,b_,e=P('hips',d['rump']),P('spine',d['waist']),P('chest',d['breast'])
    straight=((a-b_).normalized().dot((b_-e).normalized())>.93)
    for p_,k_ in ((a,1.),(e,.98)): o=ball(cloth(c),p_,d['girth']*k_*m.to_scale().x*1.0,lump=.03,sub=4); wool(o,**f_)
    if straight: bar(a,e,d['girth']*m.to_scale().x,c,fuzz=f_)
    else: bar(a,b_+(b_-a).normalized()*.06,d['girth']*m.to_scale().x,c,fuzz=f_); bar(b_+(b_-e).normalized()*.06,e,d['girth']*m.to_scale().x*.97,c,fuzz=f_)
    for sd,S_ in ((1,'L'),(-1,'R')):
        for up,lo,top,foot in (('front_leg','front_foot',d['front'][0],d['front'][1]),('hind_leg','hind_foot',d['hind'][0],d['hind'][1])):
            t=P('chest' if up[0]=='f' else 'hips',(top[0]*sd,*top[1:])); q=P(lo+'.'+S_,(foot[0]*sd,*foot[1:])); q.z=max(q.z,.030)
            if (t-q).length<.10: q=t+(q-t).normalized()*.10
            bar(t,q,d['leg']*m.to_scale().x,dark,fuzz=f_)
    H=m@D['head']@Matrix.Translation(d['head'])@Matrix.Scale(d['head_k'],4)
    bib=P('chest',d['bib']); cushion('petal',cream,Matrix.Translation(bib)@(m@D['chest']).to_3x3().to_4x4()@turn('X',70),(.075,.09,.10),fuzz=long_)
    T=[P(k,p) for k,p in d['tail']]
    if T:
        ax=(T[1]-T[0]); ln=ax.length; M_=Matrix.Translation(T[0]+ax*.56)@ax.to_track_quat('Y','Z').to_matrix().to_4x4(); cushion('drop',c,M_@turn('Z',180),(d['tail_w'],ln*.58,d['tail_w']*1.7),fuzz=long_)
        ax2=(T[2]-T[1]); cushion('petal',cream,Matrix.Translation(T[1]+ax2*.3)@ax2.to_track_quat('Y','Z').to_matrix().to_4x4(),(d['tail_w']*.56,ax2.length*.9,d['tail_w']*1.1),fuzz=long_)
    head(H,c,(1.12,.86,.94),.135,h_('saddle'))
    for sd,S_ in ((1,'L'),(-1,'R')):
        er=m@D['ear.'+S_]@Matrix.Translation(d['head'])@Matrix.Scale(d['head_k'],4)
        cushion('drop',c,er@Matrix.Translation((sd*.085,.01,.122))@turn('Y',sd*16)@turn('X',82),(.062,.074,.075),fuzz=f_); cushion('drop',h_('cream'),er@Matrix.Translation((sd*.085,-.020,.114))@turn('Y',sd*16)@turn('X',82),(.034,.045,.045),fuzz=None)
        o=ball(cloth(cream),H@Vector((sd*.076,-.078,-.040)),.066*d['head_k'],(1,.8,.75),0,sub=3); wool(o,**f_)
        op=D['eye.'+S_].to_scale().z
        if op>.45: ball(BTN,H@Vector((sd*.064,-.113,.022)),.021*d['head_k'],(1,.7,1.1),0,sub=3)
        else: tube(M('2a1c22'),[H@Vector((sd*.064+t*.026,-.121,.018-.010*(1-t*t))) for t in np.linspace(-1,1,7)],.006*d['head_k'])
    o=ball(cloth(cream),H@Vector((0,-.128,-.036)),.055*d['head_k'],(.9,1.15,.75),0,sub=3); wool(o,**f_); ball(BTN,H@Vector((0,-.190,-.018)),.022*d['head_k'],(1.15,.8,.85),0,sub=3)
from stand_normal import NRM as nrm_; NRM=nrm_()
def shoot(name):
    s.render.image_settings.media_type='IMAGE'; s.render.image_settings.file_format='PNG'; s.render.image_settings.color_mode='RGBA'; vl=bpy.context.view_layer
    s.view_settings.view_transform='AgX'; s.view_settings.look='AgX - Medium High Contrast'; s.cycles.samples=int(SPP_); s.cycles.use_denoising=True; vl.material_override=None; s.render.filepath=f'{OUTD}/{name}.png'; bpy.ops.render.render(write_still=True)
    s.view_settings.view_transform='Raw'; s.view_settings.look='None'; s.cycles.samples=4; s.cycles.use_denoising=False; vl.material_override=NRM; s.render.filepath=f'{OUTD}/{name}_n.png'; bpy.ops.render.render(write_still=True); vl.material_override=None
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
        tubes(); bpy.context.view_layer.update(); fibres(); shoot(f'{sheet_}_{i:02d}'); say(sheet_,i,act,fr)
