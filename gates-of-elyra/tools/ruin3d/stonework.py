"""What the Ruin's halls are built of: stone with a history, hewn blocks, turned pillars, leaves, and the figures cut in the walls
(docs/world-mediums-design.md, "The Ruin, painted by light"). halls.py and wood.py put them together."""
import sys, os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from lib import *
from scipy import ndimage as nd
from mathutils import noise as N
FULL='draft' not in sys.argv; s=start(1,20 if FULL else 12); s.cycles.debug_use_spatial_splits=False; rng=random.Random(7); nr=np.random.default_rng(5)
def rich(a,b,moss,amt=.5,scale=1.,bump=.5,rough=.85,attr=None,wet=None,crack=.0,metal=0,dirt=.72):
    """Stone with a history: mottled, pitted, cracked, dark in its crevices, pale on its worn edges, moss where moss would sit."""
    m=stone(a,b,moss,amt,scale,0,rough,attr=attr); t=m.node_tree; n=t.nodes; L=t.links.new; p=n['Principled BSDF']; p.inputs['Metallic'].default_value=metal
    src=p.inputs['Base Color'].links[0].from_socket; g=n.new('ShaderNodeNewGeometry')
    ao=n.new('ShaderNodeAmbientOcclusion'); ao.inputs['Distance'].default_value=.35; ao.samples=6
    r=n.new('ShaderNodeMapRange'); L(ao.outputs['AO'],r.inputs[0]); r.inputs[1].default_value=.25; r.inputs[2].default_value=.95; r.inputs[3].default_value=1-dirt; r.inputs[4].default_value=1.
    e=n.new('ShaderNodeMapRange'); L(g.outputs['Pointiness'],e.inputs[0]); e.inputs[1].default_value=.51; e.inputs[2].default_value=.60; e.inputs[3].default_value=1.; e.inputs[4].default_value=1.55
    k=n.new('ShaderNodeMath'); k.operation='MULTIPLY'; L(r.outputs[0],k.inputs[0]); L(e.outputs[0],k.inputs[1])
    v=n.new('ShaderNodeVectorMath'); v.operation='SCALE'; L(src,v.inputs[0]); L(k.outputs[0],v.inputs['Scale']); L(v.outputs[0],p.inputs['Base Color'])
    def nz(s_,d=8,q=.65):
        x=n.new('ShaderNodeTexNoise'); x.inputs['Scale'].default_value=s_*scale; x.inputs['Detail'].default_value=d; x.inputs['Roughness'].default_value=q; L(g.outputs['Position'],x.inputs['Vector']); return x.outputs[0]
    h=nz(5,10,.68)
    if crack:
        w=n.new('ShaderNodeVectorMath'); w.operation='MULTIPLY_ADD'; x=n.new('ShaderNodeTexNoise'); x.inputs['Scale'].default_value=2.2; L(g.outputs['Position'],x.inputs['Vector']); L(x.outputs[1],w.inputs[0]); w.inputs[1].default_value=(.7,)*3; L(g.outputs['Position'],w.inputs[2])
        c=n.new('ShaderNodeTexVoronoi'); c.feature='DISTANCE_TO_EDGE'; c.inputs['Scale'].default_value=.75*scale; L(w.outputs[0],c.inputs['Vector'])
        cr=n.new('ShaderNodeMapRange'); L(c.outputs['Distance'],cr.inputs[0]); cr.inputs[1].default_value=0; cr.inputs[2].default_value=.022; cr.inputs[3].default_value=-crack; cr.inputs[4].default_value=0
        ad=n.new('ShaderNodeMath'); L(h,ad.inputs[0]); L(cr.outputs[0],ad.inputs[1]); h=ad.outputs[0]
    b_=n.new('ShaderNodeBump'); b_.inputs['Strength'].default_value=bump; b_.inputs['Distance'].default_value=.07; L(h,b_.inputs['Height']); L(b_.outputs[0],p.inputs['Normal'])
    if wet:
        at=n.new('ShaderNodeVertexColor'); at.layer_name=wet; q=n.new('ShaderNodeMapRange'); L(at.outputs[0],q.inputs[0]); q.inputs[3].default_value=rough; q.inputs[4].default_value=.07; L(q.outputs[0],p.inputs['Roughness'])
        q=n.new('ShaderNodeMapRange'); L(at.outputs[0],q.inputs[0]); q.inputs[3].default_value=bump; q.inputs[4].default_value=.0; L(q.outputs[0],b_.inputs['Strength'])
    return m
ST=rich('76857a','4f5d55','62734f',.54,scale=.9,crack=.5); DK=rich('5a6961','3b4842','596a49',.56,scale=.9,crack=.4); PA=rich('93a093','6b786d','6b7a55',.46,scale=1.2,crack=.35)
# ---- mesh helpers
def np_mesh(v,q,mat,smooth=True):
    me=bpy.data.meshes.new('m'); v=np.asarray(v,'f'); q=np.asarray(q,'i'); k=q.shape[1]
    me.vertices.add(len(v)); me.vertices.foreach_set('co',v.ravel()); me.loops.add(q.size); me.loops.foreach_set('vertex_index',q.ravel()); me.polygons.add(len(q)); me.polygons.foreach_set('loop_start',np.arange(0,q.size,k,dtype='i'))
    me.update(calc_edges=True)
    if smooth: me.shade_smooth()
    return obj(me,mat)
def hewn(c,hs,mat,rot=(0,0,0),seed=None,chip=.05,n=None):
    """A block cut by hand: soft worn corners, a face that isn't flat, bites out of its edges."""
    seed=rng.random()*99 if seed is None else seed; n=n or max(5,min(16,int(max(hs)*13)))
    bm=bmesh.new(); bmesh.ops.create_cube(bm,size=2); bmesh.ops.subdivide_edges(bm,edges=bm.edges[:],cuts=n,use_grid_fill=True)
    r=.055+.05*min(hs); M=Matrix.Translation(c)@Euler(rot).to_matrix().to_4x4()
    for v in bm.verts:
        p=Vector((v.co.x*hs[0],v.co.y*hs[1],v.co.z*hs[2])); q=Vector([max(-h+r,min(h-r,x)) for x,h in zip(p,hs)]); d=p-q
        if d.length>1e-6:
            e=N.noise(p*3.1+Vector((seed,0,0))); bite=max(0,N.noise(p*1.7+Vector((0,seed,0)))-.18)*(1.6 if d.length>r*1.05 else .25)
            p=q+d.normalized()*(r*(1+.35*e))-d.normalized()*bite*chip*5
        v.co=M@p
    me=bpy.data.meshes.new('h'); bm.to_mesh(me); bm.free(); me.shade_smooth(); return obj(me,mat)
def lathe(c,H,rad,mat,nz=120,na=96,M=None):
    z=np.linspace(0,1,nz); a=np.linspace(0,2*np.pi,na,endpoint=False); A,Z=np.meshgrid(a,z); r=rad(Z,A)
    v=np.stack([r*np.cos(A),r*np.sin(A),Z*H],-1).reshape(-1,3)
    if M is not None: v=v@np.array(M.to_3x3()).T
    v=v+np.array(c); i=np.arange(nz*na).reshape(nz,na); j=np.roll(i,-1,1); q=np.stack([i[:-1],j[:-1],j[1:],i[1:]],-1).reshape(-1,4)
    return np_mesh(v,q,mat)
LEAF=np.array([(0,0,0),(.16,.30,.05),(.42,.36,.03),(.62,.20,.05),(1,0,-.06),(.62,-.20,.05),(.42,-.36,.03),(.16,-.30,.05),(.45,0,-.05)])
def leaves(items,mat,thin=1.):   # items: (pos, along, normal, size); one mesh
    V=[];Q=[]
    for k,(p,d,nn,sz) in enumerate(items):
        d=Vector(d).normalized(); nn=Vector(nn); sd=nn.cross(d).normalized(); nn=d.cross(sd)
        B=np.array([d,sd,nn]); V.append(LEAF*(sz,sz*thin,sz)@B+np.array(p)); o=k*9; Q+=[(o+8,o+a,o+b) for a,b in ((0,1),(1,2),(2,3),(3,4),(4,5),(5,6),(6,7),(7,0))]
    return np_mesh(np.concatenate(V),Q,mat)
def leafmat(a,b,rough=.45):
    m=stone(a,b,scale=5,bump=0,rough=rough); m.node_tree.nodes['Principled BSDF'].inputs['Subsurface Weight'].default_value=.08; return m
IV=leafmat('4f8a35','25511f'); FE=leafmat('6a9c3c','356325',.6); DRY=leafmat('b0602a','6e3a1c',.7); BARK=rich('5d5140','352d23','34492a',.35,scale=3,bump=.9)
ss=lambda a,b,x:(lambda t:t*t*(3-2*t))(np.clip((x-a)/(b-a),0,1))
def courses(x0,x1,z0,z1,y,d,mat,hmin=.42,hmax=.62):
    z=z0
    while z<z1-.02:
        hh=min(rng.uniform(hmin,hmax),z1-z); x=x0-rng.random()*.5
        while x<x1-.02:
            w=rng.uniform(.6,1.25); a,b=max(x,x0),min(x+w,x1)
            if b-a>.12: hewn(((a+b)/2,y+rng.uniform(-.05,.05),z+hh/2),((b-a)/2-.012,d,hh/2-.012),mat)
            x+=w
        z+=hh
def keeper(x,y,z,k,face,seed):
    def rad(t,a):
        r=np.interp(t,[0,.03,.10,.45,.66,.76,.84,.90,1],[.27,.30,.27,.215,.195,.225,.215,.15,.09])
        fold=np.sin(a*9+np.sin(t*5+seed)*1.2+seed)*.5+np.sin(a*5-t*3+seed)*.5; return r+.034*fold*np.clip(1.05-t*1.15,0,1)
    M=tm((x,y,z),face,k); q=[lathe((0,0,0),.80,rad,PA,nz=90,na=140)]
    q+=[prim('ball',PA,(0,.03,.90),s=(.205,.205,.225)),prim('ball',PA,(0,.10,.80),s=(.20,.15,.16)),prim('ball',PA,(0,-.120,.845),s=(.095,.085,.115)),prim('ball',PA,(0,-.205,.840),s=(.017,.026,.038)),prim('ball',DK,(-.036,-.190,.868),s=(.017,.012,.012)),prim('ball',DK,(.036,-.190,.868),s=(.017,.012,.012)),prim('ball',DK,(0,-.197,.792),s=(.026,.010,.006))]
    # a deep cowl, drawn forward over the face, its edge worn
    HD=Matrix.Rotation(math.radians(104),4,'X')@Matrix.Diagonal((.92,1.12,1,1))
    q.append(lathe((0,.19,.93),.40,lambda t,a:.225*np.sqrt(np.clip(1-(1-np.minimum(t*1.35,1))**2,0,1))-.050*np.clip((t-.72)/.28,0,1)**1.5+.010*np.sin(a*3+seed)*t,PA,nz=60,na=90,M=HD))
    for s_ in (-1,1): q+=limb(PA,(s_*.215,.0,.64),(s_*.225,-.12,.50),.075,.085)+limb(PA,(s_*.225,-.12,.50),(s_*.075,-.285,.50),.085,.062); q.append(prim('ball',PA,(s_*.045,-.325,.505),s=(.045,.05,.035)))
    q.append(lathe((0,-.35,.52),.075,lambda t,a:.05+.055*np.sqrt(t)-.10*(t>.97),PA,nz=24,na=40)); return group(q,M)
def pillar(x,y,H_=3.35,seed=0,bite=.0):
    def rad(z,a):
        fl_=.022*np.abs(np.sin(a*9))**.6; r=.40-.05*z+0*a; body=ss(.09,.11,z)*ss(.86,.84,z); r=r-fl_*body*1.9+.0
        for c,w,q in ((.055,.03,.10),(.10,.012,.05),(.865,.012,.05)): r+=q*np.exp(-((z-c)/w)**4)
        up=np.clip((z-.88)/.12,0,1); r+=up**1.5*.17+(.05*np.abs(np.cos(a*4))**.5*np.exp(-((up-.55)/.32)**2)+.035*np.abs(np.cos(a*4+.78))**.5*np.exp(-((up-.25)/.2)**2))*(z>.88)
        nn=np.vectorize(lambda q,t:N.noise((math.cos(t)*1.3+seed*7,math.sin(t)*1.3,q*3.6*1.3)))(z[::2,::2],a[::2,::2]); nn=nd.zoom(nn,2,order=1)
        return r-np.clip(nn-.30+bite,0,1)*.42*ss(0,.05,z)+.012*nn
    lathe((x,y,.30),H_,rad,ST,nz=200,na=180); hewn((x,y,.14),(.66,.66,.22),PA); hewn((x,y,H_+.44),(.70,.70,.17),PA,chip=.10)
def ivy(it,p,d,n,nrm=(0,-1,0),sz=.2,wob_=.28):
    p=Vector(p); d=Vector(d); nn=Vector(nrm); pts=[p.copy()]
    for i in range(n):
        d=(d+Vector((rng.gauss(0,wob_),0,rng.gauss(-.05,wob_*.5)))).normalized(); p=p+d*.13; pts.append(p.copy())
        for _ in range(2): it.append((p+nn*rng.uniform(.02,.12)+Vector((rng.gauss(0,.08),0,rng.gauss(0,.06))),Vector((rng.gauss(0,.8),0,-1)),nn+Vector((rng.gauss(0,.4),0,rng.uniform(0,.9))),sz*rng.uniform(.6,1.25)))
    rope(BARK,pts,[.018]*len(pts))
