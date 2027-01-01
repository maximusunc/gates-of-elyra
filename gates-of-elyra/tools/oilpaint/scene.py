"""What the painter looks at: the west end of Kite Green, in 3D, to the world's own plan. Nothing here is seen; paint.py paints from it.
scene.py <out dir> [width] [samples] [middle x,y,width in game px] -> <out>/ref.exr (colour, normal, depth, which thing) and ref.json"""
import sys,os; sys.path.insert(0,os.path.join(os.path.dirname(os.path.abspath(__file__)),'../softwood')); sys.argv+=['960','32','120,880,640'][max(0,len(sys.argv)-2):]
from base import *
import base as B
SPEC=json.load(open(REPO+'server/priv/world_seeds/loftreach.json')); SKY=SPEC['sky']; IDS={}; CUR=[None]
def thing(kind,y,**k): i=len(IDS)+1; IDS[i]=dict(kind=kind,y=y,**k); CUR[0]=i; return i
def flat(c,rough=.9,vary=.12): return M(c,sheen=.1,vary=vary,rough=rough)
def tag():                         # whatever was made since the last call belongs to the current thing
    B.tubes(); B.TUBES.clear()
    for o in bpy.context.collection.objects:
        if o.type in('MESH','CURVE') and not o.pass_index: o.pass_index=CUR[0]
def island(i):
    P=[Vector(p) for p in i['poly']]; n=len(P); pts=smooth([(p.x,p.y,0) for p in P+P[:3]],(n+2)*5+1)[:n*5]
    c=sum((Vector(p) for p in pts),Vector())/len(pts); D=6.5; rings=[]
    thing('grass',-9999); v=[tuple(at(p[0],p[1],0)) for p in pts]; mesh(v+[tuple(at(c.x,c.y,0))],[(k,(k+1)%len(v),len(v))[::-1] for k in range(len(v))],flat('6fae3f')); tag()
    thing('rock',-10000); v=[]; f=[]; m=len(pts); K=16
    for j in range(K+1):
        t=j/K; z=-t*D; q=1-.26*t**1.4
        for a,p in enumerate(pts):
            d=Vector((p[0],p[1],0))-c; w=MN.fractal(Vector((p[0]*.012,p[1]*.012,z*.55)),.9,2.,4)*(.2+t)*26; ledge=6*math.sin(z*4.2+a*.12); e=c+d*q+d.normalized()*(w+ledge*(t>.05)-3); v.append(tuple(at(e.x,e.y,z-(.6*MN.noise(Vector((a*.23,7,0)))*t))))
    for j in range(K):
        for a in range(m): b=(a+1)%m; f.append((j*m+a,j*m+b,(j+1)*m+b,(j+1)*m+a)[::-1])
    mesh(v,f,flat('9c7c66',vary=.3)); tag()
def bank(x,y,z,w,h,n,r0,deep):
    """A heap of cloud whose middle shows at x,y (game px on the picture), z units down: big in the middle, small at the ends, drawn out along the wind."""
    thing('cloud',-20000+z*100+y*.01,deep=deep); ux,uy=.93,-.36
    for k in range(n):
        t=rng.gauss(0,.42); t=max(-1,min(1,t)); q=rng.gauss(0,.40); f=(1-abs(t)**1.6); r=r0*(.35+.75*f)*rng.uniform(.65,1.2); X=x+(ux*t*w-uy*q*h*.5); Y=y+(uy*t*w*.55+q*h*(.4+.6*f)); up=f*rng.random()*r0*.8
        ball(CLOUD_,at(X,Y+z*LC*PX,z+up),r,(1.15,1.,.86),.30,sub=4,f=1.7)
    tag()
SAG=.55
CLOUD_=None
def cloud_sea():
    global CLOUD_; CLOUD_=flat('ffffff',vary=0); x0,x1,y0,y1=CROP[0]-CROP[2]/2-60,CROP[0]+CROP[2]/2+60,CROP[1]-CROP[2]*9/32-40,CROP[1]+CROP[2]*9/32+60
    r_=random.Random(8)
    for j in range(6):
        for i in range(5):
            if r_.random()<.42: continue
            x=x0+(i+r_.random()*.8)*(330/5); y=y0+(j+r_.random()*.8)*(y1-y0)/6; bank(x,y,-30,62,26,16,.72,1)      # the far deck
    for x,y,w,h,n,r in ((-160,752,95,40,40,1.25),(-48,806,60,26,24,.95),(-168,900,64,30,24,1.05),(-20,968,88,38,36,1.25),(-150,1034,70,34,26,1.15),(62,1082,70,34,24,1.1),(36,860,46,52,30,1.1),(80,985,60,40,26,1.1)): bank(x,y,-15,w,h,n,r,0)
def trail(a,b,c,w=26):
    P=smooth([(*a,0),(*b,0),(*c,0)],40); d=np.gradient(P[:,:2],axis=0); d/=np.linalg.norm(d,axis=1)[:,None]; nn=np.c_[-d[:,1],d[:,0]]; W_=w*(1-.75*np.linspace(0,1,40)**3)/2; v=[]
    for p,q,h in zip(P,nn,W_): v+=[tuple(at(p[0]+q[0]*h,p[1]+q[1]*h,.03)),tuple(at(p[0]-q[0]*h,p[1]-q[1]*h,.03))]
    thing('trail',-9000); mesh(v,[(2*k,2*k+1,2*k+3,2*k+2) for k in range(39)],flat('d9b27a')); tag()
def bridge(b):
    a,e=Vector(b['a']),Vector(b['b']); n=int((e-a).length/9); d=(e-a).normalized(); s_=Vector((-d.y,d.x)); thing('bridge',-9500); sag=lambda t:-SAG*4*t*(1-t)
    for k in range(n+1):
        t=k/n; p=a+(e-a)*t; h=26; q=[p-s_*h-d*3.7,p-s_*h+d*3.7,p+s_*h+d*3.7,p+s_*h-d*3.7]; z=sag(t)+rng.uniform(-.03,.03); v=[at(*x,z) for x in q]+[at(*x,z-.1) for x in q]; mesh(v,[(3,2,1,0),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)],flat(rng.choice(('b07a4c','9a6840','c48f5c','8a5d3c'))),False)
    for sd in(-1,1):
        tube(flat('e6cf9c'),[at(*(a+(e-a)*t+s_*28*sd),.95+sag(t)*1.25) for t in np.linspace(0,1,24)],.055)
        for t in np.linspace(0,1,7): p=a+(e-a)*t+s_*28*sd; tube(flat('e6cf9c'),[at(*p,sag(t)-.05),at(*p,.95+sag(t)*1.25)],.035)
        for p in(a,e): tube(flat('7d5436'),[at(*(p+s_*29*sd),-.3),at(*(p+s_*29*sd),1.25)],.13,.11)
    tag()
LEAF=dict(round=('4f9a3c','6db648','3f8a4a'),birch=('9dbb3e','c0cf52','7fae48'),oak=('4a8a3a','66a344','3a7a48'))
def tree(x,y,kind):
    p=at(x,y); C=LEAF.get(kind,LEAF['round']); th=dict(round=1.0,birch=1.6)[kind]; k=1.25 if kind=='round' else 1.
    thing('trunk',y-.1); tube(flat('e9e0cf' if kind=='birch' else '7a4f36'),smooth([p,p+Vector((.05,0,th*.6)),p+Vector((.16,0,th+1.0))],10),list(np.linspace(.17,.09,10)*k)); tag()
    i=thing('leaf',y,sp=kind); q=p+Vector((.18,0,th+.85*k))
    if kind=='birch': L=[(0,0,-.35,.62),(.1,0,.35,.60),(.2,0,1.05,.46),(.32,0,1.6,.30),(-.35,-.2,-.1,.42),(.42,-.15,.1,.40),(-.2,-.2,.75,.36),(.46,-.1,.8,.30)]
    else: L=[(0,0,0,.95),(-.72,-.1,-.12,.62),(.76,-.1,-.02,.66),(.1,-.1,.72,.74),(-.4,-.3,.42,.55),(.6,-.2,.55,.52),(0,-.55,-.22,.6),(-.36,-.5,-.3,.45),(.5,-.5,-.22,.48),(.95,-.1,.32,.34)]
    for a,b,c,r in L: ball(flat(rng.choice(C),vary=.25),q+Vector(((a+rng.uniform(-.1,.1))*k,b*k,c*k)),r*k,(1.05,.95,.9),.26,sub=4)
    tag()
def kite(x,y,ln,col,col2,sz,ang=0,climb=1.):
    a=at(x,y,.75); e=a+Vector((.80,0,.0))*ln/PX*.62+Vector((0,.35,.95))*ln/PX*.78*climb
    thing('string',y+.3); tube(flat('fff6dc'),[a+(e-a)*t+Vector((0,0,-.5*4*t*(1-t)*.6)) for t in np.linspace(0,1,24)],.021); tag()
    thing('kite',9000+y); r=sz/PX*1.55; m=Matrix.Translation(e)@turn('X',90-43)@turn('Z',-32+ang)
    V=[m@Vector(q) for q in((0,1.15*r,0),(-.82*r,.25*r,0),(0,-1.25*r,0),(.82*r,.25*r,0),(0,.25*r,.10*r))]
    mesh(V,[(0,1,4),(2,3,4)],flat(col),False); mesh(V,[(1,2,4),(3,0,4)],flat(col2),False)
    T=[m@Vector((math.sin(t*5)*.28*r*(1+t)+t*1.9*r,-1.25*r-t*3.2*r+.9*t*t*r,0)) for t in np.linspace(0,1,26)]; tube(flat('fff6dc'),T,.02)
    for k in(6,11,16,21,25):
        d=(T[k]-T[k-1]).normalized(); nn=d.cross(BACK).normalized(); mesh([T[k],T[k]+nn*.2*r+d*.13*r,T[k]+nn*.2*r-d*.13*r,T[k]-nn*.2*r+d*.13*r,T[k]-nn*.2*r-d*.13*r],[(0,1,2),(0,4,3)],flat(col2 if k%2 else col),False)
    tag()
def stake(x,y): thing('prop',y); p=at(x,y); tube(flat('8a5c3a'),[p,p+Vector((0,0,.85))],.12,.10); tube(flat('fdf3dc'),[p+Vector((.12*math.cos(t),.12*math.sin(t),.45+t*.008)) for t in np.linspace(0,30,90)],.035); tag()
def hammock(x,y):
    thing('prop',y); a,b=at(x-28,y),at(x+28,y)
    for p,s_ in((a,-1),(b,1)): tube(flat('8a5c3a'),[p,p+Vector((s_*.08,0,1.05))],.10)
    n=15; v=[]; f=[]
    for i in range(n):
        t=i/(n-1); w=.42*math.sin(math.pi*t)**.5+.03
        for j in range(5): u=j/2-1; v.append(tuple(a+(b-a)*t+Vector((0,u*w,.92-.62*4*t*(1-t)*(1-.35*u*u)))))
    for i in range(n-1):
        for j in range(4): f.append((i*5+j,i*5+j+1,(i+1)*5+j+1,(i+1)*5+j))
    for k in range(n-1): mesh([v[q] for q in range(k*5,k*5+10)],[(j,j+1,j+6,j+5) for j in range(4)],flat(('3f78c4','f3ead0')[k%2]))
    tag()
def barrel(x,y): thing('prop',y); p=at(x,y); tube(flat('a4683c'),[p+Vector((0,0,z)) for z in(0,.18,.42,.66,.84)],[.27,.34,.37,.34,.27]); [tube(flat('5a5a66'),[p+Vector((.355*math.cos(a),.355*math.sin(a),z)) for a in np.linspace(0,6.3,24)],.03) for z in(.2,.64)]; tag()
def sign(x,y): thing('prop',y); p=at(x,y); tube(flat('7d5436'),[p,p+Vector((0,0,1.15))],.08); c=[(-.5,.72),(.35,.72),(.58,.93),(.35,1.14),(-.5,1.14)]; mesh([p+Vector((a,-.11,b)) for a,b in c]+[p+Vector((a,-.03,b)) for a,b in c],[(0,1,2,3,4),(9,8,7,6,5)]+[(i,(i+1)%5,(i+1)%5+5,i+5)[::-1] for i in range(5)],flat('d8a968'),False); tag()
def pennant(x,y):
    thing('prop',y); p=at(x,y); tube(flat('f3ead8'),[p,p+Vector((0,0,2.5))],.075); [mesh([p+Vector((.06+a*.52,0,2.4-a*.12)),p+Vector((.06+a*.52,0,1.95-a*.02)),p+Vector((.06+a*.52+.56,-.05,2.14-a*.1))],[(0,1,2)],flat(c),False) for a,c in enumerate(('e8503c','fbf3df','3f8fd0'))]; tag()
def box(c,p,sx,sy,sz): o=R.prim('box',flat(c),p,(0,0,0),(sx,sy,sz)); return o
def table(x,y):
    thing('prop',y); p=at(x,y); box('b5804e',p+Vector((0,0,.62)),.82,.36,.045)
    for a in(-.7,.7):
        for b in(-.26,.26): tube(flat('8a5c3a'),[p+Vector((a,b,0)),p+Vector((a,b,.6))],.05)
    for i,(a,b,c) in enumerate(((-.5,.05,'e8503c'),(-.2,-.1,'f7c944'),(.12,.08,'3f8fd0'),(.42,-.08,'fbf3df'))): mesh([p+Vector((a-.17,b,.68+i*.004)),p+Vector((a,b-.2,.68)),p+Vector((a+.17,b,.68)),p+Vector((a,b+.2,.68))],[(0,1,2,3)],flat(c),False)
    tube(flat('c95a86'),[p+Vector((.62,0,.67)),p+Vector((.62,0,.92))],.10); tag()
def figure(blend,meshes,act,fr,m,cols,kind,y):
    with bpy.data.libraries.load(REPO+'art-src/rig3d/'+blend+'.blend') as (f,t): t.objects=['rig']+meshes; t.actions=[a for a in f.actions if a==act]
    rig=t.objects[0]; a=t.actions[0]; [link(o) for o in t.objects]; rig.animation_data_create(); rig.animation_data.action=a; rig.animation_data.action_slot=a.slots[0]; s.frame_set(int(fr),subframe=fr%1); bpy.context.view_layer.update(); dg=bpy.context.evaluated_depsgraph_get(); out=[]; got={}
    for o in t.objects[1:]:
        me=bpy.data.meshes.new_from_object(o.evaluated_get(dg)); me.transform(o.matrix_world)
        for i,q in enumerate(me.materials):
            n=q.name.split('.')[1]; F_=[z for z in me.polygons if z.material_index==i]
            if F_: got.setdefault(n,(sum((z.center for z in F_),Vector())/len(F_),sum((z.normal for z in F_),Vector()).normalized(),[z.center.copy() for z in F_]))
            me.materials[i]=flat(cols.get(n,cols['*']),vary=.05)
        me.shade_smooth(); out.append((o.name.split('.')[0],me))
    for o in t.objects: bpy.data.objects.remove(o)
    print(blend,sorted(got)); G={'body':'legs','kind':'head','hair':'hair','top':'top','bottom':'legs','scarf':'scarf','hat':'hair'}
    for n,me in out: i=thing(kind,y,part=G.get(n.split('_')[0],'fur') if blend=='player' else 'fur'); q=link(bpy.data.objects.new(n,me)); q.matrix_world=m; tag()
    bpy.context.view_layer.update(); return got
def person(x,y,rz,hair,c,act='idle',fr=0,meshes=('top_sweater','bottom_trousers','scarf')):
    m=put(at(x,y,.03),('Z',rz),('X',-9))@Matrix.Scale(1.42,4); g=figure('player',['kind_person','body','hair_'+hair,*meshes],act,fr,m,c,'person',y); thing('eye',y+.5)
    for e in('eye_l','eye_r'): q,n,_=g[e]; ball(bead(),m@(q-n*.004),.034,(.85,.8,1.25),sub=3,lump=0)
    tag()
    for e,c_,z in(('mouth','8c3f3a',.012),): q,n,_=g[e]; sd=n.cross(Vector((0,0,1))).normalized(); thing('mouth',y+.5); tube(flat(c_),[m@(q+n*z+sd*t+Vector((0,0,-.014+9*t*t))) for t in np.linspace(-.038,.038,7)],.008); tag()
def pal(x,y,rz,act,fr,cols,k=1.6):
    m=put(at(x,y,.03),('Z',rz))@Matrix.Scale(k,4); g=figure('fox',['body'],act,fr,m,cols,'pal',y); thing('eye',y+.5)
    E_=sorted(g['eyes'][2],key=lambda c:c.x); mid=(E_[0].x+E_[-1].x)/2        # (it may have turned its head)
    for sd in(-1,1): q=[c for c in E_ if (c.x-mid)*sd>0]; c=sum(q,Vector())/len(q); ball(bead(),m@(c+Vector((sd*.006,-.006,.002))),.0135*k,(1,.9,1.2),sub=3,lump=0)
    ball(bead(),m@g['nose'][0],.0155*k,(1.1,.9,.8),sub=3,lump=0); tag()
YOU=dict(skin='f2c39c',hand='f2c39c',hair='7a3f22',top='e9a62f',sleeve='e9a62f',band='fff0d0',bottom='39508c',shoes='6a3b30',scarf='d8432f',eye_l='f2c39c',eye_r='f2c39c',nose='eeb48c',mouth='f2c39c',blush_l='ee8f7c',blush_r='ee8f7c'); YOU['*']='d8432f'
FOX=dict(coat='f08734',head='f08734',brush='f08734',saddle='dd7430',sock='54322f',cream='fdeed6',nose='1a1418',eyes='f08734'); FOX['*']='f08734'
def place():
    near=lambda x,y,mx=70,up=120:abs(x-CROP[0])<CROP[2]/2+mx and -CROP[2]*9/32-40<y-CROP[1]<CROP[2]*9/32+up
    for i in SKY['islands']:
        if i['id']=='kite': island(i)
    cloud_sea()
    for b in SKY['bridges']:
        if b['id'] in('millstone_kite',): bridge(b)
    trail((29,722),(120,738),(208,778)); trail((520,622),(430,690),(330,742))
    for t in SPEC['trees']:
        if near(*t[:2]) and t[2] in('round','birch') and t[0]>0: tree(*t)
    st={}
    for q in SPEC['props']:
        t=q['type'][3:]; x,y=q['position']
        if near(x,y) and x>0 and t in('kite_stake','hammock','barrel','sign','pennant','kite_table'): dict(kite_stake=stake,hammock=hammock,barrel=barrel,sign=sign,pennant=pennant,kite_table=table)[t](x,y)
def kites(t=0.):
    """t: seconds. They tug and swing on the wind."""
    q=lambda f,p,a:a*(math.sin(t*f+p)*.7+math.sin(t*f*2.3+p*1.7)*.3) if t else 0
    kite(155,806,190,'ef4f3a','ffd98a',13,6+q(1.7,0,9)); kite(220,870,215+q(1.3,1,9),'8a5cd0','ffc857',12,-8+q(2.1,2,13),.72+q(1.6,.5,.06)); kite(386,892,190+q(1.5,3,8),'f07aa8','fff0d6',12,10+q(1.9,1,10),1.+q(1.2,2,.05))
def light_and_look():
    R.world('86b4f5',.95); sun=R.light((0,0,20),'ffe2ae',4.6,.02,'SUN',rot=(math.radians(38),math.radians(-46),0))
    s.view_settings.view_transform='Standard'; vl=s.view_layers[0]; vl.use_pass_normal=vl.use_pass_z=vl.use_pass_object_index=True; s.cycles.filter_width=.8; s.render.film_transparent=True
    s.render.image_settings.media_type='MULTI_LAYER_IMAGE'; s.render.image_settings.file_format='OPEN_EXR_MULTILAYER'; s.render.image_settings.color_depth='32'; pass
def shoot(name):
    json.dump(dict(ids=IDS,crop=CROP),open(OUT+'/'+name+'.json','w')); s.render.filepath=OUT+'/'+name+'.exr'; bpy.context.view_layer.update(); bpy.ops.render.render(write_still=True); say('DONE',name)
if __name__=='__main__': place(); kites(); person(222,925,-14,'bob',YOU); pal(266,938,-52,'sit',2,FOX); light_and_look(); shoot('ref')
