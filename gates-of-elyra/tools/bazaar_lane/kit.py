"""The pieces the Bazaar's lane is built from (lane.py), in Blender's Python: pots, lamps, rugs, awnings' cloth, people. Everything is
one flat colour: the line and the light are put on afterwards (ink.py). Units: a person is about 1.5 tall."""
import sys,math,random,os
sys.path.insert(0,os.path.join(os.path.dirname(os.path.abspath(__file__)),'../ruin3d'))
from lib import *
EL=math.radians(36)     # how far the camera looks down
_m={}
FAR=[False]             # set while making the houses round about: everything there is in a dusky rose of its own, so it never looks like somewhere to walk
def far(c): v=[int(c[i:i+2],16)/255 for i in(0,2,4)]; g=sum(v)/3; return ''.join('%02x'%round(255*min(1,(a*.78+g*.22)*k)) for a,k in zip(v,(.86,.68,.75)))
def M_(col,kind='clay'):
    if FAR[0]: col=far(col)
    k=(col,kind)
    if k in _m: return _m[k]
    if kind=='glow': m=glow(col,1)
    else:
        m=bpy.data.materials.new(col+kind); m.use_nodes=True; p=m.node_tree.nodes['Principled BSDF']; p.inputs['Base Color'].default_value=lin(col); p.inputs['Roughness'].default_value=.9
    _m[k]=m; return m
def tl(l,rz=0,s=1): return Matrix.Translation(l)@Matrix.Rotation(math.radians(-15),4,"X")@Matrix.Rotation(rz,4,"Z")@Matrix.Scale(s,4)     # someone standing, leant to the camera a little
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
def folk(x,y,z,rz,sc,skin,hair,top,legs,shoe,apron=None,hat=None,arm=None,step=0.,look=0.,bun=False,beard=None,carry=None):
    k=dict(skin=C(skin),hair=C(hair),top=F(top),legs=F(legs),shoe=C(shoe),eye=C('20160f'))
    T=tl((x,y,z),rz,sc); person(T,k,step,look,arm); ex=[]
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
def at(objs,M): return group(objs,M)
def rug(M,w,d,c,fr=True):
    """lies on the ground, its long side along x; stand it up with M"""
    a,b,e,f_=c; o=[box(F(a),0,0,0,w,d,.03,b=.005),box(F(b),0,0,.012,w-.16,d-.16,.03,b=.005),box(F(a),0,0,.024,w-.26,d-.26,.03,b=.005),box(F(e),0,0,.034,w-.56,d-.56,.03,b=.005)]
    n=max(1,int((w-.5)/.52)); 
    for i in range(n):
        x=(i-(n-1)/2)*.52; o+=[box(F(b),x,0,.05,.30,.30,.03,rot=(0,0,math.pi/4),b=.005),box(F(f_),x,0,.062,.16,.16,.03,rot=(0,0,math.pi/4),b=.005)]
    for i in range(int(w/.34)): 
        for q in(-1,1): o.append(box(F(f_),(i-(int(w/.34)-1)/2)*.34,q*(d/2-.15),.036,.09,.09,.025,rot=(0,0,math.pi/4),b=.003))
    if fr:
        for i in range(int(d/.17)):
            for q in(-1,1): o.append(box(F('f3e3bf'),q*(w/2+.05),(i-(int(d/.17)-1)/2)*.17,0,.12,.06,.02,b=.003))
    return at(o,M)
def hung(x,y,z,w,h_,c): return rug(tm((x,y,z-h_/2))@Matrix.Rotation(math.pi/2,4,'X')@Matrix.Rotation(math.pi/2,4,'Z'),h_,w,c)
def moon(x,y,z,c,kind=0,r=.17,drop=.4):   # mosaic lamps
    br=M_('c9943a','metal'); rope(M_('4a3524','metal'),[(x,y,z+drop+r),(x,y,z+r)],[.012,.012]); m=G(c)
    if kind==0: ball(m,x,y,z,r,(1,1,.95)); [ball(C(['c43f2f','2f6fa8','f6e6b0'][k%3]),x+r*.93*math.cos(k*.785),y+r*.93*math.sin(k*.785),z+(.04 if k%2 else -.05),.035) for k in range(8)]
    if kind==1: turn(m,x,y,z-r*1.3,[(.02,0),(r*.55,r*.55),(r*1.05,r*1.3),(r*.9,r*1.9),(r*.3,r*2.5)],10)
    if kind==2: turn(m,x,y,z-r*1.1,[(r*.6,0),(r*.9,r*.3),(r*.9,r*1.5),(r*.35,r*2.2)],6)
    if kind==3: turn(m,x,y,z-r*1.6,[(.02,0),(r*.5,r*.9),(r*.75,r*1.7),(r*.4,r*2.5),(r*.15,r*3.0)],12)
    cyl(br,x,y,z+r*.85,r*.5,.06,.5); ball(br,x,y,z-r*(1.05 if kind==0 else 1.35 if kind!=3 else 1.65),.03)
def spice(x,y,c,r=.30,h_=.42,z=0,sack='d9c39a'):
    turn(F(sack),x,y,z,[(r*.85,0),(r*1.05,h_*.5),(r*.92,h_*.9),(r*1.08,h_),(r*1.05,h_*1.08)]); turn(C(c),x,y,z+h_*.95,[(r*.95,0),(r*.62,r*.5),(r*.25,r*.95),(.01,r*1.12)])
def plate(x,y,z,c,c2,r=.2,face=True):
    rot=(math.pi/2-.25,0,0) if face else (0,0,0); M=tm((x,y,z))@Euler(rot).to_matrix().to_4x4()
    o=[cyl(C(c),0,0,0,r,.03),cyl(C('f6ecd2'),0,0,.012,r*.78,.03),cyl(C(c2),0,0,.024,r*.5,.03),cyl(C('f6ecd2'),0,0,.036,r*.2,.03)]+[ball(C(c),r*.64*math.cos(k*.785),r*.64*math.sin(k*.785),.043,r*.09) for k in range(8)]; at(o,M)
def teapot(x,y,z,s_=1,c='c9943a'):
    m=M_(c,'metal'); turn(m,x,y,z,[(.09*s_,0),(.17*s_,.10*s_),(.15*s_,.22*s_),(.06*s_,.30*s_),(.07*s_,.33*s_),(.01,.42*s_)]); rope(m,[(x+.14*s_,y,z+.10*s_),(x+.24*s_,y,z+.17*s_),(x+.29*s_,y,z+.30*s_)],[.03*s_,.022*s_,.015*s_]); rope(m,[(x-.13*s_,y,z+.24*s_),(x-.24*s_,y,z+.22*s_),(x-.24*s_,y,z+.10*s_),(x-.15*s_,y,z+.07*s_)],[.015*s_]*4)
def robe(x,y,z,rz,sc,c,c2=None,open_=False):
    o=[turn(F(c),0,0,.07,[(.20,0),(.185,.12),(.155,.30),(.125,.42)])]
    if c2: o+=[turn(F(c2),0,0,.065,[(.205,0),(.20,.045)]),turn(F(c2),0,0,.40,[(.150,0),(.150,.05)])]+([box(F(c2),0,-.155,.09,.05,.05,.34,rot=(-.18,0,0),b=.005)] if open_ else [])
    at(o,tl((x,y,z),rz,sc))
def scarf(x,y,z,rz,sc,c): at([ball(F(c),0,.045,.83,.25,(1,.92,1.0)),ball(F(c),0,.09,.64,.19,(1.05,.75,.9)),ball(F(c),0,-.02,.62,.17,(1.05,.95,.45))],tl((x,y,z),rz,sc))
def fez(x,y,z,rz,sc,c): at([cyl(F(c),0,.03,.96,.14,.17,.8),limb(F('2a1a1c'),(0,.03,1.13),(.13,.05,1.06),.012,.012)[0]],tl((x,y,z),rz,sc))
def turb(x,y,z,rz,sc,c,c2='e8b23a'): at([ball(F(c),0,.03,.91,.25,(1.05,1.0,.62)),ball(F(c),0,.02,1.02,.19,(1.05,1.,.72)),ball(M_(c2,'metal'),0,-.20,.97,.042)],tl((x,y,z),rz,sc))
def archz(t,sp=1.85,ap=3.36,R=1.42): t=min(1,abs(t)); return sp+(ap-sp)*math.sqrt(max(0,R*R-(t+R-1)**2))/math.sqrt(R*R-(R-1)**2)
def sit(x,y,rz,sc,skin,hair,top,cush): # sat cross-legged on a cushion
    ball(F(cush),x,y,.10,.34,(1,1,.42)); T=tl((x,y,-.12),rz,sc); person(T,dict(skin=C(skin),hair=C(hair),top=F(top),legs=F(top),shoe=C(skin),eye=C('20160f')),0,0,(1,(.20,-.10,.47),(.10,-.24,.42))); at([ball(F(top),0,-.05,.30,.23,(1.25,1.0,.55))],T)
def who(x,y,rz,sc,skin,hair,top,skirt=None,c2=None,head=None,hc=None,op=False,**k):
    folk(x,y,0,rz,sc,skin,hair,top,k.pop('legs','5a4636'),k.pop('shoe','5a3a28'),**k)
    if skirt: robe(x,y,0,rz,sc,skirt,c2,op)
    if head: dict(turb=turb,scarf=scarf,fez=fez)[head](x,y,0,rz,sc,hc)
def strung(a,b,sag,n,f):
    P=lambda t:Vector(a).lerp(Vector(b),t)-Vector((0,0,sag*4*t*(1-t))); rope(C('4a3524'),[P(i/40) for i in range(41)],[.012]*41); [f(P((i+.5)/n),i) for i in range(n)]
