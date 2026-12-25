import sys,math,random,os
sys.path.insert(0,os.path.join(os.path.dirname(os.path.abspath(__file__)),'../../gates-of-elyra/tools/ruin3d'))
from lib import *
STYLE=sys.argv[1]; Q=float(sys.argv[2]) if len(sys.argv)>2 else .4; SAM=int(sys.argv[3]) if len(sys.argv)>3 else 16
os.environ.setdefault('T','4')
s=start(Q,SAM); R=random.Random(4)
EL=math.radians(36)
_m={}
def M_(col,kind='clay'):
    k=(col,kind)
    if k in _m: return _m[k]
    if kind=='glow': m=glow(col,dict(mini=6,oil=5,line=1)[STYLE]); _m[k]=m; m['flat']=1; return m
    m=bpy.data.materials.new(col+kind); m.use_nodes=True; t=m.node_tree; n=t.nodes; L=t.links.new; p=n['Principled BSDF']
    p.inputs['Base Color'].default_value=lin(col); p.inputs['Roughness'].default_value=dict(clay=.55,cloth=.95,wood=.6,metal=.3,glass=.1,paper=.9,stone=.85)[kind]
    if kind=='metal' and STYLE!='line': p.inputs['Metallic'].default_value=.85
    if kind=='glass' and STYLE!='line': p.inputs['Transmission Weight'].default_value=.55; p.inputs['Emission Color'].default_value=lin(col); p.inputs['Emission Strength'].default_value=.5 if STYLE=='mini' else 1.4
    if STYLE=='mini' and kind in('clay','cloth','wood','stone','paper'):
        tc=n.new('ShaderNodeNewGeometry'); 
        def noise(sc,d=4,st=None):
            x=n.new('ShaderNodeTexNoise'); x.inputs['Scale'].default_value=sc; x.inputs['Detail'].default_value=d
            if st:
                mp=n.new('ShaderNodeMapping'); mp.inputs['Scale'].default_value=st; L(tc.outputs['Position'],mp.inputs[0]); L(mp.outputs[0],x.inputs['Vector'])
            else: L(tc.outputs['Position'],x.inputs['Vector'])
            return x.outputs[0]
        def bump(h,st,dist,prev=None):
            b=n.new('ShaderNodeBump'); b.inputs['Strength'].default_value=st; b.inputs['Distance'].default_value=dist; L(h,b.inputs['Height'])
            if prev: L(prev,b.inputs['Normal'])
            return b.outputs[0]
        def tint(f,lo,hi,a,b_):
            r=n.new('ShaderNodeMapRange'); L(f,r.inputs[0]); r.inputs[1].default_value=lo; r.inputs[2].default_value=hi
            r.inputs[3].default_value=a; r.inputs[4].default_value=b_
            v=n.new('ShaderNodeVectorMath'); v.operation='SCALE'; v.inputs[0].default_value=lin(col)[:3]; L(r.outputs[0],v.inputs['Scale']); L(v.outputs[0],p.inputs['Base Color'])
        if kind=='clay':
            L(bump(noise(26,2),.35,.03,bump(noise(5,2),.5,.06)),p.inputs['Normal']); tint(noise(4),.3,.7,.86,1.1)
            p.inputs['Subsurface Weight'].default_value=.12; p.inputs['Subsurface Radius'].default_value=(.1,.05,.03)
        if kind=='cloth':
            w=n.new('ShaderNodeTexWave'); w.inputs['Scale'].default_value=17; w.bands_direction='X'; w2=n.new('ShaderNodeTexWave'); w2.inputs['Scale'].default_value=17; w2.bands_direction='Z'
            for q in (w,w2): L(tc.outputs['Position'],q.inputs['Vector']); q.inputs['Distortion'].default_value=1.2
            a=n.new('ShaderNodeMath'); a.operation='MULTIPLY'; L(w.outputs[1],a.inputs[0]); L(w2.outputs[1],a.inputs[1])
            L(bump(a.outputs[0],.7,.03,bump(noise(3,3),.6,.08)),p.inputs['Normal']); tint(noise(60,2),.3,.7,.78,1.12); p.inputs['Sheen Weight'].default_value=.4
        if kind=='wood':
            g=noise(9,5,(.6,5,5)); L(bump(g,.5,.03),p.inputs['Normal']); tint(g,.3,.7,.62,1.2)
        if kind=='stone': L(bump(noise(14,6),.5,.04),p.inputs['Normal']); tint(noise(3,6),.3,.7,.75,1.15)
        if kind=='paper': L(bump(noise(40,3),.2,.02),p.inputs['Normal'])
    _m[k]=m; return m
C=lambda c:M_(c,'clay'); F=lambda c:M_(c,'cloth'); W=lambda c:M_(c,'wood'); G=lambda c:M_(c,'glow')
def box(m,x,y,z,w,d,h,rot=(0,0,0),b=.03): return prim('box',m,(x,y,z+h/2),rot,(w/2,d/2,h/2),bevel=b)
def ball(m,x,y,z,r,sq=(1,1,1),n=24): return prim('ball',m,(x,y,z),s=(r*sq[0],r*sq[1],r*sq[2]),n=n)
def cyl(m,x,y,z,r,h,top=1,rot=(0,0,0),n=28): return prim('cyl',m,(x,y,z+h/2),rot,(r,r,h/2),top=top,n=n)
def turn(m,x,y,z,prof,n=28):   # a turned pot: [(r,z)]
    bm=bmesh.new(); rows=[[bm.verts.new((r*math.cos(a*2*math.pi/n),r*math.sin(a*2*math.pi/n),zz)) for a in range(n)] for r,zz in prof]
    for a,b in zip(rows,rows[1:]):
        for i in range(n): bm.faces.new((a[i],a[(i+1)%n],b[(i+1)%n],b[i]))
    bm.faces.new(rows[0][::-1]); me=bpy.data.meshes.new('t'); bm.to_mesh(me); bm.free(); me.shade_smooth(); o=obj(me,m); o.location=(x,y,z); return o
def sheet_(m,f,nu,nv,th=.03,flat=False):   # a cloth from f(u,v)->point
    bm=bmesh.new(); g=[[bm.verts.new(f(i/nu,j/nv)) for i in range(nu+1)] for j in range(nv+1)]
    for j in range(nv):
        for i in range(nu): bm.faces.new((g[j][i],g[j][i+1],g[j+1][i+1],g[j+1][i]))
    me=bpy.data.meshes.new('c'); bm.to_mesh(me); bm.free(); me.shade_smooth(); o=obj(me,m); q=o.modifiers.new('s','SOLIDIFY'); q.thickness=th; return o
def sign(txt,x,y,z,size,col,rot=0.):
    c=bpy.data.curves.new('t','FONT'); c.body=txt; c.size=size; c.extrude=.012; c.align_x='CENTER'; c.align_y='CENTER'; o=bpy.data.objects.new('t',c); bpy.context.collection.objects.link(o)
    o.location=(x,y,z); o.rotation_euler=(math.radians(90),rot,0); c.materials.append(M_(col,'paper')); return o
def awning(x,w,cols,y0=4.15,y1=2.75,z0=3.45,z1=2.85,n=9):
    for i in range(n):
        u0=x-w/2+w*i/n; u1=u0+w/n; m=F(cols[i%len(cols)])
        sheet_(m,lambda u,v,u0=u0,u1=u1:(u0+(u1-u0)*u,y0+(y1-y0)*v,z0+(z1-z0)*v-.10*math.sin(v*math.pi)+.025*math.sin(u*math.pi)),5,10)
        sheet_(m,lambda u,v,u0=u0,u1=u1:(u0+(u1-u0)*u,y1-.02-.02*v,z1-(.06+.20*math.sqrt(max(0,1-(2*u-1)**2)))*v),10,3)
def folk(x,y,z,rz,sc,skin,hair,top,legs,shoe,apron=None,hat=None,arm=None,step=0.,look=0.,bun=False,beard=None,carry=None):
    k=dict(skin=C(skin),hair=C(hair),top=F(top),legs=F(legs),shoe=C(shoe),eye=C('20160f'))
    T=tm((x,y,z),rz,sc); person(T,k,step,look,arm); ex=[]
    if apron:
        a=F(apron); ex+=[ball(a,0,-.045,.47,.15,(1.0,.72,1.15)),ball(a,0,-.03,.36,.16,(1.02,.80,.75))]
    if hat=='wide': ex+=[cyl(M_('d8b066','cloth'),0,.02,.93,.36,.03),ball(M_('d8b066','cloth'),0,.03,.96,.20,(1,1,.75)),cyl(F('a8443a'),0,.03,.955,.205,.05)]
    if hat=='wrap': ex+=[ball(F('c8553d'),0,.03,.87,.245,(1,.95,.80)),ball(F('e0a13a'),0,.05,1.03,.13,(1.1,1,.7))]
    if hat=='cap': ex+=[ball(F('3f6f73'),0,.03,.89,.24,(1,.98,.72)),ball(F('3f6f73'),0,-.17,.90,.15,(1.1,.9,.22))]
    if hat=='beanie': ex+=[ball(F('7d5a94'),0,.03,.90,.243,(1,.98,.80)),ball(F('efe0c0'),0,.03,1.10,.06)]
    if bun: ex+=[ball(C(hair),0,.13,1.02,.10)]
    if beard: ex+=[ball(C(beard),0,-.13,.70,.14,(1.15,.75,.9))]
    if carry=='basket': ex+=[cyl(W('a8743c'),-.26,-.10,.26,.12,.12,1.2),ball(C('c43f2f'),-.29,-.12,.40,.05),ball(C('e0a030'),-.22,-.10,.40,.05),ball(C('6f8f3a'),-.26,-.05,.41,.05)]
    if carry=='cup': ex+=[cyl(C('e9dcc4'),.0,-.27,.50,.05,.08,1.2)]
    group(ex,T)
def bottle(x,y,z,c,h=.3,r=.07): turn(M_(c,'glass'),x,y,z,[(r*.9,0),(r,h*.1),(r,h*.5),(r*.4,h*.68),(r*.35,h*.92),(r*.5,h)],20); 
def lamp(x,y,z,c,r=.16,drop=.3,shape=0):
    rope(M_('4a3524','metal'),[(x,y,z+drop+r),(x,y,z+r)],[.012,.012]); m=G(c)
    if shape==0: ball(m,x,y,z,r,(1,1,1.1))
    elif shape==1: turn(m,x,y,z-r,[(r*.35,0),(r*1.0,r*.8),(r*.95,r*1.3),(r*.35,r*2)],8)
    else: cyl(m,x,y,z-r*.8,r*.7,r*1.7)
    cyl(M_('b5843a','metal'),x,y,z+r*.9,r*.45,.05); cyl(M_('b5843a','metal'),x,y,z-r*1.12,r*.35,.05)
def pot(x,y,z,c,h=.4,r=.16,k=0):
    P=[[(r*.6,0),(r,h*.4),(r*.9,h*.7),(r*.45,h*.88),(r*.6,h)],[(r*.7,0),(r*.95,h*.5),(r*1.05,h*.95),(r*1.12,h)],[(r*.5,0),(r*1.05,h*.3),(r*.5,h*.65),(r*.35,h*.85),(r*.55,h)]][k]
    turn(C(c),x,y,z,P)
# ---------- ground
LIGHT={'mini':'d9b58a','oil':'9b7a5c','line':'f0d9a8'}[STYLE]
g=random.Random(9)
if STYLE=='mini': box(M_('8d6a48','stone'),0,-1,-.2,40,24,.16)
else: box(M_({'oil':'5e4636','line':'e6c88e'}[STYLE],'stone'),0,-1,-.2,40,24,.16)
pal={'mini':['c79d6e','bb8f62','d3ad80','c49772','b0855c'],'oil':['8f6c4e','7d5e46','9c7a58','86644a'],'line':['f0d9a8','ecd29c','f3deb2','e9cd98']}[STYLE]
yy=2.0; row=0
while yy>-9:
    h=g.uniform(.42,.56); x=-11+g.random()*.5
    while x<11:
        w=g.uniform(.5,1.0); box(M_(g.choice(pal),'stone'),x+w/2,yy-h/2,-.14,w-.05,h-.05,.13+g.uniform(0,.025),b=.045); x+=w
    yy-=h
# ---------- back street wall & roofs
wall=M_({'mini':'c98f5f','oil':'8a5c3e','line':'e9b878'}[STYLE],'stone')
box(wall,0,4.75,0,30,.5,4.6); 
for i in range(9):
    x=-9.2+i*2.3; box(G('ffb84d') if STYLE!='line' else M_('5a4a6a','paper'),x,4.49,3.62,.42,.04,.55); cyl(G('ffb84d') if STYLE!='line' else M_('5a4a6a','paper'),x,4.49,4.15,.21,.04,rot=(math.pi/2,0,0))
# ---------- shops
SX=[-6.05,-2.02,2.02,6.05]; SW=3.75
AW=[('2f6f78','efe2c4'),('b23a48','f3dfb8'),('6b7f3f','f0e2bd'),('d98a2b','f6e6c2')]
WD='8a5a34'; WL='b07a48'
for i,x in enumerate(SX):
    box(W(WL),x,3.3,0,SW,2.4,.2)                              # raised floor
    box(M_(['5c4a63','7a3f45','6e5a3c','4f6468'][i],'cloth'),x,4.40,.2,SW,.1,3.0)
    for q in (-1,1):
        box(W(WD),x+q*(SW/2-.06),2.72,0,.13,.13,2.98); box(W(WD),x+q*(SW/2-.05),3.5,.2,.08,1.7,1.0)
    for zz in (.82,1.32,1.80): box(W(WL),x,4.12,zz,SW-.3,.42,.06)
    box(W(WD),x,2.25,0,SW-.1,.55,.68); box(W('c08a55'),x,2.22,.68,SW,.66,.08)
    for j in range(7): box(W(WL),x-SW/2+.3+j*(SW-.6)/6,1.96,.06,.42,.03,.54,b=.015)
    awning(x,SW+.12,AW[i]); box(W(WD),x,2.72,2.86,SW,.1,.1)
def sh(j): return (.88,1.38,1.86)[j]
# 0 the lantern & glass maker
x=SX[0]; cg=['3fa7a0','d8553f','e8a62e','6b8fd0','9a63b5','5fae5a']
for j in range(3):
    for k in range(9):
        bottle(x-1.5+k*.375,4.08,sh(j),cg[(k*2+j)%6],.24+.12*((k+j)%3)/2,.075)
for k,(c,sp) in enumerate(zip(['ffcf70','ff8f5a','8fe0c8','ffcf70','e8a0ff'],[0,1,2,1,0])): lamp(x-1.45+k*.72,2.72,2.30-.12*(k%2),c,.17,.38+.12*(k%2),sp)
for k,c in enumerate(['e8a62e','3fa7a0','d8553f']): bottle(x-1.5+.3*k,2.2,.76,c,.36,.09)
lamp(x+1.35,2.2,.97,'ffcf70',.17,.0,1); lamp(x+.95,2.15,.93,'8fe0c8',.13,.0,2)
folk(x+.05,3.05,.2,.15,1.5,'a86f48','2b1c16','3f6f73','4a3a4a','3a261c',apron='e6d4ae',beard='2b1c16',arm=(1,(.22,-.12,.52),(.14,-.27,.60)))
# 1 the tailor
x=SX[1]
for j in range(2):
    for k in range(6):
        c=['b23a48','e0a13a','3f7f86','7d5a94','e8d3ae','5f8a4a'][(k+j*3)%6]
        for q in range(3): box(F(c if q%2==0 else ['e0a13a','b23a48','e8d3ae'][k%3]),x-1.5+k*.6,4.05,sh(j)+q*.10,.46,.3,.09,b=.035)
for k,c in enumerate(['7d5a94','d98a2b','3f7f86','b23a48']):
    xx=x-1.38+k*.92; rope(M_('4a3524','metal'),[(xx,2.72,2.86),(xx,2.72,2.70)],[.015]*2)
    if k in(0,3):    # a coat on a hanger
        sheet_(F(c),lambda u,v,xx=xx:(xx+(u-.5)*(.44+.28*v),2.70-.05*math.sin(u*9),2.70-.72*v-.10*abs(u-.5)*2*(1-v)),14,8,.05)
        for q in(-1,1): limb(F(c),(xx+q*.20,2.7,2.60),(xx+q*.36,2.68,2.22),.075,.085)
        for z_ in(2.5,2.35,2.2): ball(C('f0d58a'),xx,2.63,z_,.025)
    else:            # a hat
        cyl(F(c),xx,2.70,2.52,.24,.03); ball(F(c),xx,2.70,2.56,.15,(1,1,.95))
for k,c in enumerate(['b23a48','e8d3ae','3f7f86','e0a13a']):  # bolts of cloth lying on the counter
    prim('cyl',F(c),(x-1.35+k*.21,2.2,.86+.0*k),(math.pi/2,0,0),(.10,.10,.28))
turn(W('c9a06a'),x+1.45,2.2,.76,[(.10,0),(.03,.03),(.03,.22),(.12,.26),(.16,.42),(.15,.6),(.05,.68),(.05,.74)]); ball(F('b23a48'),x+1.45,2.2,1.25,.165,(1,.8,.7))
folk(x+.35,3.05,.2,-.25,1.46,'f0c9a4','8a3f26','e8d3ae','7d5a94','5a3a28',apron='7d5a94',bun=True,arm=(-1,(-.24,-.10,.55),(-.24,-.26,.66)))
# 2 things for the home: the keeper has stepped out
x=SX[2]
for k in range(7): pot(x-1.5+k*.5,4.08,sh(1),['c8693f','4f8a8b','e6d2a8','a8503a','6b7f3f','d9a441','8a6a9a'][k],.34,.13,k%3)
for k in range(6): pot(x-1.4+k*.56,4.08,sh(0),['e6d2a8','c8693f','6b8fb0','d9a441','a8503a','4f8a8b'][k],.36,.15,(k+1)%3)
cyl(W('9a6236'),x-1.1,4.02,1.9,.2,.09,rot=(math.pi/2,0,0)); cyl(M_('f4ead2','paper'),x-1.1,3.95,1.9,.16,.04,rot=(math.pi/2,0,0))
for k in range(3): prim('cyl',F(['a83a3f','2f5f7a','d08a35'][k]),(x+1.45,3.3-.0*k,.42+.0*k),(0,0,0),(.13,.13,.0001))
for k,c in enumerate(['a83a3f','2f5f7a','d08a35']):   # rolled rugs standing in the corner
    cyl(F(c),x+.95+k*.29,3.55-.05*k,.2,.13,1.35+.12*(k%2)); cyl(F('f0dcae'),x+.95+k*.29,3.55-.05*k,1.35,.135,.08); cyl(F('f0dcae'),x+.95+k*.29,3.55-.05*k,.45,.135,.08)
for k,(c,z_) in enumerate((('e8b45a',2.45),('d8785a',2.5))): lamp(x-1.35+k*.6,2.72,z_-.1,['ffd890','ffb27a'][k],.17,.32,1)
# a chair and a little table stood out for sale in front; a card on the counter
def chair(x,y,c,cu,rz=0):
    o=[box(W(c),0,0,.42,.5,.48,.07),box(F(cu),0,-.01,.48,.44,.42,.09,b=.04)]+[box(W(c),a,b,0,.07,.07,.44) for a in(-.2,.2) for b in(-.19,.19)]+[box(W(c),a,.21,.44,.07,.07,.62) for a in(-.21,.21)]+[box(W(c),0,.21,z,.46,.05,.12) for z in(.68,.90)]
    group(o,tm((x,y,0),rz,1.05))
chair(x+1.15,1.25,'a8683a','4f8a8b',-.35)
cyl(W('b57a45'),x+.3,1.3,.5,.33,.06); cyl(W('8a5a34'),x+.3,1.3,0,.06,.5); cyl(W('8a5a34'),x+.3,1.3,0,.2,.05); pot(x+.3,1.3,.56,'e6d2a8',.26,.10,0)
for a in range(6): ball(C(['d8553f','e8a62e','e88aa0'][a%3]),x+.3+.10*math.cos(a),1.3+.10*math.sin(a),.95+.04*(a%2),.055)
box(M_('f6ecd2','paper'),x-.45,2.10,.76,1.15,.05,.56,rot=(-.18,0,0)); 
t=sign('BACK SOON',x-.45,2.055,1.10,.19,'8a2f2f'); t.rotation_euler=(math.radians(90-10),0,0); t=sign('gone for tea',x-.45,2.09,.92,.13,'4a3524'); t.rotation_euler=(math.radians(90-10),0,0)
cyl(W('9a6236'),x-.2,3.1,.2,.2,.5); cyl(F('d98a2b'),x-.2,3.1,.70,.2,.06)      # an empty stool
# 3 rods, nets, and tools
x=SX[3]
for k in range(5):
    xx=x-1.45+k*.30; rope(W(['a8743c','6e4a2a','c79a55','8a3f35','4f6f5a'][k]),[(xx,3.75,.3),(xx+.10,3.95,1.6),(xx+.26,3.9,2.75)],[.035,.026,.012]); cyl(M_('c9a24a','metal'),xx+.02,3.72,.62,.06,.06,rot=(0,math.pi/2,0))
for j in range(3):
    for k in range(5):
        xx=x+.1+k*.36; c=['d8553f','3f7f86','e8a62e'][(j+k)%3]
        if j==0: box(W('9a6236'),xx,4.08,sh(j),.3,.3,.24); [ball(C(c),xx-.08+.08*q,4.0,sh(j)+.27,.055) for q in range(3)]
        elif j==1: ball(C(c),xx,4.05,sh(j)+.11,.11); ball(C('f6ecd2'),xx,4.05,sh(j)+.15,.105); rope(C('4a3524'),[(xx,4.05,sh(j)+.2),(xx,4.05,sh(j)+.32)],[.015]*2)
        else: cyl(M_('c9a24a','metal'),xx,4.05,sh(j),.08,.2,.7)
box(M_('9aa6a8','metal'),x-1.35,2.1,.80,.5,.14,.04,rot=(0,0,.4)); box(W('8a5a34'),x-1.05,2.23,.80,.25,.09,.07,rot=(0,0,.4))
turn(M_('6f9a8a','metal'),x-.55,2.2,.76,[(.16,0),(.16,.24),(.10,.28),(.10,.31)]); limb(M_('6f9a8a','metal'),(x-.42,2.2,.85),(x-.16,2.2,1.08),.03,.025)    # a watering can
prim('cyl',M_('c9a24a','metal'),(x+.75,2.15,.87),(0,math.pi/2,.5),(.06,.06,.17)); prim('cyl',M_('8a3f35','clay'),(x+1.0,2.29,.87),(0,math.pi/2,.5),(.08,.08,.14))  # a spyglass
cyl(M_('c9a24a','metal'),x+1.45,2.2,.76,.14,.05); cyl(M_('f6ecd2','paper'),x+1.45,2.2,.81,.115,.012)                         # a compass
lamp(x+1.5,2.72,2.33,'ffcf70',.17,.36,0); lamp(x-1.5,2.72,2.33,'ffcf70',.17,.36,0)
folk(x+.15,3.05,.2,.2,1.5,'7a4a30','cfc6b8','8a3f35','3f4f5a','2a1c14',apron='4f6f5a',hat='cap',beard='cfc6b8',arm=(1,(.24,-.08,.50),(.20,-.24,.47)))
# ---------- in the lane
for zz,(r,c) in enumerate(((1.55,'cfae86'),(1.32,'d9bb94'))): cyl(M_({'oil':'8d725c'}.get(STYLE,c),'stone'),-6.1,-2.7,.0,r,.36+.05*zz,n=12 if zz==0 else 40)
cyl(M_('4fa3a8','glass') if STYLE!='line' else C('6fc0c4'),-6.1,-2.7,.34,1.18,.10,n=40); turn(M_('cfae86','stone'),-6.1,-2.7,.3,[(.32,0),(.18,.3),(.18,.8),(.66,1.0),(.72,1.08),(.58,1.08),(.12,1.0),(.12,1.35),(.02,1.42)],24)
cyl(M_('4fa3a8','glass') if STYLE!='line' else C('6fc0c4'),-6.1,-2.7,1.33,.6,.04)
folk(-4.55,-2.35,-.12,.75,1.45,'d9a57c','4a2a1c','6b7f3f','5a4636','3a261c',apron='e6d4ae',hat='wrap',arm=(1,(.18,-.12,.52),(.05,-.24,.55)),carry='cup')
folk(-3.0,.75,0,math.pi-.25,1.42,'e8bd96','c8803a','3f6fa0','6a4a3a','3a261c',step=.35)                     # shopping at the tailor's
folk(-1.7,.55,0,math.pi+.35,1.30,'8a5a3c','20160f','e0a13a','4f6f5a','3a261c',step=-.2,hat='beanie')
folk(4.55,-.5,0,1.2,1.44,'c98f66','6a3a20','a8503a','3f4f5a','2a1c14',step=.7,carry='basket',hat='wide')
folk(5.9,.95,0,math.pi-.1,1.42,'f0c9a4','e6d08a','7d5a94','e8d3ae','5a3a28',step=.1)
folk(.15,-1.55,0,.25,1.46,'e3b48c','5a3420','2f8f8a','3f3a55','7a4a2a',step=.55,arm=None)                   # you
fur={'coat':C('d8712c'),'default':C('d8712c'),'cream':C('f6ead2'),'saddle':C('b9561f'),'sock':C('3a2218'),'nose':C('20160f'),'eyes':C('20160f')}
critter('fox',tm((1.55,-1.75,0),-.75,2.0),fur,'trot',3)
# a rug with a barrow of fruit
box(F('8f2f3a'),3.3,-3.2,-.01,3.3,1.9,.04,b=.01); box(F('e3b35a'),3.3,-3.2,.0,3.0,1.6,.035,b=.01); box(F('8f2f3a'),3.3,-3.2,.005,2.75,1.35,.036,b=.01)
for a,c in zip((-.8,0,.8),('e3b35a','2f6f78','e3b35a')): box(F(c),3.3+a,-3.2,.012,.5,.5,.036,rot=(0,0,math.pi/4),b=.01)
def crate(x,y,cs,r=.105,n=(5,3)):
    box(W('a8743c'),x,y,0,1.15,.8,.34)
    for l in range(3):
        for i in range(n[0]-l):
            for j in range(max(1,n[1]-l)): ball(C(cs[(i+j+l)%len(cs)]),x+(i-(n[0]-l-1)/2)*.205,y+(j-(max(1,n[1]-l)-1)/2)*.22,.40+l*.15,r)
crate(6.55,-2.15,['c43f2f','d8553f','b8342a']); crate(7.8,-2.2,['e8a62e','f0b840']); crate(7.1,-3.25,['7f9a3f','94ad4a']); 
for k,(c,dx) in enumerate((('d8872a',-8.0),('b8342a',-7.2))):  # sacks of spice by the lantern shop
    turn(F('cdb48a'),dx+.0,1.2-.1*k,0,[(.30,0),(.36,.22),(.31,.44),(.36,.50)]); turn(C(c),dx,1.2-.1*k,.44,[(.30,0),(.2,.13),(.02,.24)])
# strings of lights and bunting over the lane
def strung(a,b,sag,n,f):
    P=lambda t:Vector(a).lerp(Vector(b),t)-Vector((0,0,sag*4*t*(1-t))); rope(M_('4a3524','clay'),[P(i/40) for i in range(41)],[.012]*41); [f(P((i+.5)/n),i) for i in range(n)]
bc=['d8553f','e8a62e','3f7f86','e8d3ae','7d5a94']
strung((-9,2.7,3.2),(0,.2,3.7),.7,15,lambda p,i:ball(G('ffcf70'),p.x,p.y,p.z-.07,.065))
strung((0,.2,3.7),(9.5,2.6,3.2),.7,15,lambda p,i:ball(G('ffcf70'),p.x,p.y,p.z-.07,.065)) 
def flag(p,i): sheet_(F(bc[i%5]),lambda u,v:(p.x+(u-.5)*.34*(1-v),p.y,p.z-.36*v),4,4,.015)
strung((-9.5,-4.9,3.0),(9.5,-5.5,3.2),.5,30,flag)
# ---------- light & camera
o=cam((0,-30*math.cos(EL)+0,30*math.sin(EL)+0),(math.pi/2-EL,0,0),ortho=16.2)
up=Vector((0,math.sin(EL),math.cos(EL))); o.location+=up*1.15
if STYLE=='mini':
    c=o.data; c.type='PERSP'; c.lens=85; dist=16.2/36*85*1.0; o.location=up*1.15+Vector((0,-dist*math.cos(EL),dist*math.sin(EL)))
    c.dof.use_dof=True; c.dof.focus_distance=dist-.6; c.dof.aperture_fstop=.09
    world('eadfe6',.5); light((0,0,0),'ffe6c4',3.3,.09,'SUN',(math.radians(48),0,math.radians(-38))); light((-9,-8,9),'9fb6ff',420,6,'AREA',(math.radians(45),0,math.radians(-45)))
    for x in SX: light((x,3.0,2.6),'ffb060',38,.2)
    s.view_settings.exposure=.1; s.view_settings.look='AgX - Medium High Contrast'
if STYLE=='oil':
    world('2c3a6e',.8); light((0,0,0),'5a6fb8',.45,.2,'SUN',(math.radians(40),0,math.radians(35)))
    for x in SX: light((x-.5,2.55,2.35),'ffa040',95,.18); light((x+.7,2.55,2.35),'ffb050',75,.18)
    for i in range(6): light((-7.5+i*3,.9,2.7),'ffb865',62,.2)
    light((-6.1,-2.7,1.9),'60d0d0',14,.3); light((5,-3.8,2.6),'ffa040',36,.2); light((0,-3.6,2.8),'ffa850',26,.2)
    s.view_settings.exposure=.25; s.view_settings.look='AgX - Medium High Contrast'
if STYLE=='line':
    world('ffffff',.0); light((0,0,0),'ffffff',3.14,.002,'SUN',(math.radians(44),0,math.radians(-34)))
    s.view_settings.view_transform='Standard'; s.cycles.use_denoising=False; s.cycles.max_bounces=0; s.cycles.diffuse_bounces=0
    vl=bpy.context.view_layer; vl.use_pass_normal=vl.use_pass_diffuse_color=vl.use_pass_z=vl.use_pass_diffuse_direct=vl.use_pass_object_index=vl.use_pass_emit=True
    for i,ob in enumerate(bpy.data.objects): ob.pass_index=i+1
    get=exr('line'); np.savez('line.npz',col=get('Diffuse Color','RGB'),n=get('Normal','XYZ'),d=get('Diffuse Direct','RGB'),emit=get('Emission','RGB'),comb=get('Combined','RGBA'))
else:
    s.render.filepath=os.path.abspath(STYLE+'.png'); s.render.image_settings.file_format='PNG'; bpy.ops.render.render(write_still=True)
