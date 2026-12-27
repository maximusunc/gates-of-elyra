"""What the Vale's pictures are built from (Blender's own Python module, bpy): earth, bark, leaves, moss, stone, planks. The scene's units
are the game's: one is 17.6 px across the ground, and we look down at it at 36 degrees, so 10.35 px up the screen."""
import sys, math, random, os
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, os.path.join(HERE, '../ruin3d'))
from lib import *
from mathutils import noise as nz
os.environ.setdefault('T', '1')
EL = math.radians(36); PXU = 17.6; PYU = PXU * math.sin(EL); PZU = PXU * math.cos(EL)      # px a unit: across, away from us, up
TX = 3                                                                                    # texels a px
KIND = dict(ground=1, path=2, water=3, leaf=4, trunk=5, stone=6, plant=7, figure=8, flower=9, portal=10, wood=11, grass=12, glow=13, cloth=14, moss=15)
PAL = dict(trunk='7a5a46', bark='d9cfc0', stone='84837a', stone2='96938a', moss='86a04e', fern='6f9a4a', wood='8f6846')
G1 = ['2f5a34','3f7038','5a8a40','7fa64a','a3bd5a']; G2 = ['3f6a3a','5c8a42','86a84c','b0bf5c','d0cc72']; G3 = ['7a8a4a','b0a850','d8bf62','ecd68a']
G4 = ['24503a','2f6142','42794a','5c9055','7ea661']; GM_ = ['34613a','4b7c40','699648','8bad52','abc062']; BL = ['e2b4b4','f0ccc8','f8e0da','fff4ec']
_m = {}; N = np.random.default_rng(0); rg = random.Random(0)
def fresh(seed, samples=16):
    """An empty scene, and the dice thrown afresh (so changing one thing never changes another)."""
    s = start(1, samples); _m.clear(); N.bit_generator.state = np.random.default_rng(seed).bit_generator.state; rg.seed(seed)
    s.cycles.max_bounces = 5; s.cycles.transmission_bounces = 3; s.view_settings.view_transform = 'Standard'; return s
def H(x, y): return 0.
P_ = lambda c: PAL.get(c, c)
def mat(col,kind='wool',emit=0):
    col=P_(col); k=(col,kind,emit)
    if k in _m: return _m[k]
    m=bpy.data.materials.new(col); m.use_nodes=True; t=m.node_tree; n=t.nodes; L=t.links.new; p=n['Principled BSDF']; p.inputs['Base Color'].default_value=lin(col); p.inputs['Roughness'].default_value=.95; m['hex']=col; m['kind']=kind
    if emit: p.inputs['Emission Color'].default_value=lin(col); p.inputs['Emission Strength'].default_value=emit
    g=n.new('ShaderNodeNewGeometry')
    def noise(sc,d=4): x=n.new('ShaderNodeTexNoise'); x.inputs['Scale'].default_value=sc; x.inputs['Detail'].default_value=d; L(g.outputs['Position'],x.inputs['Vector']); return x.outputs[0]
    if kind=='glass': p.inputs['Roughness'].default_value=.12; _m[k]=m; return m
    r=n.new('ShaderNodeMapRange'); L(noise(2.2,6),r.inputs[0]); [setattr(r.inputs[i+1],'default_value',v) for i,v in enumerate((.3,.7,.7,1.25))]
    v=n.new('ShaderNodeVectorMath'); v.operation='SCALE'; v.inputs[0].default_value=lin(col)[:3]; L(r.outputs[0],v.inputs['Scale']); L(v.outputs[0],p.inputs['Base Color'])
    b=n.new('ShaderNodeBump'); b.inputs['Strength'].default_value=.5; b.inputs['Distance'].default_value=.05; L(noise(9,5),b.inputs['Height']); L(b.outputs[0],p.inputs['Normal'])
    _m[k]=m; return m
def tag(o,kind,*_):
    for q in (o if isinstance(o,(list,tuple)) else [o]): q.pass_index=KIND[kind]
    return o
def cushion(x,y,z,r,sq):
    """Moss: a low cushion of very small leaves."""
    n=int(90+5200*r*r); u=N.normal(size=(n,3)); u[:,2]=np.abs(u[:,2])*1.1-.25; u/=np.linalg.norm(u,axis=1,keepdims=True); leaves(np.array([x,y,z])+u*np.array(sq)*r*N.uniform(.86,1.12,(n,1)),u+[0,0,.4],['5f7f3e','7a9848','93ad56','a9bf66'],.030,'moss',.7)
def ball(c,x,y,z,r,sq=(1,1,1),kind='plant',n=24,w=1.,emit=0):
    if c=='moss': return cushion(x,y,z,r,sq)
    return tag(prim('ball',mat(c,emit=emit),(x,y,z),s=(r*sq[0],r*sq[1],r*sq[2]),n=n),kind,w)
def box(c,x,y,z,w,d,h,rot=(0,0,0),b=.03,kind='stone',wool=1.): return tag(prim('box',mat(c),(x,y,z+h/2),rot,(w/2,d/2,h/2),bevel=b),kind,wool,.04)
def cyl(c,x,y,z,r,h,top=1,rot=(0,0,0),kind='wood',n=24): return tag(prim('cyl',mat(c),(x,y,z+h/2),rot,(r,r,h/2),top=top,n=n),kind)
def lump(o,amt,sc,seed):   # knock a round thing out of true
    me=o.data; me.transform(Matrix.Diagonal((*o.scale,1))); o.scale=(1,1,1)
    for v in me.vertices: v.co+=v.co.normalized()*amt*nz.noise(v.co*sc+Vector((seed*7.3,seed*3.1,0)))
    return o
def leafmat(h,tr=.55):
    k=('leaf',h)
    if k in _m: return _m[k]
    m=bpy.data.materials.new(h); m.use_nodes=True; t=m.node_tree; n=t.nodes; n.clear(); d,r,x,o=n.new('ShaderNodeBsdfDiffuse'),n.new('ShaderNodeBsdfTranslucent'),n.new('ShaderNodeMixShader'),n.new('ShaderNodeOutputMaterial'); d.inputs[0].default_value=lin(h); r.inputs[0].default_value=lin(h); x.inputs[0].default_value=tr
    t.links.new(d.outputs[0],x.inputs[1]); t.links.new(r.outputs[0],x.inputs[2]); t.links.new(x.outputs[0],o.inputs[0]); _m[k]=m; return m
def leaves(P,nn,cols,size,kind='leaf',w=.42):
    n=len(P); nn=nn+N.normal(size=(n,3))*.5; nn/=np.linalg.norm(nn,axis=1,keepdims=True); t=np.cross(nn,N.normal(size=(n,3))); t/=np.linalg.norm(t,axis=1,keepdims=True)+1e-6; b=np.cross(nn,t); s_=size*N.uniform(.65,1.35,(n,1))
    v=np.stack([P-t*s_,P-t*s_*.2+b*s_*w,P+t*s_*.5+b*s_*w*.8,P+t*s_*1.1,P+t*s_*.5-b*s_*w*.8,P-t*s_*.2-b*s_*w],1).reshape(-1,3); me=bpy.data.meshes.new('l'); me.from_pydata(v.tolist(),[],np.arange(6*n).reshape(-1,6).tolist()); [me.materials.append(leafmat(c)) for c in cols]; me.polygons.foreach_set('material_index',N.integers(0,len(cols),n)); me.update(); return tag(obj(me),kind,0)
def crown(x,y,z,R_,cols,size=.10,dens=1.,flat=.62,seed=0,clumps=34):
    r=np.random.default_rng(seed+50); PP=[];NN=[]
    for i in range(clumps):
        d=r.normal(size=3); d/=np.linalg.norm(d); d[2]=d[2]*.8+.12; k=r.uniform(.45,.95); c=np.array([x,y,z])+d*np.array([R_,R_*.85,R_*flat])*k; q=R_*r.uniform(.24,.38); n=int(620*dens*(q/size/10)**2*8/ (1)); u=r.normal(size=(n,3)); u/=np.linalg.norm(u,axis=1,keepdims=True); PP.append(c+u*np.array([1,1,.72])*q*r.uniform(.72,1.05,(n,1))); NN.append(u*.8+d*.4)
    P,nn=np.concatenate(PP),np.concatenate(NN); hi=(P[:,2]-z)/(R_*flat)+N.normal(size=len(P))*.25; k=len(cols)//2; leaves(P[hi<.1],nn[hi<.1],cols[:k+1],size); leaves(P[hi>=.1],nn[hi>=.1],cols[k:],size)
def trunk(x,y,r,h,c='trunk',lean=0,roots=7):
    z=H(x,y)-.1; pts=[(x+lean*t*t+.06*math.sin(t*5+x),y,z+h*t) for t in np.linspace(0,1,9)]; tag(rope(mat(c),pts,[r*(1.25-.55*t if t>.12 else 1.6-3*t) for t in np.linspace(0,1,9)]),'trunk')
    for i in range(roots):
        a=i*6.28/roots+rg.uniform(-.3,.3); L_=r*rg.uniform(1.7,2.7); q=[(x+math.cos(a)*L_*t,y+math.sin(a)*L_*t,H(x+math.cos(a)*L_*t,y+math.sin(a)*L_*t)+.55*r*(1-t)**2-.02) for t in np.linspace(.2,1,6)]; tag(rope(mat(c),q,[r*(.50-.42*t) for t in np.linspace(0,1,6)]),'trunk')
    for i in range(int(26*r/.4)):
        a=rg.uniform(-3.0,-.1); q=z+.1+abs(rg.gauss(0,.3))*h*.42
        if r>.8 and abs(a+1.5)<.62: continue
        ball('moss',x+math.cos(a)*r*1.12*(1+.5*max(0,.5-(q-z))),y+math.sin(a)*r*1.12*(1+.5*max(0,.5-(q-z))),q,rg.uniform(.08,.17),(1.2,.5,1.0),'plant',10)
def turn2(m,x,y,z,prof,bend=0,n=16):
    bm=bmesh.new(); rows=[[bm.verts.new((r*math.cos(a*2*math.pi/n)+bend*math.sin(zz*6),r*math.sin(a*2*math.pi/n),zz)) for a in range(n)] for r,zz in prof]
    for a,b in zip(rows,rows[1:]):
        for i in range(n): bm.faces.new((a[i],a[(i+1)%n],b[(i+1)%n],b[i]))
    me=bpy.data.meshes.new('t'); bm.to_mesh(me); bm.free(); me.shade_smooth(); o=obj(me,m); o.location=(x,y,z); return o
def seat(x,y,rz,cush=None,l=1.25,r=.25):
    z=H(x,y)+r*.8; M=Matrix.Translation((x,y,z))@Matrix.Rotation(rz,4,'Z')@Matrix.Rotation(math.pi/2,4,'Y'); o=prim('cyl',mat('trunk')); o.matrix_world=M@Matrix.Diagonal((r,r,l/2,1)); tag(o,'wood'); [tag((lambda e:(setattr(e,'matrix_world',M@Matrix.Translation((0,0,q*l/2))@Matrix.Diagonal((r*.86,r*.86,.02,1))),e)[1])(prim('cyl',mat('dcb888'))),'wood') for q in(-1,1)]
    for i in range(5): ball('moss',x+rg.uniform(-.4,.4)*math.cos(rz),y+rg.uniform(-.4,.4)*math.sin(rz)+.1,z+r*.8,rg.uniform(.08,.14),(1.4,1,.5),'plant',10)
    if cush: o=prim('box',mat(cush),(x,y-.04,z+r+.02),(0,.04,rz),(.36,.24,.07),bevel=.06); tag(o,'cloth')
def fibres(P,D_,ln,r,cols,kind):
    n=len(P); k=N.integers(0,len(cols),n)
    for j,c in enumerate(cols):
        q=k==j; m=int(q.sum()); 
        if not m: continue
        a,d,l=P[q],D_[q],ln[q][:,None]; h=bpy.data.hair_curves.new('g'); h.add_curves([4]*m); u=np.array([0,0,1.]); h.attributes['position'].data.foreach_set('vector',np.stack([a,a+u*l*.45+d*l*.12,a+u*l*.8+d*l*.40,a+u*l*.95+d*l*.85],1).ravel().astype('f')); h.attributes.new('radius','FLOAT','POINT').data.foreach_set('value',np.tile([r,r*.9,r*.6,r*.1],m).astype('f')); o=bpy.data.objects.new('g',h); bpy.context.collection.objects.link(o); h.materials.append(leafmat(c,.4)); o.pass_index=KIND[kind]
def fern(x,y,h):
    z=H(x,y); PP=[]
    for a in np.linspace(0,6.28,9)[:-1]+rg.random():
        for t in np.linspace(.12,1,15):
            c_=np.array([x+math.cos(a)*t*h*.85,y+math.sin(a)*t*h*.7,z+h*math.sin(t*2.35)*.78]); s_=np.array([-math.sin(a),math.cos(a),0])*h*.20*(1-t*.85); PP+=[c_+s_*k for k in(-.85,-.45,0,.45,.85)]
    P=np.array(PP); leaves(P,np.tile([0,0,1.],(len(P),1)),['4f7f3e','6a9a48','8ab058'],.055*h/.6,'plant',.45)
def drift(cx,cy,n,sp,col,r=.068,h=.24,c2='f3d070',sy=.8):
    PP=[]
    for i in range(n): x,y=cx+rg.gauss(0,sp),cy+rg.gauss(0,sp*sy); z=h*rg.uniform(.7,1.3); PP+=[(x+r*math.cos(k*1.257),y-.3*r+r*.7*math.sin(k*1.257),z+r*.5*math.sin(k*1.257)) for k in range(5)]; ball(c2,x,y-r*.6,z+.015,r*.42,kind='flower',n=6)
    P=np.array(PP); leaves(P,np.tile([0,-.6,.8],(len(P),1)),[col],r*.75,'flower',.7)
def tufts(P,ln,cols=('557a38','6b9042','86a64e','a4ba60'),r=.012,sw=1.,kind='grass'): P=np.asarray(P,float); fibres(P,N.normal(size=(len(P),3))*np.array([1,1,.1])*sw,np.asarray(ln,float),r,list(cols),kind)
def bark(x,y,r,h,n,c):
    for i in range(n):
        a=rg.uniform(-3.1,-.05); z0=rg.uniform(.2,h*.75); L_=rg.uniform(.4,1.1); q=[]
        for t in np.linspace(0,1,7): zz=z0+L_*t; T_=min(1,zz/4.6); rr=r*(1.25-.55*T_ if T_>.12 else 1.6-3*T_)*1.0; b=a+.07*math.sin(t*6+i); q.append((x+math.cos(b)*rr,y+math.sin(b)*rr,H(x,y)-.1+zz))
        if r>.8 and abs(q[0][0]-x-.1)<.72 and z0<1.5: continue
        tag(rope(mat(c[i%len(c)]),q,[.045*r/.9*math.sin(math.pi*(.08+.84*t))+.004 for t in np.linspace(0,1,7)]),'trunk')
