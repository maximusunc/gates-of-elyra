"""Modelling clay for the Riverbank: the clay itself, and the shapes everything there is made of. bake.py photographs them; plan.py says where they are."""
import sys,os; HERE=os.path.dirname(os.path.abspath(__file__)); sys.path[:0]=[HERE,HERE+'/../softwood',HERE+'/../oilpaint']
from base import *
import base as B, importlib.util, plan as P_
q_=importlib.util.spec_from_file_location('oil',HERE+'/../oilpaint/scene.py'); O=importlib.util.module_from_spec(q_); q_.loader.exec_module(O)
rng.seed(3); thing,tag=O.thing,O.tag; bank,brook,trail,ease=P_.bank,P_.brook,P_.trail,P_.ease; VIEW=[(-1e9,1e9)]      # (only what's between these is really made)
# ---- clay: marbled, never quite smooth, with the maker's fingerprints in it
CL={}
def clay(c,c2=None,marb=.30,pr=1.,score=0,gloss=.42,pad=False,small=1.):
    k=(c,c2,marb,pr,score,gloss,pad,small)
    if k in CL: return CL[k]
    m=bpy.data.materials.new('clay'); CL[k]=m; m.use_nodes=True; t=m.node_tree; L=t.links.new; p=t.nodes['Principled BSDF']
    def N(ty,**kw):
        n=t.nodes.new('ShaderNode'+ty)
        for a,b in kw.items(): setattr(n,a,b) if hasattr(n,a) else n.inputs[a].__setattr__('default_value',b)
        return n
    def math_(op,a,b=None,c_=None):
        n=N('Math',operation=op)
        for i,v in enumerate((a,b,c_)):
            if v is None: continue
            if isinstance(v,(int,float)): n.inputs[i].default_value=v
            else: L(v,n.inputs[i])
        return n.outputs[0]
    def noise(sc,det=3,vec=None): n=N('TexNoise',Scale=sc,Detail=det); L(vec or pos,n.inputs['Vector']); return n.outputs[0]
    def ramp(v,a,b): n=N('MapRange',interpolation_type='SMOOTHSTEP'); L(v,n.inputs[0]); n.inputs[1].default_value=a; n.inputs[2].default_value=b; return n.outputs[0]
    pos=t.nodes.new('ShaderNodeNewGeometry').outputs['Position']
    if pad: a=N('Attribute'); a.attribute_name='col'; base=a.outputs['Color']
    else: a=N('RGB'); a.outputs[0].default_value=lin(c); base=a.outputs[0]
    st=N('Mapping'); st.inputs['Scale'].default_value=(1,2.6,2.2); st.inputs['Rotation'].default_value=(.3,.2,.5); L(pos,st.inputs[0])
    mk=ramp(noise(1.3/small,4,st.outputs[0]),.50,.60); mix=N('Mix',data_type='RGBA'); L(math_('MULTIPLY',mk,marb),mix.inputs[0]); L(base,mix.inputs[6])
    if c2: mix.inputs[7].default_value=lin(c2)
    else: h=N('HueSaturation',Value=1.30,Saturation=.86); L(base,h.inputs['Color']); L(h.outputs[0],mix.inputs[7])
    sp=ramp(noise(34,1),.70,.74); m2=N('Mix',data_type='RGBA'); L(math_('MULTIPLY',sp,.16),m2.inputs[0]); L(mix.outputs[2],m2.inputs[6]); m2.inputs[7].default_value=lin('fff4dc'); L(m2.outputs[2],p.inputs['Base Color'])      # a fleck of another clay
    H=math_('ADD',math_('MULTIPLY',noise(3.2/small,2),.055*small),math_('MULTIPLY',noise(30,3),.0035))
    if pr:
        wv=.036*(.6+.4*small); wob=math_('MULTIPLY',noise(2.2/small,2),9.)
        if pad: a=N('Attribute'); a.attribute_name='lp'; d=N('VectorMath',operation='LENGTH'); L(a.outputs['Vector'],d.inputs[0]); ph=math_('MULTIPLY',d.outputs['Value'],6.283/wv); mask=ramp(noise(1.1,1),.40,.52)
        else: v=N('TexVoronoi',Scale=1.5/small); L(pos,v.inputs['Vector']); ph=math_('MULTIPLY',v.outputs['Distance'],6.283/(wv*1.5/small)); sx=N('SeparateColor'); L(v.outputs['Color'],sx.inputs[0]); mask=math_('MULTIPLY',ramp(v.outputs['Distance'],.52,.34),math_('LESS_THAN',sx.outputs[0],.62))
        H=math_('ADD',H,math_('MULTIPLY',math_('MULTIPLY',math_('SINE',math_('ADD',ph,wob)),mask),.0030*pr*(.6+.4*small)))
    if score:                # drawn on with a wooden tool
        w=N('TexWave',wave_type='BANDS',bands_direction='X' if score<0 else 'Z',Scale=abs(score),Distortion=4.,Detail=2); w.inputs['Detail Scale'].default_value=.8; L(pos,w.inputs['Vector']); H=math_('ADD',H,math_('MULTIPLY',math_('POWER',w.outputs[1],.4),.030*small))
    b=N('Bump',Strength=1.,Distance=1.); L(H,b.inputs['Height']); L(b.outputs[0],p.inputs['Normal'])
    p.inputs['Roughness'].default_value=gloss; p.inputs['Specular IOR Level'].default_value=.42; p.inputs['Subsurface Weight'].default_value=.12; p.inputs['Subsurface Radius'].default_value=(.2,.12,.08); p.inputs['Subsurface Scale'].default_value=.25
    m['rgb']=list(lin(c)[:3]); return m
def pebbles(P,N,D,l,w,t,col,wet,sub=2):
    """Many stones at once. P middles, N which way is up for each, D which way it lies, l w t half its length, width and thickness, col (linear), wet 0..1."""
    m=len(P)
    if not m: return
    bm=bmesh.new(); bmesh.ops.create_icosphere(bm,subdivisions=sub,radius=1); bm.verts.ensure_lookup_table(); U=np.array([v.co for v in bm.verts]); F=np.array([[v.index for v in f.verts] for f in bm.faces]); bm.free(); k=len(U); r_=nr
    N=N/np.linalg.norm(N,axis=1,keepdims=True); D=D-N*(D*N).sum(1,keepdims=True); D=D/(np.linalg.norm(D,axis=1,keepdims=True)+1e-9); B_=np.cross(N,D); e=.86; Q=np.sign(U)*abs(U)**e; ph=r_.uniform(0,6.28,(m,4)); am=r_.normal(0,.075,(m,4)); X,Y,Z_=Q[None,:,0],Q[None,:,1],Q[None,:,2]
    wob=1+am[:,:1]*np.sin(2*np.arctan2(Y,X)+ph[:,:1])*(1-Z_**2)+am[:,1:2]*np.sin(3*np.arctan2(Y,X)+ph[:,1:2])*(1-Z_**2)+am[:,2:3]*np.sin(X*2.2+ph[:,2:3])+am[:,3:4]*np.sin(Y*2.4+Z_+ph[:,3:4]); x,y,z=X*wob*l[:,None],Y*wob*w[:,None],Z_*wob*t[:,None]
    V=P[:,None]+D[:,None]*x[...,None]+B_[:,None]*y[...,None]+N[:,None]*z[...,None]; me=bpy.data.meshes.new('peb'); me.vertices.add(m*k); me.vertices.foreach_set('co',V.astype('f').ravel()); f=(F[None]+(np.arange(m)*k)[:,None,None]).reshape(-1,3); me.loops.add(f.size); me.loops.foreach_set('vertex_index',f.astype('i').ravel()); me.polygons.add(len(f)); me.polygons.foreach_set('loop_start',(np.arange(len(f))*3).astype('i')); me.update(calc_edges=True); me.shade_smooth()
    th=r_.uniform(0,6.28,m)[:,None]; lp=np.stack([X*np.cos(th)+Y*np.sin(th),Y*np.cos(th)-X*np.sin(th),np.broadcast_to(Z_,x.shape)],-1); rs=np.c_[th[:,0],r_.random(m),wet]; A=lambda n,ty,v:me.attributes.new(n,ty,'POINT').data.foreach_set('color' if ty=='FLOAT_COLOR' else 'vector',v.astype('f').ravel())
    A('col','FLOAT_COLOR',np.repeat(np.c_[col,np.ones(m)],k,0)); A('lp','FLOAT_VECTOR',lp); A('rs','FLOAT_VECTOR',np.repeat(rs,k,0)); me.materials.append(clay('888888',pad=True,marb=.05)); link(bpy.data.objects.new('peb',me))
mat=clay
# ---- pads: a bit of clay put down and smeared with a thumb
PADS=[]
def pad(c,n,d,l,w,col,th=.06,lip=.05): q=(tuple(c),tuple(n),tuple(d),l,w,*hexf(col)*rng.uniform(.94,1.06),th,lip,rng.random()*99); any(a<c[0]*PX+X0<b for a,b in VIEW) and PADS.append(q)
def lay():
    if not PADS: return
    c=np.array([p[0] for p in PADS]); n=np.array([p[1] for p in PADS],float); d=np.array([p[2] for p in PADS],float); q=np.array([p[3:] for p in PADS]); m=len(PADS); PADS.clear()
    n/=np.linalg.norm(n,axis=1,keepdims=True); d-=n*(d*n).sum(1,keepdims=True); d/=np.linalg.norm(d,axis=1,keepdims=True)+1e-9; b=np.cross(n,d); S=22; RR=np.array([.30,.55,.74,.88,.97,1.03]); a=np.linspace(0,2*np.pi,S,False)
    r=np.r_[0,np.repeat(RR,S)]; an=np.r_[0,np.tile(a,len(RR))]; l,w,th,lip,sd=q[:,0],q[:,1],q[:,5],q[:,6],q[:,7]
    wob=1+.07*np.sin(2*an[None]+sd[:,None])+.06*np.sin(3*an[None]+sd[:,None]*2)+.035*np.sin(5*an[None]+sd[:,None]*3); u=r*np.cos(an)*wob; v=r*np.sin(an)*wob*(1+.16*np.cos(an)); z=(1-r**5)[None]*(th[:,None]+lip[:,None]*np.clip(u,-.6,1)*np.exp(-((r-.80)/.22)**2)-.35*th[:,None]*np.exp(-((u-.15)**2+v*v)/.16))-.5*th[:,None]*(r>1)
    P=c[:,None]+d[:,None]*(u*l[:,None])[...,None]+b[:,None]*(v*w[:,None])[...,None]+n[:,None]*z[...,None]; k=P.shape[1]
    F=[(0,1+i,1+(i+1)%S) for i in range(S)]+[(1+j*S+i,1+(j+1)*S+i,1+(j+1)*S+(i+1)%S,1+j*S+(i+1)%S) for j in range(len(RR)-1) for i in range(S)]; T=np.array([f for f in F if len(f)==3]); Q=np.array([f for f in F if len(f)==4]); off=(np.arange(m)*k)[:,None,None]
    t_=(T[None]+off).reshape(-1,3); q_=(Q[None]+off).reshape(-1,4); me=bpy.data.meshes.new('pads'); me.vertices.add(m*k); me.vertices.foreach_set('co',P.astype('f').ravel()); lo=np.r_[t_.ravel(),q_.ravel()]; me.loops.add(len(lo)); me.loops.foreach_set('vertex_index',lo.astype('i')); me.polygons.add(len(t_)+len(q_)); me.polygons.foreach_set('loop_start',np.r_[np.arange(len(t_))*3,len(t_)*3+np.arange(len(q_))*4].astype('i')); me.update(calc_edges=True); me.shade_smooth()
    me.attributes.new('col','FLOAT_COLOR','POINT').data.foreach_set('color',np.repeat(np.c_[q[:,2:5],np.ones(m)],k,0).astype('f').ravel()); me.attributes.new('lp','FLOAT_VECTOR','POINT').data.foreach_set('vector',np.stack([u*l[:,None]+.55*l[:,None],v*w[:,None],0*u],-1).astype('f').ravel())
    me.materials.append(clay('888888',pad=True,marb=.05)); link(bpy.data.objects.new('pads',me)); tag()
Z=Vector((0,0,1)); ndir=lambda a:Vector((math.cos(a),math.sin(a),0))
def crown(c0,lobes,cols,k=1.):
    """Lobes of clay with leaf after leaf pressed on, from the bottom up."""
    for a,b,c,r in lobes:
        o=c0+Vector((a,b,c))*k; r=r*k; ball(mat(cols[2]),o,r*.96,(1,1,.95),.08,sub=3); n=int(95*r*r)+10
        for i in range(n):
            z=-.75+1.72*(i+.5)/n; t=i*2.39996; h=math.sqrt(max(0,1-z*z)); d=Vector((h*math.cos(t),h*math.sin(t),z))
            if d.dot(BACK)<-.25: continue
            dn=Vector((d.x*d.z,d.y*d.z,-h)) if h>.05 else Vector((0,-1,0)); dn+=Vector((rng.gauss(0,.3),rng.gauss(0,.3),0)); lit=int(np.clip((d.z*.5+.5-d.x*.15)*3+rng.uniform(-.7,.7),0,2)); pad(o+d*r*1.0,d+dn*.32,dn,rng.uniform(.17,.25),rng.uniform(.13,.18),cols[2-lit],.05,.05)
LOB=[(0,0,0,.95),(-.72,-.1,-.12,.62),(.76,-.1,-.02,.66),(.1,-.1,.72,.74),(-.4,-.3,.42,.55),(.6,-.2,.55,.52),(0,-.55,-.22,.6)]
GR=(('a8cc52','79ae45','4c8440'),('8fc064','5f9f52','3f7a48'),('d8b24a','c48a38','96602c'),('b9d05a','8db548','5a8a3c'))
def tree(x,y,kind,g=0,k=1.):
    p=at(x,y); thing('trunk',y-.1); th=(1.05 if kind=='round' else .5)*k; bark=mat('8a5a3a',c2='b58258',marb=.6,score=-3.2)
    tube(bark,smooth([p+Vector((0,0,-.05)),p+Vector((.05,0,th*.6)),p+Vector((.12,0,th+.7))],10),list(np.linspace(.25,.16,10)*k)); [tube(bark,[p+Vector((math.cos(a)*.48,math.sin(a)*.40,.0)),p+Vector((math.cos(a)*.27,math.sin(a)*.2,.09)),p+Vector((math.cos(a)*.1,math.sin(a)*.07,.42))],[.06,.12,.15]) for a in(-2.8,-1.5,-.3,1.,2.2)]; tag(); thing('leaf',y)
    if kind=='round': crown(p+Vector((.12,0,th+.95*k)),LOB,GR[g],1.18*k)
    else:
        C=('6fae7a','3f8a68','2a6a5c')
        for j in range(6):
            z=(.62+j*.50)*k; R_=(1.06-.165*j)*k; ball(mat(C[2]),p+Vector((.03*j,0,z+.18)),R_*.72,(1,1,.62),.05,sub=3); n=max(6,int(R_*26))
            for row in(0,1,2):
                for a in range(n): t=2*math.pi*(a+.5*(row%2))/n+rng.uniform(-.06,.06); d=ndir(t); pad(p+Vector((.03*j,0,z+row*.15*k))+d*R_*(.86-.26*row),d+Z*(.75+.25*row),d-Z*.8,.25*k,.13*k,C[int(np.clip(1-row*.5+rng.uniform(-.3,.9),0,2))],.05,.05)
        ball(mat(C[0]),p+Vector((.17,0,3.55*k)),.16*k,(.8,.8,1.8),.1,sub=3)
    lay(); tag()
def slab(c,p,sx,sy,sz,rz=0,**k):
    bm=bmesh.new(); bmesh.ops.create_cube(bm,size=2); bmesh.ops.subdivide_edges(bm,edges=bm.edges[:],cuts=7,use_grid_fill=True); v0=Vector((rng.random()*50,3,1))
    for v in bm.verts: q=v.co.copy(); w_=Vector(q); m_=max(abs(q.x),abs(q.y),abs(q.z)); l=(abs(q.x)**6+abs(q.y)**6+abs(q.z)**6)**(1/6); q/=l; v.co=Vector((q.x*sx,q.y*sy,q.z*sz))*(1+.05*MN.noise(w_*1.3+v0))+Vector((0,0,.03*MN.noise(w_*1.1-v0)))
    me=bpy.data.meshes.new('s'); bm.to_mesh(me); bm.free(); me.shade_smooth(); me.materials.append(mat(c,**k)); o=link(bpy.data.objects.new('s',me)); o.matrix_world=put(p,('Z',rz)); return o
def bridge():
    thing('bridge',-8000); x,y=P_.BRIDGE; C=('b9824e','a8703f','c8945c','9c6639')
    for s_ in(-1,1): tube(mat('7a4c2e',marb=.5),[at(x-36,y+s_*17,.10),at(x,y+s_*17,.22),at(x+36,y+s_*17,.10)],.10)
    for i in range(9): q=(i-4)/4; slab(C[i%4],at(x+q*32,y,.26-.10*q*q),.118,.80,.075,rng.uniform(-2.5,2.5),marb=.6,c2='8a5a34' if i%2 else 'd9ab74',score=-5.5)
    tag()
    for s_ in(-1,1):
        thing('bridge',y+s_*20); post=mat('8a5835',marb=.5)
        for q in(-1,0,1): h=.95 if q else 1.02; b=at(x+q*33,y+s_*20,.0); tube(post,[b,b+Z*h],.095,.085); ball(mat('c8945c'),b+Z*(h+.03),.13,(1,1,.75),.05,sub=3)
        for z in(.50,.84): (lambda q_:tube(mat('b9824e',marb=.5),q_,.062))([at(x+t*35,y+s_*20,z+.06*(1-t*t)+.012*math.sin(t*9)) for t in np.linspace(-1,1,16)])
        tag()
def duck(x,y,k,c,hd,rz=180):
    thing('pet',y+2); m=put(at(x,y,-.13),('Z',rz))@Matrix.Scale(k,4); g=lambda a,b,h=0:m@Vector((a,b,h)); b=ball(mat(c,small=.6,marb=.35),g(0,0,.12),.30*k,(1.35,.9,.8),.06,sub=4); ball(mat(c,small=.6),g(-.38,0,.24),.13*k,(1.3,.8,.8),.05,sub=3); ball(mat(hd,small=.6),g(.30,0,.46),.19*k,(1,.95,.95),.04,sub=4); ball(mat('f0a030',pr=0),g(.50,0,.42),.09*k,(1.3,1,.5),.03,sub=3)
    [pad(g(-.05,s_*.26,.20),Vector((0,s_,.5)),m.to_3x3()@Vector((-1,0,.25)),.24*k,.13*k,'b98553' if k>.8 else 'f2d06a',.05*k,.05*k) for s_ in(-1,1)]; lay(); [ball(bead(),g(.40,s_*.14,.52),.028*k,sub=2,lump=0) for s_ in(-1,1)]; tag()
    thing('water',-7500,wet=1); [tube(mat('f2f8f5',pr=0),[g(-.1-t*.9*q,s_*(.30+t*.35*q),-.02) for t in np.linspace(0,1,9)],[.04*k*math.sin(math.pi*max(.06,min(.94,i/8)))**.5 for i in range(9)]) for s_ in(-1,1) for q in(1,)]; tag()
# ---- the land
def near(x): return any(a<x<b for a,b in VIEW)
def ground():
    """Thumbed dabs of clay: grass, a trodden path, sand along the water, and gravel where the river leaves things."""
    a_,b_=P_.X0-40,P_.X1+40; XS=[x for x in np.arange(a_,b_,8.) if near(x) or near(x+40) or near(x-40)]; thing('grass',-9999); g=mat('5f8f3a')
    mesh([at(x,y,-.03) for x in XS for y in(-420,bank(x)-1)],[(2*i+1,2*i+3,2*i+2,2*i) for i in range(len(XS)-1) if XS[i+1]-XS[i]<9],g,False); tag()
    G=('699c40','72a441','7aac43','82b245','8ab848','75a642'); G2=('5b9450','649c52','6ea556','7cae5c','88b663','68a05a'); S_=('d9b781','d3b079','dfbf8b'); T_=('b98757','bf8e5d','b38051','c4945f')
    half=lambda x:15*ease((x-P_.TRAIL[0])/26)*ease((P_.TRAIL[1]-x)/70); beach=lambda x:15+13*ease((120-x)/70)*ease((x+168)/40); span=b_-a_; thing('grass',-9998); n=0
    while n<3000*span/730:
        x,y=rng.uniform(a_,b_),rng.uniform(-300,34); k=abs(y-trail(x)); bk=bank(x)-y; h=half(x)
        if abs(x-brook(y))<21 or bk<beach(x) or (h>2 and k<h): continue
        q=MN.noise(Vector((x*.011,y*.018,2))); lower=ease((x+220*MN.noise(Vector((x*.004,y*.01,4)))-900)/700)        # (down the river it's cooler and bluer)
        c=(G2 if rng.random()<lower else G)[int(np.clip((q+.5)*6+rng.uniform(-.7,.7)-1.3*ease((-150-y)/50),0,5))]; a=1.6*MN.noise(Vector((x*.006,y*.009,7)))+rng.uniform(-.45,.45)-.35
        pad(at(x,y,rng.uniform(-.03,.07)),Z-ndir(a)*.13+Vector((rng.gauss(0,.04),rng.gauss(0,.04),0)),ndir(a),rng.uniform(.34,.58),rng.uniform(.20,.30),c); n+=1
    lay(); thing('trail',-9000)
    for _ in range(int(660*span/730)):
        x=rng.uniform(a_,b_); h=half(x); y=trail(x)+rng.gauss(0,1)*h*.5; a=rng.uniform(-.3,.3)-.9*ease((70-x)/90)
        if h<3 or abs(y-trail(x))>h+2 or abs(x-brook(y))<20: continue
        pad(at(x,y,.055+rng.uniform(0,.03)),Z-ndir(a)*.16,ndir(a),rng.uniform(.36,.6),rng.uniform(.17,.26),rng.choice(T_),.05,.04)
    lay(); thing('sand',-8900)
    for _ in range(int(760*span/730)):
        x=rng.uniform(a_,b_); y=bank(x)-rng.uniform(0,beach(x)+1); a=rng.uniform(-.35,.35)
        if abs(x-brook(y))<19 or rng.random()>.84*beach(x)/15: continue
        pad(at(x,y,.05+rng.uniform(0,.03)),Z-ndir(a)*.16+Vector((0,-.12,0)),ndir(a),rng.uniform(.3,.5),rng.uniform(.14,.22),rng.choice(S_),.05,.04)
    lay(); q=[]
    for _ in range(1500):
        x=rng.uniform(-166,110); y=bank(x)-abs(rng.gauss(0,1))*10+1; r=rng.choice((1.4,1.8,2.2,2.8,3.4))
        if rng.random()>ease((106-x)/40) or any((x-a)**2+((y-b)*1.3)**2<(r+s_)**2*.62 for a,b,s_ in q): continue
        q.append((x,y,r))
    q=[p for p in q if near(p[0])]
    if q:
        k=len(q); r=np.array([p[2] for p in q])/PX; x=np.array([tuple(at(p[0],p[1],.10+p[2]*.008)) for p in q]); pebbles(x,np.c_[nr.normal(0,.12,(k,2)),np.ones(k)],nr.normal(0,1,(k,3)),r*1.25,r*1.05,r*.62,np.array([hexf(('b8a68c','a3937e','8c7f72','ddcfb6','b98a68','c9a884')[int(p[0]*7+p[1]*3)%6]) for p in q]),np.zeros(k),3); tag()
    for k,(dy,z,r,c) in enumerate(((2,-.04,.10,'b98a58'),(4,-.16,.11,'96683f'))):
        for l,h in((a_,P_.BROOK[-1][0]-11),(P_.BROOK[-1][0]+12,b_)):
            X_=[x for x in np.arange(l,h,5) if near(x) or near(x+20) or near(x-20)]; len(X_)>2 and max(np.diff(X_))<6 and tube(mat(c,marb=.4),[at(x,bank(x)+dy,z+.02*math.sin(x*.1)) for x in X_],r)
    tag()
