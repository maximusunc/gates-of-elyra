"""The Brook Bridge on the Riverbank, to the world's own plan, for two sample pictures of how the world could look (docs/world-mediums-design.md):
  scene.py <out dir> <width> <samples> 795,-50,640 clay      the finished picture, everything modelled in clay
  scene.py <out dir> <width> <samples> 795,-50,640 stones    the same, laid in river stones: dry ones pale, wet ones deep and bright"""
import sys,os; MODE=sys.argv.pop(5); HERE=os.path.dirname(os.path.abspath(__file__)); sys.path[:0]=[HERE+'/../softwood',HERE+'/../oilpaint']
from base import *
import base as B, importlib.util
q_=importlib.util.spec_from_file_location('oil',HERE+'/../oilpaint/scene.py'); O=importlib.util.module_from_spec(q_); q_.loader.exec_module(O)
FILM=MODE=='film'; CLAY=MODE in('clay','film'); W0=json.load(open(REPO+'server/priv/world_seeds/riverbank.json')); BR=W0['riverbank']['brook']['path']; rng.seed(3); thing,tag=O.thing,O.tag
# ---- clay: marbled, never quite smooth, with the maker's fingerprints in it
CL={}; DRIFT=[]; TM=[0.]; BF={}
def clay(c,c2=None,marb=.30,pr=1.,score=0,gloss=.42,pad=False,small=1.,flow=None):
    k=(c,c2,marb,pr,score,gloss,pad,small,flow)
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
    if flow is not None: DRIFT.append((flow,N('VectorMath',operation='ADD'))); L(pos,DRIFT[-1][1].inputs[0]); pos=DRIFT[-1][1].outputs[0]      # the clay is carried along, its marbling and prints with it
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
# ---- river stones: one material for all of them, told by each stone's own numbers what it is like (rs: a turn, a kind, how wet)
ST={}
def stone(c,many=False,polish=.5,grain=1.):
    k=(c,many,polish,grain)
    if k in ST: return ST[k]
    m=bpy.data.materials.new('stone'); ST[k]=m; m.use_nodes=True; t=m.node_tree; L=t.links.new; p=t.nodes['Principled BSDF']
    def nd_(ty,*i,**kw):
        n=t.nodes.new('ShaderNode'+ty); [setattr(n,a,b) for a,b in kw.items()]
        for j,v in enumerate(i):
            if v is not None: (n.inputs[j].__setattr__('default_value',v) if isinstance(v,(int,float,tuple)) else L(v,n.inputs[j]))
        return n
    mt=lambda op,*i:nd_('Math',*i,operation=op).outputs[0]
    def noise(v,sc,det=3): n=nd_('TexNoise',v); n.inputs['Scale'].default_value=sc; n.inputs['Detail'].default_value=det; return n.outputs[0]
    ramp=lambda v,a,b:nd_('MapRange',v,a,b,interpolation_type='SMOOTHSTEP').outputs[0]
    def mixc(f,a,b): n=nd_('Mix',data_type='RGBA'); L(f,n.inputs[0]) if not isinstance(f,float) else n.inputs[0].__setattr__('default_value',f); L(a,n.inputs[6]); n.inputs[7].default_value=(*b,1); return n.outputs[2]
    pos=nd_('NewGeometry').outputs['Position']; at_=lambda n,o:nd_('Attribute',attribute_name=n).outputs[o]
    if many: base=at_('col','Color'); q=nd_('SeparateXYZ',at_('lp','Vector')).outputs; z=nd_('SeparateXYZ',at_('rs','Vector')).outputs; u=mt('ADD',q[0],mt('MULTIPLY',noise(pos,5.),.5)); kd=z[1]; wt=z[2]
    else: g=nd_('RGB'); g.outputs[0].default_value=lin(c); base=g.outputs[0]
    mo=nd_('MapRange',noise(pos,6.5,5),.3,.7,1-.24*grain,1+.20*grain).outputs[0]; v=nd_('VectorMath',base,operation='SCALE'); L(mo,v.inputs['Scale']); col=v.outputs[0]; fi=noise(pos,48,2)
    dk,li=mt('MULTIPLY',ramp(fi,.60,.68),.45*grain),mt('MULTIPLY',ramp(fi,.40,.32),.40*grain)
    if many:
        dk=mt('MULTIPLY',dk,mt('LESS_THAN',kd,.45)); li=mt('MULTIPLY',li,mt('LESS_THAN',kd,.35)); ve=mt('MULTIPLY',mt('MULTIPLY',ramp(mt('ABSOLUTE',mt('SUBTRACT',u,.35)),.13,.05),mt('LESS_THAN',mt('ABSOLUTE',mt('SUBTRACT',kd,.60)),.07)),.85); ba=mt('MULTIPLY',mt('MULTIPLY',ramp(mt('SINE',mt('MULTIPLY',u,11.)),.0,.7),mt('GREATER_THAN',kd,.80)),.30)
    col=mixc(dk,col,(.02,.02,.025)); col=mixc(li,col,(.8,.78,.72))
    if many: col=mixc(ba,col,(.75,.70,.62)); col=mixc(ve,col,(.88,.84,.76))
    L(col,p.inputs['Base Color']); b=nd_('Bump'); b.inputs['Strength'].default_value=.5; b.inputs['Distance'].default_value=.012; L(noise(pos,26,4),b.inputs['Height']); L(b.outputs[0],p.inputs['Normal']); p.inputs['Specular IOR Level'].default_value=.45
    if many: L(nd_('MapRange',wt,0.,1.,.78,.20).outputs[0],p.inputs['Roughness']); L(wt,p.inputs['Coat Weight']); p.inputs['Coat Roughness'].default_value=.06
    else: p.inputs['Roughness'].default_value=.8-.5*polish; p.inputs['Coat Weight'].default_value=.35*polish; p.inputs['Coat Roughness'].default_value=.15
    m['rgb']=list(lin(c)[:3]); return m
wetten=lambda c,w:(lambda d:np.clip(c*(1-w)+w*np.clip(d.mean(-1,keepdims=True)+(d-d.mean(-1,keepdims=True))*1.35,0.002,1),0,1))(np.clip(c,0,1)**1.38*.84)
def pebbles(P,N,D,l,w,t,col,wet,sub=2):
    """Many stones at once. P middles, N which way is up for each, D which way it lies, l w t half its length, width and thickness, col (linear), wet 0..1."""
    m=len(P)
    if not m: return
    bm=bmesh.new(); bmesh.ops.create_icosphere(bm,subdivisions=sub,radius=1); bm.verts.ensure_lookup_table(); U=np.array([v.co for v in bm.verts]); F=np.array([[v.index for v in f.verts] for f in bm.faces]); bm.free(); k=len(U); r_=nr
    N=N/np.linalg.norm(N,axis=1,keepdims=True); D=D-N*(D*N).sum(1,keepdims=True); D=D/(np.linalg.norm(D,axis=1,keepdims=True)+1e-9); B_=np.cross(N,D); e=.86; Q=np.sign(U)*abs(U)**e; ph=r_.uniform(0,6.28,(m,4)); am=r_.normal(0,.075,(m,4)); X,Y,Z_=Q[None,:,0],Q[None,:,1],Q[None,:,2]
    wob=1+am[:,:1]*np.sin(2*np.arctan2(Y,X)+ph[:,:1])*(1-Z_**2)+am[:,1:2]*np.sin(3*np.arctan2(Y,X)+ph[:,1:2])*(1-Z_**2)+am[:,2:3]*np.sin(X*2.2+ph[:,2:3])+am[:,3:4]*np.sin(Y*2.4+Z_+ph[:,3:4]); x,y,z=X*wob*l[:,None],Y*wob*w[:,None],Z_*wob*t[:,None]
    V=P[:,None]+D[:,None]*x[...,None]+B_[:,None]*y[...,None]+N[:,None]*z[...,None]; me=bpy.data.meshes.new('peb'); me.vertices.add(m*k); me.vertices.foreach_set('co',V.astype('f').ravel()); f=(F[None]+(np.arange(m)*k)[:,None,None]).reshape(-1,3); me.loops.add(f.size); me.loops.foreach_set('vertex_index',f.astype('i').ravel()); me.polygons.add(len(f)); me.polygons.foreach_set('loop_start',(np.arange(len(f))*3).astype('i')); me.update(calc_edges=True); me.shade_smooth()
    th=r_.uniform(0,6.28,m)[:,None]; lp=np.stack([X*np.cos(th)+Y*np.sin(th),Y*np.cos(th)-X*np.sin(th),np.broadcast_to(Z_,x.shape)],-1); rs=np.c_[th[:,0],r_.random(m),wet]; A=lambda n,ty,v:me.attributes.new(n,ty,'POINT').data.foreach_set('color' if ty=='FLOAT_COLOR' else 'vector',v.astype('f').ravel())
    A('col','FLOAT_COLOR',np.repeat(np.c_[np.where((np.asarray(wet)>.5)&(np.asarray(wet)<.95),.62,1.)[:,None]*wetten(col,np.asarray(wet)[:,None]),np.ones(m)],k,0)); A('lp','FLOAT_VECTOR',lp); A('rs','FLOAT_VECTOR',np.repeat(rs,k,0)); me.materials.append(stone('888888',True)); link(bpy.data.objects.new('peb',me))
def strung(pts,r,cols,wet=0.,flat=.9,gap=.95):
    """Stones end to end along a line: a rail, a trunk."""
    P=smooth(pts,200); d=np.r_[0,np.cumsum(np.linalg.norm(np.diff(P,axis=0),axis=1))]; rr=np.interp(d,np.linspace(0,d[-1],len(r)),r) if hasattr(r,'__len__') else np.full(200,r); q=0; O_=[]
    while q<d[-1]: a=np.interp(q,d,rr); ln=a*flat*rng.uniform(.8,1.25); c=min(d[-1],q+ln); O_.append(([np.interp(c,d,P[:,j]) for j in range(3)],[np.interp(min(d[-1],c+.05),d,P[:,j])-np.interp(max(0,c-.05),d,P[:,j]) for j in range(3)],a,ln)); q+=2*ln*gap
    C=np.array([o[0] for o in O_]); T=np.array([o[1] for o in O_]); a=np.array([o[2] for o in O_]); ln=np.array([o[3] for o in O_]); S_=np.cross(T,np.array(BACK)); pebbles(C,T+nr.normal(0,.012,T.shape),S_,a*nr.uniform(.9,1.12,len(a)),a*nr.uniform(.9,1.1,len(a)),ln*1.05,np.array([hexf(rng.choice(cols)) for _ in a])*nr.uniform(.85,1.12,(len(a),1)),np.full(len(a),wet),3)
STONES=MODE=='stones'
def mat(c,**k): return clay(c,**k) if CLAY else stone(c,polish=.35)
O_flat=O.flat; O.flat=lambda c,rough=.9,vary=.12: clay(c,small=.42,marb=.16,pr=1.1,score={'7a3f22':7,'f08734':0}.get(c,0),gloss=.46) if CLAY else stone(c,polish=.8,grain=.6)
# ---- pads: a bit of clay put down and smeared with a thumb
PADS=[]
def pad(c,n,d,l,w,col,th=.06,lip=.05): PADS.append((tuple(c),tuple(n),tuple(d),l,w,*hexf(col)*rng.uniform(.94,1.06),th,lip,rng.random()*99))
def pads():
    if not PADS: return
    A=np.array(PADS); PADS.clear(); return A
def lay():
    if not PADS: return
    if STONES: q=np.array([(*p[0],*p[1],*p[2],*p[3:]) for p in PADS],float); PADS.clear(); pebbles(q[:,0:3]-q[:,3:6]*.02,q[:,3:6],q[:,6:9],q[:,9]*.84,q[:,10]*.98,q[:,10]*.52,q[:,11:14],np.zeros(len(q)),2); tag(); return
    c=np.array([p[0] for p in PADS]); n=np.array([p[1] for p in PADS],float); d=np.array([p[2] for p in PADS],float); q=np.array([p[3:] for p in PADS]); m=len(PADS); PADS.clear()
    n/=np.linalg.norm(n,axis=1,keepdims=True); d-=n*(d*n).sum(1,keepdims=True); d/=np.linalg.norm(d,axis=1,keepdims=True)+1e-9; b=np.cross(n,d); S=22; RR=np.array([.30,.55,.74,.88,.97,1.03]); a=np.linspace(0,2*np.pi,S,False)
    r=np.r_[0,np.repeat(RR,S)]; an=np.r_[0,np.tile(a,len(RR))]; l,w,th,lip,sd=q[:,0],q[:,1],q[:,5],q[:,6],q[:,7]
    wob=1+.07*np.sin(2*an[None]+sd[:,None])+.06*np.sin(3*an[None]+sd[:,None]*2)+.035*np.sin(5*an[None]+sd[:,None]*3); u=r*np.cos(an)*wob; v=r*np.sin(an)*wob*(1+.16*np.cos(an)); z=(1-r**5)[None]*(th[:,None]+lip[:,None]*np.clip(u,-.6,1)*np.exp(-((r-.80)/.22)**2)-.35*th[:,None]*np.exp(-((u-.15)**2+v*v)/.16))-.5*th[:,None]*(r>1)
    P=c[:,None]+d[:,None]*(u*l[:,None])[...,None]+b[:,None]*(v*w[:,None])[...,None]+n[:,None]*z[...,None]; k=P.shape[1]
    F=[(0,1+i,1+(i+1)%S) for i in range(S)]+[(1+j*S+i,1+(j+1)*S+i,1+(j+1)*S+(i+1)%S,1+j*S+(i+1)%S) for j in range(len(RR)-1) for i in range(S)]; T=np.array([f for f in F if len(f)==3]); Q=np.array([f for f in F if len(f)==4]); off=(np.arange(m)*k)[:,None,None]
    t_=(T[None]+off).reshape(-1,3); q_=(Q[None]+off).reshape(-1,4); me=bpy.data.meshes.new('pads'); me.vertices.add(m*k); me.vertices.foreach_set('co',P.astype('f').ravel()); lo=np.r_[t_.ravel(),q_.ravel()]; me.loops.add(len(lo)); me.loops.foreach_set('vertex_index',lo.astype('i')); me.polygons.add(len(t_)+len(q_)); me.polygons.foreach_set('loop_start',np.r_[np.arange(len(t_))*3,len(t_)*3+np.arange(len(q_))*4].astype('i')); me.update(calc_edges=True); me.shade_smooth()
    me.attributes.new('col','FLOAT_COLOR','POINT').data.foreach_set('color',np.repeat(np.c_[q[:,2:5],np.ones(m)],k,0).astype('f').ravel()); me.attributes.new('lp','FLOAT_VECTOR','POINT').data.foreach_set('vector',np.stack([u*l[:,None]+.55*l[:,None],v*w[:,None],0*u],-1).astype('f').ravel())
    me.materials.append(clay('888888',pad=True,marb=.05) if CLAY else soft('888888',attr=True,sheen=0,vary=.03)); link(bpy.data.objects.new('pads',me)); tag()
Z=Vector((0,0,1)); ndir=lambda a:Vector((math.cos(a),math.sin(a),0))
# ---- where things are
bank=lambda x:31+4*math.sin(x*.021)+2.5*math.sin(x*.053+1)
def brook(y):
    for (a,b),(c,d) in zip(BR,BR[1:]):
        if b<=y<=d: return a+(c-a)*(y-b)/(d-b)
    return BR[0][0] if y<BR[0][1] else BR[-1][0]
trail=lambda x:-50+5*math.sin(x*.016+.6)+2*math.sin(x*.043)
ROCKS=[(x,y,r) for (x,y),r in zip([(600,80),(720,5),(840,95),(960,30),(1080,75),(900,128),(480,45)],(15,13,17,14,16,13,14))]
def stream(x,b):
    for rx,ry,r in ROCKS:
        if ry>28: o=b-ry-4; r=r*1.12+2; g=math.exp(-(x-rx)**2/(2*(1.15*r)**2)); b=ry+4+(1 if o>=0 else -1)*math.sqrt(o*o+r*r*.55*g)
    return b
wave=lambda x,b:b+3.0*math.sin(x*.020+b*.05)+1.6*math.sin(x*.047-b*.11)
def line(x,b): return max(stream(x,wave(x,b)),bank(x)+3+ (b-34)*.25)
def current(x,y):
    b=y.copy(); fo=0*x; sl=.06*np.cos(x*.020+y*.05)+.075*np.cos(x*.047-y*.11)
    for rx,ry,r in ROCKS:
        if ry<=28: continue
        rr=r*1.12+2; g=np.exp(-(x-rx)**2/(2*(1.15*rr)**2)); o=y-ry-4; k=rr*rr*.55*g; sg=np.where(o>=0,1,-1); b=ry+4+sg*np.sqrt(np.maximum(0,(b-ry-4)**2-k)); sl=sl+sg*.5*k*(-(x-rx)/(1.15*rr)**2)/np.maximum(abs(o),rr*.6); d=np.hypot(x-rx,(y-ry-4)*1.5); fo=np.maximum(fo,(abs(d-rr*1.25)<3.2)*(y>ry-2)*1.); fo=np.maximum(fo,(abs(y-ry-5)<2.6)*(rx-x>rr)*(rx-x<rr*3.6)*.9)
    return b,sl,fo
def floor_kind(x,y):
    k=np.zeros(len(x),int); w=np.array([9*MN.noise(Vector((a*.04,b*.06,5))) for a,b in zip(x,y)]); bk=31+4*np.sin(x*.021)+2.5*np.sin(x*.053+1); tr=-50+5*np.sin(x*.016+.6)+2*np.sin(x*.043); bx=np.interp(y,[q[1] for q in BR],[q[0] for q in BR]); k[abs(y-tr)<15.5+w*.7]=1; k[y>bk-15+w*.7]=2; k[abs(x-bx)<12+4*np.clip((y-14)/18,0,1)]=3; k[y>bk]=3; return k
def stone_floor():
    """Big stones first, then smaller and smaller ones wherever there is room."""
    x0,x1,y0,y1=CROP[0]-CROP[2]/2-14,CROP[0]+CROP[2]/2+14,CROP[1]-CROP[2]*9/32-14,CROP[1]+CROP[2]*9/32+26; X=[];cell=14.; G={}; K_=(.90,1.05,.60,1.02); AX=np.array([[1,1],[1.18,.86],[1.1,.92],[1.5,.72]])
    for R0,tries in((8.2,.5),(6.6,2.2),(5.4,5),(4.4,8),(3.5,12),(2.8,15),(2.2,18),(1.7,20),(1.25,22)):
        n=int((x1-x0)*(y1-y0)/LS/(R0*R0*4)*tries); x=nr.uniform(x0,x1,n); y=nr.uniform(y0,y1,n); kd=floor_kind(x,y)
        for a,b,k in zip(x.tolist(),y.tolist(),kd.tolist()):
            rad=R0*(.88+.24*rng.random()); 
            if rad>{0:7.0,1:5.2,2:3.0,3:6.2}[k]: continue
            if k==3: a_,b_=a/AX[3][0],b/LS/AX[3][1]
            elif k: a_,b_=a/AX[k][0],b/LS/AX[k][1]
            else: a_,b_=a,b/LS
            i,j=int(a_//cell),int(b_//cell); ok=True
            for u in(-1,0,1):
                for v in(-1,0,1):
                    for (p,q,s_) in G.get((k,i+u,j+v),()):
                        if (p-a_)**2+(q-b_)**2<((s_+rad)*.90)**2: ok=False; break
                    if not ok: break
                if not ok: break
            if ok: G.setdefault((k,i,j),[]).append((a_,b_,rad)); X.append((a,b,rad,k))
    X=np.array(X); x,y,rad,k=X.T; k=k.astype(int); n=len(X); say('STONES',n); ax=AX[k]*np.where(k==0,nr.uniform(1.,1.16,n),nr.uniform(.96,1.06,n))[:,None]; ax[:,1]=np.where(k==0,1/ax[:,0],ax[:,1]); b_,sl,fo=current(x,y); bks=(k==3)&(y<28)
    an=np.where(k==0,nr.uniform(0,6.28,n),nr.normal(0,.22,n)); an=np.where(k==3,-np.arctan(sl)/LS,an); an=np.where(bks,math.pi/2+.1*np.sin(y*.1),an)
    PAL=dict(enumerate((('8fa672','a3b886','7c966a','bccaa2','6f8a62','98ab7a','c9d2b0','86a088','b0b48a'),('b08a68','c9a680','9a7658','d6bd9c','a8836a','bf9678'),('dccaa6','ebdfc4','cbb28c','f3ebd8','c2b09a','e2c9a0'),('17486e','1f6a94','2a86a8','3fa3b4','205a8a','1a3f63','57b9bf','2f7f9c'))))
    N1=np.array([MN.noise(Vector((a*.028,b*.04,9))) for a,b in zip(x,y)]); N2=np.array([MN.noise(Vector((a*.011,c*.085,4))) for a,c in zip(x,np.where(bks,x*3,b_))]); C=np.zeros((n,3))
    for i in range(4): w_=np.nonzero(k==i)[0]; pl=np.array([hexf(c) for c in PAL[i]]); f=(N2 if i==3 else N1)[w_]; C[w_]=pl[np.clip((f*.95+.5)*len(pl)+nr.normal(0,1. if i==3 else 1.6,len(w_)),0,len(pl)-.01).astype(int)]
    od=nr.random(n); q=(k<2)&(od<.05); C[q]=np.array([hexf(c) for c in('f0ebe0','c98a6a','8a8f9c','d9b36a')])[nr.integers(0,4,q.sum())]; q=(k==3)&((od<fo*.9)|((N2>.27)&(od<.5))); C[q]=hexf('eef4ee'); q=(k==0)&(od>=.05); C[q]=np.clip(C[q].mean(1,keepdims=True)+(C[q]-C[q].mean(1,keepdims=True))*1.45,.01,1)*.92; C*=nr.uniform(.80,1.16,(n,1)); wet=(k==3)*1.; wet[(k==2)&(y>31+4*np.sin(x*.021)+2.5*np.sin(x*.053+1)-4.5)]=.9
    for a,b,c in((882,31,11),(877,24,8.5),(873,17,8),(868,10,7.5),(862,4,7),(856,-3,7)): wet[(np.hypot(x-a,y-b)<c)&(k!=3)]=.9        # somebody has just come up out of the water
    l,w=rad*ax[:,0]/PX,rad*ax[:,1]/PX; t=np.minimum(l,w)*nr.uniform(.50,.70,n); z=np.where(k==3,np.where(bks,-.05,-.16),0)+t*.18+np.where(k==1,-.03,0)+nr.normal(0,.008,n); P=np.array([at(a,b) for a,b in zip(x,y)]); P[:,2]=z; N_=np.c_[nr.normal(0,.10,(n,2)),np.ones(n)]; D_=np.c_[np.cos(an),np.sin(an),np.zeros(n)]
    for lo,hi,sb in((3.2,99,3),(0,3.2,2)): q=(rad>=lo)&(rad<hi); pebbles(P[q],N_[q],D_[q],l[q],w[q],t[q],C[q],wet[q],sb)
    g=lambda y_,z_:[at(a,y_(a),z_) for a in np.linspace(x0-60,x1+60,60)]; bl=31+4*math.sin(0)
    def strip(f,h,z_,c,rough=.95): A,B_=g(f,z_),g(h,z_); m=stone(c,grain=1.); mesh(A+B_,[(i,i+1,61+i,60+i)[::-1] for i in range(59)],m,False)
    strip(lambda a:-420,lambda a:trail(a)-16,-.12,'6f6a48'); strip(lambda a:trail(a)-16,lambda a:trail(a)+16,-.12,'8a6a4c'); strip(lambda a:trail(a)+16,lambda a:bank(a)-15,-.12,'6f6a48'); strip(lambda a:bank(a)-15,lambda a:bank(a)+1,-.12,'8a7454'); strip(lambda a:bank(a)+1,lambda a:300,-.24,'0c2c40'); A,B_=g(lambda a:bank(a)-1,-.055),g(lambda a:bank(a)+3,-.27); mesh(A+B_,[(i,i+1,61+i,60+i)[::-1] for i in range(59)],stone('5a4a38'),False); mesh([at(brook(y_)+s_*13,y_,-.10) for y_ in np.linspace(-300,31,30) for s_ in(-1,1)],[(2*i,2*i+1,2*i+3,2*i+2) for i in range(29)],stone('0c2c40'),False)
def ground():
    if STONES: thing('grass',-9999); stone_floor(); tag(); return
    thing('grass',-9999); x0,x1=VC.x-12,VC.x+12; g=lambda y,z:at(795,y,z).y
    mesh([(x0,g(-420,0),-.03),(x1,g(-420,0),-.03)]+[tuple(at(795+(x1-x0)*PX*(t/60-.5),bank(795+(x1-x0)*PX*(t/60-.5))-1,-.03)) for t in range(60,-1,-1)],[tuple(range(63))],mat('5f8f3a'),False); tag()
    G=('699c40','72a441','7aac43','82b245','8ab848','75a642'); S_=('d9b781','d3b079','dfbf8b'); T_=('b98757','bf8e5d','b38051','c4945f')
    thing('grass',-9998); n=0
    while n<(3000 if CLAY else 5200):
        x,y=rng.uniform(430,1160),rng.uniform(-300,34); k=abs(y-trail(x)); bk=bank(x)-y
        if abs(x-brook(y))<21 or bk<15 or k<15: continue
        q=MN.noise(Vector((x*.011,y*.018,2))); c=G[int(np.clip((q+.5)*6+rng.uniform(-.7,.7),0,5))]; a=1.6*MN.noise(Vector((x*.006,y*.009,7)))+rng.uniform(-.45,.45)-.35; pad(at(x,y,rng.uniform(-.03,.07)),Z-ndir(a)*.13+Vector((rng.gauss(0,.04),rng.gauss(0,.04),0)),ndir(a),rng.uniform(.34,.58),rng.uniform(.20,.30),c); n+=1
    lay(); thing('trail',-9000)
    for _ in range(640):
        x=rng.uniform(430,1160); y=trail(x)+rng.gauss(0,1)*7.5
        if abs(y-trail(x))>17 or abs(x-brook(y))<20: continue
        a=rng.uniform(-.3,.3); pad(at(x,y,.055+rng.uniform(0,.03)),Z-ndir(a)*.16,ndir(a),rng.uniform(.36,.6),rng.uniform(.17,.26),rng.choice(T_),.05,.04)
    lay(); thing('sand',-8900)
    for _ in range(620):
        x=rng.uniform(430,1160); y=bank(x)-rng.uniform(0,16)
        if abs(x-brook(y))<19: continue
        a=rng.uniform(-.35,.35); pad(at(x,y,.05+rng.uniform(0,.03)),Z-ndir(a)*.16+Vector((0,-.12,0)),ndir(a),rng.uniform(.3,.5),rng.uniform(.14,.22),rng.choice(S_),.05,.04)
    lay()
    if CLAY:
        for k,(dy,z,r,c) in enumerate(((2,-.04,.10,'b98a58'),(4,-.16,.11,'96683f'))): [tube(mat(c,marb=.4),[at(x,bank(x)+dy,z+.02*math.sin(x*.1)) for x in X_],r*1.0) for X_ in(np.arange(430,777,5),np.arange(798,1161,5))]
    tag()
def brook_ropes():
    down=lambda y,a,b:(lambda t:t*t*(3-2*t))(min(1,max(0,(y-a)/(b-a))))
    for dx,c,w in((-7.5,'2a6fa8',.10),(-4,'3f97c4',.085),(-.8,'e6f3f2',.07),(2.2,'2f7fb4',.095),(5.2,'5cb0d2',.08),(8,'256296',.09)):
        Y=[*range(-300,24,4),*range(24,58,2)]; tube(mat(c,marb=.5,**BF),[at(brook(min(y,36))+dx*(1+.5*down(y,20,44))+1.5*math.sin(y*.09+dx-TM[0]*5)-26*max(0,(y-30)/28)**2,y-3*max(0,(y-44)/14),.0-.20*down(y,24,40)) for y in Y],[w*(1+.1*math.sin(y*.3+dx-TM[0]*9))*(1-.7*down(y,48,58)) for y in Y])
def water():
    if STONES: return
    thing('water',-12000,wet=1); mesh([at(x,y,-.36) for x,y in((380,10),(1210,10),(1210,260),(380,260))],[(0,3,2,1)],mat('1f5f8c'),False); mesh([at(brook(y)+s_*14,y,-.022) for y in np.linspace(-300,20,29) for s_ in(-1,1)],[(2*i,2*i+1,2*i+3,2*i+2) for i in range(28)],mat('1f5f8c'),False); tag()
    if not CLAY: return
    thing('water',-11000,wet=1); pal=('2f7fb4','2a6fa8','3f97c4','256296','5cb0d2','2f7fb4','3a8cc0'); b=34.
    while b<215:
        r=rng.uniform(.085,.135); x=430-rng.random()*200
        while x<1170:
            ln=rng.uniform(120,330); c=rng.choice(pal); dz=rng.uniform(-.03,.03); n=int(ln/5); xs=np.linspace(x,x+ln,n); u=np.linspace(0,1,n); rr=r*np.minimum(1,6*np.minimum(u,1-u)+.25)**.5*(1+.08*np.sin(xs*.21+b)+.05*np.sin(xs*.5)); near_=min(abs(b+4-ry)/r_ for _,ry,r_ in ROCKS); f=rng.random(); P=[at(q,line(q,b),-.25+dz+.02*math.sin(q*.06+b)) for q in xs]
            if f<.07: [tube(mat(c_,marb=.1),[Vector(p)+Vector((0,math.cos(i*.62+j*math.pi)*r*.5,math.sin(i*.62+j*math.pi)*r*.5)) for i,p in enumerate(smooth(P,n*4))],r*.60) for j,c_ in enumerate((c,'eef6f4'))]
            elif f<.15: tube(mat('dff0f0',marb=.5,c2='6fb8d8'),P,list(rr*.72))
            else: tube(mat(c,marb=.55,c2=rng.choice(('7cc4dc','1f5f98','4fa6cf'))),P,list(rr))
            x+=ln+rng.uniform(-2,3)
        b+=r*PX*1.72
    brook_ropes()
    for s_ in(-1,1): tube(mat('a87245',marb=.5),[at(brook(y)+s_*13.5+1.2*math.sin(y*.12+s_),y,.02) for y in range(-300,32,4)],.10)
    for rx,ry,r in ROCKS:
        if ry>28: [tube(mat('f2f8f5',marb=.3,c2='9ad2e2'),[at(rx+math.cos(a)*(r+4+k*4)*1.05,ry+3+math.sin(a)*(r+4+k*4)*.62,-.15+k*.0) for a in np.linspace(-.2+k*.5,math.pi+.2-k*.4,26)],[.065*(1-k*.25)*math.sin(math.pi*min(1,max(.06,i/25)))**.4 for i in range(26)]) for k in(0,1)]
    for x,b in((560,66),(650,112),(770,70),(880,62),(1010,100),(1030,52),(700,128)): tube(mat('f2f8f5'),[at(q,line(q,b),-.11) for q in np.linspace(x-22,x+22,16)],[.055*math.sin(math.pi*max(.05,min(.95,i/15)))**.5 for i in range(16)])
    tag()
def rock(x,y,r):
    thing('rock',y); k=r/PX; p=at(x,y+3,-.12 if y>28 else 0); ball(mat('8f8a86',c2='c9c0b4',marb=.75),p+Vector((0,0,k*.42)),k*1.05,(1.08,.92,.86),.22,sub=5,f=.9); tag()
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
    if STONES: strung([p+Vector((0,0,-.05)),p+Vector((.05,0,th*.6)),p+Vector((.12,0,th+.7))],[.30*k,.20*k,.17*k],('9a7f68','7f6858','b09a84','8a7a70'),flat=.42); [pebbles(np.array([tuple(p+Vector((math.cos(a)*.36,math.sin(a)*.28,.04)))]),np.array([[0,0,1.]]),np.array([[math.cos(a),math.sin(a),0]]),np.array([.17*k]),np.array([.11*k]),np.array([.09*k]),np.array([hexf('8a7a70')]),np.zeros(1),3) for a in(-2.8,-1.5,-.3,1.,2.2)]
    else: tube(bark,smooth([p+Vector((0,0,-.05)),p+Vector((.05,0,th*.6)),p+Vector((.12,0,th+.7))],10),list(np.linspace(.25,.16,10)*k)); [None if STONES else tube(bark,[p+Vector((math.cos(a)*.48,math.sin(a)*.40,.0)),p+Vector((math.cos(a)*.27,math.sin(a)*.2,.09)),p+Vector((math.cos(a)*.1,math.sin(a)*.07,.42))],[.06,.12,.15]) for a in(-2.8,-1.5,-.3,1.,2.2)]; tag(); thing('leaf',y)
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
    thing('bridge',-8000); x,y=790,-50; C=('b9824e','a8703f','c8945c','9c6639') if not STONES else ('a89078','8c7868','bca68c','7c6e66')
    for s_ in(-1,1): tube(mat('7a4c2e',marb=.5),[at(x-36,y+s_*17,.10),at(x,y+s_*17,.22),at(x+36,y+s_*17,.10)],.10)
    for i in range(9): q=(i-4)/4; slab(C[i%4],at(x+q*32,y,.26-.10*q*q),.118,.80,.075,rng.uniform(-2.5,2.5),marb=.6,c2='8a5a34' if i%2 else 'd9ab74',score=-5.5)
    tag()
    for s_ in(-1,1):
        thing('bridge',y+s_*20); post=mat('8a5835',marb=.5)
        for q in(-1,0,1): h=.95 if q else 1.02; b=at(x+q*33,y+s_*20,.0); strung([b,b+Z*h],.10,('8a7a70','6f6660','9a8a7a'),flat=.75) if STONES else tube(post,[b,b+Z*h],.095,.085); ball(mat('c8945c'),b+Z*(h+.03),.13,(1,1,.75),.05,sub=3)
        for z in(.50,.84): (lambda q_:strung(q_,.062,('c4a888','a88a6c','b89a7c','d2bda0'),flat=2.4) if STONES else tube(mat('b9824e',marb=.5),q_,.062))([at(x+t*35,y+s_*20,z+.06*(1-t*t)+.012*math.sin(t*9)) for t in np.linspace(-1,1,16)])
        tag()
def small():
    for x,y in((520,-6),(560,-96),(655,-92),(700,-118),(905,-96),(950,-118),(1040,-62+34),(930,-20),(742,-22),(600,-20),(1085,-25),(680,-150),(905,-150),(500,-130)):
        thing('tuft',y); q=at(x,y,.05)
        for _ in range(9): a=rng.uniform(-.7,.7); b=q+Vector((rng.uniform(-.16,.16),rng.uniform(-.08,.08),0)); tube(mat(rng.choice(('6fa03c','97bd4c','4f8442')),pr=0),smooth([b,b+Vector((a*.12,0,.2)),b+Vector((a*.34,-.03,rng.uniform(.32,.5)))],6),[.05,.05,.045,.04,.03,.012])
        tag()
    for (x,y),c in zip(((540,-86),(566,-76),(640,-128),(672,-108),(884,-116),(902,-128),(918,-106),(1030,-90),(1052,-104),(505,-24),(640,-22),(1090,-44),(968,-90),(740,-96),(872,-88)),('f4c93e','f4c93e','e88aa8','e88aa8','fff3e0','f4c93e','fff3e0','b48ae0','b48ae0','fff3e0','e88aa8','f4c93e','e8503c','fff3e0','e8503c')):
        thing('flower',y); q=at(x,y,.06); tube(mat('5a8f3e',pr=0),[q,q+Z*.2],.03); h=q+Z*.24+Vector((0,-.02,0)); [ball(mat(c,pr=0),h+Vector((math.cos(a)*.105,math.sin(a)*.085,.01)),.078,(1,.9,.55),.1,sub=3) for a in np.linspace(.3,6.58,6)[:-1]]; ball(mat('e8962e' if c!='f4c93e' else 'a8602c',pr=0),h+Z*.045,.062,(1,1,.8),.1,sub=3); tag()
    for x0 in(560,668,745,1036,1120):
        thing('reed',bank(x0)+2)
        for _ in range(6):
            x=x0+rng.uniform(-9,9); q=at(x,bank(x)+rng.uniform(0,5),-.15); a=rng.uniform(-.16,.16); h=rng.uniform(.9,1.35); tube(mat('6a9a3e',pr=0),smooth([q,q+Vector((a*.4,0,h*.6)),q+Vector((a,0,h))],7),[.045,.042,.04,.036,.034,.03,.026]); f=rng.random()
            if f<.5: t=q+Vector((a,0,h)); tube(mat('7a4a2a',pr=0),[t-Z*.10,t+Z*.02,t+Z*.16],[.055,.075,.055]); tube(mat('d9b57c',pr=0),[t+Z*.16,t+Z*.26],.018,.008)
            else: b=rng.choice((-1,1)); tube(mat('8db548',pr=0),smooth([q,q+Vector((b*.12,0,h*.5)),q+Vector((b*.42,-.05,h*.62))],7),[.05,.055,.055,.05,.04,.03,.012])
        tag()
    for x,y,r in((548,42,.27),(573,47,.2),(1046,46,.27),(1072,42,.2),(868,48,.22)):
        thing('lily',-7000); q=at(x,y,-.12); n=26; v=[q+Z*.03]+[q+Vector((math.cos(a)*r,math.sin(a)*r,.045)) for a in np.linspace(.35,5.95,n)]; mesh(v+[p-Z*.05 for p in v[1:]],[(0,i,i+1) for i in range(1,n)]+[(i+1,i,i+n,i+n+1) for i in range(1,n)],mat('5aa05a',small=.6)); tag()
    q=at(573,47,-.06)+Z*.06; thing('flower',48); [ball(mat('f6b4c8',pr=0),q+Vector((math.cos(a)*.08,math.sin(a)*.07,.03)),.07,(1,.8,1.1),.05,sub=3) for a in np.linspace(0,6.28,7)[:-1]]; ball(mat('f4c93e',pr=0),q+Z*.08,.05,sub=3); tag()
    for (x,y,a,l) in((520,10,.25,.75),(1082,8,-.3,.8)):
        thing('wood',y); q=at(x,y,.14); d=ndir(a); tube(mat('a98a6a',c2='d6bf9c',marb=.8,score=4),smooth([q-d*l,q-d*l*.3+Z*.06,q+d*l*.4,q+d*l+Z*.05],12),[.07,.11,.12,.12,.11,.12,.13,.12,.11,.10,.08,.05]); tube(mat('a98a6a',c2='d6bf9c',marb=.8),[q+d*l*.2,q+d*l*.35+Vector((.05,.1,.26))],.06,.035); tag()
    for x,y in((640,8),(912,10)): thing('rock',y); [ball(mat(c,c2='e6ddd0',marb=.6,small=.6),at(x+a,y+b,z),r,(1.1,.95,.75),.15,sub=4) for a,b,z,r,c in((-6,0,.14,.17,'a59c94'),(5,1,.13,.16,'c2b4a2'),(0,-3,.28,.14,'8a8a92'))]; tag()
def sun_stone(x,y):
    thing('rock',y-2); p=at(x,y,.10); slab('c9ab84',p+Z*.06,.98,.42,.15,2,c2='e8d4b0',marb=.7); tag(); sal(x-10,y-4,.30,25,'e4572e'); sal(x+13,y+1,.31,200,'d8432f')
def sal(x,y,z,rz,c):
    """One of the river's salamanders."""
    thing('pet',y+3); m=put(at(x,y,z),('Z',rz)); g=lambda a,b,h=0:m@Vector((a,b,h)); body=mat(c,small=.4,marb=.2); tube(body,smooth([g(.36,.02,.03),g(.20,0,.05),g(0,.03,.06),g(-.2,-.04,.05),g(-.38,.05,.02),g(-.50,.16,.01)],18),[.07,.085,.075,.07,.08,.088,.09,.088,.082,.075,.065,.055,.048,.04,.034,.028,.02,.012]); ball(body,g(.42,.03,.05),.092,(1.2,1,.8),.03,sub=3)
    for a,s_ in((.18,1),(.18,-1),(-.16,1),(-.16,-1)): tube(body,[g(a,s_*.05,.03),g(a+.05,s_*.15,.03),g(a+.11,s_*.17,.0)],[.03,.026,.03])
    [ball(mat('ffd35a',pr=0),g(a,b,.125),.03,(1,1,.5),0,sub=2) for a,b in((.24,.03),(.10,-.02),(-.03,.05),(-.17,-.05),(-.30,.02))]; [ball(bead(),g(.45,s_*.06,.10),.02,sub=2,lump=0) for s_ in(-1,1)]; tag()
def duck(x,y,k,c,hd,rz=180):
    thing('pet',y+2); m=put(at(x,y,-.13),('Z',rz))@Matrix.Scale(k,4); g=lambda a,b,h=0:m@Vector((a,b,h)); b=ball(mat(c,small=.6,marb=.35),g(0,0,.12),.30*k,(1.35,.9,.8),.06,sub=4); ball(mat(c,small=.6),g(-.38,0,.24),.13*k,(1.3,.8,.8),.05,sub=3); ball(mat(hd,small=.6),g(.30,0,.46),.19*k,(1,.95,.95),.04,sub=4); ball(mat('f0a030',pr=0),g(.50,0,.42),.09*k,(1.3,1,.5),.03,sub=3)
    [pad(g(-.05,s_*.26,.20),Vector((0,s_,.5)),m.to_3x3()@Vector((-1,0,.25)),.24*k,.13*k,'b98553' if k>.8 else 'f2d06a',.05*k,.05*k) for s_ in(-1,1)]; lay(); [ball(bead(),g(.40,s_*.14,.52),.028*k,sub=2,lump=0) for s_ in(-1,1)]; tag()
    if CLAY: thing('water',-7500,wet=1); [tube(mat('f2f8f5',pr=0),[g(-.1-t*.9*q,s_*(.30+t*.35*q),-.02) for t in np.linspace(0,1,9)],[.04*k*math.sin(math.pi*max(.06,min(.94,i/8)))**.5 for i in range(9)]) for s_ in(-1,1) for q in(1,)]; tag()
def prints(P,deep='57803a'):
    """Where somebody trod in the clay."""
    if not CLAY: return
    thing('print',-8500)
    for x,y,a,l,w,c in P:
        m=put(at(x,y,.165),('Z',a)); n=28; rr=(0,.5,.78,.92,1.08,1.45,1.8); zz=(.012,.008,.010,.030,.062,.050,-.08); v=[m@Vector((0,0,zz[0]))]+[m@Vector((math.cos(t)*q_*l,math.sin(t)*q_*w*(1+.10*math.cos(t)),z)) for q_,z in zip(rr[1:],zz[1:]) for t in np.linspace(0,2*math.pi,n,False)]; mesh(v,[(0,1+i,1+(i+1)%n) for i in range(n)]+[(1+j*n+i,1+(j+1)*n+i,1+(j+1)*n+(i+1)%n,1+j*n+(i+1)%n) for j in range(5) for i in range(n)],mat(c,small=.5,pr=0))
    tag()
def everything():
    ground(); water(); bridge(); [rock(*r) for r in ROCKS]; sun_stone(1000,-14)
    tree(582,-192,'round',1); tree(722,-178,'pine'); tree(862,-205,'round',3); tree(1002,-176,'pine',0,1.05); tree(1096,-112,'round',2,.92); tree(530,-88,'round',0,1.0); small()
    duck(690,72,1.,'a9744a','8a5a38'); [duck(690+34+i*19,72+(3,-3,2)[i],.52,'f0c64e','f4d468') for i in range(3)]
    q=[]; [q.append((668+i*15,-38+i*1.7+(4 if i%2 else -4),-8,.13,.075,'a87245' if i<1 else '5a8f3e')) for i in range(1,5)]; [q.append((824+i*7,-38+i*6+(3 if i%2 else -3),-45,.13,.075,'6fa03c')) for i in range(3)]; prints(q)
    O.person(850,-10,-16,'bob',O.YOU); O.pal(884,-1,-50,'sit',2,O.FOX)
if not FILM: everything()
def lights():
    R.world('cfe0f5',.42); R.light((-9,7,13),'ffe9c8',2750,3.2,'AREA',rot=(math.radians(-28),math.radians(-35),0)); R.light(tuple(VC+Vector((12,-6,9))),'bcd4ff',420,5,'AREA',rot=(math.radians(35),math.radians(50),0))
    s.view_settings.view_transform='AgX'; s.view_settings.look='AgX - Medium High Contrast'; s.view_settings.exposure=float(os.environ.get('EXP','1.45')); s.cycles.max_bounces=4
if MODE=='clay': lights(); done('clay.png')
if STONES:
    R.world('d6e4f5',.40); R.light((-9,7,13),'ffecd0',3300,1.1,'AREA',rot=(math.radians(-28),math.radians(-35),0)); R.light(tuple(VC+Vector((12,-6,9))),'bcd4ff',300,5,'AREA',rot=(math.radians(35),math.radians(50),0))
    s.view_settings.view_transform='AgX'; s.view_settings.look='AgX - Medium High Contrast'; s.view_settings.exposure=float(os.environ.get('EXP','1.0')); s.cycles.max_bounces=4; done('stones.png')
