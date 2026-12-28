"""The Hollow Fire as pillows (a sample). Sew the shapes first (README.md). The same arguments as felt.py."""
import sys; sys.path.insert(0,__import__('os').path.dirname(__import__('os').path.abspath(__file__))); from pillow_kit import *
from felt import near
fuzzy.update(dens=5200,length=.042,rad=.0015,lift=.7,curl=1.,jit=.05)
shag=dict(dens=26000,length=.13,rad=.00125,lift=.62,curl=2.4,jit=.05)
def math_(n,L,op,a,b=None,c=None):
    q=n.new('ShaderNodeMath'); q.operation=op
    for i,v in enumerate((a,b,c)):
        if v is None: continue
        if isinstance(v,(int,float)): q.inputs[i].default_value=v
        else: L(v,q.inputs[i])
    return q.outputs[0]
def blend(n,L,f,a,b):
    k=n.new('ShaderNodeMix'); k.data_type='RGBA'; L(f,k.inputs[0]); L(a,k.inputs[6]); k.inputs[7].default_value=lin(b); return k.outputs[2]
def xy(n,L,v): q=n.new('ShaderNodeSeparateXYZ'); L(v,q.inputs[0]); return q.outputs[0],q.outputs[1]
def stripes(b,f=5.):
    def g(n,L,v,s_): x,_=xy(n,L,v); return blend(n,L,math_(n,L,'LESS_THAN',math_(n,L,'FRACT',math_(n,L,'MULTIPLY_ADD',x,f,40.)),.42),s_,b)
    return g
def dots(b,f=3.2,r=.23):
    def g(n,L,v,s_):
        x,y=xy(n,L,v); a=math_(n,L,'SUBTRACT',math_(n,L,'FRACT',math_(n,L,'MULTIPLY_ADD',x,f,40.)),.5); c=math_(n,L,'SUBTRACT',math_(n,L,'FRACT',math_(n,L,'MULTIPLY_ADD',y,f,40.)),.5)
        return blend(n,L,math_(n,L,'LESS_THAN',math_(n,L,'ADD',math_(n,L,'MULTIPLY',a,a),math_(n,L,'MULTIPLY',c,c)),r*r),s_,b)
    return g
def check(b,f=3.):
    def g(n,L,v,s_):
        x,y=xy(n,L,v); a=math_(n,L,'LESS_THAN',math_(n,L,'FRACT',math_(n,L,'MULTIPLY_ADD',x,f,40.)),.5); c=math_(n,L,'LESS_THAN',math_(n,L,'FRACT',math_(n,L,'MULTIPLY_ADD',y,f,40.)),.5); return blend(n,L,math_(n,L,'MULTIPLY',math_(n,L,'ADD',a,c),.5),s_,b)
    return g
PAT=[stripes('b9d8b4'),dots('d5e6c4'),check('a9cdb0'),dots('c9bdf0',4.,.17),stripes('9cc4b6',9.)]
flatfuzz=dict(fuzzy,dens=2600,length=.045)
# ---- the floor: ONE soft thing, dark and quiet, so whatever is pillow-shaped is a thing and not the ground
KIND=os.environ.get('GROUND','duvet'); ss=lambda a,b,x:(lambda t:t*t*(3-2*t))(np.clip((x-a)/(b-a),0,1)); Q=2.35      # a square of the quilting
_nz=[np.random.default_rng(k).random((64,64)) for k in range(6)]
def vnoise(x,y,k=0):
    x,y=np.asarray(x,float),np.asarray(y,float); i,j=np.floor(x).astype(int),np.floor(y).astype(int); u,v=x-i,y-j; u,v=u*u*(3-2*u),v*v*(3-2*v); g=lambda a,b:_nz[k][(j+b)%64,(i+a)%64]
    return (g(0,0)*(1-u)+g(1,0)*u)*(1-v)+(g(0,1)*(1-u)+g(1,1)*u)*v-.5
def height(X,Y):
    f=ss(1.75,2.6,np.hypot(X,Y*1.05+.1))*ss(1.5,2.3,np.hypot((X-3.6)*.75,Y-.1))          # flat where the fire's blanket and the garden lie
    if KIND=='fleece': return (.16*vnoise(X*.45,Y*.45)+.07*vnoise(X*1.1,Y*1.1,1))*f
    a,b=(X+Y*1.0)/Q,(X-Y*1.0)/Q; da,db=np.abs(a-np.round(a))*Q*.707,np.abs(b-np.round(b))*Q*.707       # how far to the nearest seam each way
    puff=(np.abs(np.sin(np.pi*a))*np.abs(np.sin(np.pi*b)))**.50; w=lambda d,t,k:np.exp(-d/.20)*(1-np.exp(-d/.03))*vnoise(t*4.6,np.round(t*0)+k,k)
    return (.50*puff-.36+.15*(w(da,b*Q,2)+w(db,a*Q,3))+.05*vnoise(X*1.3,Y*1.3,1))*f
flat_at=at
def at(x,y,z=0): p=flat_at(x,y,z); p.z+=float(height(np.array(p.x),np.array(p.y))); return p
def ground():
    hx,hy=VW/2+.6,VW*9/32/LS+.7; st=max(.02,VW/W*1.6); nx,ny=int(2*hx/st),int(2*hy/st); X,Y=np.meshgrid(np.linspace(VC.x-hx,VC.x+hx,nx),np.linspace(VC.y-hy,VC.y+hy,ny)); Z=height(X,Y)
    i=np.arange(nx*ny).reshape(ny,nx); me=bpy.data.meshes.new('g'); q=np.stack([i[:-1,:-1],i[:-1,1:],i[1:,1:],i[1:,:-1]],-1).reshape(-1,4).astype('i'); me.vertices.add(nx*ny); me.vertices.foreach_set('co',np.stack([X,Y,Z],-1).astype('f').ravel()); me.loops.add(q.size); me.loops.foreach_set('vertex_index',q.ravel()); me.polygons.add(len(q)); me.polygons.foreach_set('loop_start',np.arange(0,q.size,4,dtype='i')); me.update(calc_edges=True); me.shade_smooth()
    w=vnoise(X*.21,Y*.26,4)*1.5+vnoise(X*.6,Y*.7,5)*.5; g=ss(-.35,.45,w)[...,None]; C=hexf('356c6c')*(1-g)+hexf('568b70')*g
    me.attributes.new('col','FLOAT_COLOR','POINT').data.foreach_set('color',np.concatenate([C,np.ones((ny,nx,1))],-1).astype('f').ravel()); me.materials.append(soft('447a70',sheen=.6,vary=.04,bump=(60,.10),attr=True)); o=link(bpy.data.objects.new('g',me))
    wool(o,**(dict(dens=15000,length=.135,rad=.0019,lift=.62,curl=2.2,jit=.10,cap=2300000) if KIND=='fleece' else dict(dens=5000,length=.030,rad=.0013,lift=.7,curl=1.,jit=.03,cap=900000)))
    if KIND=='duvet':                    # the quilting: a running stitch down every seam
        t=M('8fb8ab',sheen=.2); n=int((hx+hy)*2/.17)
        for s_ in (1,-1):
            for k in range(-14,15):
                for v in range(-n,n):
                    a=[(k*Q/2+(v+e)*.085,s_*(k*Q/2-(v+e)*.085)) for e in (0,.35,.7)]
                    if abs(a[0][0]-VC.x)<hx and abs(a[0][1]-VC.y)<hy and math.hypot(*a[0])>1.9: tube(t,[(x,y,float(height(np.array(x),np.array(y)))+(.016 if e==1 else .004)) for e,(x,y) in enumerate(a)],.011)
    # the fire's own blanket, laid on top: lilac, thick, with a cord round it
    cushion('round','8d7aa8',put(flat_at(250,791,.035)),(2.25,2.0,.24),pipe='d9cdf0',fuzz=dict(flatfuzz,length=.03),pr=.030,pat=None)
def down(p,k=1.,rz=0,tilt=30):
    """A feather that got out."""
    m=put(p,('Z',rz),('X',tilt)); n=9; pts=[Vector((t*.26*k,0,.05*k*math.sin(t*3))) for t in np.linspace(0,1,n)]; w=M('ffffff',glow=.06); tube(w,[m@q for q in pts],.005*k,.002)
    for i in range(46):
        t=.12+.86*i/46; b=Vector((t*.26*k,0,.05*k*math.sin(t*3))); l=.085*k*math.sin(math.pi*min(1,t*.95+.05))**.6
        for sd in (-1,1): tube(w,[m@b,m@(b+Vector((l*.5,sd*l*.7,.012))),m@(b+Vector((l*1.0,sd*l*rng.uniform(.85,1.1),rng.uniform(-.01,.03))))],.0030,.0012)
def post(p,h,r,c,lean=0,**k): return cushion('bolster',c,put(p+Vector((0,0,h/2)),('Y',lean)),(r,r,h/4.78),**k)
def bar(a,b,r,c,**k): a,b=Vector(a),Vector(b); d=b-a; return cushion('bolster',c,Matrix.Translation((a+b)/2)@d.to_track_quat('Z','Y').to_matrix().to_4x4(),(r,r,d.length/4.78),**k)
CORD=stripes('8a665c',7.)
def tree(x,y,kind):
    p=at(x,y); k=rng.uniform(.94,1.08); post(p+Vector((0,0,-.1)),1.6*k,.25*k,'6f4f4b',rng.uniform(-3,3),pipe='b58f78',pat=CORD)
    if kind=='round':                # a stack of round ones, the biggest at the bottom
        cs=rng.choice((('5fa581','79bb8f','9bd0a0','c3e3b0'),('4f9a90','6ab3a4','8ecbb8','bfe5d2'),('79ad72','97c583','b7d998','dcebb8'))); z=1.25*k
        for i,(r,c) in enumerate(zip((1.16,.98,.76,.46),cs)): cushion('round',c,put(p+Vector((rng.uniform(-.05,.05),rng.uniform(-.05,.05),z+.34*r*k)),('Z',rng.random()*360),('X',rng.uniform(-4,4))),(r*k,r*k,.98*r*k),pipe='e9f3da',button='fbf3dc' if i==3 else None,pat=PAT[1] if i==1 and rng.random()<.5 else None); z+=.60*r*k
    elif kind=='oak':
        q=p+Vector((0,0,1.95*k))
        for dx,dy,dz,r,c,n in ((-.74,.05,-.18,.74,'5a9c7b','round'),(.76,.08,-.14,.74,'529273','round'),(0,.25,.42,.90,'6db184','round'),(-.34,-.42,.16,.66,'8ac58f','square'),(.40,-.40,.22,.62,'a7d49a','round'),(.03,-.60,-.32,.56,'77b88b','square'),(.02,-.02,.92,.50,'c6e4ae','round')):
            d=Vector((dx,dy-.45,dz+.35)).normalized(); cushion(n,c,Matrix.Translation(q+Vector((dx,dy,dz))*k)@d.to_track_quat('Z','Y').to_matrix().to_4x4()@turn('Z',rng.random()*360),(r*k,r*k,.95*r*k),pipe='e4f0d2',button='f6efd8',pat=rng.choice(PAT[:3]) if n=='square' else None)
    else:
        q=p+Vector((0,0,2.0*k)); cs=('8fc7a8','78b59a','a9d6b6','69a78f','b9c4ee')
        for i in range(30):
            a=i*2.39996; r=(.72+.26*(i%3)/2)*k; d=Vector((math.cos(a),math.sin(a),0)); L=rng.uniform(1.1,1.6)*k
            if d.y>.75: continue
            cushion('leaf',rng.choice(cs),Matrix.Translation(q+d*r+Vector((0,0,.12-L*.45)))@turn('Z',math.degrees(a))@turn('Y',-83+rng.uniform(-4,4)),(L/2.85,.26*k,.24*k),pipe=None)
        cushion('round','86c09f',put(q+Vector((0,0,.22*k))),(1.08*k,1.08*k,1.0*k),pipe='e4f0d2'); cushion('round','a9d8b4',put(q+Vector((0,0,.70*k))),(.66*k,.66*k,.75*k),pipe='e4f0d2',button='f6efd8')
def fern(x,y):
    for j in range(8): a=j*45+rng.uniform(-9,9); l=rng.uniform(.25,.33); m=put(at(x,y,.06),('Z',a),('Y',-44+rng.uniform(-9,9)))@Matrix.Translation((l*1.35,0,0)); cushion('leaf',rng.choice(('6bb383','7cc08d','5aa27a')),m,(l,.26,.22),pipe='d8ecc8',pr=.010)
def fire():
    p=at(250,786,.02)
    for i in range(12): a=i/12*6.283; cushion(('round','square')[i%2],('b3aac2','9c93b0','c6bed2','8b83a3')[i%4],put(p+Vector((math.cos(a)*.66,math.sin(a)*.66,.14)),('Z',math.degrees(a)),('Y',rng.uniform(16,34))),(.23,.23,.27),pipe='e6e0f0',pr=.010)
    for a in (.3,1.5,2.6): d=Vector((math.cos(a),math.sin(a),0))*.46; bar(p-d+Vector((0,0,.12)),p+d+Vector((0,0,.12+a*.03)),.085,'7a5147',pipe='c99f80',pr=.010)
    for (x,y),h,w,c,rz,g in (((0,.14),1.22,.50,'e2503a',4,.30),((-.25,.04),.92,.40,'ee7630',20,.42),((.25,.04),.98,.40,'f08434',-18,.42),((.02,-.10),.88,.42,'f8ad3e',2,.75),((-.12,-.20),.56,.28,'ffd970',10,1.2),((.14,-.21),.50,.26,'ffe08a',-12,1.2)):
        cushion('drop',c,put(p+Vector((x,y,.12+h*.27)),('Z',rz),('X',82)),(w*.62,h*.48,w*.62),fuzz=dict(fuzzy,length=.03),mat=M(c,glow=g,sheen=.6,rough=.55,trans=.3),pipe=M('ffd9a0',glow=g*1.2),pr=.010)
    t=p+Vector((0,.12,1.95))
    for q in ((-.72,-.10),(.72,-.10),(0,.78)): bar(p+Vector((*q,0)),t+Vector((-q[0]*.10,0,.10)),.055,'8a6557',fuzz=dict(fuzzy,length=.02))
    for k_ in range(3): tube(M('efe3cf'),[t+Vector((math.cos(a)*.085,math.sin(a)*.085,-.05+k_*.035)) for a in np.linspace(0,6.3,14)],.020)
    k=p+Vector((0,.02,1.36)); cushion('round','5a5a80',put(k),(.27,.27,.40),pipe='a9a4d6',pr=.012,button='c9b6ee'); tube(M('a9a4d6'),[k+Vector((math.cos(a)*.22,0,.12+math.sin(a)*.26)) for a in np.linspace(.1,3.04,16)],.018); bar(k+Vector((.16,-.03,-.02)),k+Vector((.38,-.08,.14)),.045,'5a5a80')
    for i in range(7): u=i/6; o=ball(M('f6f2ff',glow=.05),k+Vector((.40+.13*math.sin(i*1.7),-.06,.26+u*1.25)),.055+.085*u,(1.1,.9,.9),.2,sub=3); wool(o,dens=30000,length=.075,rad=.0009,lift=.7,curl=2.6,jit=.02)     # stuffing
def log(x,y,rz):
    m=put(at(x,y,.24),('Z',rz),('Y',90)); cushion('bolster','8a5f55',m,(.23,.23,.36),pipe='e2bd9c',pat=CORD,pr=.018)
    for e in (-1,1): o=ball(M('f0d3b0',rough=.5),m@Vector((0,0,e*.86)),.07,(1,1,1),0,sub=3)
    cushion('square','8fc58f',put(at(x,y,.45),('Z',rz+rng.uniform(-6,6))),(.30,.24,.13),pipe='e4f0d2',pr=.010,pat=PAT[0])
def chimes():
    a,b=at(150,764),at(194,764); H=1.8
    for q in (a,b): post(q,H,.075,'8a6557',pipe='d9b48f',pr=.010)
    bar(a+Vector((-.28,0,H)),b+Vector((.28,0,H)),.075,'97705f',pipe='d9b48f',pr=.010)
    for i in range(6): t=(i+.75)/6.5; q=a.lerp(b,t)+Vector((0,-.02,H-.06)); L=.98-.10*i; tube(M('efe3cf'),[q,q+Vector((0,0,-.24))],.009); post(q+Vector((0,0,-.24-L)),L,.082,('a893d6','c2b0ee','8f86d0','d3bff0','9aa6e4','8a76c8')[i],pipe='eee6ff',pr=.009)
def flower(p,c,k=1.):
    bar(p,p+Vector((0,0,.36*k)),.025,'6bb383',fuzz=None); q=put(p+Vector((0,-.05,.40*k)),('X',40),('Z',rng.uniform(0,70)))
    for j in range(5): cushion('petal',c,q@turn('Z',j*72)@Matrix.Translation((0,.115*k,0)),(.115*k,.10*k,.12*k),fuzz=dict(fuzzy,length=.018))
    cushion('round','ffd766',q@Matrix.Translation((0,0,.035*k)),(.068*k,.068*k,.09*k),fuzz=None,mat=M('ffd766',glow=.35))
def garden():
    c=at(366,779,.02); cushion('square','5f3f58',put(c+Vector((0,0,.06))),(1.60,.78,.30),pipe=None,pat=stripes('74506b',4.))
    for i in range(26): a=i/26*6.283; q=c+Vector((math.copysign(abs(math.cos(a))**.55,math.cos(a))*1.52,math.copysign(abs(math.sin(a))**.55,math.sin(a))*.72,.12)); cushion('round',rng.choice(('83c08a','6fae80','9bd09a','b4dca2')),put(q,('Z',rng.random()*360),('X',rng.uniform(5,20))),(.19,.19,.28),pipe='e4f0d2',pr=.008)
    for j,(x,y) in enumerate(SPEC['hangout']['garden']['spots']):
        if j%4!=3: flower(at(x,y,.18),('dcd3fa','bb9aea','ffc77a','f0a6c2','93b4f0')[j%5],rng.uniform(.9,1.15))
def lamp(x,y):
    p=at(x,y); post(p,1.9,.075,'6a5160',pipe='b796a8',pr=.010); bar(p+Vector((-.08,0,1.88)),p+Vector((.52,0,1.92)),.065,'6a5160'); q=p+Vector((.46,0,1.42)); tube(M('efe3cf'),[q+Vector((0,0,.45)),q],.012)
    cushion('round','ffe2ac',put(q,('X',35)),(.29,.29,.42),mat=M('ffdca0',glow=1.5,trans=.4),pipe=M('fff0cf',glow=1.),pr=.012,fuzz=dict(fuzzy,length=.05)); R.light(tuple(q+Vector((0,-.35,-.05))),'ffc27a',14,.2)
def cap(x,y,k=1.):
    p=at(x,y); post(p,.42*k,.15*k,'fbeedb',pipe='e8cdb0',pr=.010); q=p+Vector((0,0,.50*k)); cushion('round','ea8fb0',put(q),(.52*k,.52*k,.66*k),pipe='ffe3ee')
    for a,e,r in ((-1.5,.9,.10),(-2.4,.65,.075),(-.7,.65,.08),(-1.5,.42,.06)): d=Vector((math.cos(a)*math.cos(e),math.sin(a)*math.cos(e),math.sin(e))); cushion('round','fff6ea',Matrix.Translation(q+Vector((d.x*.40,d.y*.40,d.z*.31))*k)@Vector((d.x,d.y,d.z*1.6)).to_track_quat('Z','Y').to_matrix().to_4x4(),(r*k,r*k,r*.7*k),fuzz=dict(fuzzy,length=.02))
def mound(x,y): [cushion('round',c,put(at(x+a,y+b,z),('X',rng.uniform(0,16))),(r,r,r*.95),pipe='e4f0d2') for a,b,z,r,c in ((-9,0,.18,.50,'86bd7d'),(11,2,.16,.42,'9fce8c'),(1,5,.42,.36,'bbdf9f'))]
BTN=bead()
def head(m,c,sq,r,seam):
    o=ball(cloth(c),(0,0,0),r,sq,.03,sub=5); o.matrix_world=m; wool(o,**dict(fuzzy,length=.022,dens=9000,rad=.0012)); tube(M(seam),[m@Vector((math.cos(a)*r*sq[0]*1.0,.012,math.sin(a)*r*sq[2]*1.0)) for a in np.linspace(0,6.283,40)],.006); return o
def person(p,rz,hc,top,pants,skin,sit=True,lift=0,bun=None,pat=None):
    """A pillow doll: a cushion for a body, bolsters for arms and legs."""
    m=put(p+Vector((0,0,lift)),('Z',rz),('X',-6))@Matrix.Scale(1.14,4); f=dict(fuzzy,length=.024,dens=7000,rad=.0013); L=lambda a,b,r,c:bar(m@Vector(a),m@Vector(b),r*1.14,c,fuzz=f)
    hz=.10 if sit else .32
    for sd in (-1,1):
        if sit: L((sd*.075,-.02,.10),(sd*.082,-.21,.10),.062,pants); L((sd*.082,-.20,.12),(sd*.084,-.21,-.07),.055,pants); ft=(sd*.086,-.245,-.09)
        else: st_=.05*sd; L((sd*.07,0,.34),(sd*.075,-st_,.05),.062,pants); ft=(sd*.078,-st_-.04,.045)
        cushion('petal','6a4540',m@Matrix.Translation(ft)@turn('Z',180),(.085,.085,.13),fuzz=f); a=(sd*.15,-.01,hz+.24); b=(sd*.175,-.13 if sit else -.05*sd-.03,hz+.05); L(a,b,.047,top); o=ball(cloth(skin),m@Vector(b)+Vector((0,-.015,-.02)),.050,lump=.02,sub=3); wool(o,**f)
    cushion('square',top,m@Matrix.Translation((0,0,hz+.145))@turn('X',86),(.185,.185,.24),fuzz=f,pat=pat,pipe='fbf3e2',pr=.007)
    h=m@Matrix.Translation((0,-.01,hz+.475)); 
    cushion('round',hc,h@Matrix.Translation((0,.085,.03))@turn('X',84),(.285,.275,.36),fuzz=dict(f,length=.045)); head(h,skin,(1.08,.80,.98),.205,skin)
    for i,a in enumerate(np.linspace(-62,62,6)): q=math.radians(a); cushion('petal',hc,h@Matrix.Translation((math.sin(q)*.165,-.085-.035*math.cos(q),.075+.105*math.cos(q)))@turn('Y',a*.9)@turn('X',62),(.085,.115,.14),fuzz=dict(f,length=.035))
    if bun: cushion('round',hc,h@Matrix.Translation((0,.05,.30)),(.12,.12,.19),fuzz=f); tube(M(bun),[h@Vector((math.cos(a)*.075,.05+math.sin(a)*.075,.245)) for a in np.linspace(0,6.3,18)],.020)
    for sd in (-1,1):
        e=ball(BTN,h@Vector((sd*.078,-.155,-.018)),.029,(1,.6,1.12),0,sub=3); o=ball(cloth('ee9a94'),h@Vector((sd*.125,-.128,-.070)),.034,(1,.45,.75),0,sub=3); wool(o,**f)
    tube(M('8c3f3a'),[h@Vector((t,-.166+.6*t*t,-.082+9*t*t)) for t in np.linspace(-.032,.032,7)],.0055)
def pal(p,rz,c,c2,dark,cream,lying=False,k=1.4):
    m=put(p,('Z',rz))@Matrix.Scale(k,4); f=dict(fuzzy,length=.030,dens=7500,rad=.0014); z=.13 if lying else .24
    cushion('bolster',c,m@Matrix.Translation((0,.05,z))@turn('X',90),(.115,.115,.085),fuzz=f)
    for sx in (-1,1):
        for y in (-.09,.17):
            if lying: cushion('petal',dark,m@Matrix.Translation((sx*.10,y-.10,.04)),(.045,.09,.07),fuzz=f)
            else: bar(m@Vector((sx*.065,y,z-.04)),m@Vector((sx*.07,y-.01,.0)),.042*k,dark,fuzz=f)
    cushion('petal',cream,m@Matrix.Translation((0,-.135,z+.02))@turn('X',70),(.095,.11,.12),fuzz=dict(f,length=.05))
    cushion('drop',c,m@Matrix.Translation((.03,.33,z+.02))@turn('Z',14)@turn('X',28)@turn('Z',0),(.125,.17,.22),fuzz=dict(f,length=.055)); cushion('petal',cream,m@Matrix.Translation((-.03,.56,z+.13))@turn('Z',14)@turn('X',28),(.07,.09,.12),fuzz=dict(f,length=.055))
    h=m@Matrix.Translation((0,-.20,z+(.12 if lying else .19))); head(h,c,(1.15,.85,.92),.135,c2)
    for sx in (-1,1):
        cushion('drop',c,h@Matrix.Translation((sx*.088,.01,.118))@turn('Y',sx*16)@turn('X',82),(.062,.070,.075),fuzz=f); cushion('drop',cream,h@Matrix.Translation((sx*.088,-.018,.112))@turn('Y',sx*16)@turn('X',82),(.034,.045,.045),fuzz=None)
        o=ball(cloth(cream),h@Vector((sx*.082,-.075,-.035)),.062*k,(1,.8,.75),0,sub=3); wool(o,**f); ball(BTN,h@Vector((sx*.066,-.108,.020)),.0195*k,(1,.7,1.1),0,sub=3)
    o=ball(cloth(cream),h@Vector((0,-.125,-.030)),.052*k,(.9,1.15,.75),0,sub=3); wool(o,**f); ball(BTN,h@Vector((0,-.183,-.012)),.021*k,(1.15,.8,.85),0,sub=3)
if __name__=='__main__':
    ground(); say('GROUND'); fire(); chimes(); garden(); log(250,748,0); log(202,822,-14); log(298,822,14)
    for t in SPEC['trees']:
        if near(t) and tuple(t[:2])!=(289,877): tree(*t)
    for q in SPEC['props']:
        t,(x,y)=q['type'],q['position']
        if near((x,y)):
            if t=='dz_fern_clump': fern(x,y)
            elif t=='dz_hanging_lamp': lamp(x,y)
            elif t=='dz_cap_seat': cap(x,y)
            elif t=='dz_moss_mound': mound(x,y)
    for x,y,c in ((205,867,'c2b0ee'),(212,873,'dcd3fa'),(156,958,'f0a6c2'),(90,820,'c2b0ee'),(320,868,'dcd3fa'),(440,760,'f0a6c2'),(120,700,'ffc77a'),(330,720,'dcd3fa')): flower(at(x,y,.04),c,.95)
    cap(100,880,.62); cap(117,889,.42)
    for i in range(13): x,y=rng.uniform(60,480),rng.uniform(650,900); down(at(x,y,.10 if i%3 else rng.uniform(.5,1.6)),rng.uniform(.8,1.2),rng.random()*360,rng.uniform(-10,40))
    say('SET')
    person(at(232,752),12,'8f5733','e2734a','55649c','f3cdb0',lift=.36,pat=stripes('f3a27c',6.)); person(at(197,826),58,'5b4a86','9a84d8','6a628c','b98362',lift=.36); person(at(322,800),-34,'eebf6c','5fb3bd','86607a','f6d6bc',sit=False,lift=.03,bun='7fd0d8',pat=dots('d9f2f2',5.,.2))
    pal(at(286,768,.02),40,'ea8a45','c96f33','5a3b3a','fff1dc'); pal(at(232,848,.02),62,'9aa1bd','7c84a3','5d6284','f3f4fa',True); say('PEOPLE')
    tubes(); bpy.context.view_layer.update(); fibres(); light_set(); done('pillow_%s.png'%KIND)
