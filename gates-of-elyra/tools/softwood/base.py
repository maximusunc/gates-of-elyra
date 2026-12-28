"""The set for Dozewood's Hollow Fire: camera, lights, where things stand, and the shared tools for making soft things."""
import bpy, bmesh, math, sys, os, random, json, time
import numpy as np
from mathutils import Vector, Matrix, noise as MN
REPO=os.path.join(os.path.dirname(os.path.abspath(__file__)),'../../../'); sys.path.insert(0,REPO+'gates-of-elyra/tools/ruin3d')
import lib as R
from lib import lin
T0=time.time(); say=lambda *a:print(*a,round(time.time()-T0),flush=True)
OUT=sys.argv[1]; W=int(sys.argv[2]) if len(sys.argv)>2 else 640; SPP=int(sys.argv[3]) if len(sys.argv)>3 else 24
CROP=[float(x) for x in sys.argv[4].split(',')] if len(sys.argv)>4 else [268,772,430]   # middle (game px), width
PX=32.; PHI=math.radians(43); LS,LC=math.sin(PHI),math.cos(PHI); X0,Y0=250,782
UP=Vector((0,LS,LC)); BACK=Vector((0,-LC,LS))
at=lambda x,y,z=0:Vector(((x-X0)/PX,-(y-Y0)/PX/LS,z))
s=R.start(1,SPP); s.render.resolution_x=W; s.render.resolution_y=round(W*9/16); s.view_settings.view_transform='AgX'; s.view_settings.look='AgX - Medium High Contrast'
s.cycles.max_bounces=5; s.cycles.diffuse_bounces=3; s.cycles.transparent_max_bounces=6; s.cycles_curves.shape='RIBBONS'
VW=CROP[2]/PX; VC=at(CROP[0],CROP[1]); R.cam(VC+BACK*40,(math.pi/2-PHI,0,0),ortho=VW)
rng=random.Random(5); nr=np.random.default_rng(5)
def link(o): bpy.context.collection.objects.link(o); return o
def mesh(v,f,mat=None,smooth=True):
    me=bpy.data.meshes.new('m'); me.from_pydata([tuple(p) for p in v],[],[tuple(q) for q in f]); me.update()
    if smooth: me.shade_smooth()
    o=link(bpy.data.objects.new('m',me))
    if mat: me.materials.append(mat)
    return o
def hexf(c): return np.array(lin(c)[:3])
# ---- cloth-like materials. rgb: linear colour
def soft(col,sheen=.5,trans=.0,glow=0,bump=None,rough=1.,vary=.10,pat=None,attr=False):
    m=bpy.data.materials.new('soft'); m.use_nodes=True; t=m.node_tree; n=t.nodes; L=t.links.new; p=n['Principled BSDF']; p.inputs['Roughness'].default_value=rough
    c=lin(col) if isinstance(col,str) else (*col,1); m['rgb']=list(c[:3])
    p.inputs['Sheen Weight'].default_value=sheen; p.inputs['Sheen Roughness'].default_value=.6; p.inputs['Sheen Tint'].default_value=tuple(min(1,.5+.5*x**.5) for x in c[:3])+(1,); p.inputs['Specular IOR Level'].default_value=.12
    x=n.new('ShaderNodeTexNoise'); g=n.new('ShaderNodeNewGeometry'); x.inputs['Scale'].default_value=1.6; x.inputs['Detail'].default_value=6; L(g.outputs['Position'],x.inputs['Vector'])
    r=n.new('ShaderNodeMapRange'); L(x.outputs[0],r.inputs[0]); r.inputs[1].default_value=.3; r.inputs[2].default_value=.7; r.inputs[3].default_value=1-vary*1.6; r.inputs[4].default_value=1+vary
    base=n.new('ShaderNodeRGB'); base.outputs[0].default_value=c; src=base.outputs[0]
    if attr: a=n.new('ShaderNodeAttribute'); a.attribute_name='col'; src=a.outputs['Color']      # (each point's own colour)
    if pat:
        a=n.new('ShaderNodeAttribute'); a.attribute_name='rest'; src=pat(n,L,a.outputs['Vector'],src)
    v=n.new('ShaderNodeVectorMath'); v.operation='SCALE'; L(src,v.inputs[0]); L(r.outputs[0],v.inputs['Scale']); L(v.outputs[0],p.inputs['Base Color'])
    if glow: L(v.outputs[0],p.inputs['Emission Color']); p.inputs['Emission Strength'].default_value=glow
    if trans: p.inputs['Subsurface Weight'].default_value=trans; p.inputs['Subsurface Radius'].default_value=(.25,.16,.10); p.inputs['Subsurface Scale'].default_value=.5
    if bump:
        sc,st=bump; q=n.new('ShaderNodeTexNoise'); q.inputs['Scale'].default_value=sc; q.inputs['Detail'].default_value=4; L(g.outputs['Position'],q.inputs['Vector']); b=n.new('ShaderNodeBump'); b.inputs['Strength'].default_value=st; b.inputs['Distance'].default_value=.03; L(q.outputs[0],b.inputs['Height']); L(b.outputs[0],p.inputs['Normal'])
    return m
MATS={}
def M(col,**k):
    q=(col,tuple(sorted(k.items(),key=str)) if not k.get('pat') else id(k['pat']))
    if q not in MATS: MATS[q]=soft(col,**k)
    return MATS[q]
def bead(col='0c0a10'):
    m=bpy.data.materials.new('bead'); m.use_nodes=True; p=m.node_tree.nodes['Principled BSDF']; p.inputs['Base Color'].default_value=lin(col); p.inputs['Roughness'].default_value=.12; p.inputs['Coat Weight'].default_value=.6; return m
# ---- threads and yarn: gathered up and made as one object a material
TUBES={}
def tube(mat,pts,r,r2=None):
    TUBES.setdefault(mat,[]).append(([tuple(p) for p in pts],[r+(r2-r)*i/(len(pts)-1) for i in range(len(pts))] if r2 is not None else ([r]*len(pts) if not hasattr(r,'__len__') else list(r))))
def tubes():
    for m,L in TUBES.items():
        c=bpy.data.curves.new('t','CURVE'); c.dimensions='3D'; c.bevel_depth=1; c.bevel_resolution=2; c.use_fill_caps=True; c.materials.append(m)
        for pts,rad in L:
            sp=c.splines.new('POLY'); sp.points.add(len(pts)-1); sp.points.foreach_set('co',np.array([(*p,1) for p in pts],'f').ravel()); sp.points.foreach_set('radius',np.array(rad,'f')); sp.use_smooth=True
        link(bpy.data.objects.new('t',c))
def frame(pts):
    """A side and an up at each point of a path."""
    P=np.array([tuple(p) for p in pts],float); d=np.gradient(P,axis=0); d/=np.linalg.norm(d,axis=1,keepdims=True)+1e-9; ref=np.array([.31,.17,.93]) if abs(d[:,2]).mean()<.8 else np.array([.95,.2,.1])
    a=np.cross(d,ref); a/=np.linalg.norm(a,axis=1,keepdims=True)+1e-9; return P,d,a,np.cross(d,a)
def smooth(pts,n):
    P=np.array([tuple(p) for p in pts],float); t=np.linspace(0,len(P)-1,n); i=np.clip(t.astype(int),0,len(P)-2); u=(t-i)[:,None]; g=lambda k:P[np.clip(i+k,0,len(P)-1)]
    return .5*((2*g(0))+(-g(-1)+g(1))*u+(2*g(-1)-5*g(0)+4*g(1)-g(2))*u*u+(-g(-1)+3*g(0)-3*g(1)+g(2))*u**3)
def yarn(mat,pts,r,plies=3,turn=5.,r2=None):
    """Twisted yarn along a path; turn: twists a unit."""
    ln=sum((Vector(b)-Vector(a)).length for a,b in zip(pts,pts[1:])); n=max(6,int(ln*turn*7)); P,d,a,b=frame(smooth(pts,n)); t=np.linspace(0,ln*turn*2*math.pi,n); k=np.linspace(1,(r2 or r)/r,n)
    for j in range(plies): f=t+j*2*math.pi/plies; tube(mat,P+(a*np.cos(f)[:,None]+b*np.sin(f)[:,None])*(r*.52*k)[:,None],list(r*.56*k))
# ---- wool: fine fibres growing from the surface of whatever asked for them
WOOL=[]
def wool(o,dens=1500,length=.10,rad=.0036,lift=.35,curl=.5,jit=.16,fleck=None,cap=400000): WOOL.append((o,dens,length,rad,lift,curl,jit,fleck,cap)); return o
def seen(P,m=.4):
    q=P-np.array(VC); u=q[:,0]; v=q@np.array(UP); return (abs(u)<VW/2+m)&(abs(v)<VW*9/32+m)
def fibres():
    dg=bpy.context.evaluated_depsgraph_get(); allp=[]; allr=[]; allc=[]; allq=[]; K=5; bk=np.array(BACK)
    for o,dens,length,rad,lift,curl,jit,fleck,cap in WOOL:
        c_=np.array(o.matrix_world.translation); R_=max(o.dimensions)
        if not seen(c_[None],.5+R_)[0]: continue
        e=o.evaluated_get(dg); me=e.to_mesh(); me.calc_loop_triangles(); nt=len(me.loop_triangles)
        if not nt: continue
        co=np.empty(len(me.vertices)*3,'f'); me.vertices.foreach_get('co',co); no=np.empty_like(co); me.vertices.foreach_get('normal',no); co=co.reshape(-1,3); no=no.reshape(-1,3)
        mw=np.array(o.matrix_world); co=co@mw[:3,:3].T+mw[:3,3]; no=no@np.linalg.inv(mw[:3,:3]); no/=np.linalg.norm(no,axis=1,keepdims=True)+1e-9
        tr=np.empty(nt*3,'i'); me.loop_triangles.foreach_get('vertices',tr); tr=tr.reshape(-1,3); mi=np.empty(nt,'i'); me.loop_triangles.foreach_get('material_index',mi)
        a,b,c=co[tr[:,0]],co[tr[:,1]],co[tr[:,2]]; fn=np.cross(b-a,c-a); ar=np.linalg.norm(fn,axis=1)/2; ok=seen((a+b+c)/3)&((no[tr].mean(1)@bk)>-.35); ar=ar*ok; tot=ar.sum()
        n=int(min(tot*dens,cap)); 
        if n<1: continue
        k=nr.choice(nt,n,p=ar/tot); u,v=nr.random((2,n)); w=u+v>1; u[w],v[w]=1-u[w],1-v[w]; bc=np.stack([1-u-v,u,v],1)[...,None]
        P=(co[tr[k]]*bc).sum(1); N=(no[tr[k]]*bc).sum(1); N/=np.linalg.norm(N,axis=1,keepdims=True)+1e-9
        cols=np.array([list(m['rgb']) if m and 'rgb' in m else [.5]*3 for m in [q.material for q in o.material_slots]] or [[.5]*3]); C=cols[np.clip(mi[k],0,len(cols)-1)]*(1+jit*nr.normal(size=(n,1)))+jit*.25*C_(cols,mi,k)*nr.normal(size=(n,3))
        if 'col' in me.attributes: q=np.empty(len(me.vertices)*4,'f'); me.attributes['col'].data.foreach_get('color',q); C=(q.reshape(-1,4)[tr[k]][...,:3]*bc).sum(1)*(1+jit*nr.normal(size=(n,1)))
        if any(m_ and 'part' in m_ for m_ in [q.material for q in o.material_slots]): Q_=np.array([list(m_.material.get('part',(0,0,0))) for m_ in o.material_slots])[mi[k]]
        else: Q_=np.zeros((n,3))
        allq.append(Q_)
        if fleck: q=nr.random(n)<fleck[1]; C[q]=hexf(fleck[0])
        T=nr.normal(size=(n,3)); T-=N*(T*N).sum(1,keepdims=True); T/=np.linalg.norm(T,axis=1,keepdims=True)+1e-9; B=np.cross(N,T)
        ln=(length*nr.uniform(.45,1.2,n))[:,None]; lf=np.clip(nr.normal(lift,.10+.12*(nr.random(n)<.12),n),.02,1.3)[:,None]; cu=(curl*nr.normal(size=n))[:,None]; pts=np.empty((n,K,3)); t=np.linspace(0,1,K)
        for i,q in enumerate(t): pts[:,i]=P-N*.012+ln*(T*q*(1-.35*lf)+N*lf*q*(1-.45*q)+B*cu*q*q)
        allp.append(pts); allr.append(np.repeat((rad*nr.uniform(.6,1.3,n))[:,None],K,1)*np.linspace(1,.45,K)); allc.append(np.clip(C,.001,1.)); e.to_mesh_clear()
    P=np.concatenate(allp); r=np.concatenate(allr); C=np.concatenate(allc); n=len(P); say('FIBRES',n)
    h=bpy.data.hair_curves.new('wool'); h.add_curves([K]*n); h.attributes['position'].data.foreach_set('vector',P.astype('f').ravel())
    (h.attributes.get('radius') or h.attributes.new('radius','FLOAT','POINT')).data.foreach_set('value',r.astype('f').ravel()); h.attributes.new('col','FLOAT_COLOR','CURVE').data.foreach_set('color',np.concatenate([C,np.ones((n,1))],1).astype('f').ravel())
    h.attributes.new('part','FLOAT_COLOR','CURVE').data.foreach_set('color',np.concatenate([np.concatenate(allq),np.ones((n,1))],1).astype('f').ravel())
    m=bpy.data.materials.new('wool'); m.use_nodes=True; t=m.node_tree; a=t.nodes.new('ShaderNodeAttribute'); a.attribute_name='col'; p=t.nodes['Principled BSDF']; t.links.new(a.outputs['Color'],p.inputs['Base Color']); p.inputs['Roughness'].default_value=.9; p.inputs['Specular IOR Level'].default_value=.1; p.inputs['Sheen Weight'].default_value=.25
    h.materials.append(m); link(bpy.data.objects.new('wool',h))
def C_(cols,mi,k): return cols[np.clip(mi[k],0,len(cols)-1)].mean(1,keepdims=True)
# ---- shapes
def ball(mat,c,r,sq=(1,1,1),lump=.10,seed=None,sub=4,f=1.3):
    """A hand-rolled ball: never quite round."""
    seed=rng.random()*99 if seed is None else seed; bm=bmesh.new(); bmesh.ops.create_icosphere(bm,subdivisions=sub,radius=1); v0=Vector((seed,seed*1.7,-seed))
    for v in bm.verts: d=v.co.normalized(); q=MN.fractal(d*f+v0,.9,2.,3); v.co=Vector((d.x*sq[0],d.y*sq[1],d.z*sq[2]))*r*(1+lump*q)
    me=bpy.data.meshes.new('b'); bm.to_mesh(me); bm.free(); me.shade_smooth(); me.materials.append(mat); o=link(bpy.data.objects.new('b',me)); o.location=c; return o
def outline(fn,n=90): return [Vector((*fn(2*math.pi*i/n),0)) for i in range(n)]
def blob2(r,seed,wob=.22,n=90,sx=1,sy=1):
    f=[(rng.random()*6.28,wob*rng.uniform(.5,1)/k) for k in (2,3,4,5)]
    return [Vector((math.cos(a)*q*sx,math.sin(a)*q*sy,0)) for a in [2*math.pi*i/n for i in range(n)] for q in [r*(1+sum(w*math.sin(k*a+p) for k,(p,w) in zip((2,3,4,5),f)))]]
def sheet(mat,pts,M_=Matrix(),thick=.05,bev=.022):
    """A shape cut from felt: pts flat, then placed by M_."""
    c=bpy.data.curves.new('c','CURVE'); c.dimensions='2D'; c.fill_mode='BOTH'; c.extrude=max(.001,thick/2-bev); c.bevel_depth=bev; c.bevel_resolution=2; sp=c.splines.new('POLY'); sp.points.add(len(pts)-1); sp.points.foreach_set('co',np.array([(p[0],p[1],0,1) for p in pts],'f').ravel()); sp.use_cyclic_u=True
    o=link(bpy.data.objects.new('c',c)); o.matrix_world=M_; bpy.context.view_layer.update(); me=bpy.data.meshes.new_from_object(o.evaluated_get(bpy.context.evaluated_depsgraph_get())); bpy.data.objects.remove(o); me.materials.clear(); me.materials.append(mat); me.shade_smooth()
    o=link(bpy.data.objects.new('s',me)); o.matrix_world=M_; bpy.context.view_layer.update(); return o
def blanket(mat,pts,M_=Matrix(),step=.2,ln=.12,z=.03,r=.011):
    """Blanket stitch along the edge of a cut shape."""
    P=[M_@Vector((p[0],p[1],z)) for p in pts]; n=len(P); c=sum(P,Vector())/n; acc=0; last=None
    tube(mat,[p+(M_.to_3x3()@Vector((0,0,1)))*.004 for p in P]+[P[0]],r*.9)
    for i in range(n):
        a,b=P[i],P[(i+1)%n]; acc+=(b-a).length
        if acc>=step:
            acc=0; d=(b-a).normalized(); nrm=(M_.to_3x3()@Vector((0,0,1))).normalized(); inn=nrm.cross(d); inn=inn if inn.dot(c-a)>0 or True else -inn; q=a+inn*ln*rng.uniform(.85,1.15)+d*rng.uniform(-.02,.02)
            tube(mat,[a-nrm*.03,a+nrm*.012,(a+q)/2+nrm*.016,q+nrm*.004],r)
def turn(ax,deg): return Matrix.Rotation(math.radians(deg),4,ax)
def put(v,*rot):
    m=Matrix.Translation(v)
    for ax,d in rot: m=m@turn(ax,d)
    return m
# ---- light: a lilac dusk, and the fire
def light_set(fire=1.,sky=1.,key=1.):
    R.world('b3aae0',.62*sky)
    R.light((-9,3,12),'d9d2ff',1650*key,3.5,'AREA',rot=(math.radians(-12),math.radians(-38),0))
    f=at(250,784); R.light(tuple(f+Vector((0,-.15,.75))),'ff9a45',190*fire,.28); R.light(tuple(f+Vector((0,-.9,1.1))),'ffb066',80*fire,.3)
def done(name): 
    s.render.filepath=OUT+'/'+name; s.render.image_settings.media_type='IMAGE'; s.render.image_settings.file_format='PNG'; bpy.context.view_layer.update(); say('READY'); bpy.ops.render.render(write_still=True); say('DONE',name)
SPEC=json.load(open(REPO+'server/priv/world_seeds/dozewood.json'))
