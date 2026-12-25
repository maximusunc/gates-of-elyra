"""Shared pieces for baking a room and its figures from 3D (docs/world-mediums-design.md, "The Ruin, painted by light").
Runs in Blender's Python module: pip install bpy OpenEXR scipy numpy pillow opencv-python-headless."""
import bpy, bmesh, math, sys, os, random
import numpy as np
from mathutils import Vector, Matrix, Euler
SRC=os.path.join(os.path.dirname(os.path.abspath(__file__)),'../../../art-src/rig3d/')
def lin(c):
    if isinstance(c,str): c=[int(c[i:i+2],16)/255 for i in (0,2,4)]
    return tuple((x/12.92 if x<=.04045 else ((x+.055)/1.055)**2.4) for x in c)+(1.,)
def start(res=1.0,samples=48):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    s=bpy.context.scene; s.render.engine='CYCLES'; c=s.cycles
    c.device='CPU'; c.samples=samples; c.use_denoising=True; c.denoiser='OPENIMAGEDENOISE'
    c.max_bounces=4; c.diffuse_bounces=3; c.glossy_bounces=2; c.sample_clamp_indirect=4
    s.render.threads_mode='FIXED'; s.render.threads=int(os.environ.get('T','4'))
    s.render.resolution_x=int(1920*res); s.render.resolution_y=int(1080*res)
    s.view_settings.view_transform='AgX'
    w=bpy.data.worlds.new('w'); s.world=w; w.use_nodes=True
    return s
def world(col,strength):
    b=bpy.context.scene.world.node_tree.nodes['Background']; b.inputs[0].default_value=lin(col); b.inputs[1].default_value=strength
def cam(loc,rot,ortho=None,lens=50):
    c=bpy.data.cameras.new('c'); o=bpy.data.objects.new('c',c); bpy.context.collection.objects.link(o)
    o.location=loc; o.rotation_euler=rot
    if ortho: c.type='ORTHO'; c.ortho_scale=ortho
    else: c.lens=lens
    bpy.context.scene.camera=o; return o
def light(loc,col,power,r=.1,kind='POINT',rot=None,**k):
    l=bpy.data.lights.new('l',kind); l.color=lin(col)[:3]; l.energy=power
    if kind=='AREA': l.size=r
    elif kind=='SUN': l.angle=r
    else: l.shadow_soft_size=r
    for a,b in k.items(): setattr(l,a,b)
    o=bpy.data.objects.new('l',l); bpy.context.collection.objects.link(o); o.location=loc
    if rot: o.rotation_euler=rot
    return o
def glow(col,s):
    m=bpy.data.materials.new('g'); m.use_nodes=True; n=m.node_tree.nodes; n.clear()
    e=n.new('ShaderNodeEmission'); o=n.new('ShaderNodeOutputMaterial'); e.inputs[0].default_value=lin(col); e.inputs[1].default_value=s
    m.node_tree.links.new(e.outputs[0],o.inputs[0]); return m
def stone(a,b,moss=None,amt=.5,scale=1.,bump=.25,rough=.9,up=(0,0,1),attr=None,wear=None):
    """Mottled between a and b; moss gathers on faces turned `up`; attr: colours from a vertex attribute; wear: rubbed back to this."""
    m=bpy.data.materials.new('s'); m.use_nodes=True; t=m.node_tree; n=t.nodes; L=t.links.new
    p=n['Principled BSDF']; p.inputs['Roughness'].default_value=rough
    g=n.new('ShaderNodeNewGeometry')
    def noise(s,d=6,r=.6):
        x=n.new('ShaderNodeTexNoise'); x.inputs['Scale'].default_value=s*scale; x.inputs['Detail'].default_value=d; x.inputs['Roughness'].default_value=r
        L(g.outputs['Position'],x.inputs['Vector']); return x.outputs[0]
    def ramp(f,lo,hi):
        r=n.new('ShaderNodeMapRange'); r.interpolation_type='SMOOTHSTEP'; r.inputs[1].default_value=lo; r.inputs[2].default_value=hi; L(f,r.inputs[0]); return r.outputs[0]
    def mix(f,x,y):
        k=n.new('ShaderNodeMix'); k.data_type='RGBA'; L(f,k.inputs[0])
        for i,v in ((6,x),(7,y)):
            if isinstance(v,(tuple,list)): k.inputs[i].default_value=v
            else: L(v,k.inputs[i])
        return k.outputs[2]
    if attr:
        at=n.new('ShaderNodeVertexColor'); at.layer_name=attr; c=at.outputs[0]
    else: c=mix(ramp(noise(1.1),.35,.65),lin(a),lin(b))
    if wear: c=mix(ramp(noise(7,8,.7),.50,.66),c,lin(wear))
    if moss:
        d=n.new('ShaderNodeVectorMath'); d.operation='DOT_PRODUCT'; L(g.outputs['Normal'],d.inputs[0]); d.inputs[1].default_value=up
        q=n.new('ShaderNodeMath'); q.operation='MULTIPLY_ADD'; L(d.outputs['Value'],q.inputs[0]); q.inputs[1].default_value=.35; L(noise(1.7,8,.65),q.inputs[2])
        c=mix(ramp(q.outputs[0],1.0-amt,1.34-amt),c,mix(ramp(noise(9),.3,.7),lin(moss),tuple(x*.62 for x in lin(moss)[:3])+(1.,)))
    L(c,p.inputs['Base Color'])
    if bump:
        b_=n.new('ShaderNodeBump'); b_.inputs['Strength'].default_value=bump; b_.inputs['Distance'].default_value=.06; L(noise(6,10,.65),b_.inputs['Height']); L(b_.outputs[0],p.inputs['Normal'])
    return m
def obj(me,mat=None,name='o'):
    o=bpy.data.objects.new(name,me); bpy.context.collection.objects.link(o)
    if mat: me.materials.append(mat)
    return o
def prim(kind,mat,loc=(0,0,0),rot=(0,0,0),s=(1,1,1),smooth=True,bevel=0,**k):
    bm=bmesh.new()
    if kind=='ball': bmesh.ops.create_uvsphere(bm,u_segments=k.get('n',32),v_segments=k.get('n',32)//2,radius=1)
    elif kind=='cyl': bmesh.ops.create_cone(bm,cap_ends=k.get('cap',True),segments=k.get('n',32),radius1=1,radius2=k.get('top',1),depth=2)
    elif kind=='box': bmesh.ops.create_cube(bm,size=2)
    me=bpy.data.meshes.new(kind); bm.to_mesh(me); bm.free()
    if smooth and kind!='box': me.shade_smooth()
    o=obj(me,mat); o.location=loc; o.rotation_euler=rot; o.scale=s
    if bevel:
        me.transform(Matrix.Diagonal((*s,1))); o.scale=(1,1,1)
        b=o.modifiers.new('b','BEVEL'); b.width=bevel; b.segments=3; me.shade_smooth()
    return o
def limb(mat,a,b,r1,r2):
    a,b=Vector(a),Vector(b); d=b-a
    o=prim('cyl',mat,(a+b)/2,d.to_track_quat('Z','Y').to_euler(),(r1,r1,d.length/2),top=r2/r1,cap=False)
    return [o,prim('ball',mat,a,s=(r1,)*3),prim('ball',mat,b,s=(r2,)*3)]
def group(objs,M):
    e=bpy.data.objects.new('e',None); bpy.context.collection.objects.link(e)
    for o in objs: o.parent=e
    e.matrix_world=M; return e
def person(M,mats,step=.0,look=0.,arm=None):
    """Little person ~1 unit tall facing -Y. mats: skin hair top legs shoe eye"""
    k=mats; o=[]
    for s in (-1,1):
        f=s*step
        hip=(s*.085,0,.36); kn=(s*.09,-.16*f-.02*abs(step),.20); ft=(s*.09,-.30*f if f>0 else -.24*f,.05 if f>=0 else .09)
        o+=limb(k['legs'],hip,kn,.075,.062)+limb(k['legs'],kn,ft,.062,.055)
        o.append(prim('ball',k['shoe'],(ft[0],ft[1]-.035,ft[2]),s=(.066,.105,.055)))
        sh=(s*.135,0,.585); el=(s*.20,.11*f,.46); hd=(s*.19,.17*f-.05,.35)
        if isinstance(arm,dict): el,hd=arm.get(s,(el,hd))       # (both arms: side -> elbow, hand)
        elif arm and arm[0]==s: el,hd=arm[1],arm[2]
        o+=limb(k['top'],sh,el,.058,.052)+limb(k['top'],el,hd,.052,.046); o.append(prim('ball',k['skin'],hd,s=(.05,)*3))
    o.append(prim('ball',k['top'],(0,0,.49),s=(.165,.125,.185)))
    o.append(prim('ball',k['top'],(0,0,.39),s=(.155,.12,.10)))
    h=[prim('ball',k['skin'],(0,0,.80),s=(.215,.20,.20)),
       prim('ball',k['hair'],(0,.045,.835),s=(.236,.205,.212)),
       prim('ball',k['hair'],(0,.09,.75),s=(.215,.15,.19)),prim('ball',k['skin'],(0,-.205,.775),s=(.022,.022,.02))]
    for i in range(6):
        a=-.95+i*.38; h.append(prim('ball',k['hair'],(math.sin(a)*.185,-math.cos(a)*.165,.90-.012*(i%2)),(0,0,0),(.062,.055,.06)))
    for s in (-1,1): h.append(prim('ball',k['eye'],(s*.078,-.186,.79),s=(.021,.016,.030)))
    he=group(h,Matrix.Rotation(look,4,'Z')); o.append(he)
    return group(o,M)
def critter(kind,M,mats,action='trot',frame=3):
    """mats: region -> material, 'default' for the rest. Models face -Y."""
    with bpy.data.libraries.load(SRC+kind+'.blend') as (f,t): t.objects=['body','rig']; t.actions=list(f.actions)
    body,rig=t.objects; act=[a for a in t.actions if a.name.split('.')[0]==action][0]
    for o in (body,rig): bpy.context.collection.objects.link(o)
    rig.animation_data_create(); rig.animation_data.action=act
    try: rig.animation_data.action_slot=act.slots[0]
    except Exception as e: print('slot',e)
    bpy.context.scene.frame_set(frame); bpy.context.view_layer.update()
    ev=body.evaluated_get(bpy.context.evaluated_depsgraph_get()); me=bpy.data.meshes.new_from_object(ev)
    names=[m.name.split('.')[1] for m in body.data.materials]
    bpy.data.objects.remove(body); bpy.data.objects.remove(rig)
    for i,n in enumerate(names): me.materials[i]=mats.get(n,mats['default'])
    me.shade_smooth(); o=obj(me,None,kind); o.matrix_world=M; return o
def rope(mat,pts,rad):
    c=bpy.data.curves.new('r','CURVE'); c.dimensions='3D'; c.bevel_depth=1; c.bevel_resolution=4; c.use_fill_caps=True
    sp=c.splines.new('POLY'); sp.points.add(len(pts)-1)
    for q,p,r in zip(sp.points,pts,rad): q.co=(*p,1); q.radius=r
    sp.use_smooth=True; o=bpy.data.objects.new('rope',c); bpy.context.collection.objects.link(o); c.materials.append(mat); return o
def tm(loc,rz=0,s=1): return Matrix.Translation(loc)@Matrix.Rotation(rz,4,'Z')@Matrix.Scale(s,4)
def exr(path):
    """Render to a many-layered EXR and give its passes back as float arrays, the top row first."""
    s=bpy.context.scene; i=s.render.image_settings; s.render.film_transparent=True
    try: i.media_type='MULTI_LAYER_IMAGE'
    except Exception: pass
    i.file_format='OPEN_EXR_MULTILAYER'; i.color_depth='32'; i.exr_codec='ZIP'; s.render.filepath=path; bpy.ops.render.render(write_still=True)
    import OpenEXR; o={}
    with OpenEXR.File(path if path.endswith('.exr') else path+'.exr',separate_channels=True) as f:
        for p in f.parts:
            for n,c in p.channels.items(): o[n]=np.array(c.pixels)
    def get(k,ch): 
        q=[n for n in o if ('.'+k+'.') in '.'+n]; return np.stack([next(o[n] for n in q if n.endswith('.'+c)) for c in ch],-1)
    return get
E_=math.radians(47)              # how far the camera leans back from looking straight down
UP=Vector((0,math.cos(E_),math.sin(E_))); BACK=Vector((0,-math.sin(E_),math.cos(E_)))
def to_cam(n): return np.stack([n[...,0],n[...,1]*UP.y+n[...,2]*UP.z,n[...,1]*BACK.y+n[...,2]*BACK.z],-1)
