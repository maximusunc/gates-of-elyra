"""Bakes the new Bazaar's scene (scene.py) as layers the game stacks: the ground (with the houses round about), then for each terrace the
insides of its shops and their fronts, then each thing that stands about and is walked round. For each: its flat colours, normals and depth,
and the light on it by day (the sun) and by evening (the lamps). ink.py makes the pictures. Usage: python bake.py <work dir> <layer> ..."""
import sys,os
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from kit import *
import layout as P
from layout import S,SY,SZ,VIEW
OUT=sys.argv[1]; WANT=sys.argv[2:]; bpy.ops.wm.open_mainfile(filepath=os.path.join(OUT,'scene.blend')); s=bpy.context.scene; s.render.use_persistent_data=True; s.render.threads_mode='FIXED'; s.render.threads=int(os.environ.get('T','4'))
def span(o): return [o.matrix_world@Vector(c) for c in o.bound_box]
s.view_settings.view_transform='Standard'; s.cycles.use_denoising=False; s.cycles.max_bounces=0; s.cycles.diffuse_bounces=0
vl=bpy.context.view_layer; vl.use_pass_normal=vl.use_pass_diffuse_color=vl.use_pass_z=vl.use_pass_diffuse_direct=vl.use_pass_emit=True; bpy.context.view_layer.update()
def rect_of(layer):
    if layer=='ground': return tuple(VIEW)
    q=[(v.x*S,-v.y*SY-v.z*SZ) for o in bpy.data.objects if o.get('layer')==layer for v in span(o)]; x0,y0=[math.floor(min(p[i] for p in q))-2 for i in(0,1)]; x1,y1=[math.ceil(max(p[i] for p in q))+2 for i in(0,1)]
    x0,y0,x1,y1=max(x0,VIEW[0]),max(y0,VIEW[1]),min(x1,VIEW[0]+VIEW[2]),min(y1,VIEW[1]+VIEW[3])
    if layer.startswith('back'): y1=min(y1,P.px(int(layer[5:]),0,2.4)[1])
    return (x0,y0,math.ceil((x1-x0)/2)*2,math.ceil((y1-y0)/2)*2)
def shoot(layer):
    TX=3 if layer=='ground' else 4; x,y,w,h_=rect_of(layer); mx,my=x+w/2,y+h_/2; out={}
    for o in bpy.data.objects:
        if o.type in('MESH','CURVE','FONT'): o.visible_camera=o.get('layer')==layer
    up=Vector((0,math.sin(EL),math.cos(EL))); fw=Vector((0,-math.cos(EL),math.sin(EL))); c=cam(Vector((mx/S,0,0))+up*(-my/S)+fw*80,(math.pi/2-EL,0,0),ortho=max(w,h_)/S); c.data.clip_end=300
    s.render.resolution_x=round(w*TX); s.render.resolution_y=round(h_*TX); s.render.resolution_percentage=100; s.cycles.samples=int(os.environ.get('Q','14'))
    for look in('day','eve'):
        for o in bpy.data.objects:
            if o.type=='LIGHT': o.hide_render=o['look']!=look
        get=exr(os.path.join(OUT,'_%s_%s'%(layer,look))); out[look]=get('Diffuse Direct','RGB').mean(-1).astype('f')
        if look=='day': out.update(col=get('Diffuse Color','RGB').astype('f'),n=get('Normal','XYZ').astype('f'),emit=get('Emission','RGB').astype('f'),z=get('Depth','Z')[...,0].astype('f'),a=get('Combined','A')[...,0].astype('f'))
        os.remove(os.path.join(OUT,'_%s_%s.exr'%(layer,look)))
    np.savez(os.path.join(OUT,layer+'.npz'),rect=[x,y,w,h_],tx=TX,**out); print('LAYER',layer,x,y,w,h_,flush=True)
for l in WANT: shoot(l)
