"""The Vale as a soft, homey hollow in low morning sun: python hollow.py [size] [samples] [eve|gold|find|tall=<how many units high, at a phone's shape>] -> hollow.npz (the lit picture and its passes)."""
import sys,os
Q_,S_=(sys.argv[1:]+['.4','8'])[:2]; EVE='eve' in sys.argv; FIND='find' in sys.argv; GOLD='gold' in sys.argv; TALL=next((float(a[5:]) for a in sys.argv if a.startswith('tall=')),0); OUT='evening' if EVE else 'golden' if GOLD else 'finding' if FIND else 'hollow'
if TALL: OUT='phone_%g'%TALL
HERE=os.path.dirname(os.path.abspath(__file__)); sys.argv=['x','oil',Q_,S_]
exec(open(os.path.join(HERE,'scene.py')).read().split('# ---- ground, path, pond')[0].replace('__file__',repr(os.path.join(HERE,'scene.py'))))
from mathutils import noise as nz
KIND.update(leaf=4,grass=12,glow=13,cloth=14)
PAL.update(trunk='7a5a46',bark='d9cfc0',stone='a5a398',stone2='bab6a8',moss='86a04e',fern='6f9a4a',wood='8f6846')
rg=random.Random(11)
# ---- the lie of the land
def curve(P,step=.05):
    P=[Vector((*p,0)) for p in P]; o=[]
    for i in range(len(P)-1):
        a,b,c,d=P[max(0,i-1)],P[i],P[i+1],P[min(len(P)-1,i+2)]
        for t in np.arange(0,1,step): o.append(.5*((2*b)+(-a+c)*t+(2*a-5*b+4*c-d)*t*t+(-a+3*b-3*c+d)*t**3))
    return np.array([(p.x,p.y) for p in o])
PATHS=[curve([(1.3,3.2),(1.1,1.6),(.3,-.4),(-.9,-2.6),(-1.6,-5),(-2.0,-10),(-1.4,-20)]),curve([(.6,.2),(2.6,-.9),(5.2,-1.2),(8,-.6),(12,.2),(22,-.6)]),curve([(.5,.0),(-1.6,.5),(-3.6,.9),(-5.6,1.4)])]
BROOK=curve([(11,24),(11.6,15),(9.6,9),(7.6,5.2),(6.1,2.6),(5.3,.2),(5.2,-2.0),(4.2,-4.2),(4.3,-7),(5.4,-11),(4.6,-20)])
def dist(P,x,y): return np.sqrt(((P[:,0,None]-x)**2+(P[:,1,None]-y)**2).min(0))
nse=lambda x,y,s,k=0:np.array([nz.noise(Vector((a*s,b*s,k))) for a,b in zip(x,y)])
def land(x,y):
    x,y=np.atleast_1d(np.asarray(x,float)),np.atleast_1d(np.asarray(y,float)); b=dist(BROOK,x,y); p=np.minimum.reduce([dist(P,x,y) for P in PATHS]); wob=nse(x,y,.9,3)*.25
    z=.30*nse(x,y,.33)+.10*nse(x,y,1.1,5)+.035*np.clip(np.abs(x+.5)-5,0,6)**1.5+.03*np.clip(y-4,0,8)**1.4; z=z*np.clip((p-.2)/1.2,.25,1)
    z-=.75*np.exp(-((b+wob*.6)/.78)**4); return z,b+wob,p+wob*.8
GN,GM=360,380; gx,gy=np.meshgrid(np.linspace(-20,20,GN),np.linspace(-18,24,GM)); X,Y=gx.ravel(),gy.ravel(); Z,B_,P_d=land(X,Y)
me=bpy.data.meshes.new('g'); q=np.arange(GN*GM).reshape(GM,GN); me.from_pydata(np.stack([X,Y,Z],1).tolist(),[],np.stack([q[:-1,:-1],q[:-1,1:],q[1:,1:],q[1:,:-1]],-1).reshape(-1,4).tolist()); me.shade_smooth()
L3=lambda h:np.array(lin(h)[:3]); n1,n2=nse(X,Y,.5,9),nse(X,Y,2.2,12); st=lambda a,lo,hi:(lambda t:t*t*(3-2*t))(np.clip((a-lo)/(hi-lo),0,1))
c=L3('5f8240')*(1-st(n1,-.35,.4)[:,None])+L3('8da653')*st(n1,-.35,.4)[:,None]; c=c*(1+.35*n2[:,None]); f=(1-st(P_d+.25*n2,.32,.75))[:,None]; c=c*(1-f)+L3('c6a278')*(1+.25*n2[:,None])*f; f=(1-st(B_,.72,1.05))[:,None]; c=c*(1-f)+L3('8d7a5c')*f
a=me.color_attributes.new('c','FLOAT_COLOR','POINT'); a.data.foreach_set('color',np.c_[np.clip(c,0,1),np.ones(len(c))].ravel().astype('f'))
gm=bpy.data.materials.new('ground'); gm.use_nodes=True; t=gm.node_tree; v=t.nodes.new('ShaderNodeVertexColor'); v.layer_name='c'; p=t.nodes['Principled BSDF']; t.links.new(v.outputs[0],p.inputs['Base Color']); p.inputs['Roughness'].default_value=1; tag(obj(me,gm),'ground',0)
def H(x,y): return float(land(x,y)[0][0])
wm=mat('4f8a86','glass'); o=tag(prim('box',wm,(5.2,0,-.42),(0,0,0),(9,26,.02)),'water',0); wm.node_tree.nodes['Principled BSDF'].inputs['Roughness'].default_value=.06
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
G1=['2f5a34','3f7038','5a8a40','7fa64a','a3bd5a']; G2=['3f6a3a','5c8a42','86a84c','b0bf5c','d0cc72']; G3=['7a8a4a','b0a850','d8bf62','ecd68a']; BL=['e2b4b4','f0ccc8','f8e0da','fff4ec']
# the old oak, with a small round door in it
OX,OY=-5.7,3.0; trunk(OX,OY,.95,4.6,roots=9); crown(OX,OY+.6,5.3,3.7,G1,.115,1.0,.55,1,56)
z=H(OX,OY-1)
for k_,(c,r,dy) in enumerate((('6a4a34',.60,0),('b9783f',.50,-.07))): o=prim('cyl',mat(c),(OX+.1,OY-1.12+dy,z+.66),(math.pi/2-.06,0,0),(r,r*1.08,.07)); tag(o,'wood')
for q in(-.25,-.02,.22): box('8a5630',OX+.1+q,OY-1.28,z+.22,.02,.02,.86,kind='wood',b=.002)
ball('e8c060',OX+.42,OY-1.30,z+.62,.05,kind='figure'); [box('stone',OX+.1,OY-1.55-.3*i,z-.02-.09*i,1.0+.2*i,.36,.16,b=.05) for i in range(2)]
gw=ball('ffcf7a',OX+.72,OY-.80,z+1.55,.20,(1,.35,1.1),'glow',emit=9); o=prim('cyl',mat('6a4a34'),(OX+.72,OY-.76,z+1.55),(math.pi/2,0,.55),(.28,.29,.05)); tag(o,'wood')
trunk(7.6,4.0,.55,4.2,lean=-.3); crown(7.2,4.4,5.0,2.7,G2,.105,1,.58,2,40)
for i,(x,y,r,h,C_,R_) in enumerate(((-9.4,7.2,.5,4.5,G1,2.7),(-2.6,8.2,.45,4.6,G2,2.4),(1.5,9.4,.5,4.8,G1,2.8),(4.7,8.0,.36,4.4,G3,2.0),(9.6,9.0,.5,4.6,G1,2.8),(-6.2,10.6,.5,4.8,G2,2.8),(-10.6,1.0,.5,4,G1,2.3),(10.6,-1.6,.42,4.0,G1,2.1))): trunk(x,y,r,h); crown(x,y,h+.9,R_,C_,.11,.8,.6,i+10,30)
for x,y,ln in((-1.6,5.6,.12),(-1.0,6.2,-.1)): trunk(x,y,.12,3.9,'bark',ln,3); crown(x,y,4.0,1.15,G3,.085,.9,.95,int(x*7)+90,18)
trunk(4.0,4.4,.16,1.9,lean=.2,roots=4); crown(4.2,4.4,2.5,1.25,BL,.085,1.1,.7,40,24)
crown(-9.0,-6.6,1.0,2.2,G1,.12,.8,.7,60,28); crown(9.2,-7.0,.7,2.0,G2,.12,.8,.7,61,26)      # leaves close to us, in the corners
for x,y,r in((-3.1,4.0,.62),(3.4,3.1,.5),(-8.0,-.4,.75),(6.9,1.4,.6),(-2.7,2.9,.4),(7.4,-3.6,.6)): crown(x,y,H(x,y)+r*.5,r,G1 if r>.55 else G2,.075,1.1,.7,int(x*9)+200,12)
if TALL:   # the wood goes on: groves with open ground between them
    for i,(x,y,r_,h,C_,R_) in enumerate(((-13.5,4.5,.5,4.4,G2,2.6),(-14.5,-3.5,.55,4.6,G1,2.8),(-10.5,-9.5,.5,4.4,G2,2.5),(14,3.6,.5,4.5,G1,2.7),(12.5,-7,.5,4.4,G2,2.6),(16.5,-2.5,.45,4.2,G3,2.2),(-13,12,.55,4.8,G1,3.0),(14.5,11,.55,4.8,G2,3.0),(-4,-12.5,.5,4.4,G1,2.6),(9.5,-13,.5,4.4,G1,2.7),(-16.5,-10.5,.5,4.4,G1,2.8),(17.5,-9.5,.5,4.4,G1,2.8),(5.5,14.5,.5,4.8,G1,3),(-9.5,16,.5,4.8,G2,3),(0,15.5,.5,4.8,G2,3))): trunk(x,y,r_,h); crown(x,y,h+.9,R_,C_,.11,.8,.6,i+300,30)
    for i,(x,y,r_) in enumerate(((-11.6,-2.2,.7),(-12.2,1.2,.5),(11.8,1.6,.7),(10.4,-4.2,.6),(-7.4,-8.6,.7),(1.4,-9.2,.6),(-12.6,-7.4,.6),(14.6,-5.2,.7),(7.6,-9.4,.6),(12.2,6.6,.6),(-15.8,1.0,.8))): crown(x,y,H(x,y)+r_*.5,r_,G1 if i%2 else G2,.075,1.1,.7,i+400,12)
# ---- the Gateway: low, old, half taken back by moss; the light in it is soft
GX,GY=1.35,4.0; g0=H(GX,GY)
def gate():
    s3=['stone','stone2','98968a','b0aa98']
    for i,(w,d) in enumerate(((3.9,1.7),(3.3,1.3))):
        x=-w/2
        while x<w/2-.05: q=min(rg.uniform(.6,1.0),w/2-x); q=w/2-x if w/2-x-q<.3 else q; box(rg.choice(s3),GX+x+q/2,GY+rg.uniform(-.03,.03),g0-.05+i*.15,q-.03,d,.17,(rg.uniform(-.03,.03),rg.uniform(-.03,.03),0),b=.06); x+=q
    z0=g0+.28
    for q in(-1,1):
        z=z0
        for i in range(4): h=rg.uniform(.36,.5); box(rg.choice(s3),GX+q*(1.22+rg.uniform(-.05,.05)),GY,z,.66,.66,h-.02,rot=(rg.uniform(-.04,.04),rg.uniform(-.04,.04),rg.uniform(-.09,.09)),b=.09); z+=h
    zc=z0+1.68; r=1.22
    for i in range(9): a=math.pi*(i+.5)/9; o=prim('box',mat(rg.choice(s3)),(GX+r*math.cos(a),GY,zc+r*math.sin(a)),(0,-a+math.pi/2+rg.uniform(-.05,.05),0),(math.pi*r/9*.56,.33,.33+rg.uniform(-.03,.04)),bevel=.09); tag(o,'stone')
    # soft light, slowly turning
    n=256; v,u=np.mgrid[1:-1:n*1j,-1:1:n*1j]; rr=np.hypot(u,v*1.25); an=np.arctan2(v*1.25,u); sw=.5+.5*np.sin(an*3+rr*6.5+1); core=np.exp(-(rr*1.5)**2); a_,b_,c_=[np.array([int(h[i:i+2],16)/255 for i in(0,2,4)]) for h in('dd8468','ffcf92','fff4d4')]; im=a_*(1-sw[...,None])+b_*sw[...,None]; k_=np.clip(core*1.1+.12*sw,0,1)[...,None]; im=im*(1-k_)+c_*k_; I=bpy.data.images.new('sw',n,n,float_buffer=False); I.pixels.foreach_set(np.dstack([im[::-1],np.ones((n,n))]).astype('f').ravel()); I.pack()
    bm=bmesh.new(); vs=[(-.92,0),(.92,0)]+[(.92*math.cos(a),1.68+.92*math.sin(a)) for a in np.linspace(0,math.pi,24)]; f=bm.faces.new([bm.verts.new((x,0,z_)) for x,z_ in vs]); uv=bm.loops.layers.uv.new('u')
    for l in f.loops: l[uv].uv=((l.vert.co.x+.95)/1.9,l.vert.co.z/2.65)
    me=bpy.data.meshes.new('veil'); bm.to_mesh(me); bm.free(); m=bpy.data.materials.new('veil'); m.use_nodes=True; t=m.node_tree; t.nodes.clear(); e=t.nodes.new('ShaderNodeEmission'); ti=t.nodes.new('ShaderNodeTexImage'); ti.image=I; ou=t.nodes.new('ShaderNodeOutputMaterial'); t.links.new(ti.outputs[0],e.inputs[0]); e.inputs[1].default_value=.42 if EVE else .70; t.links.new(e.outputs[0],ou.inputs[0]); o=obj(me,m); o.location=(GX,GY+.05,z0); tag(o,'portal',0)
    light((GX,GY-.9,z0+1.2),'ffc890',60,.6)
    PP=[]; 
    for i in range(80): a=rg.gauss(math.pi*.55,.75); a=min(3.3,max(-.2,a)); q=r+.33+rg.uniform(-.1,.06); ball('moss',GX+q*math.cos(a),GY+rg.uniform(-.38,.3),zc+q*math.sin(a),rg.uniform(.09,.2),(1.2,1.1,.6),'plant',10)
    for x0,L_ in((-1.55,2.5),(-1.2,1.6),(1.5,2.1),(1.05,1.1),(-.5,.7),(.45,.55)):   # ivy hanging down
        t=N.random(int(130*L_)); top=zc+math.sqrt(max(0,(r+.3)**2-x0*x0)) if abs(x0)<1.5 else zc+.3; PP.append(np.stack([GX+x0+.10*np.sin(t*9+x0*5)+N.normal(size=len(t))*.10,GY-.40-N.random(len(t))*.09,top-t*L_],1))
    P=np.concatenate(PP); leaves(P,np.tile([0,-1,.5],(len(P),1)).astype(float),G1[1:],.075,'plant',.6)
    for q in(-1,1): 
        for i in range(9): ball('moss',GX+q*rg.uniform(1.3,1.95),GY-rg.uniform(.3,.85),g0+.12,rg.uniform(.12,.25),(1.4,1.1,.5),'plant',10)
gate()
def turn2(m,x,y,z,prof,bend=0,n=16):
    bm=bmesh.new(); rows=[[bm.verts.new((r*math.cos(a*2*math.pi/n)+bend*math.sin(zz*6),r*math.sin(a*2*math.pi/n),zz)) for a in range(n)] for r,zz in prof]
    for a,b in zip(rows,rows[1:]):
        for i in range(n): bm.faces.new((a[i],a[(i+1)%n],b[(i+1)%n],b[i]))
    me=bpy.data.meshes.new('t'); bm.to_mesh(me); bm.free(); me.shade_smooth(); o=obj(me,m); o.location=(x,y,z); return o
# ---- the hearth: a fire, a kettle, somewhere to sit
FX,FY=-3.75,-1.5; f0=H(FX,FY)
for i in range(11): a=i*.571; ball(rg.choice(['stone','stone2']),FX+.52*math.cos(a),FY+.48*math.sin(a),f0+.05,rg.uniform(.12,.17),(1.1,1,.8),'stone',12)
for i in range(4): a=i*.8; tag(limb(mat('5a4032'),(FX+.3*math.cos(a),FY+.3*math.sin(a),f0+.03),(FX-.25*math.cos(a),FY-.25*math.sin(a),f0+.18),.055,.05),'wood')
for dx,dy,h,r,c,e in((0,0,.62,.17,'ff8a3a',4),(-.13,.02,.42,.12,'ff9a42',4),(.14,.03,.46,.12,'ff8436',4),(.02,-.08,.42,.11,'ffc85e',6),(-.07,-.10,.28,.08,'ffe08a',7),(.09,-.10,.26,.07,'ffe08a',7)):
    tag(turn2(mat(c,emit=e),FX+dx,FY+dy,f0+.10,[(.01,0),(r*.75,h*.10),(r,h*.28),(r*.72,h*.52),(r*.3,h*.78),(.005,h)],.05*(1 if dx>0 else -1)),'glow',0)
for a in(.5,2.6,4.7): tag(limb(mat('5a4032'),(FX+.72*math.cos(a),FY+.62*math.sin(a),f0),(FX,FY,f0+1.35),.03,.025),'wood')
ball('4a5560',FX,FY,f0+.86,.19,(1,1,.85),'wood'); cyl('4a5560',FX,FY,f0+1.0,.09,.06); tag(limb(mat('4a5560'),(FX+.15,FY-.05,f0+.86),(FX+.34,FY-.1,f0+.98),.045,.03),'wood'); light((FX,FY-.15,f0+.75),'ff9a48',70,.25)
def seat(x,y,rz,cush=None,l=1.25,r=.25):
    z=H(x,y)+r*.8; M=Matrix.Translation((x,y,z))@Matrix.Rotation(rz,4,'Z')@Matrix.Rotation(math.pi/2,4,'Y'); o=prim('cyl',mat('trunk')); o.matrix_world=M@Matrix.Diagonal((r,r,l/2,1)); tag(o,'wood'); [tag((lambda e:(setattr(e,'matrix_world',M@Matrix.Translation((0,0,q*l/2))@Matrix.Diagonal((r*.86,r*.86,.02,1))),e)[1])(prim('cyl',mat('dcb888'))),'wood') for q in(-1,1)]
    for i in range(5): ball('moss',x+rg.uniform(-.4,.4)*math.cos(rz),y+rg.uniform(-.4,.4)*math.sin(rz)+.1,z+r*.8,rg.uniform(.08,.14),(1.4,1,.5),'plant',10)
    if cush: o=prim('box',mat(cush),(x,y-.04,z+r+.02),(0,.04,rz),(.36,.24,.07),bevel=.06); tag(o,'cloth')
seat(FX-1.5,FY-.1,1.3,'c9705a'); seat(FX+.1,FY-1.45,.06,'e0b05c'); seat(FX+1.35,FY+.55,-1.0,'7f98a8')
# lanterns in the old oak's boughs and on a line to the birches
def lant(x,y,z,s_=.13):
    tag(rope(mat('4a3a2c'),[(x,y,z+.55),(x,y,z+s_)],[.012,.012]),'wood'); ball('ffd488',x,y,z,s_,(1,1,1.2),'glow',emit=8); cyl('6a4a34',x,y,z+s_*1.05,s_*.6,.05); light((x,y-.1,z-.1),'ffb865',9,.15)
for x,y,z_ in((-7.4,1.4,2.7),(-4.0,1.3,3.0),(-3.2,2.2,2.3)): lant(x,y,z_)
A,B=Vector((-3.6,3.0,3.5)),Vector((0.0,4.0,3.35)); C_=[A.lerp(B,t)-Vector((0,0,2.2*t*(1-t))) for t in np.linspace(0,1,24)]; tag(rope(mat('4a3a2c'),C_,[.012]*24),'wood'); [ (ball('ffd488',*(C_[i]-Vector((0,0,.12))),.085,kind='glow',emit=8)) for i in(4,8,12,16,20)]
# a plank bridge
bx,by=5.2,-1.2
for i in range(9): box(rg.choice(['wood','9a7450','84603f']),bx-1.15+i*.29,by+.02*math.sin(i*2),.06+.20*math.sin(math.pi*(i+.5)/9),.27,1.25+rg.uniform(-.06,.06),.08,(0,.35*-math.cos(math.pi*(i+.5)/9)*.6,rg.uniform(-.03,.03)),b=.02,kind='wood')
for q in(-1,1): tag(rope(mat('wood'),[(bx-1.2+2.4*t,by+q*.6,.55+.20*math.sin(math.pi*t)) for t in np.linspace(0,1,9)],[.04]*9),'wood'); [cyl('wood',bx+a,by+q*.6,-.1,.055,.75+(.18 if a==0 else 0)) for a in(-1.15,0,1.15)]
for x,y,r in((-1.9,2.3,.33),(3.0,1.7,.3),(6.5,-.1,.33),(4.0,-2.7,.26),(6.2,-3.4,.34),(5.0,1.6,.2),(5.6,-3.0,.18),(4.7,-5.2,.3),(-7.4,-3.0,.38),(2.2,-4.6,.26)): z=H(x,y); tag(lump(prim('ball',mat('stone'),(x,y,z+r*.25),s=(r,r*.85,r*.7)),.2*r,1.4/r,int(x*10)),'stone'); ball('moss',x-.03,y+.04,z+r*.62,r*.72,(1.1,1,.45),'plant',14)
for P in PATHS[:2]:   # flat stones let into the path
    for i in range(3,len(P),7): x,y=P[i]+N.normal(size=2)*.10; z=H(x,y); (tag(lump(prim('ball',mat(rg.choice(['stone2','c4b8a0','b4a890'])),(x,y,z+.0),s=(rg.uniform(.22,.32),rg.uniform(.17,.24),.05)),.03,3,i),'stone') if abs(x-bx)>1.4 else None)
# ---- grass, ferns, flowers, toadstools
def fibres(P,D_,ln,r,cols,kind):
    n=len(P); k=N.integers(0,len(cols),n)
    for j,c in enumerate(cols):
        q=k==j; m=int(q.sum()); 
        if not m: continue
        a,d,l=P[q],D_[q],ln[q][:,None]; h=bpy.data.hair_curves.new('g'); h.add_curves([4]*m); u=np.array([0,0,1.]); h.attributes['position'].data.foreach_set('vector',np.stack([a,a+u*l*.45+d*l*.12,a+u*l*.8+d*l*.40,a+u*l*.95+d*l*.85],1).ravel().astype('f')); h.attributes.new('radius','FLOAT','POINT').data.foreach_set('value',np.tile([r,r*.9,r*.6,r*.1],m).astype('f')); o=bpy.data.objects.new('g',h); bpy.context.collection.objects.link(o); h.materials.append(leafmat(c,.4)); o.pass_index=KIND[kind]
n=230000 if not TALL else 620000; x,y=(N.uniform(-11,11,n),N.uniform(-9,9,n)) if not TALL else (N.uniform(-18,18,n),N.uniform(-16,16,n)); z,b,p=land(x[:1],y[:1]); from scipy.interpolate import RegularGridInterpolator as RGI
ax=(np.linspace(-18,24,GM),np.linspace(-20,20,GN)); fz,fb,fp=[RGI(ax,a.reshape(GM,GN)) for a in(Z,B_,P_d)]; q=np.stack([y,x],1); z,b,p=fz(q),fb(q),fp(q); fn=RGI(ax,n1.reshape(GM,GN))(q); ok=(p>.50+N.random(n)*.4)&(b>.95)&(N.random(n)<.35+.65*st(fn,-.3,.3)); P=np.stack([x,y,z-.01],1)[ok]; tall=N.random(len(P))**3; ln=.09+.10*st(fn[ok],-.2,.4)+.16*tall*(fn[ok]>.0); D_=N.normal(size=(len(P),3))*np.array([1,1,.1]); fibres(P,D_,ln,.012,['557a38','6b9042','86a64e','a4ba60'],'grass'); print('grass',len(P))
def fern(x,y,h):
    z=H(x,y); PP=[]
    for a in np.linspace(0,6.28,9)[:-1]+rg.random():
        for t in np.linspace(.12,1,15):
            c_=np.array([x+math.cos(a)*t*h*.85,y+math.sin(a)*t*h*.7,z+h*math.sin(t*2.35)*.78]); s_=np.array([-math.sin(a),math.cos(a),0])*h*.20*(1-t*.85); PP+=[c_+s_*k for k in(-.85,-.45,0,.45,.85)]
    P=np.array(PP); leaves(P,np.tile([0,0,1.],(len(P),1)),['4f7f3e','6a9a48','8ab058'],.055*h/.6,'plant',.45)
for i in range(46):
    x,y=rg.uniform(-9,9),rg.uniform(-7,6.5); _,b,p=land(x,y)
    if b[0]>1.15 and p[0]>1.2 and (x-FX)**2+(y-FY)**2>5 and not(abs(x-GX)<2.2 and 1<y<5) and (abs(x)>3.5 or y>3): fern(x,y,rg.uniform(.5,.85))
def drift(cx,cy,n,sp,col,r=.068,h=.24,c2='f3d070'):
    n=int(n*1.7)
    PP=[]
    for i in range(n):
        x,y=cx+rg.gauss(0,sp),cy+rg.gauss(0,sp*.8); _,b,p=land(x,y)
        if b[0]<1.0 or p[0]<.5: continue
        z=H(x,y)+h*rg.uniform(.7,1.3); PP+=[(x+r*math.cos(k*1.257),y-.3*r+r*.7*math.sin(k*1.257),z+r*.5*math.sin(k*1.257)) for k in range(5)]; ball(c2,x,y-r*.6,z+.015,r*.42,kind='flower',n=6)
    if PP: P=np.array(PP); leaves(P,np.tile([0,-.6,.8],(len(P),1)),[col],r*.75,'flower',.7)
for a in((-1.0,-5.0,20,.9,'f8f2e4'),(2.4,-2.6,18,.7,'f8f2e4'),(-6.3,-4.4,22,.9,'b9a5dc'),(2.6,1.0,14,.5,'f0b8b4'),(-2.9,2.0,16,.6,'b9a5dc'),(-6.9,.6,14,.6,'f8f2e4'),(7.2,-2.2,18,.7,'f3cf78'),(6.9,-5.2,18,.8,'f8f2e4'),(1.0,-6.4,18,.9,'f0b8b4'),(-4.6,-5.6,14,.7,'f3cf78'),(-.3,3.4,12,.5,'f3cf78')): drift(*a)
if TALL:
    for i in range(46):
        x,y=rg.uniform(-17,17),rg.uniform(-14,12)
        if abs(x)<9.5 and abs(y)<7: continue
        drift(x,y,16,.8,rg.choice(['f8f2e4','b9a5dc','f0b8b4','f3cf78'])) if i%2 else fern(x,y,rg.uniform(.5,.85))
for x,y,s_ in((-4.4,1.4,1),(-4.15,1.2,.7),(-4.6,1.15,.6),(6.6,2.6,.9),(6.9,2.4,.6),(-7.2,1.6,.8)): z=H(x,y); cyl('f0e4cc',x,y,z,.05*s_,.2*s_,kind='plant'); ball('cf5a42',x,y,z+.21*s_,.15*s_,(1,1,.65),'flower',16)
# ---- the small things you find when you look: bark, pebbles, fallen leaves and petals, reeds, light on the brook
def bark(x,y,r,h,n,c):
    for i in range(n):
        a=rg.uniform(-3.1,-.05); z0=rg.uniform(.2,h*.75); L_=rg.uniform(.4,1.1); q=[]
        for t in np.linspace(0,1,7): zz=z0+L_*t; T_=min(1,zz/4.6); rr=r*(1.25-.55*T_ if T_>.12 else 1.6-3*T_)*1.0; b=a+.07*math.sin(t*6+i); q.append((x+math.cos(b)*rr,y+math.sin(b)*rr,H(x,y)-.1+zz))
        if r>.8 and abs(q[0][0]-x-.1)<.72 and z0<1.5: continue
        tag(rope(mat(c[i%len(c)]),q,[.045*r/.9*math.sin(math.pi*(.08+.84*t))+.004 for t in np.linspace(0,1,7)]),'trunk')
bark(OX,OY,.95,4.6,120,['5f4334','8f6d54','a3815f','6b4c3a']); bark(7.6,4.0,.55,4.2,40,['5f4334','8f6d54'])
for i in range(260):
    P=PATHS[rg.randrange(2 if i%4 else 3)]; x,y=P[rg.randrange(len(P))]+N.normal(size=2)*.34; _,b,p=land(x,y)
    if b[0]>1 and p[0]<.62 and abs(y)<8: r_=rg.uniform(.022,.06); ball(rg.choice(['b9a58a','a39684','d6c4a4','8f8474']),x,y,H(x,y)+r_*.2,r_,(1.2,1,.6),'stone',8)
def fallen(cx,cy,n,sp,cols,size):
    x,y=N.normal(size=n)*sp+cx,N.normal(size=n)*sp*.8+cy; z,b,p=land(x,y); q=(b>1.0)&(np.hypot(x-FX,y-FY)>.6); P=np.stack([x,y,z+.02+.10*(p>.7)],1)[q]; leaves(P,np.tile([0,0,1.6],(len(P),1)),cols,size,'flower',.6)
fallen(4.0,3.2,260,1.1,['f6d8d2','fff0ea','eebdb9'],.045); fallen(-4.6,.9,170,2.0,['b98a42','c9a552','8f7a3a'],.06); fallen(.2,-1.5,120,3.2,['c9a552','a3a050','d8b866'],.05); fallen(6.4,2.4,120,1.4,['d8bf62','c9a552'],.055)
for i in range(3,len(BROOK),2):
    for q in(-1,1):
        if rg.random()<.42 and abs(BROOK[i][1]-by)>1.0:
            x,y=BROOK[i]+np.array([q*rg.uniform(.78,1.0),0]); m=rg.randrange(4,9); P=np.array([[x+rg.gauss(0,.10),y+rg.gauss(0,.08),-.3] for _ in range(m)]); fibres(P,N.normal(size=(m,3))*np.array([.5,.4,0]),N.uniform(.45,.95,m),.022,['6a9048','8fae58'],'plant')
for i in range(34): j=rg.randrange(len(BROOK)-1); x,y=BROOK[j]+np.array([rg.uniform(-.5,.5),0]); d=BROOK[j+1]-BROOK[j]; o=prim('ball',mat('dff2e4','glass'),(x,y,-.40),(0,0,math.atan2(d[1],d[0])),(rg.uniform(.08,.20),.010,.004),n=8); tag(o,'water',0)
for i in range(60): a=rg.uniform(0,6.28); R_=rg.uniform(.6,1.7); x,y=FX+R_*math.cos(a),FY+R_*math.sin(a)*.9; ball(rg.choice(['b9a58a','8f8474','c9b592']),x,y,H(x,y)+.01,rg.uniform(.02,.05),(1.2,1,.5),'stone',8)
# ---- you, your fox, a rabbit
def grp(e): [tag(q,'figure',0) for q in e.children_recursive]
x,y=-.35,-2.1; M=Matrix.Translation((x,y,H(x,y)+.02))@Matrix.Rotation(.45,4,'Z')@Matrix.Scale(1.5,4); k=dict(skin=mat('f0c6a4'),hair=mat('6f4630'),top=mat('c9604a'),legs=mat('4a5f72'),shoe=mat('5f4030'),eye=mat('20160f')); e=person(M,k,.45,-.35); e2=group([prim('ball',mat('f0c878'),(0,-.01,.63),s=(.18,.155,.07)),prim('ball',mat('f0c878'),(.10,-.15,.52),s=(.045,.03,.11))],M); bpy.context.view_layer.update(); grp(e); grp(e2)
fur={'coat':mat('d97f3e'),'default':mat('d97f3e'),'cream':mat('f8ecd8'),'saddle':mat('c2682e'),'sock':mat('5a3a2c'),'brush':mat('d97f3e'),'nose':mat('1c1210'),'eyes':mat('1c1210')}; wr={'default':mat('c9b496'),'cream':mat('f3e8d6'),'brush':mat('f8f0e2'),'eyes':mat('1c1210'),'nose':mat('b06a6a')}
EVE and [setattr(o.data,'energy',o.data.energy*2.6) for o in bpy.data.objects if o.type=='LIGHT']
def beast(kd,x,y,rz,sc,m,act,fr): tag(critter(kd,Matrix.Translation((x,y,H(x,y)+.02))@Matrix.Rotation(rz,4,'Z')@Matrix.Scale(sc,4),m,act,fr),'figure',0)
def coat(a,b,c,d='3a2c26'): return {'default':mat(a),'coat':mat(a),'head':mat(a),'brush':mat(a),'saddle':mat(b),'mask':mat(b),'wing':mat(b),'cream':mat(c),'sock':mat(d),'ear':mat(b),'eyes':mat('1c1210'),'nose':mat('4a2e2a'),'beak':mat('e0a040'),'legs':mat('c08a40')}
if FIND:   # the search: a small wild flock, and one of them is yours
    beast('fox',2.5,-2.7,-.9,2.2,fur,'idle',1); beast('cat',.9,-4.7,.9,2.0,coat('e0b27a','b98650','f8ecd8','b98650'),'trot',3); beast('wolf',3.2,.75,-1.9,2.3,coat('9a9aa2','6f7280','ece6da','5a5c68'),'trot',4); beast('rabbit',-1.4,2.0,.5,1.8,wr,'idle',1); beast('bird',-5.6,-3.6,.9,1.9,coat('6fa3b8','4a7f9c','f6ead2','c08a40'),'idle',1); beast('rabbit',7.0,-3.0,-.8,1.8,coat('8a6a52','6f5240','f0e2cc'),'idle',1); beast('cat',.9,1.55,2.7,1.9,coat('4f4a50','3a363c','ece4d8','ece4d8'),'idle',1)
else: beast('fox',1.0,-2.55,-.55,2.3,fur,'trot',3); beast('rabbit',2.8,-3.5,-.9,1.6,wr,'idle',1); beast('rabbit',-2.2,3.1,.6,1.5,wr,'idle',1)
# ---- low sun from behind the wood, through leaves
CAM=o=cam((0,0,0),(math.pi/2-EL,0,0),ortho=16.6 if not TALL else TALL*1688/780); up=Vector((0,math.sin(EL),math.cos(EL))); o.location=Vector((0,-30*math.cos(EL),30*math.sin(EL)))+up*(1.35 if not TALL else .4); o.data.clip_end=200; TALL and (setattr(s.render,'resolution_x',int(1688*float(Q_))),setattr(s.render,'resolution_y',int(780*float(Q_))))
N=np.random.default_rng(5); PP=[]   # boughs out of sight that dapple the light
sd=Vector((-.70,.22,.78) if not GOLD else (.80,.12,.46)).normalized()
for i in range(13 if not TALL else 34): c_=np.array([rg.uniform(-9,9)*(1.8 if TALL else 1),rg.uniform(-7,5)*(1.9 if TALL else 1),0])+np.array(sd)*17; PP.append(c_+N.normal(size=(260,3))*.62)
q=leaves(np.concatenate(PP),np.tile(np.array(sd),(len(PP)*260,1)),['5a8a40'],.17); q.visible_camera=False
world('5a6cb8' if EVE else 'c0a8d0' if GOLD else 'b8cbe8',.42 if EVE else .72 if GOLD else 1.1); light((0,0,0),'8fa4e8' if EVE else 'ffa65c' if GOLD else 'ffdca8',.75 if EVE else 7.4 if GOLD else 6.8,.012,'SUN',sd.to_track_quat('Z','Y').to_euler()); s.view_settings.view_transform='Standard'; s.cycles.max_bounces=5; s.cycles.transmission_bounces=3
vl=bpy.context.view_layer; vl.use_pass_normal=vl.use_pass_diffuse_color=vl.use_pass_z=vl.use_pass_object_index=vl.use_pass_emit=True
get=exr(os.path.abspath(OUT)); g=lambda a,b,t='f2':get(a,b).astype(t); np.savez(OUT+'.npz',lit=g('Combined','RGBA','f'),col=g('Diffuse Color','RGB'),n=g('Normal','XYZ'),z=g('Depth','Z','f'),k=g('Object Index','X'),em=g('Emission','RGB'),ppu=s.render.resolution_x/CAM.data.ortho_scale)
