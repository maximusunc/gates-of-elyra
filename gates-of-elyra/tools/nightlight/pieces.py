"""What grows and lives in the glowing Nocthollow, each on its own, to be packed for the game (pack.py) from night.py, lush.py and life.py.
pieces.py <out dir> <kind_n> ...   writes <kind_n>_soft.exr (evenly lit: how it's made) and <kind_n>_glow.exr (its own light), its foot FOOT of it up from the bottom."""
import os, sys, subprocess
from pieces_list import KINDS, LOW            # (a plant is of no colour yet, lit white: the world tints it)
if len(sys.argv)<4:
    out,want=sys.argv[1],[f'{k}_{i}' for k,v in KINDS.items() for i in range(v[2])]
    if len(sys.argv)==3: want=[w for w in want if w.split('_')[0] in sys.argv[2].split(',')]
    job=[(w,p) for w in want for p in ('soft','glow') if not (w.startswith('tile') and p=='glow')]
    run=lambda j:(subprocess.run([sys.executable,__file__,out,*j],env=dict(os.environ,T='2'),stdout=open(f'{out}/{j[0]}_{j[1]}.log','w'),stderr=subprocess.STDOUT),print(j,flush=True))
    from concurrent.futures import ThreadPoolExecutor
    with ThreadPoolExecutor(2) as e: list(e.map(run,job))
    sys.exit()
out,name,PASS_=sys.argv[1:4]; kind,n=name.split('_'); n=int(n); wide,den,_=KINDS[kind]
os.environ['PASS']=PASS_; os.environ.setdefault('LAMP','1.3' if kind in('hop','snail','jelly','whisk','ray') else '4'); os.environ.update(WHO=kind,N=str(n)); AT=(0,300)
sys.argv=[sys.argv[0],out,str(int(wide*den)),'16' if kind=='tile' else '96',f'0,300,{wide}']
import life, night; from night import *; import lush, wild
s.render.resolution_y=s.render.resolution_x; low=LOW.get(kind,.14)

def skin(m,cells,bump):
    """A living surface: a little bumpy, its colour uneven, and its light in a net of fine veins with soft patches between, not one flat glow."""
    t=m.node_tree; n,L=t.nodes,t.links.new; p=n['Principled BSDF']; g=n.new('ShaderNodeNewGeometry').outputs['Position']
    z=n.new('ShaderNodeTexNoise'); z.inputs['Scale'].default_value=cells*.55; z.inputs['Detail'].default_value=5; L(g,z.inputs['Vector'])
    v=n.new('ShaderNodeTexVoronoi'); v.feature='DISTANCE_TO_EDGE'; v.inputs['Scale'].default_value=cells; q=n.new('ShaderNodeVectorMath'); q.operation='MULTIPLY_ADD'; q.inputs[1].default_value=(.16,)*3; L(z.outputs['Color'],q.inputs[0]); L(g,q.inputs[2]); L(q.outputs[0],v.inputs['Vector'])
    def ramp(s,a,b,x,y): r=n.new('ShaderNodeMapRange'); r.interpolation_type='SMOOTHSTEP'; [setattr(r.inputs[i],'default_value',k) for i,k in ((1,a),(2,b),(3,x),(4,y))]; L(s,r.inputs[0]); return r.outputs[0]
    def mul(a,b): r=n.new('ShaderNodeMath'); r.operation='MULTIPLY'; L(a,r.inputs[0]); L(b,r.inputs[1]); return r.outputs[0]
    def tint(sock,k): o=sock.links[0].from_socket; r=n.new('ShaderNodeVectorMath'); r.operation='SCALE'; L(o,r.inputs[0]); L(k,r.inputs['Scale']); L(r.outputs[0],sock)
    vein=ramp(v.outputs['Distance'],.0,.13,1.9,.62); patch=ramp(z.outputs['Fac'],.32,.70,.45,1.45); tint(p.inputs['Emission Color'],mul(vein,patch)); tint(p.inputs['Base Color'],ramp(z.outputs['Fac'],.3,.7,.62,1.25))
    b=n.new('ShaderNodeBump'); b.inputs['Strength'].default_value=bump; b.inputs['Distance'].default_value=.05; L(mul(patch,ramp(v.outputs['Distance'],.0,.2,1.15,.9)),b.inputs['Height']); L(b.outputs[0],p.inputs['Normal'])
if kind not in ('bits','tile','reeds'): skin(night.SOFT_,dict(shroom=5.,elder=4.,bench=6.,bell=6.,stalk=6.,moonstone=5.,puff=7.).get(kind,9.),dict(leafy=.25,frond=.2,grass=.1).get(kind,.45))
s.view_layers[0].use_pass_normal=PASS_=='soft'
import base; base.seen=lambda P,m=0:np.ones(len(P),bool)
cam=s.camera; cam.location=cam.location+UP*(VW*(.5-low)); night.height=lambda x,y:0.; night.on=lambda x,y,z=0:at(x,y,z); lush.on=wild.on=night.on; rng.seed(100+n*17); X,Y=AT; W1=np.array([1.,1.,1.])
if kind=='tile':                                          # the moss itself, and the way people walk, side by side
    g=mesh([VC+V((a*VW*.7,b*VW,0)) for a,b in ((-1,-1),(1,-1),(1,1),(-1,1))],[(0,1,2,3)],DRY); me=g.data; me.attributes.new('col','FLOAT_COLOR','POINT').data.foreach_set('color',[.05,.05,.05,1]*4); me.attributes.new('em','FLOAT_COLOR','POINT').data.foreach_set('color',[0,0,0,1]*4)
    bpy.context.view_layer.update(); g.data.transform(Matrix.Translation(-VC)); g.location=VC; bpy.context.view_layer.update(); C=np.array([.11,.11,.11]); g.data.attributes['col'].data.foreach_set('color',[*C,1]*4); wool(g,dens=2300,length=.17,rad=.0085,lift=.95,curl=.5,jit=.36,cap=1700000)
elif kind=='leafy': lush.leafy(X,Y,W1,(.62,.72,.80,.70,.85,.60)[n],(6,7,8,7,6,9)[n])
elif kind=='frond': lush.frond(X,Y,W1,(.80,.95,1.08,.88,1.0,.75)[n],(5,6,6,7,5,6)[n])
elif kind=='grass': lush.grass(X,Y,W1,(.7,.8,.9,.75,.6)[n],(13,15,18,11,14)[n])
elif kind=='cups': lush.cups(X,Y,W1,(3,5,7,4)[n])
elif kind=='fern': night.fern(X,Y,W1)
elif kind=='caps': night.caps(X,Y,W1)
elif kind=='moss': night.moss(X,Y,W1)
elif kind=='lily': night.at=lambda x,y,z=0:at(x,y,z+.165); night.lily(X,Y,W1)
elif kind=='bits':
    for j in range((4,6,3,8,5,2)[n]): p=at(X+rng.gauss(0,7),Y+rng.gauss(0,6)); h=rng.uniform(.10,.26); q=p+V((rng.uniform(-.05,.05),0,h)); stem([p,(p+q)/2,q],.006,.004,(.05,.12,.12),(0,0,0),4); dot(q,rng.uniform(.012,.024),W1*rng.uniform(1.5,7))
elif kind=='reeds':
    for j in range((7,9,5,11)[n]): p=at(X+rng.gauss(0,11),Y+rng.gauss(0,4),-.1); h=rng.uniform(.5,1.3); l=rng.uniform(-.14,.14); T=smooth([p,p+V((l*.3,0,h*.6)),p+V((l,0,h))],8); stem(T,.020,.008,(.03,.10,.11),np.array([W1*.12*(t**4) for t in np.linspace(0,1,8)]),5); (stem([V(T[-2]),V(T[-1])+V((0,0,.05))],.030,.022,(.2,.2,.2),W1*3.2,6) if rng.random()<.6 else 0)
elif kind=='shroom': night.shroom(X,Y,(TEAL*.8+BLUE*.35,VIO*.75+PINK*.4,BLUE)[n],(1.,1.1,.9)[n])
elif kind=='bell': night.bell(X,Y,(GOLD,PINK*.8+VIO*.2)[n],.95)
elif kind=='elder': rng.seed(100+n*17-(n==0)*0); lush.elder(X,Y,1.,(3.3,2.7)[n])
elif hasattr(wild,kind): getattr(wild,kind)(X,Y,{'crystal':(BLUE*.8+TEAL*.35,VIO*.8+BLUE*.35,TEAL*.75+BLUE*.4)[n%3],'stalk':(TEAL*.75+GOLD*.35,VIO*.7+PINK*.4)[n%2],'moonstone':TEAL*.45+BLUE*.6,'gate':W1,'vent':(TEAL*.8+BLUE*.3,GOLD*.8+PINK*.2)[n%2]}.get(kind,W1),n)
elif kind=='bench': night.on=lambda x,y,z=0:at(X,Y,z); night.bench()
else: F_=at(X,Y); life.F_=F_; night.FOOT=F_; getattr(life,kind)()
R.world('ffffff' if PASS_=='soft' else '000000',.8 if PASS_=='soft' else 0)
if PASS_=='soft': R.light(tuple(at(X,Y)+V((-3,-4,7))),'ffffff',620,2.5) if kind!='tile' else R.light((VC.x-8,VC.y-6,16),'ffffff',2600,9,'AREA',rot=(math.radians(20),math.radians(-24),0))
np.save(out+'/cam.npy',np.array(cam.matrix_world)[:3,:3]); finish(name+'_'+PASS_,kind!='tile')
