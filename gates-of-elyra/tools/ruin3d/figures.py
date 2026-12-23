"""You and your companion for the Ruin, drawn from 3D under its own camera: every pose from every side, once as colour and once as
which way each part faces, so the room's lights fall on them (docs/world-mediums-design.md). One look only: a prototype.

    python figures.py <out dir> [draft]"""
import sys, os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from lib import *
OUT=sys.argv[1]; FULL='draft' not in sys.argv; TEX=84 if FULL else 42
s=start(1,48 if FULL else 12); rng=random.Random(7); os.makedirs(OUT,exist_ok=True)
def cloth(c,c2,kind='WAVE',sc=26,st_=.6):
    m=stone(c,c2,scale=3,bump=0,rough=.9); t=m.node_tree; n=t.nodes; tc=n.new('ShaderNodeTexCoord'); w=n.new('ShaderNodeTexWave' if kind=='WAVE' else 'ShaderNodeTexNoise'); w.inputs['Scale'].default_value=sc; t.links.new(tc.outputs['Object'],w.inputs['Vector'])
    if kind=='WAVE': w.bands_direction='Z'; w.inputs['Distortion'].default_value=2.5
    b_=n.new('ShaderNodeBump'); b_.inputs['Strength'].default_value=st_; b_.inputs['Distance'].default_value=.02; t.links.new(w.outputs[1 if kind=='WAVE' else 0],b_.inputs['Height']); t.links.new(b_.outputs[0],n['Principled BSDF'].inputs['Normal'])
    p=n['Principled BSDF']; src=p.inputs['Base Color'].links[0].from_socket   # a little dark where parts meet
    ao=n.new('ShaderNodeAmbientOcclusion'); ao.inputs['Distance'].default_value=.12; r=n.new('ShaderNodeMapRange'); t.links.new(ao.outputs['AO'],r.inputs[0]); r.inputs[1].default_value=.3; r.inputs[3].default_value=.45
    v=n.new('ShaderNodeVectorMath'); v.operation='SCALE'; t.links.new(src,v.inputs[0]); t.links.new(r.outputs[0],v.inputs['Scale']); t.links.new(v.outputs[0],p.inputs['Base Color']); return m
eye=stone('120c0a','120c0a',bump=0,rough=.15); white=stone('ffffff','ffffff',bump=0)
ME={'skin':cloth('eab08e','e2a481','N',4,.05),'hair':cloth('7a4b2c','4c2c19','N',22,.9),'top':cloth('cf4a2c','a93620'),'legs':cloth('46658c','32496a','N',60,.4),'shoe':cloth('6a452c','452b1b','N',20,.4),'eye':eye}
hl=cloth('8a5632','55321d','N',30,.8); cheek=cloth('e08a70','e08a70','N',4,.05)
def ring(z,rx,ry,t,m):
    bpy.ops.mesh.primitive_torus_add(major_radius=1,minor_radius=t/rx,major_segments=40); o=bpy.context.object; o.scale=(rx,ry,rx); o.location=(0,0,z); o.data.materials.append(m); o.data.shade_smooth(); return o
def seg(a,b,l1,l2,fwd=1):  # where a knee or elbow goes, between a and b
    a,b=Vector(a),Vector(b); d=b-a; L=min(d.length,l1+l2-1e-4); x=(l1*l1-l2*l2+L*L)/(2*L); h=math.sqrt(max(l1*l1-x*x,0)); u=d.normalized(); q=Vector((0,-fwd,0)); q=(q-u*q.dot(u)).normalized(); return a+u*x+q*h
def me(M,ph):
    """ph: how far through a stride (0..1), or None: standing."""
    o=[]; k=ME; w=0 if ph is None else 1; T=0 if ph is None else ph*2*math.pi; bob=.018*w*abs(math.sin(T))-.012*w
    for s_ in (-1,1):
        t=T+(0 if s_>0 else math.pi); y=-.17*math.cos(t)*w; z=.055+.095*max(0,math.sin(t+math.pi))*w if w else .055     # planted going back, lifted coming forward
        y=.17*math.cos(t)*w; z=.055+.10*max(0,-math.sin(t))*w
        hip=(s_*.082,0,.36+bob); ft=(s_*.088,y,z); kn=seg(hip,ft,.165,.155)
        o+=limb(k['legs'],hip,kn,.076,.064)+limb(k['legs'],kn,ft,.064,.056); o.append(prim('ball',k['shoe'],(ft[0],ft[1]-.035,ft[2]-.005),(.5*max(0,-math.sin(t))*w,0,0),(.066,.105,.056)))
        sw=-.15*math.cos(t)*w; sh=(s_*.140,0,.590+bob); hd=(s_*.195,sw-.035,.345+bob+.05*abs(sw)*2); el=seg(sh,hd,.135,.125,-1)
        o+=limb(k['top'],sh,el,.058,.052)+limb(k['top'],el,hd,.052,.047); o.append(prim('ball',k['skin'],Vector(hd)+Vector((0,0,-.015)),s=(.048,)*3))
    h=[prim('ball',k['top'],(0,0,.49),s=(.165,.125,.185)),prim('ball',k['top'],(0,0,.39),s=(.155,.12,.10)),ring(.655,.115,.10,.036,k['top']),ring(.33,.152,.118,.028,k['top']),ring(.372,.158,.124,.020,k['shoe']),
       prim('ball',k['skin'],(0,0,.80),s=(.215,.20,.20)),prim('ball',k['hair'],(0,.045,.835),s=(.236,.205,.212)),prim('ball',k['hair'],(0,.09,.75),s=(.215,.15,.19)),prim('ball',k['skin'],(0,-.205,.765),s=(.022,.022,.02))]
    for i in range(6): a=-.95+i*.38; h.append(prim('ball',k['hair'],(math.sin(a)*.185,-math.cos(a)*.155,.925-.010*(i%2)),s=(.062,.055,.055)))
    for s_ in (-1,1): h+=[prim('ball',eye,(s_*.078,-.186,.785),s=(.023,.017,.034)),prim('ball',white,(s_*.078+.008,-.203,.798),s=(.007,.005,.008),n=8),prim('ball',cheek,(s_*.125,-.160,.735),s=(.036,.016,.022))]
    q=random.Random(3)
    for i in range(60):
        a=q.uniform(-math.pi,math.pi); e=q.uniform(.1,1.0); c=Vector((0,.03,.83)); d=Vector((math.sin(a)*math.sin(e*1.45),math.cos(a)*math.sin(e*1.45),math.cos(e*1.45)))
        if d.y<-.40 and d.z<.50: continue
        p=c+Vector((d.x*.232,d.y*.208,d.z*.212)); g=(Vector((0,0,-1))+d*d.z).normalized(); h.append(rope(hl,[p-g*.05,p+d*.012,p+g*.07,p+g*.13-d*.004],[.012,.034,.028,.003]))
    up=group(h,Matrix.Translation((0,0,bob))); return group(o+[up],M)
fur=lambda c,d:cloth(c,d,'N',34,1.0)
FM={'default':fur('d9682c','b04c1d'),'cream':fur('efe0c2','d3bd95'),'sock':fur('43261c','2a1610'),'saddle':fur('ab4c20','82361a'),'eyes':eye,'nose':eye,'brush':fur('d26226','ab481b')}
X=Vector((1,0,0)); DIRS=(0,45,90,135,180)          # facing you, round by the right, to facing away; the left is these mirrored
def sheet(name,cw,ch,foot,scale,poses,make,lean):
    """lean: degrees tipped back toward the camera, so a face isn't all hair from up here. poses: what make() takes, one a column. A cell is cw x ch units; the figure stands `foot` units up from its bottom."""
    for o in list(bpy.data.objects): bpy.data.objects.remove(o)
    nx,ny=len(poses),len(DIRS)
    for j,d in enumerate(DIRS):
        for i,p in enumerate(poses):
            c=X*((i+.5)*cw-nx*cw/2)+UP*(ny*ch/2-(j+1)*ch+foot); make(Matrix.Translation(c)@Matrix.Rotation(math.radians(-lean),4,'X')@Matrix.Rotation(math.radians(d),4,'Z')@Matrix.Scale(scale,4),p)
    s.render.resolution_x,s.render.resolution_y=round(nx*cw*TEX),round(ny*ch*TEX); s.cycles.use_denoising=False; s.cycles.max_bounces=0
    vl=bpy.context.view_layer; vl.use_pass_normal=vl.use_pass_diffuse_color=True; cam(BACK*60,(E_,0,0),ortho=max(nx*cw,ny*ch)); g=exr(OUT+'/f')
    np.savez_compressed(f'{OUT}/{name}.npz',albedo=g('Diffuse Color','RGB').astype('f'),normal=to_cam(g('Normal','XYZ')).astype('f'),alpha=g('Combined','A')[...,0].astype('f')); print('SHEET',name,s.render.resolution_x,s.render.resolution_y,flush=True)
if 'fox' not in sys.argv: sheet('you',1.5,2.0,.5,1.3,[None]+[i/8 for i in range(8)],me,20)
if 'you' not in sys.argv: sheet('fox',2.0,1.6,.62,1.32,[('idle',1+2*i) for i in range(8)]+[('trot',i) for i in range(8)],lambda M,p:critter('fox',M,FM,*p),14)
