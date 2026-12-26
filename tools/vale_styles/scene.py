"""The Vale's clearing, one scene for every style sample: python scene.py felt|paper|oil|page [size] [samples]."""
import sys,math,random,os,cv2
HERE=os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0,os.path.join(HERE,'../../gates-of-elyra/tools/ruin3d'))
from lib import *
STYLE=sys.argv[1]; Q=float(sys.argv[2]) if len(sys.argv)>2 else .4; SAM=int(sys.argv[3]) if len(sys.argv)>3 else 12
os.environ.setdefault('T','3'); s=start(Q,SAM); R=random.Random(7); N=np.random.default_rng(7); EL=math.radians(36)
FELT,PAPER,OIL,PAGE=[STYLE==k for k in('felt','paper','oil','page')]
KIND=dict(ground=1,path=2,water=3,crown=4,trunk=5,stone=6,plant=7,figure=8,flower=9,portal=10,wood=11)
PAL=dict(
 felt=dict(grass='86a35c',grass2='9db566',path='dcb47c',water='6fb4ba',deep='4f98a6',oak='5c9150',oak2='82ab52',beech='a3bd58',birch='d6c65e',fir='3d7a62',may='f6dcd4',trunk='7a563c',bark='e9e2d2',stone='b3b0ac',stone2='c9c5bd',moss='7f9448',fern='6d9150',wood='8a6040'),
 paper=dict(grass='8fb573',grass2='a6c787',path='f2d197',water='6fb7bd',deep='3f8f9f',oak='4f9272',oak2='74ab78',beech='8dbb74',birch='c9cf7c',fir='2f7568',may='f7e4dc',trunk='a8714d',bark='fbf4e4',stone='c3bfb4',stone2='d8d3c5',moss='8bb06e',fern='5fa06f',wood='b98254'),
 oil=dict(grass='6a9150',grass2='8fab60',path='d3ab80',water='3f7f8c',deep='2a5f74',oak='3a6b40',oak2='5a8a48',beech='7fa052',birch='b9b45c',fir='2f5f42',may='f0ead6',trunk='6a4a38',bark='e6dfd2',stone='98948a',stone2='b0aa9c',moss='748f3a',fern='5f8a34',wood='7d5638'),
 page=dict(grass='8fae6b',grass2='a5bd78',path='dcb984',water='5fa3a6',deep='3f8492',oak='4f8258',oak2='6b9a5e',beech='86ad62',birch='bcc06a',fir='37695c',may='f4e6dc',trunk='7f5a48',bark='f3ead9',stone='a9a7a0',stone2='bfbbaf',moss='7f9f5a',fern='5f9560',wood='94674a'))[STYLE]
P_=lambda c:PAL.get(c,c)
_m={}
def mat(col,kind='wool',emit=0):
    col=P_(col); k=(col,kind,emit)
    if k in _m: return _m[k]
    m=bpy.data.materials.new(col); m.use_nodes=True; t=m.node_tree; n=t.nodes; L=t.links.new; p=n['Principled BSDF']; p.inputs['Base Color'].default_value=lin(col); p.inputs['Roughness'].default_value=.95; m['hex']=col; m['kind']=kind
    if emit: p.inputs['Emission Color'].default_value=lin(col); p.inputs['Emission Strength'].default_value=emit if not PAGE else 0
    g=n.new('ShaderNodeNewGeometry')
    def noise(sc,d=4):
        x=n.new('ShaderNodeTexNoise'); x.inputs['Scale'].default_value=sc; x.inputs['Detail'].default_value=d; L(g.outputs['Position'],x.inputs['Vector']); return x.outputs[0]
    def tint(f,lo,hi,a,b):
        r=n.new('ShaderNodeMapRange'); L(f,r.inputs[0]); [setattr(r.inputs[i+1],'default_value',v) for i,v in enumerate((lo,hi,a,b))]
        v=n.new('ShaderNodeVectorMath'); v.operation='SCALE'; v.inputs[0].default_value=lin(col)[:3]; L(r.outputs[0],v.inputs['Scale']); L(v.outputs[0],p.inputs['Base Color'])
    def bump(h,st,d):
        b=n.new('ShaderNodeBump'); b.inputs['Strength'].default_value=st; b.inputs['Distance'].default_value=d; L(h,b.inputs['Height']); L(b.outputs[0],p.inputs['Normal'])
    if FELT and kind!='glass': tint(noise(11,6),.3,.7,.82,1.16); bump(noise(24,5),.8,.05); p.inputs['Sheen Weight'].default_value=.5
    if PAPER: bump(noise(55,4),.22,.012); p.inputs['Roughness'].default_value=.8
    if OIL and kind!='glass': tint(noise(2.2,6),.3,.7,.7,1.25); bump(noise(9,5),.5,.05)
    if kind=='glass' and not PAGE: p.inputs['Roughness'].default_value=.12 if OIL else .3
    _m[k]=m; return m
FIB=[]    # what grows wool: (object, how thickly, how long)
def tag(o,kind,wool=1.,ln=.09):
    for q in (o if isinstance(o,(list,tuple)) else [o]):
        q.pass_index=KIND[kind]
        if FELT and wool and q.type=='MESH': FIB.append((q,wool,ln))
    return o
def ball(c,x,y,z,r,sq=(1,1,1),kind='plant',n=24,w=1.,emit=0): return tag(prim('ball',mat(c,emit=emit),(x,y,z),s=(r*sq[0],r*sq[1],r*sq[2]),n=n),kind,w)
def box(c,x,y,z,w,d,h,rot=(0,0,0),b=.03,kind='stone',wool=1.): return tag(prim('box',mat(c),(x,y,z+h/2),rot,(w/2,d/2,h/2),bevel=b if not FELT or min(w,d,h)<.16 else .07),kind,wool,.04)
def cyl(c,x,y,z,r,h,top=1,rot=(0,0,0),kind='wood',n=24): return tag(prim('cyl',mat(c),(x,y,z+h/2),rot,(r,r,h/2),top=top,n=n),kind)
def lump(o,amt,sc,seed):   # knock a round thing out of true
    from mathutils import noise as nz
    me=o.data; me.transform(Matrix.Diagonal((*o.scale,1))); o.scale=(1,1,1)
    for v in me.vertices: v.co+=v.co.normalized()*amt*nz.noise(v.co*sc+Vector((seed*7.3,seed*3.1,0)))
    return o
# ---- cut paper: any shape painted on a mask becomes a sheet with thickness
PX=60
def cut(draw,w,h,c,M,th=.03,kind='crown',emit=0,smooth=2.0):
    """draw(img,px): white on black, w x h units, the origin at its foot's middle"""
    im=np.zeros((int(h*PX),int(w*PX)),'u1'); draw(im,PX); im=cv2.GaussianBlur(im,(0,0),smooth); _,im=cv2.threshold(im,127,255,0); cs,_=cv2.findContours(cv2.copyMakeBorder(im,1,1,1,1,0),cv2.RETR_CCOMP,cv2.CHAIN_APPROX_TC89_L1)
    cu=bpy.data.curves.new('cut','CURVE'); cu.dimensions='2D'; cu.fill_mode='BOTH'; cu.extrude=th/2; cu.bevel_depth=0
    for q in cs:
        if len(q)<4: continue
        sp=cu.splines.new('POLY'); sp.points.add(len(q)-1); sp.use_cyclic_u=True
        for a,(px,py) in zip(sp.points,q[:,0]): a.co=((px-1)/PX-w/2,h-(py-1)/PX,0,1)
    o=bpy.data.objects.new('cut',cu); bpy.context.collection.objects.link(o); cu.materials.append(mat(c,emit=emit)); o.matrix_world=M; return tag(o,kind)
def flat(o):   # a cut-out made a plain mesh
    me=bpy.data.meshes.new_from_object(o.evaluated_get(bpy.context.evaluated_depsgraph_get())); q=obj(me); q.matrix_world=o.matrix_world.copy(); q.pass_index=o.pass_index; bpy.data.objects.remove(o); return q
UPR=Matrix.Rotation(math.pi/2,4,'X')      # stands a sheet up facing us
def stand(x,y,z=0,lean=0,rz=0): return Matrix.Translation((x,y,z))@Matrix.Rotation(rz,4,'Z')@Matrix.Rotation(lean,4,'X')@UPR
def blobs(im,px,cs,h,w): [cv2.circle(im,(int((x+w/2)*px),int((h-z)*px)),int(r*px),255,-1) for x,z,r in cs]
def leafy(cs,rng,r=.17):   # a rim of leaves round a crown's circles
    o=list(cs)
    for x,z,q in cs:
        for a in np.arange(0,2*math.pi,r*1.5/q): o.append((x+q*math.cos(a),z+q*math.sin(a),r*rng.uniform(.8,1.15)))
    return o
def leaf(im,x,y,a,l,v=0,w=.38): cv2.ellipse(im,(int(x),int(y)),(int(l),max(1,int(l*w))),math.degrees(a),0,360,int(v),-1)
# ---- leaves for the oil: thousands of little cards over a crown
def cards(pts,nrm,c,size,kind='crown',cols=None):
    n=len(pts); t=np.cross(nrm,N.normal(size=(n,3))); t/=np.linalg.norm(t,axis=1,keepdims=True)+1e-6; b=np.cross(nrm,t); sz=size*N.uniform(.6,1.3,(n,1)); v=np.stack([pts-t*sz,pts+b*sz*.5,pts+t*sz,pts-b*sz*.5],1).reshape(-1,3)
    me=bpy.data.meshes.new('l'); me.from_pydata(v.tolist(),[],np.arange(4*n).reshape(-1,4).tolist()); me.update()
    for q in (cols or [c]): me.materials.append(mat(q))
    if cols: me.polygons.foreach_set('material_index',N.integers(0,len(cols),n))
    o=bpy.data.objects.new('l',me); bpy.context.collection.objects.link(o); return tag(o,kind,0)
SPEC=dict(   # crown circles (x, up, r, depth), trunk (r, height), colours
 oak=([(0,3.1,1.25,0),(-1.15,2.7,.95,.1),(1.2,2.75,.95,.05),(-.55,3.9,.95,.15),(.7,3.8,.9,.1),(0,2.45,.85,-.5),(-.8,2.25,.6,-.4),(.9,2.2,.62,-.35)],(.34,2.2),('oak','oak2','beech')),
 beech=([(0,3.4,1.15,0),(-.95,2.9,.9,.1),(.95,3.0,.9,0),(.1,4.35,.85,.1),(-.1,2.6,.8,-.45),(.6,2.35,.55,-.3)],(.27,2.3),('oak2','beech','birch')),
 birch=([(0,3.5,.72,0),(-.4,2.95,.6,.05),(.45,3.0,.58,0),(0,4.2,.55,0),(.1,2.55,.45,-.2)],(.12,2.9),('beech','birch','birch')),
 may=([(0,2.0,.85,0),(-.75,1.75,.62,.05),(.75,1.8,.62,0),(.05,2.6,.62,.1),(0,1.5,.6,-.35)],(.17,1.3),('oak2','may','may')),
 bush=([(0,.42,.5,0),(-.42,.32,.36,-.05),(.42,.32,.38,0)],None,('oak','oak2','beech')))
def tree(k,x,y,sc=1,seed=0):
    rg=random.Random(seed*13+5); cs,tr,cols=SPEC[k]; bark='bark' if k=='birch' else 'trunk'
    if k=='fir': return
    if PAPER:
        if tr:
            r,h=tr
            for j,(dy,c) in enumerate(((.10,'trunk' if k!='birch' else 'stone2'),(-.06,bark))):
                def T(im,px,j=j):
                    H=im.shape[0]; X=im.shape[1]/2; q=np.array([(X-r*1.9*px,H),(X-r*.9*px,H-.35*px),(X-r*.7*px,H-h*px),(X+r*.7*px,H-h*px),(X+r*.9*px,H-.35*px),(X+r*1.9*px,H)],int); cv2.fillPoly(im,[q],255)
                    if j and k=='birch': [leaf(im,X+rg.uniform(-.6,.6)*r*px,H-rg.uniform(.3,h)*px,0,r*.35*px,0,.3) for _ in range(9)]
                    if j and k!='birch': [leaf(im,X+rg.uniform(-.4,.4)*r*px,H-rg.uniform(.4,h*.8)*px,1.57,r*.7*px,0,.16) for _ in range(4)]
                cut(T,3,h+.05,c,stand(x,y+dy*sc,0)@Matrix.Scale(sc,4),.05,'trunk')
        sh=[P_('fir')]+[P_(c) for c in cols]
        if k=='may': sh=[P_('oak'),P_('oak2'),'f3c9c4',P_('may')]
        for j,f in enumerate((1.0,.90,.74,.52)):
            q=[(X*f+rg.uniform(-.05,.05),Z*(.5+.5*f)+(1-f)*(1.55 if tr else .1)*1.0+.10*j,r_*f**.8) for X,Z,r_,_ in cs]; q=leafy(q,rg,.15 if k!='bush' else .10)
            def Cw(im,px,q=q,j=j):
                blobs(im,px,q,im.shape[0]/px,im.shape[1]/px)
                if j:
                    for _ in range(int(60*f*(1 if tr else .25))):
                        X,Z,r_=rg.choice(q[:len(cs)]); a=rg.uniform(0,6.28); d=rg.random()**.5*r_*.8; leaf(im,(X+d*math.cos(a)+im.shape[1]/px/2)*px,im.shape[0]-(Z+d*math.sin(a))*px,rg.uniform(-.9,-.2) if X>0 else rg.uniform(-2.9,-2.2),.12*px)
            cut(Cw,6.4,6.2,sh[j],stand(x+.04*j,y-(.16*j-.1)*sc,0)@Matrix.Scale(sc,4),.03,'crown',smooth=1.2)
        return
    if tr:
        r,h=tr
        if k=='birch':
            tag(rope(mat(bark),[(x,y,0),(x+.05*sc,y,h*.5*sc),(x-.02*sc,y,h*1.15*sc)],[r*1.25*sc,r*sc,r*.7*sc]),'trunk'); o=prim('cyl',mat(bark),(x+.02*sc,y,h*.55*sc),(0,0,0),(r*1.12*sc,r*1.12*sc,h*.55*sc)); tag(o,'trunk',1,.05)
            for _ in range(8): a=rg.uniform(-2.4,-.7); ball('4a423c',x+.02*sc+math.cos(a)*r*1.1*sc,y+math.sin(a)*r*1.1*sc,rg.uniform(.3,h)*sc,.06*sc,(1.3,.7,.4),'trunk',8,0)
        else:
            o=prim('cyl',mat(bark),(x,y,h*.6*sc),(0,0,0),(r*1.15*sc,r*1.15*sc,h*.6*sc),top=.68); tag(o,'trunk',1,.06)
            for a in range(6): t=a*1.05+rg.uniform(-.2,.2); tag(limb(mat(bark),(x+math.cos(t)*r*.6*sc,y+math.sin(t)*r*.6*sc,.42*sc),(x+math.cos(t)*r*2.1*sc,y+math.sin(t)*r*2.1*sc,.02),r*.45*sc,r*.18*sc),'trunk',1,.06)
            for q in(-1,1): tag(limb(mat(bark),(x,y,h*.8*sc),(x+q*.7*sc,y,h*1.2*sc),r*.55*sc,r*.35*sc),'trunk')
    for i,(X,Z,r_,D) in enumerate(cs):
        c=cols[0] if Z<2.6 and tr else cols[1 if i%3 else 2]
        if k=='may': c='oak2' if i in(3,1) and not FELT else 'may'
        for m_ in range(1 if FELT else 1):
            o=prim('ball',mat(c if not OIL else cols[0] if k!='may' else 'oak2'),(x+X*sc,y+D*sc,Z*sc),s=(r_*sc,r_*sc*.95,r_*sc*.88),n=40); lump(o,.30*r_*sc,1.9/sc/r_**.5,seed+i); tag(o,'crown',2.2,.085)
        if OIL or FELT:   # leaves
            n=int((900 if OIL else 60)*r_*r_*sc*sc); d=N.normal(size=(n,3)); d/=np.linalg.norm(d,axis=1,keepdims=True); d=d[(d[:,2]>-.5)&(d[:,1]<.6)]; p=d*np.array([1,.95,.88])*r_*sc*N.uniform(.96,1.12,(len(d),1))+np.array([x+X*sc,y+D*sc,Z*sc])
            if OIL: cards(p,d+N.normal(size=d.shape)*.45,None,.13,cols=[P_(c) for c in cols] if k!='may' else [P_('may'),'ffffff',P_('oak2')])
def fir(x,y,sc,seed=0):
    rg=random.Random(seed)
    if PAPER:
        for j,(f,c) in enumerate(((1,'255f58'),(.84,'fir'),(.62,'oak'))):
            def D(im,px,f=f):
                H,W=im.shape
                for i in range(5): z=.7+i*.78; w=(1.45-i*.25)*f; q=[(W/2-w*px,H-z*px)]+[(W/2+(-w+2*w*t/8)*px,H-(z+(.0 if t%2==0 else .16))*px) for t in range(1,8)]+[(W/2+w*px,H-z*px),(W/2,H-(z+1.5)*px)]; cv2.fillPoly(im,[np.array(q,int)],255)
            cut(D,4,5.6,c,stand(x,y-.13*j)@Matrix.Scale(sc,4),.03,'crown',smooth=.8)
        cut(lambda im,px:cv2.rectangle(im,(int(im.shape[1]/2-.14*px),0),(int(im.shape[1]/2+.14*px),im.shape[0]),255,-1),1,.9,'trunk',stand(x,y+.05)@Matrix.Scale(sc,4),.04,'trunk'); return
    cyl('trunk',x,y,0,.17*sc,1*sc,.8,kind='trunk')
    for i in range(6):
        z=(.6+i*.68)*sc; r=(1.42-i*.22)*sc; o=prim('cyl',mat('fir' if i%2 else ('fir' if not FELT else '4b7a5a')),(x,y,z+.5*sc),(0,0,rg.random()*6),(r,r,.55*sc),top=.12,n=22); tag(o,'crown',2.2,.085)
        if OIL: a=N.uniform(0,6.28,700); h=N.random(700); rr=r*(1-.85*h)*1.04; cards(np.stack([x+np.cos(a)*rr,y+np.sin(a)*rr,z+h*1.05*sc],1),np.stack([np.cos(a),np.sin(a),.5+0*a],1)+N.normal(size=(700,3))*.3,None,.12,cols=['2f5f42','3f7048','56824a'])
# ---- ground, path, pond
def wob(a,seed,amt): return 1+amt*(math.sin(3*a+seed)+.6*math.sin(5*a+seed*2.1)+.35*math.sin(9*a+seed*.7))/2
def poly(f,n,z,c,kind,th=0,wool=1,ln=.05):
    bm=bmesh.new(); bm.faces.new([bm.verts.new((*f(i/n*2*math.pi),0)) for i in range(n)]); bmesh.ops.triangulate(bm,faces=bm.faces[:]); me=bpy.data.meshes.new('p'); bm.to_mesh(me); bm.free(); o=obj(me,mat(c,'glass' if kind=='water' else 'wool')); o.location.z=z
    if th: q=o.modifiers.new('s','SOLIDIFY'); q.thickness=th; q.offset=1
    return tag(o,kind,wool,ln)
def ribbon(pts,w,z,c,seed,th=0):
    P=[Vector((*p,0)) for p in pts]; out=[]
    for i in range(len(P)-1):
        a,b,c_,d=P[max(0,i-1)],P[i],P[i+1],P[min(len(P)-1,i+2)]
        for t in np.arange(0,1,.06): out.append(.5*((2*b)+(-a+c_)*t+(2*a-5*b+4*c_-d)*t*t+(-a+3*b-3*c_+d)*t**3))
    out.append(P[-1]); L_,R_=[],[]
    for i,p in enumerate(out):
        d=(out[min(i+1,len(out)-1)]-out[max(i-1,0)]).normalized(); n=Vector((-d.y,d.x,0)); s_=i*.35; L_.append(p+n*w*(1+.16*math.sin(s_*1.3+seed)+.10*math.sin(s_*3.1))); R_.append(p-n*w*(1+.16*math.sin(s_*1.1+seed*2)+.10*math.sin(s_*2.7+1)))
    bm=bmesh.new(); V=[(bm.verts.new(a),bm.verts.new(b)) for a,b in zip(L_,R_)]; [bm.faces.new((V[i][0],V[i][1],V[i+1][1],V[i+1][0])) for i in range(len(V)-1)]
    me=bpy.data.meshes.new('r'); bm.normal_update(); bm.to_mesh(me); bm.free(); o=obj(me,mat(c)); o.location.z=z
    if th: q=o.modifiers.new('s','SOLIDIFY'); q.thickness=th; q.offset=1 if me.polygons[0].normal.z>0 else -1
    return tag(o,'path',1,.05),out
pond=lambda f,amt=.13:(lambda a:(5.7+2.75*f*math.cos(a)*wob(a,1.2,amt),-3.9+1.95*f*math.sin(a)*wob(a,1.2,amt)))
PO=[[(.95,2.9),(.95,2.0),(.6,.4),(1.3,-1.3),(.4,-3.6),(-.6,-6),(-1.0,-10)],[(.6,.3),(-1.8,.9),(-5,-.1),(-8.5,.6),(-12,.2)],[(.6,.3),(3.2,.7),(6,-.4),(9,.4),(12,.6)]]
def gz(x,y): return 0
if FELT:
    bm=bmesh.new(); bmesh.ops.create_grid(bm,x_segments=150,y_segments=130,size=1); me=bpy.data.meshes.new('g'); 
    from mathutils import noise as nz
    for v in bm.verts:
        v.co.x*=13; v.co.y=v.co.y*12+1.5; x,y=v.co.x,v.co.y; e=((x-5.7)/2.75)**2+((y+3.9)/1.95)**2; v.co.z=.10*nz.noise(Vector((x*.8,y*.8,0)))-.05-(.35 if e<.85 else .35*max(0,1.25-e)/.4 if e<1.25 else 0)
    bm.to_mesh(me); bm.free(); me.shade_smooth(); tag(obj(me,mat('grass')),'ground',1.9,.075)
    for i in range(26): X,Y=R.uniform(-9,9),R.uniform(-8,8); (tag(lump(prim('ball',mat(R.choice(['grass2','grass2','8a9c4c','6f8a4c'])),(X,Y,-.05),s=(R.uniform(.7,1.5),R.uniform(.6,1.2),.12)),.1,1.5,i),'ground',1.9,.075) if ((X-5.7)/3.2)**2+((Y+3.9)/2.4)**2>1 and not(-2.2<Y<2.6) and not(abs(X-.2)<2.4) else None)
else:
    if PAPER:   # the page, with the pond cut out of it down to blue sheets
        def pg(im,px): H,W=im.shape; im[:]=255; cv2.fillPoly(im,[np.array([((x+W/px/2)*px,(-y+16)*px) for x,y in (pond(1.0)(a) for a in np.linspace(0,6.28,140))],int)],0)
        q_=cut(pg,28,29,'grass',Matrix.Translation((0,-13,-.06)),.05,'ground',smooth=.6); q_.data.bevel_depth=0; bpy.context.view_layer.update(); flat(q_)
        for f,z,c in((1.35,-.62,'deep'),(.86,-.30,'water'),): pass
        poly(lambda a:(5.7+3.6*math.cos(a),-3.9+2.8*math.sin(a)),60,-.75,'2f7488','water')
        def ringd(f):
            def d(im,px): H,W=im.shape; im[:]=255; cv2.fillPoly(im,[np.array([((x-5.7+W/px/2)*px,(-(y+3.9)+H/px/2)*px) for x,y in (pond(f)(a) for a in np.linspace(0,6.28,140))],int)],0)
            return d
        for f,z,c in((.90,-.26,'8ccac8'),(.74,-.42,'water'),(.52,-.58,'deep')): cut(ringd(f),7.6,6.4,c,Matrix.Translation((5.7,-3.9-3.2,z)),.03,'water')
        for i in range(24):
            X,Y=R.uniform(-9,9),R.uniform(-8,8)
            if ((X-5.7)/4.2)**2+((Y+3.9)/3)**2>1: o=poly(lambda a,rx=R.uniform(.7,1.7),ry=R.uniform(.5,1.2),k=R.random()*6:(X+rx*math.cos(a)*wob(a,k,.2),Y+ry*math.sin(a)*wob(a,k,.2)),60,-.028+.0012*i,R.choice(['grass2','9bbe7e','86ae6c']),'ground',.02)
    else: poly(lambda a:(26*math.cos(a),2+22*math.sin(a)),40,0,'grass','ground')
def ribs(p,w,seed):
    o,out=ribbon(p,w,0,'path',seed); FIB[:]=[q for q in FIB if q[0] is not o]; v=[(q.co.x,q.co.y) for q in o.data.vertices]; bpy.data.objects.remove(o); return v[0::2],v[1::2],out
_r=[ribs(p,.62 if i==0 else .46,i*2+1) for i,p in enumerate(PO)]; DR=[a[2] for a in _r]
def pm(im,px):
    H,W=im.shape
    for A,B,_ in _r: [cv2.fillPoly(im,[np.array([((x+W/px/2)*px,(11-y)*px) for x,y in (A[k],A[k+1],B[k+1],B[k])],int)],255) for k in range(len(A)-1)]
bpy.context.view_layer.update(); PATH=cut(pm,24,22,'path',Matrix.Translation((0,-11,.0 if PAPER else -.012 if not FELT else .02)),.04,'path',smooth=9); bpy.context.view_layer.update(); PATH=flat(PATH)
if FELT: FIB.append((PATH,1.9,.045))
if not PAPER:
    poly(pond(1.0),120,.02 if not FELT else -.12,'water','water',0,.6 if FELT else 0,.05)
    if FELT: poly(pond(.62),90,-.11,'deep','water',0,.8,.06)
    if OIL or PAGE:
        o=poly(pond(1.12),120,.008,'path' if OIL else 'path','path'); 
        if OIL: poly(pond(.7),90,.024,'deep','water')
def clear(x,y,r=.5):
    if ((x-5.7)/(3.1+r*.5))**2+((y+3.9)/(2.3+r*.5))**2<1 or (-1.8<x<3.6 and 2.2<y<5) : return False
    return min((p.x-x)**2+(p.y-y)**2 for d in DR for p in d[::3])>(r+.35)**2
# ---- the Gateway
GX,GY=.95,3.4
def gate():
    st=['stone','stone2','stone','c9c2b0' if PAPER else 'a7a392']; g=random.Random(3)
    for i,(w,d) in enumerate(((4.9,1.9),(4.3,1.5),(3.8,1.15))):
        x=-w/2
        while x<w/2-.05: q=min(g.uniform(.6,1.0),w/2-x); q=w/2-x if w/2-x-q<.3 else q; box(g.choice(st),GX+x+q/2,GY,i*.19,q-.025,d,.18); x+=q
    for q in(-1,1):
        z=.57
        for i in range(5): h=g.uniform(.38,.52); box(g.choice(st),GX+q*(1.48+g.uniform(-.03,.03)),GY,z,.74,.74,h-.025,rot=(0,0,g.uniform(-.04,.04)),b=.05); z+=h
        box('stone2',GX+q*1.48,GY,z,.92,.88,.18,b=.05)
    zc=z+.12; r=1.48
    for i in range(11):
        a=math.pi*(i+.5)/11; w=math.pi*r/11*.5*1.12; o=prim('box',mat(g.choice(st) if i!=5 else 'stone2'),(GX+r*math.cos(a),GY,zc+r*math.sin(a)),(0,-a+math.pi/2,0),(w-.012,.37 if i!=5 else .45,.36 if i!=5 else .46),bevel=.05); tag(o,'stone')
    # the swirl
    c0=(GX,GY+.12,2.05); cc=dict(felt=['6d3a5a','a8506a','d98a7a','f0c98a'],paper=['7a3f66','c2607a','f0a08a','fbe0a0'],oil=['5f2f5a','b04a6a','ee9a7c','ffe39a'],page=['7d4468','bf6478','eba28a','f8dc9c'])[STYLE]; em=0 if PAPER else (.35 if FELT else 1.6)
    o=box(cc[0],GX,GY+.25,.5,2.5,.05,4.0,b=.0,kind='portal',wool=.7); 
    if em: o.data.materials[0]=mat(cc[0],emit=em*.6)
    for j in range(6):
        c=cc[1+(j%3 if j%3<2 else 0)] if j%2 else cc[2]; bm=bmesh.new(); pr=None
        for i in range(60):
            t=i/59; a=j*math.pi/3+t*4.6; rr=.10+1.62*t; wd=.04+.30*t; P0,P1=[(c0[0]+q*.95*math.cos(a),c0[1]-.02*j*.4,c0[2]+q*1.45*math.sin(a)) for q in(rr-wd*.55,rr+wd*.45)]; v=(bm.verts.new(P0),bm.verts.new(P1)); 
            if pr: bm.faces.new((pr[0],pr[1],v[1],v[0]))
            pr=v
        bmesh.ops.delete(bm,geom=[v for v in bm.verts if abs(v.co.x-GX)>1.3 or v.co.z>zc+math.sqrt(max(0,1.35**2-(v.co.x-GX)**2)) ],context='VERTS'); me=bpy.data.meshes.new('sw'); bm.to_mesh(me); bm.free(); o=obj(me,mat(c,emit=em)); q=o.modifiers.new('s','SOLIDIFY'); q.thickness=.05 if PAPER or FELT else .01; tag(o,'portal',1,.05)
    ball(cc[3],c0[0],c0[1]-.1,c0[2],.24,(1,.3,1.35),'portal',w=.8,emit=em*1.6)
    # ivy and moss
    for q,(a0,a1) in enumerate(((-1.75,2.9),(1.7,2.2))):
        for i in range(26 if q==0 else 18):
            t=i/26; X=GX+a0+.16*math.sin(t*9)+g.uniform(-.12,.12); Z=.6+a1*t; Y=GY-.42; c=g.choice(['oak','oak2','moss'])
            (cut(lambda im,px:leaf(im,im.shape[1]/2,im.shape[0]/2,g.uniform(-1,1),.13*px,255,.6),.4,.4,c,stand(X,Y-.02*(i%3),Z,-.3),.02,'plant',smooth=.8) if PAPER else ball(c,X,Y,Z,.13,(1.1,.5,.8),'plant',10,1.2))
    for i in range(9): a=math.pi*(.18+.07*i); (ball('moss',GX+(r+.36)*math.cos(a),GY-.1,zc+(r+.36)*math.sin(a),g.uniform(.12,.22),(1.3,1.2,.6),'plant',12) if not PAPER else cut(lambda im,px:leaf(im,im.shape[1]/2,im.shape[0]/2,-a+1.57,.17*px,255,.5),.5,.5,'moss',stand(GX+(r+.34)*math.cos(a),GY-.4,zc-.25+(r+.34)*math.sin(a)),.02,'plant'))
gate()
# ---- trees
T_=[('oak',-6.7,2.3,1.12),('beech',7.2,2.5,1.08),('birch',-3.9,4.4,.98),('birch',-3.1,5.9,.9),('may',4.9,3.6,.95),('may',-8.6,-3.2,.95),('oak',-9.3,6.6,1.15),('beech',-5.6,8.2,1.1),('oak',-1.4,9.4,1.1),('beech',3.4,9.0,1.1),('oak',6.4,7.9,1.05),('oak',10.2,6.2,1.1),('birch',9.3,-.3,1.0),('beech',-7.6,-8.6,.95)]
for i,(k,x,y,sc) in enumerate(T_): tree(k,x,y,sc,i+1)
for i,(x,y,sc) in enumerate(((-7.6,10,1.15),(-3.3,10.5,1.2),(1.2,11.2,1.25),(8.6,10.2,1.2),(5.0,11,1.1))): fir(x,y,sc,i)
for i,(x,y,sc) in enumerate(((-5.0,2.1,1.0),(5.9,1.9,1.1),(-8.4,.2,1.0),(8.5,-6.3,1.2),(-2.2,3.9,.8),(3.9,4.6,.9),(-3.4,-7.2,1.1))): tree('bush',x,y,sc*1.1,40+i)
# ---- stones, lantern and logs, signpost
def rock(x,y,r,h=.7,i=0,moss=True):
    if PAPER:
        for j,(f,c) in enumerate(((1,'stone'),(.72,'stone2'))+(((.5,'moss'),) if moss else ())): cut(lambda im,px,f=f,j=j:cv2.fillPoly(im,[np.array([(im.shape[1]/2+r*f*px*math.cos(a)*(1+.12*math.sin(a*3+i)),im.shape[0]*1.0-(h*r*1.7*(f if j<2 else .3)*max(0,math.sin(a))*(1+.1*math.sin(a*4+i))+(h*r*1.15 if j==2 else 0))*px) for a in np.linspace(0,math.pi,9)],int)],255),3*r,3*r*h+.3,c,stand(x+.03*j,y-.12*j),.05,'stone' if j<2 else 'plant',smooth=1.)
        return
    tag(lump(prim('ball',mat('stone'),(x,y,r*h*.35),s=(r,r*.8,r*h)),.22*r,1.4/r,i),'stone'); moss and tag(lump(prim('ball',mat('moss'),(x-.05,y+.05,r*h*.72),s=(r*.72,r*.6,r*h*.62)),.18*r,2/r,i+3),'plant')
for i,(x,y,r,h) in enumerate(((-2.9,2.5,.42,1.9),(4.5,2.2,.42,1.7),(-6.1,-1.0,.5,.8),(2.9,-5.2,.45,.7),(8.6,-2.2,.5,.8),(-3.0,-4.0,.35,.7),(2.6,-2.0,.30,.7))): rock(x,y,r,h,i)
LX,LY=-4.5,-2.0
def log(x,y,rz,l=1.3,r=.24): 
    M=Matrix.Translation((x,y,r))@Matrix.Rotation(rz,4,'Z')@Matrix.Rotation(math.pi/2,4,'Y'); o=prim('cyl',mat('trunk'),s=(r,r,l/2)); o.matrix_world=M@Matrix.Diagonal((r,r,l/2,1)); tag(o,'wood',1,.06)
    for q in(-1,1): e=prim('cyl',mat('e2c08c')); e.matrix_world=M@Matrix.Translation((0,0,q*l/2))@Matrix.Diagonal((r*.86,r*.86,.02,1)); tag(e,'wood',1,.03)
    ball('moss',x,y,r*1.75,r*.8,(1.6,.8,.35),'plant')
log(LX-1.45,LY-.1,1.2); log(LX+.1,LY-1.35,.05); log(LX+1.5,LY+.1,-1.15)
cyl('wood',LX,LY,0,.09,1.7,kind='wood'); box('wood',LX,LY,1.7,.55,.55,.07,kind='wood'); cyl('stone',LX,LY,0,.3,.14,.9,kind='stone')
o=ball('ffd078',LX,LY,2.0,.22,(1,1,1.05),'flower',w=.6,emit=.8 if PAPER else 3.); [box('wood',LX+a*.23,LY+b*.23,1.75,.05,.05,.5,kind='wood',wool=0) for a in(-1,1) for b in(-1,1)]; o=prim('cyl',mat('wood'),(LX,LY,2.38),(0,0,math.pi/4),(.42,.42,.16),top=.1,n=4,smooth=False); tag(o,'wood')
if not PAGE: light((LX,LY-.35,1.9),'ffb860',30,.2)
SX,SY=3.05,-.55; cyl('wood',SX,SY,0,.08,1.55,kind='wood'); box('wood',SX-.12,SY-.1,1.12,1.05,.08,.24,(0,.05,0),kind='wood'); box('a87a50',SX+.12,SY-.1,.80,1.0,.08,.22,(0,-.06,0),kind='wood')
for i in range(5): # the crystal
    a=(i-2)*.32; o=prim('cyl',mat('9fe0d8',emit=.0 if PAPER else .5),(-7.3+.24*(i-2),-4.9,.38+.12*(2-abs(i-2))),(0,a,0),(.13,.13,.38+.13*(2-abs(i-2))),top=.12,n=6,smooth=False); tag(o,'portal',.2,.04)
rock(-7.3,-4.75,.55,.45,9)
# ---- small growing things
def blade(x,y,h,c,n=6,sp=.2,kind='plant'):
    if PAPER:
        def d(im,px): H,W=im.shape; [cv2.fillPoly(im,[np.array([(W/2+(i-n/2)*.07*px,H),(W/2+((i-n/2)*.07+(i-n/2+.5)*sp*.45)*px,H-h*R.uniform(.65,1)*px),(W/2+((i-n/2)*.07+.085)*px,H)],int)],255) for i in range(n)]
        cut(d,2,h+.05,c,stand(x,y),.02,kind,smooth=.7); return
    for i in range(n):
        a=(i-(n-1)/2)*sp*1.4+R.uniform(-.1,.1); q=h*R.uniform(.65,1); tag(rope(mat(c),[(x+(i-n/2)*.05,y+R.uniform(-.08,.08),0),(x+(i-n/2)*.05+a*q*.4,y,q*.6),(x+(i-n/2)*.05+a*q*1.05,y-.03,q)],[.035,.028,.006]),kind)
def bloom(x,y,h,c,r=.1,c2='f3c95a'):
    if PAPER:
        cut(lambda im,px:cv2.rectangle(im,(int(im.shape[1]/2-.018*px),0),(int(im.shape[1]/2+.018*px),im.shape[0]),255,-1),.3,h,'fern',stand(x,y),.02,'plant',smooth=.3); M=stand(x,y-.03,h-r*1.1,-.35)
        cut(lambda im,px:[leaf(im,im.shape[1]/2+.6*r*px*math.cos(k*1.257),im.shape[0]/2+.6*r*px*math.sin(k*1.257),k*1.257,r*.6*px,255,.62) for k in range(5)],r*2.6,r*2.6,c,M,.02,'flower',smooth=.6); ball(c2,x,y-.06,h+r*.1,r*.3,(1,.5,1),'flower',8); return
    tag(rope(mat('fern'),[(x,y,0),(x+.02,y,h)],[.02,.016]),'plant'); [ball(c,x+r*.62*math.cos(k*1.257),y-.02-.3*r*math.sin(k*1.257),h+r*.5*math.sin(k*1.257),r*.52,(1,.7,.8),'flower',10,.5) for k in range(5)]; ball(c2,x,y-r*.5,h+.02,r*.34,(1,1,.8),'flower',8,.4)
def fernp(x,y,h):
    if PAPER:
        def d(im,px):
            H,W=im.shape
            for a in(-1.0,-.5,0,.5,1.0):
                for t in np.arange(.1,1,.07): X=W/2+math.sin(a*(.5+.5*t))*t*h*px; Y=H-math.cos(a*(.5+.5*t))*t*h*px; [leaf(im,X+q*.09*(1-t)*px,Y,a-1.57+q*.9,.13*(1.1-t)*px,255,.3) for q in(-1,1)]
        cut(d,2.4*h,h*1.1,'fern',stand(x,y,0,.15),.02,'plant',smooth=.6); return
    for a in np.linspace(0,6.28,8)[:-1]:
        pts=[(x+math.cos(a)*t*h*.8,y+math.sin(a)*t*h*.6,h*math.sin(t*2.2)*.75) for t in np.linspace(.05,1,7)]; tag(rope(mat('fern'),pts,[.05,.075,.08,.07,.055,.035,.01]),'plant')
fl=['f2e6d0','e58a6f','f3c95a','d9829c','a78bc0'] if not OIL else ['fff6e6','ee7a5a','ffd050','e07a9c','a78be0']
for i in range(170 if not PAPER else 130):
    x,y=R.uniform(-9.6,9.6),R.uniform(-8.6,7)
    if not clear(x,y,.35) or abs(x-GX)<1.6 and y>-.5 and y<3: continue
    k=R.random()
    if k<.50: blade(x,y,R.uniform(.3,.55),R.choice(['grass2','fern','moss']),5)
    elif k<.62: fernp(x,y,R.uniform(.55,.8))
    else: c=R.choice(fl); [bloom(x+R.uniform(-.45,.45),y+R.uniform(-.3,.3),R.uniform(.28,.5),c,R.uniform(.09,.13)) for _ in range(R.choice([2,3,4]))]
for a in np.linspace(2.2,5.0,11): X,Y=pond(1.1)(a+2.2); blade(X,Y,R.uniform(.7,1.15),'fern',5,.10)
for i,(x,y,r) in enumerate(((4.9,-4.3,.34),(6.6,-3.5,.30),(5.7,-4.9,.24),(7.2,-4.4,.26))):
    z=-.22 if PAPER else .05 if not FELT else -.04; poly(lambda a:(x+r*math.cos(a)*(1 if not 1.2<a<1.6 else .25),y+r*.8*math.sin(a)*(1 if not 1.2<a<1.6 else .25)),40,z,'8fb45c' if not PAPER else '9fcf84','plant',.03,.8,.04)
    if i%2==0: [ball('f7dfe0',x+.09*math.cos(k),y+.07*math.sin(k),z+.1,.075,(1,1,1.2),'flower',10,.4) for k in np.arange(0,6.28,1.05)]; ball('f3c95a',x,y,z+.14,.05,kind='flower',w=.3)
for i in range(7): x,y=-6.0+.35*i+R.uniform(-.1,.1),-6.3+.35*math.sin(i); cyl('f0e4cc',x,y,0,.05,.2,kind='plant'); ball('d8553f',x,y,.22,.14,(1,1,.65),'flower',14,.7)
# ---- you, your fox, two wild rabbits
def grp(e,wool=1):
    for q in e.children_recursive if hasattr(e,'children_recursive') else []: tag(q,'figure',wool*1.6,.022)
sq=Matrix.Diagonal((1,.16,1,1)) if PAPER else Matrix.Identity(4)
M=Matrix.Translation((-.75,-2.7,0))@sq@Matrix.Rotation(.35,4,'Z')@Matrix.Scale(1.42,4); k=dict(skin=mat('efc3a0'),hair=mat('6a3f2c'),top=mat('c8553d'),legs=mat('3f5568'),shoe=mat('5a3a28'),eye=mat('20160f'))
e=person(M,k,.55,-.25); bpy.context.view_layer.update(); grp(e); e2=group([prim('ball',mat('f0c060'),(0,-.01,.63),s=(.175,.15,.065)),prim('ball',mat('f0c060'),(.10,-.15,.52),s=(.045,.03,.11))],M); bpy.context.view_layer.update(); grp(e2,.8)
fur={'coat':mat('d9742e'),'default':mat('d9742e'),'cream':mat('f6ead6'),'saddle':mat('bf5f24'),'sock':mat('4a2c22'),'brush':mat('d9742e'),'nose':mat('1c1210'),'eyes':mat('1c1210')}
def beast(kind,x,y,rz,sc,m,act,fr):
    M=Matrix.Translation((x,y,0))@sq@Matrix.Rotation(rz,4,'Z')@Matrix.Scale(sc,4)
    try: tag(critter(kind,M,m,act,fr),'figure',2.,.028)
    except Exception as ex: print('beast',kind,ex)
beast('fox',.75,-3.0,-.8,2.15,fur,'trot',3)
wr={'default':mat('cdb79a'),'coat':mat('cdb79a'),'head':mat('cdb79a'),'saddle':mat('b89f80'),'cream':mat('f3e8d6'),'brush':mat('f8f0e2'),'eyes':mat('1c1210'),'nose':mat('b06a6a')}
with bpy.data.libraries.load(SRC+'rabbit.blend') as (f,t): print('rabbit',list(f.actions),list(f.materials))
beast('rabbit',-2.3,-.9,2.3,1.7,wr,'idle',1); beast('rabbit',4.3,-1.35,-2.2,1.6,wr,'idle',1)
bpy.context.view_layer.update()
# ---- wool: real fibres over everything
if FELT:
    dg=bpy.context.evaluated_depsgraph_get(); by={}
    for o,w,ln in FIB:
        ev=o.evaluated_get(dg); me=ev.to_mesh(); me.calc_loop_triangles(); nt=len(me.loop_triangles)
        if not nt: continue
        v=np.empty(len(me.vertices)*3,'f'); me.vertices.foreach_get('co',v); v=v.reshape(-1,3); tr=np.empty(nt*3,'i'); me.loop_triangles.foreach_get('vertices',tr); tr=tr.reshape(-1,3); mi=np.empty(nt,'i'); me.loop_triangles.foreach_get('material_index',mi); A=np.array(o.matrix_world); v=v@A[:3,:3].T+A[:3,3]; p=v[tr]; cr=np.cross(p[:,1]-p[:,0],p[:,2]-p[:,0]); ar=np.linalg.norm(cr,axis=1)/2
        if ar.sum()<=0: continue
        nrm=cr/(2*ar[:,None]+1e-9); big=ln>.07; n=int(min(130000,ar.sum()*w*(300 if big else 480))); f=N.choice(nt,n,p=ar/ar.sum()); a,b=N.random((2,n)); fl_=a+b>1; a[fl_],b[fl_]=1-a[fl_],1-b[fl_]; P=p[f,0]+a[:,None]*(p[f,1]-p[f,0])+b[:,None]*(p[f,2]-p[f,0]); nn=nrm[f]
        ok=(np.abs(P[:,0])<10.5)&(P[:,1]>-10)&((nn[:,1]*-math.cos(EL)+nn[:,2]*math.sin(EL))>-.35); P,nn,f=P[ok],nn[ok],f[ok]
        for m_ in set(mi[f]): q=mi[f]==m_; by.setdefault((o.data.materials[m_].name),[]).append((P[q],nn[q],np.full(q.sum(),ln)))
        ev.to_mesh_clear()
    tot=0
    for name,l in by.items():
        if name.split('.')[0] in('20160f','1c1210','efc3a0'): continue   # eyes, noses and faces stay smooth
        P=np.concatenate([a for a,_,_ in l]); nn=np.concatenate([a for _,a,_ in l]); ln=np.concatenate([a for *_,a in l])[:,None]*N.uniform(.5,1.5,(len(P),1)); n=len(P); tot+=n; d1=nn*.35+N.normal(size=(n,3))*.75; d2=N.normal(size=(n,3))*.9-nn*.35
        c=np.stack([P-nn*.01,P+d1*ln*.5,P+(d1+d2)*ln*.5,P+(d1+d2*1.5+N.normal(size=(n,3))*.5)*ln*.5],1).reshape(-1,3); h=bpy.data.hair_curves.new('w'); h.add_curves([4]*n); h.attributes['position'].data.foreach_set('vector',c.ravel().astype('f')); r=h.attributes.new('radius','FLOAT','POINT'); r.data.foreach_set('value',np.tile([.0075,.007,.006,.003],n).astype('f')); o=bpy.data.objects.new('w',h); bpy.context.collection.objects.link(o); h.materials.append(bpy.data.materials[name])
    print('fibres',tot,flush=True)
# ---- camera and light
o=cam((0,0,0),(math.pi/2-EL,0,0),ortho=17.4); up=Vector((0,math.sin(EL),math.cos(EL))); o.location=Vector((0,-30*math.cos(EL),30*math.sin(EL)))+up*1.45; o.data.clip_end=200
if FELT or PAPER:
    c=o.data; c.type='PERSP'; c.lens=110; dist=17.4/36*110; o.location=up*1.45+Vector((0,-dist*math.cos(EL),dist*math.sin(EL))); c.dof.use_dof=True; c.dof.focus_distance=dist-1; c.dof.aperture_fstop=.16
    world('dfe6ee',.65 if FELT else .75); light((0,0,0),'ffe2bd',3.6 if FELT else 3.3,.05,'SUN',(math.radians(46),0,math.radians(-40))); s.view_settings.look='AgX - Medium High Contrast'; s.view_settings.exposure=.22 if FELT else .1
if OIL:
    world('8a9ff5',1.15); light((0,0,0),'ffdcae',4.4,.02,'SUN',(math.radians(50),0,math.radians(-48))); s.view_settings.look='AgX - High Contrast'; s.view_settings.exposure=.15
if PAGE:
    world('ffffff',0); light((0,0,0),'ffffff',3.14,.002,'SUN',(math.radians(44),0,math.radians(-40))); s.view_settings.view_transform='Standard'; s.cycles.use_denoising=False; s.cycles.max_bounces=0; s.cycles.diffuse_bounces=0
    vl=bpy.context.view_layer; vl.use_pass_normal=vl.use_pass_diffuse_color=vl.use_pass_z=vl.use_pass_diffuse_direct=vl.use_pass_object_index=True
    get=exr(os.path.abspath('page')); np.savez('page.npz',col=get('Diffuse Color','RGB'),n=get('Normal','XYZ'),d=get('Diffuse Direct','RGB'),z=get('Depth','Z'),k=get('Object Index','X'))
else: s.render.filepath=os.path.abspath(STYLE+'.png'); s.render.image_settings.file_format='PNG'; bpy.ops.render.render(write_still=True)
