"""The Brook Bridge's corner of the Riverbank in clay, baked in pieces the game puts together (tools/riverbank_look/demo): the same scene as the samples, cut up.
  bake.py <out dir> 2100 <samples> 790,-30,700 film floor|things[:name,...]|ropes
floor: the ground with everybody's shadow on it and nothing standing. things: each thing that stands or floats, by itself, at 3 texels a game px. ropes: what the
river and the brook are rolled from, straight and by themselves (4 texels a px). pack.py makes the game's pictures of them."""
import sys,json; HERE=__file__.rsplit('/',1)[0] if '/' in __file__ else '.'; sys.path.insert(0,HERE); WHAT=sys.argv.pop()
from scene import *
import scene as SC; s=bpy.context.scene; T=3
def made(f): a=set(bpy.data.objects); f(); return [o for o in bpy.data.objects if o not in a]
def sky(power=1.):           # the sample's own light, but the same all along the bank: its two lamps as two suns
    R.world('cfe0f5',.42); d=lambda v:Vector(v).to_track_quat('Z','Y').to_euler()
    R.light((0,0,20),'bcd4ff',.50,.31,'SUN',rot=d((12,-6,9))); R.light((0,0,20),'ffe9c8',.12,.08,'SUN',rot=d((-26,-31,13)))
    s.view_settings.view_transform='AgX'; s.view_settings.look='AgX - Medium High Contrast'; s.view_settings.exposure=1.45; s.cycles.max_bounces=4
# ---- what stands, each once; PLACES says where it goes
THINGS={}; PLACES=[]
def one(n,x,y,f,sort='still',also=()): THINGS[n]=dict(objs=made(f),at=(x,y),sort=sort); PLACES.append((n,x,y)); [PLACES.append((n,*p)) for p in also]
def tuft(x,y):
    q=at(x,y,.05)
    for _ in range(9): a=rng.uniform(-.7,.7); b=q+Vector((rng.uniform(-.16,.16),rng.uniform(-.08,.08),0)); tube(mat(rng.choice(('6fa03c','97bd4c','4f8442')),pr=0),smooth([b,b+Vector((a*.12,0,.2)),b+Vector((a*.34,-.03,rng.uniform(.32,.5)))],6),[.05,.05,.045,.04,.03,.012])
    tag()
def flower(x,y,c):
    q=at(x,y,.06); tube(mat('5a8f3e',pr=0),[q,q+Z*.2],.03); h=q+Z*.24+Vector((0,-.02,0)); [ball(mat(c,pr=0),h+Vector((math.cos(a)*.105,math.sin(a)*.085,.01)),.078,(1,.9,.55),.1,sub=3) for a in np.linspace(.3,6.58,6)[:-1]]; ball(mat('e8962e' if c!='f4c93e' else 'a8602c',pr=0),h+Z*.045,.062,(1,1,.8),.1,sub=3); tag()
def reed(x0):
    for _ in range(6):
        x=x0+rng.uniform(-9,9); q=at(x,bank(x)+rng.uniform(0,5),-.15); a=rng.uniform(-.16,.16); h=rng.uniform(.9,1.35); tube(mat('6a9a3e',pr=0),smooth([q,q+Vector((a*.4,0,h*.6)),q+Vector((a,0,h))],7),[.045,.042,.04,.036,.034,.03,.026])
        if rng.random()<.5: t=q+Vector((a,0,h)); tube(mat('7a4a2a',pr=0),[t-Z*.10,t+Z*.02,t+Z*.16],[.055,.075,.055]); tube(mat('d9b57c',pr=0),[t+Z*.16,t+Z*.26],.018,.008)
        else: b=rng.choice((-1,1)); tube(mat('8db548',pr=0),smooth([q,q+Vector((b*.12,0,h*.5)),q+Vector((b*.42,-.05,h*.62))],7),[.05,.055,.055,.05,.04,.03,.012])
    tag()
def lily(x,y,r,bloom=False):
    q=at(x,y,-.12); n=26; v=[q+Z*.03]+[q+Vector((math.cos(a)*r,math.sin(a)*r,.045)) for a in np.linspace(.35,5.95,n)]; mesh(v+[p-Z*.05 for p in v[1:]],[(0,i,i+1) for i in range(1,n)]+[(i+1,i,i+n,i+n+1) for i in range(1,n)],mat('5aa05a',small=.6)); tag()
    if bloom: q=at(x,y,0); [ball(mat('f6b4c8',pr=0),q+Vector((math.cos(a)*.08,math.sin(a)*.07,.03)),.07,(1,.8,1.1),.05,sub=3) for a in np.linspace(0,6.28,7)[:-1]]; ball(mat('f4c93e',pr=0),q+Z*.08,.05,sub=3); tag()
def wood(x,y,a,l): q=at(x,y,.14); d=ndir(a); tube(mat('a98a6a',c2='d6bf9c',marb=.8,score=4),smooth([q-d*l,q-d*l*.3+Z*.06,q+d*l*.4,q+d*l+Z*.05],12),[.07,.11,.12,.12,.11,.12,.13,.12,.11,.10,.08,.05]); tube(mat('a98a6a',c2='d6bf9c',marb=.8),[q+d*l*.2,q+d*l*.35+Vector((.05,.1,.26))],.06,.035); tag()
def stones(x,y): [ball(mat(c,c2='e6ddd0',marb=.6,small=.6),at(x+a,y+b,z),r,(1.1,.95,.75),.15,sub=4) for a,b,z,r,c in((-6,0,.14,.17,'a59c94'),(5,1,.13,.16,'c2b4a2'),(0,-3,.28,.14,'8a8a92'))]; tag()
def ring(x,y,r,f): [tube(mat('f2f8f5',marb=.3,c2='9ad2e2'),[at(x+math.cos(a)*(r+4+(k+f/3)*4)*1.05,y+3+math.sin(a)*(r+4+(k+f/3)*4)*.62,-.15) for a in np.linspace(-.2+k*.4,math.pi+.2-k*.4,26)],[.062*(1-(k+f/3)*.36)*math.sin(math.pi*min(1,max(.06,i/25)))**.4 for i in range(26)]) for k in(0,1)]; tag()
def standing():
    thing('all',0)
    for i,a in enumerate(((582,-192,'round',1),(722,-178,'pine'),(862,-205,'round',3),(1002,-176,'pine',0,1.05),(1096,-112,'round',2,.92),(530,-88,'round',0,1.))): one('tree_%d'%i,a[0],a[1],lambda a=a:tree(*a),'tree')
    A=[(520,-6),(560,-96),(655,-92),(700,-118),(905,-96),(950,-118),(1040,-28),(930,-20),(742,-22),(600,-20),(1085,-25),(680,-150),(905,-150),(500,-130)]; [one('tuft_%d'%i,*A[i],lambda p=A[i]:tuft(*p),'tuft',A[i+4::4]) for i in range(4)]
    for n,c,P in(('yellow','f4c93e',((540,-86),(566,-76),(902,-128),(1090,-44))),('pink','e88aa8',((640,-128),(672,-108),(640,-22))),('white','fff3e0',((884,-116),(918,-106),(505,-24),(740,-96))),('violet','b48ae0',((1030,-90),(1052,-104))),('red','e8503c',((968,-90),(872,-88)))): one('flower_'+n,*P[0],lambda:flower(*P[0],c),'tuft',P[1:])
    X=(560,668,745,1036,1120); [one('reed_%d'%i,X[i],bank(X[i])+2,lambda x=X[i]:reed(x),'reed',[(x,bank(x)+2) for x in X[i+3::3]]) for i in range(3)]
    one('lily_big',548,42,lambda:lily(548,42,.27),'float',((1046,46),)); one('lily_small',868,48,lambda:lily(868,48,.21),'float',((1072,42),)); one('lily_bloom',573,47,lambda:lily(573,47,.2,True),'float')
    one('wood_0',520,10,lambda:wood(520,10,.25,.75)); one('wood_1',1082,8,lambda:wood(1082,8,-.3,.8)); one('stones',640,8,lambda:stones(640,8),also=((912,10),))
    [one('rock_%d'%i,x,y,lambda x=x,y=y,r=r:rock(x,y,r)) for i,(x,y,r) in enumerate(ROCKS)]; one('sun_stone',1000,-14,lambda:sun_stone(1000,-14))
    b=made(bridge); q=lambda o:sum(((o.matrix_world@Vector(c)) for c in o.bound_box),Vector())/8; bpy.context.view_layer.update(); y0=at(790,-50).y
    for n,f,y in(('deck',lambda d:abs(d)<.9 ,-50),('rail_back',lambda d:d>=.9,-70),('rail_front',lambda d:d<=-.9,-30)): THINGS[n]=dict(objs=[o for o in b if f(q(o).y-y0)],at=(790,y),sort='deck' if n=='deck' else 'still'); PLACES.append((n,790,y)); say(n,len(THINGS[n]['objs']))
    shade=[o for l in THINGS.values() for o in l['objs']]
    for f in range(3): THINGS['ring_%d'%f]=dict(objs=made(lambda:ring(840,95,15,f)),at=(840,95),sort='ring')
    THINGS['duck']=dict(objs=made(lambda:duck(690,72,1.,'a9744a','8a5a38')),at=(690,72),sort='duck'); THINGS['duckling']=dict(objs=made(lambda:duck(724,72,.52,'f0c64e','f4d468')),at=(724,72),sort='duck'); return shade
def copies():
    bpy.context.view_layer.update(); out=[]
    for n,x,y in PLACES:
        t=THINGS[n]; d=at(x,y)-at(*t['at'])
        if d.length<.01: continue
        for o in t['objs']: c=o.copy(); m=o.matrix_world.copy(); c.parent=None; c.matrix_world=Matrix.Translation(d)@m; link(c); out.append(c)
    return out
def frame(x0,y0,x1,y1,t=T):
    w,h=math.ceil((x1-x0)*t/2)*2,math.ceil((y1-y0)*t/2)*2; s.render.resolution_x,s.render.resolution_y=w,h; c=s.camera; c.data.ortho_scale=max(w,h)/t/PX; c.location=at(x0+w/t/2,y0+h/t/2)+BACK*40
def save(n,alpha=True): s.render.film_transparent=alpha; s.render.image_settings.media_type='IMAGE'; s.render.image_settings.file_format='PNG'; s.render.image_settings.color_mode='RGBA'; s.render.filepath=OUT+'/'+n+'.png'; bpy.context.view_layer.update(); bpy.ops.render.render(write_still=True); say('DONE',n)
def box(l):
    bpy.context.view_layer.update(); P=np.array([o.matrix_world@Vector(c) for o in l for c in o.bound_box]); x=X0+P[:,0]*PX; y=Y0-(P[:,1]*LS+P[:,2]*LC)*PX; return x.min()-3,y.min()-3,x.max()+3,y.max()+3
def floor_(): 
    ground(); thing('water',-12000); deep=made(lambda:mesh([at(x,y,-.36) for x,y in((380,10),(1210,10),(1210,260),(380,260))],[(0,3,2,1)],mat('1f5f8c'),False)); deep[0].visible_camera=False
    mesh([at(brook(y)+s_*14,y,-.022) for y in np.linspace(-300,20,29) for s_ in(-1,1)],[(2*i,2*i+1,2*i+3,2*i+2) for i in range(28)],mat('1f5f8c'),False); [tube(mat('a87245',marb=.5),[at(brook(y)+s_*13.5+1.2*math.sin(y*.12+s_),y,.02) for y in range(-300,32,4)],.10) for s_ in(-1,1)]; tag()
what,_,names=WHAT.partition(':')
if what in('floor','things'):
    FL=made(floor_); shade=standing()
    if what=='floor':
        shade+=copies(); hide=[o for n in THINGS for o in THINGS[n]['objs'] if o not in shade]
        for o in hide: o.hide_render=True
        for o in shade: o.visible_camera=False
        sky(); frame(440,-240,1140,180); save('floor')
    else:
        wl=made(lambda:mesh([at(x,y,-.155) for x,y in((380,36),(1210,36),(1210,260),(380,260))],[(0,3,2,1)],mat('1f5f8c'),False)); all_=[o for t in THINGS.values() for o in t['objs']]; sky(); meta={}
        for o in FL+wl: o.visible_camera=False
        for n,t in THINGS.items():
            b=box(t['objs']); meta[n]=dict(box=[float(v) for v in b],at=t['at'],sort=t['sort'])
            if names and n not in names.split(','): continue
            on=set(t['objs']); near=set(o for m in(('rail_back','rail_front') if n=='deck' else ()) for o in THINGS[m]['objs'])
            for o in all_: o.hide_render=not(o in on or o in near); o.visible_camera=o in on
            wl[0].hide_render=n.startswith(('lily','ring','duck')) ; frame(*b); save(n)
            for o in FL+wl: o.visible_camera=o.is_holdout=True            # ...and once more, quickly, for what the ground hides of its foot
            c=s.cycles; k=c.samples; c.samples=4; c.use_denoising=False; save(n+'_cut'); c.samples=k; c.use_denoising=True
            for o in FL+wl: o.visible_camera=o.is_holdout=False
        json.dump(dict(things=meta,places=[(n,float(x),float(y)) for n,x,y in PLACES],rocks=ROCKS,brook=BR),open(OUT+'/things.json','w'))
if what=='ropes':
    sky(); pairs=(('2f7fb4','7cc4dc'),('2a6fa8','4fa6cf'),('3f97c4','1f5f98'),('256296','4fa6cf'),('5cb0d2','7cc4dc'),('3a8cc0','7cc4dc'),('2f7fb4','1f5f98'),('dff0f0','6fb8d8')); r=.11; gap=10.; y0=100.
    thing('water',0); mesh([at(x,y,-.36) for x,y in((380,10),(1210,10),(1210,260),(380,260))],[(0,3,2,1)],mat('1f5f8c'),False)
    for i in range(-1,10):
        y=y0+i*gap; c,c2=pairs[i%8]
        if i==8: [tube(mat(q,marb=.1),[at(x,y,-.25)+Vector((0,math.cos(x*2*math.pi/(256/12)+z*math.pi)*r*.5,math.sin(x*2*math.pi/(256/12)+z*math.pi)*r*.5)) for x in np.arange(440,810,1.5)],r*.60) for z,q in enumerate(('2f7fb4','eef6f4'))]
        else: tube(mat(c,marb=.55 if i!=7 else .5,c2=c2),[at(x,y,-.25) for x in np.arange(440,810,5.)],r)
    tag(); lift=.25*PX*LC; frame(460,y0+lift-gap/2,460+320,y0+lift+gap*8.5,4); save('ropes',False)
    drop=[o for o in bpy.data.objects if o.type in('MESH','CURVE')]; [bpy.data.objects.remove(o) for o in drop]; B.TUBES.clear()
    thing('water',0); mesh([at(x,y,-.022) for x,y in((770,-400),(810,-400),(810,100),(770,100))],[(0,3,2,1)],mat('1f5f8c'),False); [tube(mat('a87245',marb=.5),[at(790+s_*13.5,y,.02) for y in range(-400,100,4)],.10) for s_ in(-1,1)]
    for dx,c,w in((-7.5,'2a6fa8',.10),(-4,'3f97c4',.085),(-.8,'e6f3f2',.07),(2.2,'2f7fb4',.095),(5.2,'5cb0d2',.08),(8,'256296',.09)): tube(mat(c,marb=.5),[at(790+dx,y) for y in range(-400,100,4)],[w*(1+.08*math.sin(2*math.pi*y/256*9+dx)) for y in range(-400,100,4)])
    tag(); frame(779,-340,801,-20,4); save('brook',False)
