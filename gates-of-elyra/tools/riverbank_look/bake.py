"""The Riverbank in clay, photographed in the pieces the game puts together (plan.py says where everything is):
  bake.py <out dir> 2100 <samples> 790,-30,700 floor:<0..3>      a quarter of the land, with the shadows of what never moves
  bake.py <out dir> 2100 <samples> 790,-30,700 things[:name,...]  each thing that stands or floats, by itself, at 3 texels a game px; and its shadow, if it can go away
  bake.py <out dir> 2100 <samples> 790,-30,700 ropes              what the river and the brook are rolled from, straight and by themselves (4 texels a px)
pack.py makes the game's pictures of them."""
import sys,json; HERE=__file__.rsplit('/',1)[0] if '/' in __file__ else '.'; sys.path.insert(0,HERE); WHAT=sys.argv.pop()
from scene import *
import scene as SC; s=bpy.context.scene; T=3; what,_,names=WHAT.partition(':')
def made(f): a=set(bpy.data.objects); f(); return [o for o in bpy.data.objects if o not in a]
def sky():           # the same light all along the bank
    R.world('cfe0f5',.42); d=lambda v:Vector(v).to_track_quat('Z','Y').to_euler()
    R.light((0,0,20),'bcd4ff',.50,.31,'SUN',rot=d((12,-6,9))); R.light((0,0,20),'ffe9c8',.12,.08,'SUN',rot=d((-26,-31,13)))
    s.view_settings.view_transform='AgX'; s.view_settings.look='AgX - Medium High Contrast'; s.view_settings.exposure=1.45; s.cycles.max_bounces=4
DRY,WET=(1330,-112),(1330,96); BANK=(1330,bank(1330)+2); THINGS={}; PLACES=[]
if what=='things': VIEW[:]=[(690,890),(1190,1470)]
if what=='floor': i=int(names); VIEW[:]=[(P_.X0+i*P_.TILE-50,P_.X0+(i+1)*P_.TILE+50)]
def one(n,p,f,sort='still',shade=False): THINGS[n]=dict(objs=made(lambda:f(*p)),at=p,sort=sort,shade=shade)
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

# ---- what can be turned over, picked up, caught or chopped
def rock(x,y,r,wet,f):
    """A river stone: as it lies, tipping, and over on its side with its damp underneath showing."""
    thing('rock',y); k=r/PX; c=at(x,y+3,(-.12 if wet else 0)+k*.42); rng.seed(int(r)*7+wet); m=mat('8f8a86',c2='c9c0b4',marb=.75); L=[ball(m,Vector((0,0,0)),k*1.05,(1.08,.92,.86),.22,sub=5,f=.9)]; me=L[0].data; me.materials.append(mat('5d4a3c',c2='7d6a56',marb=.6))
    for v in me.vertices: v.co.z=max(v.co.z,-k*(.50+.05*math.sin(v.co.x*9+v.co.y*7)))      # (flat underneath, and damp)
    for p in me.polygons: p.material_index=int(p.center.z<-k*.44 and p.normal.z<-.8)
    M_=(Matrix.Translation(c),put(c+Vector((.16,0,k*.34)),('Z',14),('Y',32)),put(c+Vector((.50+k*.5,0,k*.26)),('Z',38),('Y',100)))[f]
    for o in L: o.matrix_world=M_
    tag()
def hollow(x,y):
    """Where it lay: a damp dent with a lip."""
    thing('rock',y); m=put(at(x,y+2,.16 if y<0 else -.02),('Z',8)); n=40; rr=(0,.5,.74,.90,1.04,1.22,1.42); zz=(.02,.02,.035,.085,.13,.08,-.05); w=lambda t:1+.06*math.sin(2*t+1)+.05*math.sin(3*t); mesh([m@Vector((0,0,.02))]+[m@Vector((math.cos(t)*q*.44*w(t),math.sin(t)*q*.40*w(t),z)) for q,z in zip(rr[1:],zz[1:]) for t in np.linspace(0,2*math.pi,n,False)],[(0,1+i,1+(i+1)%n) for i in range(n)]+[(1+j*n+i,1+(j+1)*n+i,1+(j+1)*n+(i+1)%n,1+j*n+(i+1)%n) for j in range(5) for i in range(n)],mat('6b5140',c2='8b7058',marb=.6)); tag()
def sal(x,y,w=0.,k=1.,c='e4572e',sp='ffd35a',z=.17,rz=-6):
    """One of the river's salamanders; w: which way its tail has swung."""
    thing('pet',y+3); m=put(at(x,y,z),('Z',rz))@Matrix.Scale(k,4); g=lambda a,b,h=0:m@Vector((a,b,h)); body=mat(c,small=.4,marb=.2); r=lambda l:[q*k for q in l]; tube(body,smooth([g(.36,.02,.03),g(.20,0,.05),g(0,.03,.06),g(-.2,-.04,.05),g(-.38,.05+w*.5,.02),g(-.50,.10+w*1.5,.01)],18),r([.07,.085,.075,.07,.08,.088,.09,.088,.082,.075,.065,.055,.048,.04,.034,.028,.02,.012])); ball(body,g(.42,.03,.05),.092*k,(1.2,1,.8),.03,sub=3)
    for a,s_ in((.18,1),(.18,-1),(-.16,1),(-.16,-1)): tube(body,[g(a,s_*.05,.03),g(a+.05,s_*.15,.03),g(a+.11,s_*.17,.0)],r([.03,.026,.03]))
    [ball(mat(sp,pr=0),g(a,b,.125),.03*k,(1,1,.5),0,sub=2) for a,b in((.24,.03),(.10,-.02),(-.03,.05),(-.17,-.05),(-.30,.02))]; [ball(bead(),g(.45,s_*.06,.10),.02*k,sub=2,lump=0) for s_ in(-1,1)]; tag()
def sun_stone(x,y): thing('rock',y-2); rng.seed(9); slab('c9ab84',at(x,y,.16),.98,.42,.15,2,c2='e8d4b0',marb=.7); tag()
def elder(x,y,w): thing('rock',y-2); rng.seed(4); slab('8f8a86',at(x,y+2,.14),.74,.44,.16,-4,c2='c9c0b4',marb=.75); tag(); sal(x+1,y-4,w,1.34,'e9b02e','fff0a8',.33,8)
def pickup_wood(x,y): wood(x,y,.25,.52); wood(x+2,y-4,-.35,.40)
def log_(x,y): q=at(x,y,-.13); d=ndir(.12); m=mat('a98a6a',c2='d6bf9c',marb=.8,score=4); tube(m,smooth([q-d*.62,q-d*.2+Z*.03,q+d*.3,q+d*.66+Z*.05],12),[.05,.09,.10,.10,.10,.11,.12,.11,.10,.09,.07,.04]); tube(m,[q+d*.1,q+d*.22+Vector((.04,.1,.24))],.055,.03); tube(mat('8db548',pr=0),[q+d*.22+Vector((.04,.1,.24)),q+d*.30+Vector((.1,.1,.34))],.03,.05); tag()
def foam(x,y): rng.seed(2); [ball(mat('f2f8f5',pr=0,c2='bfe0e8',marb=.4),at(x+a,y+b,-.12),r,(1.1,1.05,.7),.1,sub=3) for a,b,r in((-9,0,.15),(-4,-2,.20),(2,-1,.24),(8,0,.17),(-2,3,.16),(4,3,.14),(12,1,.10),(-13,2,.09))]; tag()
def leaf(x,y,c='f0be3a',k=1.,z=-.10):
    q=at(x,y,z); d=ndir(.2); n=14; e=[(t,.19*math.sin(math.pi*t)**.8*(1+.12*math.sin(9*t))) for t in np.linspace(.02,.98,n)]; v=[q+d*(t-.5)*.72*k+Z*(.02+.26*abs(t-.5)**1.6) for t,_ in e]; s_=Vector((-d.y,d.x,0)); v+=[a+s_*w*k+Z*w*.5 for a,(_,w) in zip(v[:n],e)]+[a-s_*w*k+Z*w*.5 for a,(_,w) in zip(v[:n],e)]; o=mesh(v,[(i+1,i,n+i,n+i+1) for i in range(n-1)]+[(i,i+1,2*n+i+1,2*n+i) for i in range(n-1)],mat(c,small=.5)); tk=o.modifiers.new('t','SOLIDIFY'); tk.thickness=.045; tube(mat('b9862a',pr=0),[a+Z*.03 for a in v[:n]]+[q+d*.5*k+Z*.16],.014*k); tag()
def dragonfly(x,y,f):
    q=at(x,y,-.13); d=ndir(.1); tube(mat('8a5a3a',c2='b58258',marb=.6),[q-d*.5,q-d*.1+Z*.02,q+d*.5+Z*.03],[.05,.06,.035]); h=q+d*.05+Z*.17; tube(mat('2f7fd0',pr=0),[h+d*.20,h+d*.06+Z*.01,h-d*.12,h-d*.34+Z*.03],[.055,.06,.035,.026]); ball(mat('3fa6e0',pr=0),h+d*.25,.065,sub=3); up=.10 if f else .34
    for s_ in(-1,1):
        for a in(.10,-.02): pad(h+d*(a+.02)+Vector((0,s_*.20,up*.5+.02)),Vector((0,-s_*up,.4)),Vector((.15 if a>0 else -.15,s_,up)),.24,.065,'dff2f6',.02,.01)
    lay(); tag()
def frog(x,y):
    lily(x,y,.34); q=at(x+1,y,.0); m=mat('6fb33e',small=.5); ball(m,q+Z*.05,.17,(1.15,.95,.8),.05,sub=4); ball(m,q+Vector((.13,-.02,.13)),.12,(1,1.05,.85),.04,sub=4); [ball(m,q+Vector((.15,s_*.075,.22)),.045,sub=3) or ball(bead(),q+Vector((.185,s_*.085,.235)),.022,sub=2,lump=0) for s_ in(-1,1)]; [tube(m,[q+Vector((-.08,s_*.10,.03)),q+Vector((.03,s_*.20,.04)),q+Vector((-.10,s_*.20,.0))],.045) for s_ in(-1,1)]; tag()
def apple(x,y): q=at(x,y,-.10); ball(mat('d8392c',c2='f0a04a',marb=.5,small=.6),q,.19,(1,1,.92),.05,sub=4); tube(mat('6a4326',pr=0),[q+Z*.15,q+Z*.27+Vector((.03,0,0))],.018); pad(q+Vector((.09,0,.24)),Vector((-.2,-.5,1)),Vector((1,0,.3)),.10,.05,'6fae3e',.02,.02); lay(); tag()
def feather(x,y,z=-.11):
    q=at(x,y,z); d=ndir(.28); s_=Vector((-d.y,d.x,0)); [pad(q+d*(t-.35)+s_*k*.055+Z*.02,Z+s_*k*.2,d*.8+s_*k*.5,.14*(1.15-t*.55),.055,rng.choice(('a7b0b8','97a1ab','b6bec6') if t<.62 else ('6a7480','5e6874')),.02,.02) for t in np.linspace(.02,.86,11) for k in(-1,1)]; lay(); tube(mat('f0ece2',pr=0),[q-d*.55+Z*.03,q+Z*.06,q+d*.56+Z*.05],[.02,.02,.01]); tag()
def float_(x,y): q=at(x,y,-.10); ball(mat('f4efe4',small=.5),q,.13,(1,1,1),.03,sub=4); ball(mat('e0382a',small=.5),q+Z*.045,.132,(1,1,.78),.03,sub=4); tube(mat('3a2a22',pr=0),[q+Z*.10,q+Z*.36],.018); ball(mat('e0382a',pr=0),q+Z*.37,.04,sub=3); tag()
def stick(x,y,mine): q=at(x,y,.05); c='b07a45' if mine else '8a6a4c'; tube(mat(c,c2='d9b57c',marb=.6),[q-Vector((.24,0,0)),q,q+Vector((.24,0,.01))],[.045,.055,.04]); ball(mat('f0e0b8',pr=0),q+Vector((.25,0,.01)),.036,sub=3); tag()
def glass(x,y): rng.seed(1); q=at(x,y,.20); ball(mat('3f8fd0',c2='8fd0f0',marb=.5,gloss=.12,small=.6),q,.17,(1.1,.85,.6),.14,sub=4); tag()
def snail(x,y): q=at(x,y,.24); m=mat('b9703a',c2='e6c08a',marb=.5,small=.5); tube(m,[q+Vector((math.cos(t)*.15*(1-t/17),-.02,math.sin(t)*.15*(1-t/17)+.06)) for t in np.linspace(-1.2,13,46)],list(np.linspace(.075,.025,46))); tube(mat('d9c49a',small=.5),[q+Vector((-.12,0,-.07)),q+Vector((.10,0,-.08)),q+Vector((.24,0,-.04))],[.03,.06,.055]); [tube(mat('d9c49a',pr=0),[q+Vector((.25,s_*.02,-.02)),q+Vector((.30,s_*.04,.07))],.012) for s_ in(-1,1)]; tag()
def button(x,y): q=at(x,y,.16); m=mat('d8a63c',c2='f4d880',marb=.4,gloss=.18,small=.5); ball(m,q,.19,(1,1,.28),.02,sub=4); tube(m,[q+Vector((math.cos(a)*.16,math.sin(a)*.16,.05)) for a in np.linspace(0,6.283,26)],.032); [ball(mat('5a3c1c',pr=0),q+Vector((a*.055,b*.055,.05)),.026,sub=2) for a in(-1,1) for b in(-1,1)]; tag()
def fish(x,y): q=at(x,y,.20); m=mat('9aa6b0',c2='d8dee2',marb=.6,small=.6); ball(m,q,.18,(1.25,.7,.6),.05,sub=4); pad(q-Vector((.27,0,0)),Z,Vector((-1,0,0)),.12,.10,'9aa6b0',.06,.02); lay(); ball(bead(),q+Vector((.14,-.05,.08)),.022,sub=2,lump=0); tag()
def beetle(x,y): q=at(x,y,.20); ball(mat('2f8f6a',c2='7fd0a0',marb=.5,gloss=.15,small=.5),q,.17,(1.15,.9,.7),.03,sub=4); ball(mat('26382f',pr=0),q+Vector((.19,0,0)),.085,sub=3); tube(mat('1c4a38',pr=0),[q+Vector((a,0,.125-.35*a*a)) for a in(-.17,-.05,.05,.13)],.012); [tube(mat('26382f',pr=0),[q+Vector((a,s_*.12,0)),q+Vector((a*1.4,s_*.22,-.07))],.016) for a in(-.12,0,.1) for s_ in(-1,1)]; tag()
def stump(x,y): p=at(x,y); tube(mat('8a5a3a',c2='b58258',marb=.6,score=-3.2),[p+Z*-.05,p+Z*.16,p+Z*.34],[.29,.25,.25]); [tube(mat('8a5a3a',c2='b58258',marb=.6,score=-3.2),[p+Vector((math.cos(a)*.48,math.sin(a)*.40,.0)),p+Vector((math.cos(a)*.27,math.sin(a)*.2,.09)),p+Vector((math.cos(a)*.1,math.sin(a)*.07,.30))],[.06,.12,.13]) for a in(-2.8,-1.5,-.3,1.,2.2)]; ball(mat('e0b878',c2='c8945c',marb=.7,score=5.),p+Z*.34,.245,(1,1,.14),.02,sub=4); [tube(mat('b9824e',pr=0),[p+Vector((math.cos(a)*r,math.sin(a)*r,.378)) for a in np.linspace(0,6.283,24)],.010) for r in(.07,.13,.19)]; tag()
def fern(x,y,g):
    q=at(x,y,.04)
    for a in np.linspace(-.35,math.pi+.35,7): d=Vector((math.cos(a)*.9,-.25-.25*math.sin(a),0)); h=.34+.28*math.sin(a); P=smooth([q,q+d*.16+Z*h*.8,q+d*.38+Z*h*.95,q+d*.58+Z*h*.55],9); tube(mat('5a8f3e',pr=0),P,.02,.01); [pad(Vector(P[i])+Vector((0,s_*.05,0)),Z-d*.3,d*.5+Vector((-d.y,d.x,0))*s_*1.2+Z*.1,.10*(1.15-i*.08),.035,g[(i+(s_>0))%2],.02,.02) for i in range(2,9) for s_ in(-1,1)]
    lay(); tag()
def mushroom(x,y,c):
    for a,b,k in((0,0,1.),(7,2,.62),(-6,3,.5)): q=at(x+a,y+b,.05); tube(mat('f0e4cc',pr=0),[q,q+Z*.20*k],[.065*k,.05*k]); ball(mat(c,small=.5),q+Z*.24*k,.16*k,(1,1,.66),.05,sub=4); [ball(mat('fff4e0',pr=0),q+Z*.24*k+Vector((math.cos(t)*.10,math.sin(t)*.09-.03,.075+.01*(t<4)))*k,.024*k,(1,1,.6),0,sub=2) for t in(.4,1.9,3.6,5.1)]
    tag()
def pebble(x,y,j): rng.seed(j+20); [ball(mat(c,c2='d9d0c4',marb=.6,small=.7),at(x+a,y+b,.06),r,(1.15,.95,.7),.16,sub=4) for a,b,r,c in(((-5,0,.20,'8f8a86'),(5,2,.13,'a59c94')),((0,0,.24,'97918c'),(8,1,.11,'b9aa98'),(-7,3,.12,'8a8a92')))[j]]; [pad(at(x-5+k*3,y-1,.24),Z,ndir(k),.09,.07,'7aa04a',.03,.02) for k in range(3)]; lay(); tag()
def gate(x,y):
    """The way home: stones of clay stood in a ring, with moss on their shoulders."""
    thing('gate',y); rng.seed(12); c=at(x,y,1.30); n=13; H_=('8f8a86','9a948c','857f7e','a59c94')
    for i in range(n): a=-math.pi/2+2*math.pi*(i+.5)/n; r=.225+.03*(i%3); ball(mat(H_[i%4],c2='c9c0b4',marb=.75),c+Vector((math.cos(a)*.69,0,math.sin(a)*1.0)),r,(1.08,.95,1.),.20,sub=5,f=.9)
    for i,a in enumerate((-.30,.10,.42,.85,2.0,2.3,2.8)): [pad(c+Vector((math.cos(math.pi/2+a*.72)*.69+rng.gauss(0,.09),-.16+rng.gauss(0,.05),math.sin(math.pi/2+a*.72)*1.0+.17+rng.gauss(0,.03))),Vector((rng.gauss(0,.3),-.35,1)),ndir(rng.random()*6),.11,.08,rng.choice(('7aac43','8ab848','699c40')),.04,.03) for _ in range(7)]
    for q,r in((-.62,.28),(.62,.30)): ball(mat('857f7e',c2='c9c0b4',marb=.75),at(x,y,.14)+Vector((q,-.12,0)),r,(1.15,.9,.8),.2,sub=5,f=.9)
    lay(); tag()
def swirl(x,y,f):
    """What turns in it: three ropes of pale clay wound into the middle (the game gives them the door's own colour)."""
    c=at(x,y,1.30); tube_=lambda m,P,r:tube(m,P,r); mesh([c+Vector((0,.10,0))]+[c+Vector((math.cos(a)*.62,.10,math.sin(a)*.92)) for a in np.linspace(0,6.283,40,False)],[(0,1+(i+1)%40,1+i) for i in range(40)],mat('8f94a8'),False)
    for k in range(6): cc=('ffffff','c9cfe0','aab2ca')[k%3]; tube_(mat(cc,marb=.35,c2='8f97b4',pr=.6),[c+Vector((math.cos(t)*.60*q,.0,math.sin(t)*.90*q)) for q in np.linspace(.04,1.,40) for t in [q*4.6+k*math.pi/3+f*math.pi/3/8*2]],list(np.linspace(.03,.115,40)))
    tag()
def butterfly(x,y,f):
    c=at(x,y,.5); up=(.15,.9,2.6)[f]
    for s_ in(-1,1): w=Vector((s_*1.,0,up)).normalized(); nn=Vector((-s_*up,-.6,1)); pad(c+w*.15+Vector((0,.05,.04)),nn,w+Vector((0,.5,.35)),.17,.125,'ffffff',.03,.03); pad(c+w*.11+Vector((0,-.07,-.03)),nn,w+Vector((0,-.6,-.35)),.12,.095,'f0f0f0',.03,.03)
    lay(); tube(mat('4a3a34',pr=0),[c+Vector((0,.10,.04)),c+Vector((0,-.10,0))],[.03,.022]); tag()
def cuttable(k,cut):
    def f(x,y):
        rng.seed(len(k)*31); q=at(x,y,.04); h=.24 if cut else 1.
        if k=='reed':
            for _ in range(7): b=q+Vector((rng.uniform(-.20,.20),rng.uniform(-.08,.08),0)); a=rng.uniform(-.14,.14); tp=b+Vector((a*h,0,.78*h)); tube(mat(rng.choice(('6a9a3e','8db548')),pr=0),[b,b+Vector((a*.3*h,0,.4*h)),tp],[.042,.038,.03]); (not cut) and _%2==0 and tube(mat('7a4a2a',pr=0),[tp-Z*.06,tp+Z*.04,tp+Z*.14],[.045,.062,.045]); cut and ball(mat('dfe6b0',pr=0),tp,.034,sub=2)
        elif k in('grass','straw'):
            for _ in range(15): a=rng.uniform(-.7,.7); b=q+Vector((rng.uniform(-.20,.20),rng.uniform(-.09,.09),0)); tp=b+Vector((a*.34*h,-.03,rng.uniform(.42,.66)*h)); tube(mat(rng.choice(('6fa03c','97bd4c','4f8442') if k=='grass' else ('e0bc5a','cfa544','ecd07e')),pr=0),smooth([b,b+Vector((a*.12*h,0,.28*h)),tp],6),[.05,.05,.045,.04,.03,.014] if not cut else .045); k=='straw' and not cut and _%3==0 and tube(mat('d9a63a',pr=0),[tp-Z*.02,tp+Z*.05,tp+Z*.13],[.03,.045,.02])
        elif k=='flower':
            for i,(a,b,c) in enumerate(((-7,0,'e88aa8'),(1,-3,'f4c93e'),(8,1,'b48ae0'),(-2,4,'fff3e0'))): p=at(x+a,y+b,.04); l=(.42+.07*(i%2))*h; tube(mat('5a8f3e',pr=0),[p,p+Z*l],.032); e=p+Z*(l+.04); (not cut) and ([ball(mat(c,pr=0),e+Vector((math.cos(t)*.105,math.sin(t)*.085,.01)),.078,(1,.9,.55),.1,sub=3) for t in np.linspace(.3,6.58,6)[:-1]],ball(mat('e8962e',pr=0),e+Z*.045,.062,(1,1,.8),.1,sub=3)); cut and ball(mat('dfe6b0',pr=0),p+Z*l,.03,sub=2)
        else:
            for i in range(6): a=rng.uniform(-1,1); P=smooth([q,q+Vector((a*.18,0,.40*h)),q+Vector((a*.42,-.05,.42*h)),q+Vector((a*.60,-.08,.14*h))],10); tube(mat('7a4a5a',pr=0),P,.035,.02); [pad(Vector(P[j])+Vector((0,-.04,.04)),Vector((rng.gauss(0,.4),-.5,1)),ndir(rng.random()*6),.10,.07,rng.choice(('4f8442','6fa03c','5a8a3c')),.03,.02) for j in range(2,10,2)]; (not cut) and [ball(mat('6a2a5a' if j%3 else 'c83a4a',pr=0,gloss=.2),Vector(P[j])+Vector((.02,-.09,-.01)),.05,sub=3) for j in(4,7)]
            lay()
        tag()
    return f
def bits(x,y,c,c2): [pad(at(x+a*5,y,.3),Vector((.2,-.8,.6)),ndir(a+.4),.13,.08,(c,c2)[a%2],.03,.03) for a in(0,)]; lay(); tag()
# ---- each once, at a place to be photographed
def standing():
    thing('all',0)
    for n,f in(('round_0',lambda x,y:tree(x,y,'round',0)),('round_1',lambda x,y:tree(x,y,'round',1,1.04)),('round_2',lambda x,y:tree(x,y,'round',2,.94)),('round_3',lambda x,y:tree(x,y,'round',3)),('pine_0',lambda x,y:tree(x,y,'pine')),('pine_1',lambda x,y:tree(x,y,'pine',0,1.14))): one(n,DRY,f,'tree',True)
    one('stump',DRY,stump,shade=True); [one('tuft_%d'%i,DRY,tuft,'tuft') for i in range(4)]
    for n,c in(('yellow','f4c93e'),('pink','e88aa8'),('white','fff3e0'),('violet','b48ae0'),('red','e8503c'),('blue','6f9fe0')): one('flower_'+n,DRY,lambda x,y:flower(x,y,c),'tuft')
    for i,g in enumerate((('6fa03c','4f8442'),('5f9f6a','3f7a58'))): one('fern_%d'%i,DRY,lambda x,y:fern(x,y,g),'tuft'); one('mushroom_%d'%i,DRY,lambda x,y:mushroom(x,y,('d8452f','d98a3a')[i])); one('pebble_%d'%i,DRY,lambda x,y:pebble(x,y,i))
    [one('reed_%d'%i,BANK,lambda x,y:reed(x),'reed') for i in range(3)]
    for n,r,b in(('lily_big',.27,0),('lily_small',.21,0),('lily_bloom',.22,1)): one(n,WET,lambda x,y:lily(x,y,r,b),'float')
    for w in(0,1):
        for r in((14,16,13,17) if w else (15,13)): [one('rock_%s%d_%d'%('wet' if w else 'dry',r,f),WET if w else DRY,lambda x,y:rock(x,y,r,w,f),shade=not w) for f in range(3)]
        one('hollow_'+('wet' if w else 'dry'),WET if w else DRY,hollow,'flat')
    for i,t in enumerate((-.13,0,.13)): one('sal_%d'%i,DRY,lambda x,y:sal(x,y,t),'flat'); one('elder_%d'%i,DRY,lambda x,y:elder(x,y,t),shade=i==0)
    for n,f in(('glass',glass),('feather',lambda x,y:feather(x,y,.20)),('snail',snail),('button',button),('fish',fish),('beetle',beetle)): one('find_'+n,DRY,f,'flat')
    one('sun_stone',DRY,sun_stone,shade=True); one('pickup_stone',DRY,stones,shade=True); one('pickup_driftwood',DRY,pickup_wood,shade=True)
    for n,f in(('foam',foam),('leaf',leaf),('dragonfly_0',lambda x,y:dragonfly(x,y,0)),('dragonfly_1',lambda x,y:dragonfly(x,y,1)),('frog',frog),('branch',log_),('apple',apple),('feather',feather),('float',float_)): one('drift_'+n,WET,f,'float')
    one('stick_mine',DRY,lambda x,y:stick(x,y,1),'flat'); one('stick_theirs',DRY,lambda x,y:stick(x,y,0),'flat')
    for f in range(3): one('ring_%d'%f,WET,lambda x,y:ring(x,y,15,f),'ring'); one('wake_%d'%f,WET,lambda x,y:ring(x,y,5,f),'ring')
    one('duck',WET,lambda x,y:duck(x,y,1.,'a9744a','8a5a38'),'duck'); one('duckling',WET,lambda x,y:duck(x,y,.52,'f0c64e','f4d468'),'duck')
    one('gate',DRY,gate,'gate',True); [one('swirl_%d'%f,DRY,lambda x,y:swirl(x,y,f),'swirl') for f in range(8)]; [one('butterfly_%d'%f,DRY,lambda x,y:butterfly(x,y,f),'flat') for f in range(3)]
    for k in('reed','grass','flower','bramble','straw'): one('cut_'+k,DRY,cuttable(k,False),'cut'); one('cut_'+k+'_cut',DRY,cuttable(k,True),'cut')
    for n,c,c2 in(('round','8fc064','79ae45'),('gold','d8b24a','c48a38'),('pine','3f8a68','6fae7a')): one('leaf_'+n,DRY,lambda x,y:bits(x,y,c,c2),'flat')
    b=made(bridge); q=lambda o:sum(((o.matrix_world@Vector(c)) for c in o.bound_box),Vector())/8; bpy.context.view_layer.update(); bx,by=P_.BRIDGE; y0=at(bx,by).y
    for n,f,y in(('deck',lambda d:abs(d)<.9 ,by),('rail_back',lambda d:d>=.9,by-20),('rail_front',lambda d:d<=-.9,by+20)): THINGS[n]=dict(objs=[o for o in b if f(q(o).y-y0)],at=(bx,y),sort='deck' if n=='deck' else 'still',shade=False)
def copies():                # all that never moves, where it is
    bpy.context.view_layer.update(); out=[]
    for n,x,y in P_.PLANTS+[['sun_stone',*p] for p in P_.STONES]+[['gate',*P_.GATE]]:
        if not near(x) or n.startswith('lily'): continue
        t=THINGS[n]; d=at(x,y)-at(*t['at'])
        for o in t['objs']: c=o.copy(); m=o.matrix_world.copy(); c.parent=None; c.matrix_world=Matrix.Translation(d)@m; link(c); out.append(c)
    return out
def frame(x0,y0,x1,y1,t=T):
    w,h=math.ceil((x1-x0)*t/2)*2,math.ceil((y1-y0)*t/2)*2; s.render.resolution_x,s.render.resolution_y=w,h; c=s.camera; c.data.ortho_scale=max(w,h)/t/PX; c.location=at(x0+w/t/2,y0+h/t/2)+BACK*40
def save(n,alpha=True): s.render.film_transparent=alpha; s.render.image_settings.media_type='IMAGE'; s.render.image_settings.file_format='PNG'; s.render.image_settings.color_mode='RGBA'; s.render.filepath=OUT+'/'+n+'.png'; bpy.context.view_layer.update(); bpy.ops.render.render(write_still=True); say('DONE',n)
def box(l):
    bpy.context.view_layer.update(); P=np.array([o.matrix_world@Vector(c) for o in l for c in o.bound_box]); x=X0+P[:,0]*PX; y=Y0-(P[:,1]*LS+P[:,2]*LC)*PX; return x.min()-3,y.min()-3,x.max()+3,y.max()+3
def floor_():
    ground(); thing('water',-12000); q=(P_.X0-60,P_.X1+60); deep=made(lambda:mesh([at(x,y,-.36) for x,y in((q[0],4),(q[1],4),(q[1],300),(q[0],300))],[(0,3,2,1)],mat('1f5f8c'),False)); deep[0].visible_camera=False
    mesh([at(brook(y)+s_*14,y,-.022) for y in np.linspace(-300,20,29) for s_ in(-1,1)],[(2*i,2*i+1,2*i+3,2*i+2) for i in range(28)],mat('1f5f8c'),False); [tube(mat('a87245',marb=.5),[at(brook(y)+s_*13.5+1.2*math.sin(y*.12+s_),y,.02) for y in range(-300,32,4)],.10) for s_ in(-1,1)]; tag()
if what in('floor','things'):
    FL=made(floor_); say('LAND'); k=rng.getstate(); rng.seed(3); standing(); all_=[o for t in THINGS.values() for o in t['objs']]; say('THINGS',len(THINGS),len(all_))
    if what=='floor':
        for o in copies()+[o for n in('deck','rail_back','rail_front') for o in THINGS[n]['objs']]: o.visible_camera=False
        for o in all_: o.hide_render=o not in THINGS['deck']['objs']+THINGS['rail_back']['objs']+THINGS['rail_front']['objs']
        sky(); i=int(names); frame(P_.X0+i*P_.TILE,P_.Y0,P_.X0+(i+1)*P_.TILE,P_.Y1); save('floor_%d'%i)
    else:
        q=(1190,1470); wl=made(lambda:mesh([at(x,y,-.155) for x,y in((q[0],bank(1330)+3),(q[1],bank(1330)+3),(q[1],260),(q[0],260))],[(0,3,2,1)],mat('1f5f8c'),False)); plain=made(lambda:mesh([at(x,y,.045) for x,y in((1000,-420),(1700,-420),(1700,200),(1000,200))],[(0,3,2,1)],mat('8a9a70',marb=0,pr=0),False)); plain[0].hide_render=True; sky(); meta={}
        for o in FL+wl: o.visible_camera=False
        for n,t in THINGS.items():
            b=box(t['objs']); g=THINGS['gate']; b=box(g['objs']) if t['sort'] in('swirl','gate') else b; meta[n]=dict(box=[float(v) for v in b],at=t['at'],sort=t['sort'])
            if names and not any(n.startswith(q) for q in names.split(',')): continue
            on=set(t['objs']); near_=set(o for m in(('rail_back','rail_front') if n=='deck' else ()) for o in THINGS[m]['objs'])
            for o in all_: o.hide_render=not(o in on or o in near_); o.visible_camera=o in on
            wl[0].hide_render=t['sort'] in('float','ring','duck'); frame(*b); save(n)
            if t['sort'] not in('flat','cut','swirl'):                    # ...and once more, quickly, for what the ground hides of its foot
                for o in FL+wl: o.visible_camera=o.is_holdout=True
                c=s.cycles; k=c.samples; c.samples=4; c.use_denoising=False; save(n+'_cut'); c.samples=k; c.use_denoising=True
                for o in FL+wl: o.visible_camera=o.is_holdout=False
            if t['shade']:                                                # ...and its shadow, on bare clay
                for o in FL+wl: o.hide_render=True
                for o in on: o.visible_camera=False
                x,y=t['at']; h=max(x-b[0],b[2]-x)+26; q=(x-h,max(-400,y-h*.9),x+h,y+h*.7); meta[n]['shade']=[float(v) for v in q]; plain[0].hide_render=False; frame(*q,1.5); save(n+'_shade',False); plain[0].hide_render=True
                for o in FL+wl: o.hide_render=False
        json.dump(meta,open(OUT+'/things%s.json'%('' if not names else '_'+names.split(',')[0]),'w'))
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
