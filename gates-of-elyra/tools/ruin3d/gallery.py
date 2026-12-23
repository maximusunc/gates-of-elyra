"""The Ruin's Gallery, baked for light that moves (docs/world-mediums-design.md, "The Ruin, painted by light").

    python gallery.py <out dir> [draft]      then  python pack.py <out dir>

What a stone IS (its colour, which way it faces, how high it stands, where it is wet) goes in one set of pictures, and what each LIGHT
does goes in another, one grey layer to a light, so the game can flicker, light or put out each by itself. See ruin_light/."""
import sys, os, json; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from lib import *
from scipy import ndimage as nd
import time; T0=time.time()
from mathutils import noise as N
OUT=sys.argv[1]; FULL='draft' not in sys.argv; os.makedirs(OUT,exist_ok=True)
s=start(1,20 if FULL else 12); rng=random.Random(7); nr=np.random.default_rng(5)
UX,UV=26.,16.; TEX=84 if FULL else 28          # units across and up the picture; texels a unit (28 game px, 3 texels each)
s.cycles.debug_use_spatial_splits=False; s.render.resolution_x=int(UX*TEX); s.render.resolution_y=int(UV*TEX)
CROP=[float(q) for a in sys.argv if a.startswith('crop=') for q in a[5:].split(',')]      # to look closely at a part: crop=left,top,right,bottom (0..1)
if CROP: r_=s.render; r_.use_border=r_.use_crop_to_border=True; r_.border_min_x,r_.border_max_y,r_.border_max_x,r_.border_min_y=CROP[0],1-CROP[1],CROP[2],1-CROP[3]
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
def leaves(items,mat):   # items: (pos, along, normal, size); one mesh
    V=[];Q=[]
    for k,(p,d,nn,sz) in enumerate(items):
        d=Vector(d).normalized(); nn=Vector(nn); sd=nn.cross(d).normalized(); nn=d.cross(sd)
        B=np.array([d,sd,nn]); V.append(LEAF*sz@B+np.array(p)); o=k*9; Q+=[(o+8,o+a,o+b) for a,b in ((0,1),(1,2),(2,3),(3,4),(4,5),(5,6),(6,7),(7,0))]
    return np_mesh(np.concatenate(V),Q,mat)
def leafmat(a,b,rough=.45):
    m=stone(a,b,scale=5,bump=0,rough=rough); m.node_tree.nodes['Principled BSDF'].inputs['Subsurface Weight'].default_value=.08; return m
IV=leafmat('4f8a35','25511f'); FE=leafmat('6a9c3c','356325',.6); DRY=leafmat('b0602a','6e3a1c',.7); BARK=rich('5d5140','352d23','34492a',.35,scale=3,bump=.9)
# ---- the floor: courses of worn slabs, a great cut wheel, standing water, grit and moss in the joints
W,H=27.,23.; nx,ny=(1900,1620) if FULL else (1100,936); X,Y=np.meshgrid(np.linspace(-W/2,W/2,nx),np.linspace(H/2-2,-H/2-2,ny)); px=W/nx
def fbm(f,o,seed,g=.55):
    r=np.random.default_rng(seed); t=np.zeros((ny,nx)); a=1
    for i in range(o):
        n=max(2,int(f*2**i)); q=r.random((n+3,int(n*W/H)+3)); t+=a*(nd.zoom(q,(ny/(n+1),nx/(q.shape[1]-2)),order=3)[:ny,:nx]-.5); a*=g
    return t/t.std()
ss=lambda a,b,x:(lambda t:t*t*(3-2*t))(np.clip((x-a)/(b-a),0,1))
n1,n2,wob=fbm(4,7,1),fbm(16,6,2),fbm(8,4,3); XX,YY=X+wob*.035,Y+np.roll(wob,200,1)*.04
gap=np.full((ny,nx),9.); idx=np.zeros((ny,nx),int); P=[]; yy=-14.
while yy<11:
    hh=rng.choice((.62,.85,1.15,1.5,1.7))*rng.uniform(.92,1.08); xx=-15.+rng.random()
    while xx<14.5:
        ww=rng.choice((.7,1.1,1.6,2.3,2.9))*rng.uniform(.9,1.1); i0,i1=np.searchsorted(X[0],(xx-.6,xx+ww+.6)); j0,j1=np.searchsorted(-Y[:,0],(-yy-hh-.6,-yy+.6)); w_=(slice(j0,j1),slice(i0,i1)); U,V=XX[w_],YY[w_]      # (only the part of the floor near this slab)
        q=(U>=xx)&(U<xx+ww)&(V>=yy)&(V<yy+hh); a,b=np.abs(U-xx-ww/2)-ww/2,np.abs(V-yy-hh/2)-hh/2; rc=.10
        sd=np.hypot(np.maximum(a+rc,0),np.maximum(b+rc,0))+np.minimum(np.maximum(a+rc,b+rc),0)-rc
        gap[w_]=np.where(q,-sd,gap[w_]); idx[w_]=np.where(q,len(P),idx[w_]); P.append((xx+ww/2,yy+hh/2)); xx+=ww
    yy+=hh
P=np.array(P); T=nr.uniform(-1,1,(len(P),5))
h=ss(0,.09,gap+n2*.012)*.10+T[idx,0]*.022+T[idx,1]*.030*(X-P[idx,0])+T[idx,2]*.034*(Y-P[idx,1])+n1*.010+n2*.0045
br=(T[idx,3]>.62); h-=br*np.exp(-(np.abs((X-P[idx,0])*.8+(Y-P[idx,1])*T[idx,4]*1.4+wob*.09)/.016))*.06     # some slabs have cracked right across
cx,cy=.9,-3.1; r_=np.hypot(X-cx,Y-cy); th=np.arctan2(Y-cy,X-cx); keep=ss(-1.5,-.4,n1+.4)
for rr,w,dp in ((3.6,.045,.06),(3.42,.025,.045),(1.9,.035,.055),(.42,.03,.05)): h-=keep*dp*np.exp(-((r_-rr)/w)**2)
for k in range(12):
    a=2*math.pi*k/12; u=(X-cx)*math.cos(a)+(Y-cy)*math.sin(a); v=-(X-cx)*math.sin(a)+(Y-cy)*math.cos(a); e=((u-1.12)/.60)**2+(v/.19)**2; h+=keep*(.045*np.sqrt(np.clip(1-e,0,1))-.045*np.exp(-((e-1.12)/.2)**2)-.03*np.exp(-(v/.018)**2)*(e<.8))
for k in range(26):
    a=2*math.pi*k/26; q=np.hypot(X-cx-(2.68+.17*(-1)**k)*math.cos(a),Y-cy-(2.68+.17*(-1)**k)*math.sin(a)); h-=keep*.055*np.exp(-(q/.10)**4)
    for d in (-.35,0,.35): q=np.hypot(X-cx-(2.86+.17*(-1)**k)*math.cos(a+d*.13),Y-cy-(2.86+.17*(-1)**k)*math.sin(a+d*.13)); h-=keep*.04*np.exp(-(q/.035)**4)
low=nd.gaussian_filter(fbm(3,3,21),3); level=.045+.075*ss(.35,1.3,low); level[low<.30]=-9; wet=ss(-.004,.006,level-h); h=np.maximum(h,level)
grit=ss(.5,1.6,fbm(5,6,31)); mossm=np.clip(ss(.07,.0,gap)*ss(-.6,.6,fbm(6,5,9))+ss(.9,1.9,fbm(4,7,12)),0,1)*(1-wet)*.8
h+=mossm*(.02+.016*np.abs(n2))*.9
tone=(1+T[idx,1]*.13)[...,None]; col=np.stack([.168+.022*n1+.02*n2,.212+.022*n1+.02*n2,.190+.018*n1+.018*n2],-1)*tone
col=col*(1-ss(.05,.0,gap)[...,None]*.75); col=col*(1-.35*grit[...,None])+np.array([.10,.085,.06])*.35*grit[...,None]
g_=np.stack([.066+.022*n2,.118+.032*n2,.042+.01*n2],-1); col=col*(1-mossm[...,None])+g_*mossm[...,None]; col=col*(1-.62*wet[...,None]); col=np.clip(col,.006,1)
i=np.arange(nx*ny).reshape(ny,nx); fl=np_mesh(np.stack([X,Y,h-.06],-1).reshape(-1,3),np.stack([i[:-1,:-1],i[1:,:-1],i[1:,1:],i[:-1,1:]],-1).reshape(-1,4),None)
for nm,d in (('col',col),('wet',np.repeat(wet[...,None],3,2))): fl.data.color_attributes.new(nm,'FLOAT_COLOR','POINT').data.foreach_set('color',np.concatenate([d,np.ones((ny,nx,1))],-1).astype('f').ravel())
fl.data.materials.append(rich('000000','000000',None,attr='col',wet='wet',scale=1.5,bump=.35,rough=.7,dirt=.5))
hz=lambda x,y: float(h[min(max(int((H/2-2-y)/px),0),ny-1),min(max(int((x+W/2)/px),0),nx-1)])-.06
# loose stones, fallen leaves, small ferns
def pebbles(cx_,cy_,sx,sy,n,lo=.03,hi=.12):
    for _ in range(n):
        x,y,q=rng.gauss(cx_,sx),rng.gauss(cy_,sy),rng.uniform(lo,hi)*rng.random()**.5; hewn((x,y,hz(x,y)+q*.35),(q,q*rng.uniform(.6,1),q*.6),rng.choice((ST,DK,PA)),(rng.random(),rng.random(),rng.random()*6),n=3)
pebbles(-6.2,2.2,1.8,.9,75,.05,.17); pebbles(9.2,-3.1,1.0,.6,26); pebbles(-4.2,-7.9,1.1,.7,26,.04,.13); pebbles(7.2,-7.9,1.2,.7,30,.04,.14); pebbles(0,-2,8,4,40,.02,.07)
it=[]
for _ in range(150):
    x,y=(rng.gauss(-2.8,2.4),rng.gauss(-1.2,1.7)) if rng.random()<.7 else (rng.uniform(-10,11),rng.uniform(-7,4)); a=rng.random()*6.28; it.append(((x,y,hz(x,y)+.03),(math.cos(a),math.sin(a),rng.uniform(-.1,.3)),(rng.gauss(0,.3),rng.gauss(0,.3),1),rng.uniform(.09,.17)))
leaves(it,DRY)
def fern(x,y,z=None,k=9,L=.75):
    it=[]; z=hz(x,y) if z is None else z
    for j in range(k):
        a=j*6.28/k+rng.uniform(-.3,.3); l=L*rng.uniform(.7,1.1); up=rng.uniform(.75,1.2)
        for q in range(2,17):
            t=q/16; rr=l*t*.8; p=Vector((x+math.cos(a)*rr,y+math.sin(a)*rr,z+l*(up*t-.95*t*t))); d=Vector((math.cos(a),math.sin(a),up-1.9*t)).normalized(); sd=Vector((-math.sin(a),math.cos(a),0))
            for s_ in (-1,1): it.append((p,sd*s_+d*.45,sd.cross(d)*-1 if False else Vector((0,0,1)),.24*l*(1-t)**.7+.02))
    leaves(it,FE)
for x,y,k in ((-9.9,-1.6,11),(-9.4,-5.4,10),(-8.6,3.6,10),(-3.0,4.1,8),(2.5,4.3,9),(7.9,.0,8),(10.6,-3.9,11),(-5.5,-.5,7),(1.8,-.35,6),(10.7,3.6,9),(-4.4,-6.3,9),(-9.8,-9.6,11),(9.9,-9.9,10),(2.4,-10.3,9),(-6.0,-8.4,8)): fern(x,y,k=k)
# ---- the back wall, course on course, with three deep bays
WY=5.4; bays=(-7.0,-1.8,3.4,8.6)
hewn((0,WY+2.6,3),(17,.2,4),DK,n=4,chip=0)
def courses(x0,x1,z0,z1,y,d,mat,hmin=.42,hmax=.62):
    z=z0
    while z<z1-.02:
        hh=min(rng.uniform(hmin,hmax),z1-z); x=x0-rng.random()*.5
        while x<x1-.02:
            w=rng.uniform(.6,1.25); a,b=max(x,x0),min(x+w,x1)
            if b-a>.12: hewn(((a+b)/2,y+rng.uniform(-.05,.05),z+hh/2),((b-a)/2-.012,d,hh/2-.012),mat)
            x+=w
        z+=hh
for k,x in enumerate((-9.6,-4.4,.8,6.0,11.2)):
    courses(x-.78,x+.78,.42,5.6,WY+.45,.75,ST); 
    for q in (-.62,0,.62): hewn((x+q,WY+.32,.2),(.32,1.0,.24),PA)
    # a carved tile let into each buttress: a paw or a hand in a ring
    hewn((x,WY-.36,2.05),(.46,.10,.46),PA,chip=.02); bpy.ops.mesh.primitive_torus_add(major_radius=.33,minor_radius=.035,location=(x,WY-.47,2.05),rotation=(math.pi/2,0,0)); bpy.context.object.data.materials.append(PA); bpy.context.object.data.shade_smooth()
    if k%2: prim('ball',PA,(x,WY-.46,1.97),s=(.11,.05,.09)); [prim('ball',PA,(x+.12*math.sin(a),WY-.46,2.0+.17*math.cos(a)),s=(.036,.04,.05)) for a in (-.95,-.32,.32,.95)]
    else: prim('ball',PA,(x,WY-.46,1.95),s=(.085,.05,.09)); [limb(PA,(x+.07*math.sin(a),WY-.47,2.0),(x+.20*math.sin(a),WY-.47,2.0+.20*math.cos(a)),.024,.018) for a in (-1.2,-.4,-.05,.3,.62)]
for x in bays:
    courses(x-1.9,x+1.9,0,5.4,WY+1.95,.35,DK)
    for k in range(11):
        a=math.pi*(k+.0)/10; hewn((x+math.cos(a)*1.98,WY+.42,2.75+math.sin(a)*1.55),(.28,.78,.40),PA if k==5 else ST,(0,math.pi/2-a,0))
    hewn((x,WY+.75,.14),(1.75,.95,.20),PA); hewn((x,WY+1.05,.42),(1.35,.62,.16),PA)
    courses(x-1.9,x+1.9,4.65,5.6,WY+.5,.7,ST)
sm={k:PA for k in ('skin','hair','top','legs','shoe','eye')}
FL=[];LT=[]
def candles(x,y,z,n,p):
    for i in range(n):
        q=x+(i-(n-1)/2)*.2+rng.uniform(-.04,.04); l=rng.uniform(.08,.22); prim('cyl',stone('d8c79c','b09a6a',bump=0),(q,y,z+l/2),s=(.045,.045,l/2),n=12); FL.append([q,y,z+l+.03,.055,len(LT)])
    LT.append(((x,y-.18,z+.38),p,.08))
# the three keepers with their beasts, one gone but its beast still waiting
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
keeper(-7.5,WY+.72,.55,1.62,math.radians(10),1); critter('wolf',tm((-6.15,WY+.75,.55),math.radians(28),1.75),{'default':PA},'idle',1)
keeper(-2.3,WY+.72,.55,1.62,math.radians(6),2); critter('fox',tm((-.95,WY+.75,.55),math.radians(30),1.75),{'default':PA},'idle',1)
critter('wolf',tm((4.1,WY+.8,.55),math.radians(-35),1.85),{'default':PA},'idle',6)
for q in range(3): hewn((2.4+q*.36,WY+1.0+.1*q,.68),(.22,.24,.12+.05*(q==0)),PA,(0,.1*q,q))
keeper(8.1,WY+.72,.55,1.62,math.radians(4),4); critter('cat',tm((9.4,WY+.75,.55),math.radians(25),1.6),{'default':PA},'idle',1)
for x,n in ((-6.9,4),(-1.75,5),(3.5,3),(8.7,4)): candles(x,WY-.02,.36,n,34)
# ---- left wall with its door
courses(-11.6-1.4,-11.0,0,3.4,1.5,2.2,DK)
for y in (-14.1,-11.8,-9.5,-7.2,-4.9,-2.6,-.3,2.,4.3): hewn((-12.0,y,1.2),(1.1,1.12,1.6),DK); hewn((-11.9,y+.4,2.95),(1.3,1.1,.24),ST)
# ---- pillars: fluted, ringed, bitten, a carved band of leaves under each cap
def pillar(x,y,H_=3.35,seed=0,bite=.0):
    def rad(z,a):
        fl_=.022*np.abs(np.sin(a*9))**.6; r=.40-.05*z+0*a; body=ss(.09,.11,z)*ss(.86,.84,z); r=r-fl_*body*1.9+.0
        for c,w,q in ((.055,.03,.10),(.10,.012,.05),(.865,.012,.05)): r+=q*np.exp(-((z-c)/w)**4)
        up=np.clip((z-.88)/.12,0,1); r+=up**1.5*.17+(.05*np.abs(np.cos(a*4))**.5*np.exp(-((up-.55)/.32)**2)+.035*np.abs(np.cos(a*4+.78))**.5*np.exp(-((up-.25)/.2)**2))*(z>.88)
        nn=np.vectorize(lambda q,t:N.noise((math.cos(t)*1.3+seed*7,math.sin(t)*1.3,q*3.6*1.3)))(z[::2,::2],a[::2,::2]); nn=nd.zoom(nn,2,order=1)
        return r-np.clip(nn-.30+bite,0,1)*.42*ss(0,.05,z)+.012*nn
    lathe((x,y,.30),H_,rad,ST,nz=200,na=180); hewn((x,y,.14),(.66,.66,.22),PA); hewn((x,y,H_+.44),(.70,.70,.17),PA,chip=.10)
pillar(-4.9,.35,seed=1,bite=.05); pillar(.9,.35,seed=2); pillar(6.7,.35,seed=4,bite=.04)
for x,y,H_,sd in ((-4.9,-7.6,1.15,8),(6.7,-7.6,.62,9)):   # a second row, long broken off
    def rad(z,a,sd=sd):
        nn=np.vectorize(lambda t:N.noise((math.cos(t)*1.5+sd,math.sin(t)*1.5,sd)))(a[0]); r=.40-.05*z-.03*np.abs(np.sin(a*9))**.6*(z>.14)+.10*np.exp(-((z-.07)/.05)**4); return r*np.clip((1-z)/(.05+.12*np.abs(nn))[None,:],0,1)**.35
    lathe((x,y,.28),H_,rad,ST,nz=150,na=180); hewn((x,y,.14),(.66,.66,.22),PA)
# the right wall, and a low broken one across the front
for y in (-14.1,-11.8,-9.5,-7.2,-4.9,-2.6,-.3,2.,4.3): hewn((12.6,y,1.2),(1.1,1.12,1.6),DK); hewn((12.5,y+.4,2.95),(1.3,1.1,.24),ST)
x=-11.
while x<11.4: w=rng.uniform(.5,1.05); hewn((x+w,-11.7,.12+rng.uniform(-.06,.10)),(w,.55,.34),ST); x+=2*w
hewn((11.05,-.9,.9),(.16,.16,.9),PA); hewn((11.0,-.9,1.86),(.30,.30,.10),PA)   # a post with a lamp left on it
FL.append([11.0,-.9,2.0,.16,5]); LANTERN=((10.85,-.95,2.32),60,.08)
# ---- the fall
for x,y,z,a,b,c,r in ((-7.0,2.7,.40,1.05,.6,.42,(.18,.08,.35)),(-5.4,3.2,.42,.8,.55,.46,(-.12,.22,1.0)),(-6.3,3.4,1.12,.85,.5,.38,(.22,-.25,.15)),(-8.2,3.0,.36,.55,.5,.4,(.1,.3,.7)),(-4.3,2.3,.22,.46,.34,.26,(.3,.1,.3)),(-7.6,1.75,.2,.40,.3,.22,(.1,.2,1.3)),(-5.9,2.0,.24,.5,.36,.26,(.2,-.1,2.)),(-6.7,3.0,1.72,.4,.34,.26,(.4,.2,.8)),(-3.5,3.2,.16,.3,.24,.18,(.3,.3,.6)),(9.0,-2.6,.30,.9,.42,.34,(.08,.1,.5)),(10.3,-2.2,.2,.4,.36,.24,(.3,.2,.1)),(-5.3,2.55,1.0,.34,.3,.24,(.5,.2,.2))): hewn((x,y,z+.02),(a,b,c),rng.choice((ST,PA)),r,chip=.10)
M=Euler((math.radians(88),0,math.radians(62))).to_matrix().to_4x4()   # a drum from a fallen pillar
lathe((9.3,-5.2,.36),1.3,lambda z,a:.38-.035*np.abs(np.sin(a*9))**.6*ss(.02,.05,z)*ss(.98,.95,z)-.38*(ss(.012,.0,z)+ss(.988,1.,z)),PA,nz=90,na=140,M=M)
# ---- ivy down the wall and round a pillar; roots through the broken roof
it=[]
def ivy(p,d,n,nrm=(0,-1,0),sz=.2,wob_=.28):
    p=Vector(p); d=Vector(d); nn=Vector(nrm); pts=[p.copy()]
    for i in range(n):
        d=(d+Vector((rng.gauss(0,wob_),0,rng.gauss(-.05,wob_*.5)))).normalized(); p=p+d*.13; pts.append(p.copy())
        for _ in range(2): it.append((p+nn*rng.uniform(.02,.12)+Vector((rng.gauss(0,.08),0,rng.gauss(0,.06))),Vector((rng.gauss(0,.8),0,-1)),nn+Vector((rng.gauss(0,.4),0,rng.uniform(0,.9))),sz*rng.uniform(.6,1.25)))
    rope(BARK,pts,[.018]*len(pts))
for x in (-9.6,-4.4,.8,6.0,11.2):
    for _ in range(5): ivy((x+rng.uniform(-.75,.75),WY-.36,5.5),(rng.uniform(-.2,.2),0,-1),rng.randint(9,29))
for x in bays:
    for _ in range(4): ivy((x+rng.uniform(-1.5,1.5),WY-.4,4.6),(0,0,-1),rng.randint(2,9))
for k in range(74):
    a=k*.21; z=.4+k*.036; q=.44; it.append(((-4.9+q*math.cos(a),.35+q*math.sin(a),z),(-math.sin(a),math.cos(a),rng.uniform(-.6,.2)),(math.cos(a),math.sin(a),.4),.19*rng.uniform(.7,1.2)))
leaves(it,IV)
# ---- the brazier: bronze gone green
BZ=rich('7d6238','4c3b22','3f8a78',.42,scale=3,bump=.4,rough=.42); bx,by=8.6,2.9
lathe((bx,by,.02),1.15,lambda z,a:np.where(z<.62,.075+.17*np.exp(-(z/.07)**2)+.05*np.exp(-((z-.34)/.03)**2),.10+.36*np.sqrt(np.clip((z-.62)/.38,0,1))+.03*(z>.95)+.012*np.cos(a*12)*(z>.8)*(z<.94)),BZ,nz=160,na=120)
for k in range(3): a=k*2.09+.5; limb(BZ,(bx+.12*math.cos(a),by+.12*math.sin(a),.42),(bx+.36*math.cos(a),by+.36*math.sin(a),.04),.035,.05)
prim('cyl',stone('b0400c','7a2408',bump=0),(bx,by,1.08),s=(.40,.40,.02)); 
for i in range(9): a=rng.random()*6.28; q=rng.random()*.28; prim('ball',rich('2a1c14','120c08',None),(bx+q*math.cos(a),by+q*math.sin(a),1.12),s=(.09,.07,.06),n=10)
for q,z,k in ((0,1.16,.36),(-.15,1.14,.23),(.14,1.14,.20)): FL.append([bx+q,by,z,k,len(LT)])
LT.append(((bx,by-.05,1.72),120,.12))
# ---- one shaft of day, cut up by the broken vault and what hangs in the hole
A=Vector((7,14,19)); B=Vector((-2.7,-1.0,0)); ax=(B-A).normalized(); sx=ax.cross(Vector((0,0,1))).normalized(); sy=sx.cross(ax)
hid=[]
for i in range(42):
    a=(i*6.283/18+rng.uniform(-.1,.1)) if i<18 else rng.uniform(0,6.28); q=A.lerp(B,.52); r=2.75+(.45 if i<18 else -.35); p=q+sx*math.cos(a)*r+sy*math.sin(a)*r; e=(q-p).normalized()
    if i<18: hid.append(prim('box',DK,p+e*rng.uniform(-.1,.45),(rng.random()*3,)*3,(rng.uniform(.95,1.35),rng.uniform(.8,1.2),.5)))
    else:
        d=(e+sx*rng.uniform(-.6,.6)+sy*rng.uniform(-.6,.6)).normalized(); pts=[p]; lv=[]
        for j in range(12):
            pts.append(pts[-1]+d*.24); d=(d+sx*rng.gauss(0,.25)+sy*rng.gauss(0,.25)).normalized()
            for _ in range(3): lv.append((pts[-1]+sx*rng.gauss(0,.13)+sy*rng.gauss(0,.13),sx*rng.gauss(0,1)+sy*rng.gauss(0,1),ax+sx*rng.gauss(0,.4),rng.uniform(.13,.24)))
        hid+=[rope(BARK,pts,[.05*(1-j/16) for j in range(13)]),leaves(lv,IV)]
for o in hid: o.visible_camera=False
DAY=[light(A,'ffffff',62000,.12,'SPOT',ax.to_track_quat('-Z','Y').to_euler(),spot_size=.40,spot_blend=.05)]
SKY=[light((-9,-12,11),'ffffff',520,5,'AREA',(Vector((0,2,0))-Vector((-9,-12,11))).to_track_quat('-Z','Y').to_euler())]
LT.append(LANTERN); PTS=[[light(p,'ffffff',e,r)] for p,e,r in LT]     # four alcoves, the brazier, the lamp
GROUPS=[('day',DAY,0),('sky',SKY,1.0)]+[(n,l,0) for n,l in zip(('candles_a','candles_b','candles_c','candles_d','brazier','lamp'),PTS)]
world('ffffff',0); bg=bpy.context.scene.world.node_tree.nodes['Background']
vl=bpy.context.view_layer; vl.use_pass_normal=vl.use_pass_position=vl.use_pass_diffuse_color=True
D=40; cam(BACK*D,(E_,0,0),ortho=UX); s.render.use_persistent_data=True
if 'light' not in sys.argv:
    s.cycles.use_denoising=False; s.cycles.max_bounces=0; g=exr(OUT+'/geo'); p=g('Position','XYZ'); a=g('Combined','A')[...,0]
    np.savez_compressed(OUT+'/geo.npz',albedo=g('Diffuse Color','RGB').astype('f'),normal=to_cam(g('Normal','XYZ')).astype('f'),pos=p.astype('f'),alpha=a.astype('f'),wet=wet.astype('f'),floor=np.array([W,H]))
json.dump(dict(unit=28,texel=TEX,ux=UX,uv=UV,lean=47,sun=list(-ax),flames=FL,lights=[dict(name=n,pos=list(l[0].location)) for n,l,_ in GROUPS]),open(OUT+'/room.json','w'))
if 'geo' in sys.argv: sys.exit()
for m in bpy.data.materials:                   # (nothing finer than a texel)
    for q in (m.node_tree.nodes if m.node_tree else ()):
        if q.type=='TEX_NOISE': q.inputs['Detail'].default_value=min(q.inputs['Detail'].default_value,5)
for m in bpy.data.materials:                   # the same stones, all of one pale grey, to catch each light
    if m.node_tree and 'Principled BSDF' in m.node_tree.nodes:
        p=m.node_tree.nodes['Principled BSDF']; t=m.node_tree
        for k,v in (('Base Color',(.6,.6,.6,1)),('Roughness',1.),('Metallic',0.),('Subsurface Weight',0.)):
            for l in list(p.inputs[k].links): t.links.remove(l)
            p.inputs[k].default_value=v
s.cycles.use_denoising=True; s.cycles.max_bounces=2; s.cycles.use_adaptive_sampling=True; s.cycles.adaptive_threshold=.04; s.cycles.adaptive_min_samples=8; s.cycles.samples=24 if FULL else 10
ALL=[l for _,q,_ in GROUPS for l in q]; o={}
def each(tag):
    for n,q,w in GROUPS:
        for l in ALL: l.hide_render=l not in q
        bg.inputs[1].default_value=.09*w; o[tag+n]=exr(OUT+'/l')('Combined','RGB').mean(-1).astype('f')/.6; print('LIGHT',tag+n,round(time.time()-T0),flush=True)
each('room_')
if CROP: np.savez_compressed(OUT+'/light.npz',**o); sys.exit()
# the light that reaches someone standing on the floor, looked down on from above: what lights the figures
for q in bpy.data.objects:
    if q.type in ('MESH','CURVE') and q is not fl: q.visible_camera=False
s.render.resolution_x,s.render.resolution_y=260,220; cam((0,-3,40),(0,0,0),ortho=26); each('floor_')     # 10 texels a unit; y from 8 to -14
np.savez_compressed(OUT+'/light.npz',**o); print('BAKED')
