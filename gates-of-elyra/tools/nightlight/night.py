"""The Lumen Mere as a long exposure (a sample): the pieces, lit only by themselves.
night.py <out dir> <width> <samples> <x,y,width in game px>; WHAT=plate|rest|walk|fox|jelly. Writes float EXRs; expose.py develops them."""
import os, sys; sys.path.insert(0,os.path.join(os.path.dirname(os.path.abspath(__file__)),'../softwood')); from felt import *
WHAT=os.environ.get('WHAT','plate'); PASS=os.environ.get('PASS',''); EMK=0. if PASS in ('soft','under') else 1.; BASE=[0,0,0]; LUSH='LUSH' in os.environ; NH=json.load(open(REPO+'server/priv/world_seeds/nocthollow.json')); V=Vector
TEAL,PINK,BLUE,GOLD,VIO=[np.array(c) for c in ((.10,1.,.72),(1.,.16,.62),(.18,.42,1.),(1.,.62,.16),(.52,.26,1.))]
hue=lambda c:np.array(c)**2.2/max(np.array(c)**2.2)
LAMP=float(os.environ.get('LAMP','7'))
xy=lambda p:(p.x*PX+X0,Y0-p.y*PX*LS)
# ---- the lake: its ponds run together, with a wandering edge (px; below 0 is water)
def shore(x,y):
    d=np.full(np.shape(x),1e9)
    for p in NH['ponds'][:5]: q=np.hypot(x-p['center'][0],y-p['center'][1])-p['radius']; h=np.clip(.5+.5*(q-d)/46,0,1); d=q*(1-h)+d*h-46*h*(1-h)
    return d+7*np.sin(x*.031+y*.017)+4*np.sin(x*.083-y*.05+1.3)
# ---- one material: its own colour, its own light, a little light let through
def stuff(rough=.55,trans=.25,spec=.4):
    m=bpy.data.materials.new('n'); m.use_nodes=True; t=m.node_tree; L=t.links.new; p=t.nodes['Principled BSDF']; p.inputs['Roughness'].default_value=rough; p.inputs['Specular IOR Level'].default_value=spec
    a=t.nodes.new('ShaderNodeAttribute'); a.attribute_name='col'; b=t.nodes.new('ShaderNodeAttribute'); b.attribute_name='em'; L(a.outputs['Color'],p.inputs['Base Color']); L(b.outputs['Color'],p.inputs['Emission Color']); p.inputs['Emission Strength'].default_value=1
    p.inputs['Subsurface Weight'].default_value=trans; p.inputs['Subsurface Radius'].default_value=(.3,.3,.3); p.inputs['Subsurface Scale'].default_value=.4; return m
SOFT_,DRY=stuff(),stuff(.9,0,.15); PARTS={}
def add(v,f,col,em,m=None):
    """Gathered up: one mesh a material."""
    v=np.asarray(v,float).reshape(-1,3); n=len(v); g=PARTS.setdefault(m or SOFT_,[[],[],[],[],0,[]]); g[5].append(np.broadcast_to(np.array(BASE,float),(n,3))); g[0].append(v); g[1].append(np.asarray(f)+g[4]); g[2].append(np.broadcast_to(col,(n,3))); g[3].append(np.broadcast_to(em,(n,3))); g[4]+=n
def parts():
    for m,(v,f,c,e,n,b) in PARTS.items():
        me=bpy.data.meshes.new('p'); me.from_pydata(np.concatenate(v).tolist(),[],[k for a in f for k in a.tolist()]); me.shade_smooth()
        for k,q in (('col',c),('em',e),('base',b)): me.attributes.new(k,'FLOAT_COLOR','POINT').data.foreach_set('color',np.c_[np.concatenate(q)*(EMK if k=='em' else 1),np.ones(n)].astype('f').ravel())
        me.materials.append(m); link(bpy.data.objects.new('p',me))
def lathe(prof,M_,col,em,n=40,wob=0,m=None):
    """prof: (radius, height) up the middle; col and em: one, or one for each ring."""
    P=np.array(prof,float); k=len(P); a=np.linspace(0,2*math.pi,n,endpoint=False); w=1+wob*(np.sin(a*3+rng.random()*6)+.6*np.sin(a*5+rng.random()*6)); X=P[:,0,None]*np.cos(a)*w; Y=P[:,0,None]*np.sin(a)*w; Z=np.repeat(P[:,1,None],n,1)
    v=np.stack([X,Y,Z],-1).reshape(-1,3); M3=np.array(M_); v=v@M3[:3,:3].T+M3[:3,3]; i=np.arange(k-1)[:,None]*n; j=np.arange(n)[None]; f=np.stack([i+j,i+(j+1)%n,i+n+(j+1)%n,i+n+j],-1).reshape(-1,4)
    ex=lambda q:np.repeat(np.broadcast_to(np.asarray(q,float),(k,3)),n,0); add(v,f,ex(col),ex(em),m); return a
def stem(pts,r0,r1,col,em,n=10,m=None):
    P,d,a,b=frame(pts); k=len(P); R_=np.linspace(r0,r1,k)[:,None,None] if not hasattr(r0,'__len__') else np.asarray(r0)[:,None,None]; t=np.linspace(0,2*math.pi,n,endpoint=False)[None,:,None]; v=(P[:,None]+R_*(a[:,None]*np.cos(t)+b[:,None]*np.sin(t))).reshape(-1,3); i=np.arange(k-1)[:,None]*n; j=np.arange(n)[None]
    ex=lambda q:np.repeat(np.broadcast_to(np.asarray(q,float),(k,3)),n,0); add(v,np.stack([i+j,i+(j+1)%n,i+n+(j+1)%n,i+n+j],-1).reshape(-1,4),ex(col),ex(em),m)
def dot(p,r,em,col=(.1,.1,.1),sq=1.): lathe([(math.sin(t)*r,-math.cos(t)*r*sq) for t in np.linspace(0,math.pi,7)],Matrix.Translation(p),col,em,9)
def lamp_(p,c,w,r=.12):
    if EMK: R.light(tuple(p),'ffffff',w*LAMP,r); bpy.context.collection.objects[-1].data.color=tuple(c)
def height(x,y): return .16+.10*np.sin(x*.021+y*.013)+.07*np.sin(x*.05-y*.041)+.03*np.sin(x*.13+y*.11)
def on(x,y,z=0): return at(x,y,float(height(x,y))+z)
# ---- ground and water
def ground():
    w,h=VW/2+1.5,VW*9/32/LS+2.5; nx,ny=int(w*2/.10),int(h*2/.10); X,Y=np.meshgrid(np.linspace(VC.x-w,VC.x+w,nx),np.linspace(VC.y-h,VC.y+h,ny)); x,y=X*PX+X0,Y0-Y*PX*LS; d=shore(x,y); k=np.clip((d+16)/34,0,1); k=k*k*(3-2*k); Z=height(x,y)*k-(1-k)*.62+.04*np.sin(x*.4)*np.sin(y*.37)*k
    wt=np.clip(1-abs(d)/26,0,1)[...,None]; n=.5+.5*np.sin(x*.013+y*.02)*np.sin(x*.019-y*.011+2); C=np.array([.045,.15,.10])*(1-n[...,None])+np.array([.085,.080,.19])*n[...,None]; C=C*(1-.55*wt)+np.array([.10,.10,.14])*.55*wt
    f=np.stack([(j:=np.arange((ny-1)*nx).reshape(ny-1,nx)[:,:-1]),j+1,j+nx+1,j+nx],-1).reshape(-1,4); me=bpy.data.meshes.new('g'); me.from_pydata(np.stack([X,Y,Z],-1).reshape(-1,3).tolist(),[],f.tolist()); me.shade_smooth(); C=C.reshape(-1,3)
    for a,q in (('col',C),('em',C*0)): me.attributes.new(a,'FLOAT_COLOR','POINT').data.foreach_set('color',np.c_[q,np.ones(len(C))].astype('f').ravel())
    me.materials.append(DRY); me.transform(Matrix.Translation(-VC)); o=link(bpy.data.objects.new('g',me)); o.location=VC; bpy.context.view_layer.update()
    wool(o,dens=float(os.environ.get('DENS','2300')),length=.17,rad=.0085,lift=.95,curl=.5,jit=.30,cap=1700000)
    m=bpy.data.materials.new('water'); m.use_nodes=True; p=m.node_tree.nodes['Principled BSDF']; p.inputs['Base Color'].default_value=(.002,.004,.012,1); p.inputs['Roughness'].default_value=.20; p.inputs['IOR'].default_value=1.6; q=R.prim('box',m,V((VC.x,VC.y,-.30)),(0,0,0),(w+3,h+3,.12)); q.pass_index=1
def bit(n):
    """The little night flowers in the moss: points of light on hairs."""
    for _ in range(int(n*(VW/28)**1.2)):
        x=VC.x*PX+X0+rng.uniform(-.5,.5)*VW*PX; y=Y0-VC.y*PX*LS+rng.uniform(-.55,.6)*VW*PX*9/16
        if shore(x,y)<14: continue
        c=(TEAL,TEAL,PINK,VIO,GOLD,BLUE)[int((math.sin(x*.012)+math.cos(y*.017)+2+rng.random()*2)*1.2)%6]
        for j in range(rng.choice((1,1,2,4,6))): p=on(x+rng.gauss(0,7),y+rng.gauss(0,6)); h=rng.uniform(.10,.26); q=p+V((rng.uniform(-.05,.05),0,h)); stem([p,(p+q)/2,q],.006,.004,(.05,.12,.12),(0,0,0),4); dot(q,rng.uniform(.010,.022),c*rng.uniform(1.5,7))
# ---- what grows here
def cap_(M_,r,h,c,g,k=1.,spots=9):
    """A mushroom's cap: its light is strongest at the rim, where it is thinnest."""
    t=np.linspace(0,math.pi/2*1.04,22); pr=[(r*math.sin(a),h*math.cos(a)) for a in t]; pr+=[(r*.97,-h*.12),(r*.80,-h*.02),(r*.4,h*.06),(r*.1,h*.02)]; q=np.array([*(t/t[-1]),1,1,.8,.6])[:,None]
    lathe(pr,M_,c*(.12+.25*q),c*(.02+.55*q**6)*k*g,64,.012)
    for i in range(spots):
        a=i*2.4+rng.uniform(-.3,.3); e=rng.uniform(.15,1.25) if i else .1; s_=r*rng.uniform(.045,.115); n=V((math.sin(e)*math.cos(a)*h,math.sin(e)*math.sin(a)*h,math.cos(e)*r)).normalized(); p=V((r*math.sin(e)*math.cos(a),r*math.sin(e)*math.sin(a),h*math.cos(e)))
        lathe([(s_,-.01),(s_*.95,s_*.12),(s_*.6,s_*.30),(.001,s_*.36)],M_@Matrix.Translation(p)@n.to_track_quat('Z','Y').to_matrix().to_4x4(),(.5,.5,.5),(c*.7+.12)*1.5*g*k,14)
def shroom(x,y,c,k=1.,g=1.):
    p=on(x,y); H=2.35*k; ln=rng.uniform(-.22,.22)*k; P=smooth([p-V((0,0,.1)),p+V((ln*.2,0,H*.3)),p+V((ln*.9,0,H*.7)),p+V((ln,0,H))],26); t=np.linspace(0,1,26); rad=(.155+.16*np.exp(-t*9)+.05*t**6)*k; pale=np.array([.42,.36,.62])
    stem(P,rad,None,pale*.6,(c*.8+VIO*.2)[None]*(.004+.16*t**5)[:,None]*g,20); lathe([(.17*k,0),(.33*k,-.10*k),(.30*k,-.16*k)],Matrix.Translation(P[int(26*.70)])  if 0 else Matrix.Translation(V(P[18])),pale*.7,c*.05*g,30,.05)
    M_=Matrix.Translation(p+V((ln,0,H-.05)))@Matrix.Rotation(ln*.35,4,'Y'); r=1.12*k; cap_(M_,r,.62*k,c,g,1.,12)
    for i in range(40): a=i/40*6.283; e=lambda q,z:M_@V((math.cos(a)*r*q,math.sin(a)*r*q,z)); stem([e(.2,-.03),e(.6,-.07*k),e(.94,-.08*k)],.012*k,.006*k,c*.3,c*.55*g,4)
    for i in range(17): a=i*2.4; l=rng.uniform(.10,.5)*k; q=M_@V((math.cos(a)*r*.97,math.sin(a)*r*.97,-.07*k)); stem([q,q-V((0,0,l*.5)),q-V((0,0,l))],.006,.003,c*.2,c*.5*g,4); dot(q-V((0,0,l)),.018,c*7*g)
    lamp_(p+V((ln*.8,-.05,H-.55*k)),c,62*k*k*g,.4)
def bell(x,y,c,k=1.,g=1.):
    p=on(x,y); P=smooth([p,p+V((-.16,0,.9))*k,p+V((-.12,0,1.9))*k,p+V((.22,-.02,2.6))*k,p+V((.78,-.04,2.62))*k,p+V((1.0,-.05,2.28))*k],40); stem(P,.085*k,.034*k,(.10,.22,.20),c*.02*g,10)
    for a,l in ((2.6,.9),(.4,.8),(-1.9,.7),(1.6,.6)): d=V((math.cos(a),math.sin(a),0)); Q=smooth([p,p+d*l*.45*k+V((0,0,.42*k)),p+d*l*k+V((0,0,.12*k))],14); stem(Q,np.array([.03,.07,.11,.14,.155,.16,.155,.145,.13,.11,.09,.06,.035,.008])*k,None,(.04,.15,.13),(0,.004,.003),8)
    q=V(P[-1]); M_=Matrix.Translation(q)@Matrix.Rotation(.10,4,'Y'); u=np.linspace(0,1,24); pr=[(k*(.07+.30*z**.55+.14*max(0,z-.72)**1.4*4),-k*.74*z) for z in u]; e=np.array([c*(.05+.9*z**2.2)*g for z in u]); lathe(pr,M_,c*.45+.06,e,48,.0)
    n=48
    for i in range(6): a=i/6*6.283; b=M_@V((math.cos(a)*.47*k,math.sin(a)*.47*k,-.74*k)); t_=M_@V((math.cos(a)*.60*k,math.sin(a)*.60*k,-.80*k)); stem([b,(b+t_)/2,t_],.05*k,.006*k,c*.5,c*1.5*g,6)
    for i in range(3): b=q+V((math.cos(i*2.1)*.09*k,math.sin(i*2.1)*.09*k,-.80*k-.05*i)); stem([q-V((0,0,.2)),b],.010,.008,c*.5,c*1.5*g,5); dot(b,.045*k,c*16*g)
    lamp_(q-V((0,.05,.62*k)),c,58*k*g,.12)
def caps(x,y,c,g=1.):
    for i in range(7):
        a=i*2.4; r=.09*i**.8; p=on(x,y)+V((math.cos(a)*r*1.5,math.sin(a)*r,0)); h=rng.uniform(.18,.56)*(1-.05*i); l=V((math.cos(a)*.06,math.sin(a)*.04,h)); stem([p,p+l*.5,p+l],.036,.028,(.30,.30,.42),c*.06*g,8); cap_(Matrix.Translation(p+l),rng.uniform(.12,.22),.10,c,g,1.3,4)
    lamp_(on(x,y,.30)+V((0,-.12,0)),c,7*g,.15)
def moss(x,y,c,g=1.):
    p=on(x,y,-.05); k=rng.uniform(.8,1.15); o=ball(MOSS,p,.50*k,(1.35,.9,.52),.22); wool(o,dens=5200,length=.11,rad=.006,lift=1.,curl=.5,jit=.3,cap=30000)
    for i in range(46): a=rng.random()*6.28; e=math.acos(rng.uniform(.1,1)); q=p+V((math.sin(e)*math.cos(a)*.70,math.sin(e)*math.sin(a)*.47,math.cos(e)*.29))*k; h=rng.uniform(.05,.16); stem([q,q+V((0,0,h))],.005,.004,c*.1,c*.1*g,4); dot(q+V((0,0,h)),rng.uniform(.010,.024),c*rng.uniform(3,14)*g)
    lamp_(p+V((0,-.1,.62)),c,5.5*g,.3)
def fern(x,y,c,g=1.):
    p=on(x,y)
    for j in range(8):
        a=j*2.4; d=V((math.cos(a),math.sin(a)*.8,0)); L=rng.uniform(.6,1.1); T=[p+d*(L*.62*math.sin(t*1.4))+V((0,0,L*1.25*math.sin(t*1.35))) for t in np.linspace(0,1,12)]; e=T[-1]; T+=[e+(d*math.sin(t)-V((0,0,1))*(1-math.cos(t)))*.16*(1-t/9) for t in np.linspace(.4,7.5,18)]; stem(T,.028,.010,(.04,.16,.14),np.array([c*(.01+1.3*(i/29)**5)*g for i in range(30)]),6); dot(T[-1],.03,c*9*g)
    lamp_(p+V((0,-.1,.9)),c,5*g,.3)
def lily(x,y,c,g=1.):
    p=at(x,y,-.165)
    for i in range(3): a=i*2.2+x; q=p+V((math.cos(a)*.42,math.sin(a)*.34,0)); lathe([(.001,.012),(.2,.012),(.30,.03),(.32,.012)],Matrix.Translation(q),(.02,.10,.11),c*.006*g,26,.02)
    for ring,(n,l,tl) in enumerate(((8,.40,.35),(7,.34,.8),(5,.25,1.2))):
        for i in range(n):
            a=(i+ring*.5)/n*6.283; d=V((math.cos(a)*math.cos(tl),math.sin(a)*math.cos(tl),math.sin(tl))); T=[p+V((0,0,.05))+d*l*t+V((0,0,.05*math.sin(t*3.1))) for t in np.linspace(0,1,9)]; w=np.sin(np.linspace(.35,math.pi*.99,9))*.075; stem(T,w,None,c*.4+.08,np.array([c*(1.2-.75*t)*g for t in np.linspace(0,1,9)]),7)
    dot(p+V((0,0,.16)),.06,(c*.7+.3)*14*g); lamp_(p+V((0,0,.42)),c,11*g,.12)
def reeds():
    for i in range(230):
        x=rng.uniform(-820,160); y=None
        for yy in range(-560,40,3):
            if shore(x,yy+0.)<0 and shore(x,yy+3.)>=0 and yy>-420: y=yy
        if y is None or math.sin(x*.045)+.5*math.sin(x*.021+2)<-.1: continue
        x+=rng.gauss(0,4); y+=rng.uniform(-13,3); p=at(x,y,-.2); h=rng.uniform(.45,1.25); l=rng.uniform(-.14,.14); T=smooth([p,p+V((l*.3,0,h*.6)),p+V((l,0,h))],8); c=TEAL if rng.random()<.75 else BLUE; stem(T,.020,.008,(.03,.10,.11),np.array([c*.12*(t**4) for t in np.linspace(0,1,8)]),5)
        if rng.random()<.6: stem([V(T[-2]),V(T[-1])+V((0,0,.05))],.030,.022,c*.2,c*3.2,6)
def bench():
    p=on(-300,-200); w=(.38,.30,.46)
    for sx in (-1,1): stem(smooth([p+V((sx*.72,0,-.1)),p+V((sx*.66,0,.25)),p+V((sx*.70,0,.50))],8),[.15,.12,.10,.095,.09,.10,.12,.14],None,w,TEAL*.004,12)
    stem(smooth([p+V((-1.0,0,.52)),p+V((-.4,0,.58)),p+V((.4,0,.58)),p+V((1.0,0,.52))],18),[.06,.13]+[.16]*14+[.13,.06],None,w,(0,0,0),12)
    for i in range(16): x=-.85+i*.11; dot(p+V((x,-.15+rng.uniform(-.02,.02),.58+rng.uniform(-.04,.05))),.018,TEAL*6)
MOSS=soft((.05,.20,.13),sheen=.2); MOSS['rgb']=[.05,.20,.13]
def world():
    ground(); say('GROUND'); bit(900 if LUSH else 380); reeds(); bench(); m=PX*2.; X,Y=xy(VC); hw,hh=VW*PX/2+90,VW*PX*9/32+110
    near_=lambda q:abs(q[0]-X)<hw and abs(q[1]-Y)<hh+50; vs=[TEAL*.8+BLUE*.35,VIO*.75+PINK*.4,BLUE,TEAL]
    for i,t in enumerate(NH['trees']):
        if not near_(t): continue
        BASE[:]=(t[0]/1000+4,t[1]/1000+4,1)
        if len(t)<3: k=rng.uniform(.88,1.12); shroom(t[0],t[1],vs[(i*7+int(abs(t[0])))%4],k)
        elif t[2]=='bell_flower': bell(t[0],t[1],GOLD if t[0]==-254 else PINK*.8+VIO*.2,.95)
    for q in NH['props']:
        t,(x,y)=q['type'],q['position']; c=hue(q.get('color',(1,1,1)))*.9+.02
        if not near_((x,y)): continue
        BASE[:]=(x/1000+4,y/1000+4,1)
        {'glow_moss':moss,'glowcaps':caps,'curl_fern':fern,'lily_light':lily,'lumen_bloom':caps}.get(t,lambda *a:0)(x,y,c)
    BASE[:]=(0,0,0)
    for x,y,c in ((-470,-150,PINK),(-385,-120,TEAL),(-130,-120,BLUE),(-650,-150,VIO)): (BASE.__setitem__(slice(None),(x/1000+4,y/1000+4,1)),caps(x,y,c,.8),BASE.__setitem__(slice(None),(0,0,0)))
    for x,y,c in ((-345,-95,VIO),(-600,-110,TEAL),(-215,-88,PINK),(-60,-90,TEAL)): moss(x,y,c,.8)
    fern(-452,-262,BLUE); fern(-190,-120,TEAL,.6); fern(-690,-120,PINK,.7)
    if LUSH: sys.modules['night']=sys.modules[__name__]; import lush; lush.plant()
    say('SET')
# ---- you, and your companion
SK=lambda top,pants,skin,hc:dict(skin=skin,hand=skin,hair=hc,top=top,sleeve=top,band='f3dfb8',bottom=pants,shoes='6b3f35',eye_l=skin,eye_r=skin,nose=skin,mouth=skin,blush_l='e58f86',blush_r='e58f86')
def you(p,rz,act,fr,lift=0): person(p,rz,'bob','a5522c','e2643c','46619c','f0c6a4',act,fr,lift)
def fox(p,rz,act,fr): c=dict(coat='ef7f2e',head='ef7f2e',brush='ef7f2e',saddle='cf6325',sock='4a2f33',cream='fff2df',nose='1a1418',eyes='ef7f2e'); c['*']='ef7f2e'; pal(p,rz,act,fr,c,1.30)
def finish(name,clear=False):
    tubes(); parts(); bpy.context.view_layer.update()
    if WOOL: fibres()
    s.view_settings.view_transform='Raw'; s.view_settings.look='None'; s.render.film_transparent=clear
    s.render.image_settings.media_type='MULTI_LAYER_IMAGE'; s.render.image_settings.file_format='OPEN_EXR_MULTILAYER'; s.render.image_settings.color_depth='16'; s.render.filepath=OUT+'/'+name; bpy.context.view_layer.update(); say('READY'); bpy.ops.render.render(write_still=True); say('DONE',name)
def sky(k=1.): R.world('2c4a9c',.050*k); R.light((VC.x-10,VC.y+16,16),'6f8cff',330*k,8,'AREA',rot=(math.radians(-48),math.radians(-20),0))
FOOT=VC-UP*(.85 if PASS else .62)
def studio():
    c=FOOT; R.world('5a6fd0',.30); R.light(tuple(c+V((-3,-2.5,1.6))),'50ffcf',420,.5); R.light(tuple(c+V((3,-3,2.4))),'ffcf9a',900,.5); R.light(tuple(c+V((1.5,3.5,3))),'c070ff',1300,.5)
if __name__=='__main__':
    if WHAT in ('plate','rest'):
        world()
        if PASS=='soft': R.world('ffffff',.55); R.light((VC.x-8,VC.y-6,16),'ffffff',2600,9,'AREA',rot=(math.radians(20),math.radians(-24),0))      # how everything is made, evenly lit
        elif PASS=='glow': R.world('000000',0)
        elif PASS=='base':                       # where each thing stands (px / 1000 + 4: a light can't be less than none), for lighting it all at once
            R.world('000000',0); WOOL.clear(); tubes(); parts(); k=R.glow('000000',0); m=bpy.data.materials.new('b'); m.use_nodes=True; q=m.node_tree; q.nodes.clear(); e=q.nodes.new('ShaderNodeEmission'); o_=q.nodes.new('ShaderNodeOutputMaterial'); a=q.nodes.new('ShaderNodeAttribute'); a.attribute_name='base'; v=q.nodes.new('ShaderNodeVectorMath'); v.operation='MULTIPLY'; v.inputs[1].default_value=(1,1,0); q.links.new(a.outputs['Vector'],v.inputs[0]); q.links.new(v.outputs[0],e.inputs[0]); q.links.new(e.outputs[0],o_.inputs[0])
            for o in bpy.data.objects:
                if o.type in ('MESH','CURVE'): p_=o.name.split('.')[0]=='p'; o.data.materials.clear(); o.data.materials.append(m if p_ else k)
                elif o.type=='LIGHT': o.hide_render=True
            TUBES.clear(); PARTS.clear(); s.cycles.samples=1; s.cycles.use_denoising=False; s.cycles.pixel_filter_type='BOX'; s.cycles.filter_width=.01; finish('base'); sys.exit()
        else: sky()
        if WHAT=='rest': you(on(-310,-268),10,'idle',0); fox(on(-346,-262),30,'sit',7); lamp_(on(-318,-238,1.5),np.array([1.,.86,.70]),5.5,.7)
        if os.environ.get('WATER'):                      # only where the lake shows: white, everything else black
            for o in bpy.data.objects:
                if o.type=='LIGHT': o.hide_render=True
            R.world('000000',0); k=R.glow('000000',0); w_=R.glow('ffffff',1.); WOOL.clear()
            tubes(); parts()
            for o in bpy.data.objects:
                if o.type in('MESH','CURVE'): o.data.materials.clear(); o.data.materials.append(w_ if o.pass_index==1 else k)
            TUBES.clear(); PARTS.clear(); finish('water'); sys.exit()
        if WHAT=='rest' and 'WHOLE' not in os.environ:                      # only the part they change
            x,y=xy(VC); u=lambda v:(v-x)/(VW*PX)+.5; w=lambda v:.5-(v-y)/(VW*PX*9/16); r=s.render; r.use_border=True; r.border_min_x,r.border_max_x,r.border_min_y,r.border_max_y=u(-450),u(-180),w(-170),w(-350)
        finish(WHAT if not PASS else PASS)
    else:
        n=int(os.environ['N']); studio()
        if WHAT=='walk': you(FOOT.copy(),80,'walk',n)
        elif WHAT=='fox': fox(FOOT.copy(),80,'trot',n)
        elif WHAT=='jelly':
            c=PINK*.6+VIO*.5; M_=Matrix.Translation(FOOT+V((0,0,.95))); t=np.linspace(0,1.65,16); lathe([(.40*math.sin(a),.32*math.cos(a)) for a in t],M_,c*.3,np.array([c*(.10+.9*(a/1.65)**5) for a in t]),40)
            for i in range(13): a=i/13*6.283; q=M_@V((math.cos(a)*.34,math.sin(a)*.34,-.03)); l=rng.uniform(.5,.95); stem([q+V((.05*math.sin(z*7+i),0,-l*z)) for z in np.linspace(0,1,10)],.014,.004,c*.2,np.array([c*(1.3-z) for z in np.linspace(0,1,10)]),5)
            dot(M_@V((0,0,.08)),.10,(c+.3)*7)
        finish('%s_%d'%(WHAT,n),True)
