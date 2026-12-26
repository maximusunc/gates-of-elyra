"""The Bazaar as a 3D scene (docs/bazaar-revamp-design.md): three terraces of shops, what stands about on them, and the houses round
about. Every object is marked with the layer it belongs to; bake.py turns each layer into a picture. Usage: python scene.py <work dir>
(writes scene.blend there, and says which layers there are)."""
import sys,os
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from kit import *
import shops as SH, layout as P
from shops import RG,BR,TI,at,drum
from layout import S,SY,SZ,UP,FY,VIEW,TERRACES,STAIRS,THINGS,POSTS,col
OUT=sys.argv[1]; s=start(1,1); g=random.Random(5); w4=P.W
seen=set(); placed=[]
def fresh():
    bpy.context.view_layer.update(); r=[o for o in bpy.data.objects if o.name not in seen]; seen.update(o.name for o in r); return r
def span(o): return [o.matrix_world@Vector(c) for c in o.bound_box]
def put(layer,x=0.,t=0,y=0.,z=0.):     # everything made since last time: its layer, and its place (made round 0,0 on its own terrace)
    T=Matrix.Translation((x,UP[0]*t+y,UP[1]*t+z)); new=fresh()
    for o in new:
        if o.type in('MESH','CURVE','FONT'):
            if layer: o['layer']=layer
            else: q=[v.y for v in span(o)]; o['layer']=('back_%d' if (min(q)+max(q))/2>3.28 else 'front_%d')%t
    for o in new:
        if o.parent is None: o.matrix_world=T@o.matrix_world
    for o in new: bpy.context.collection.objects.unlink(o); placed.append(o)       # (out of the way: a big scene is slow to keep up to date)
def over(side):                        # a shop just made: its counter and its goods move over, to leave its keeper a way out at that end
    bpy.context.view_layer.update(); new=[o for o in bpy.data.objects if o.name not in seen]; kids={}
    for o in new:
        if o.parent is not None: r=o; 
        else: r=o
        while r.parent is not None: r=r.parent
        if o.type!='EMPTY': kids.setdefault(r.name,[]).append(o)
    for r,k in kids.items():
        q=[v for o in k for v in span(o)]; lo=[min(v[i] for v in q) for i in range(3)]; hi=[max(v[i] for v in q) for i in range(3)]; cx,cy,cz=[(a+b)/2 for a,b in zip(lo,hi)]
        if cz>1.7 or lo[2]>1.75: continue
        o=bpy.data.objects[r]
        if 2.0<cy<2.72:
            if hi[0]-lo[0]>2.4: o.matrix_world=Matrix.Translation((-.33*side,0,0))@Matrix.Diagonal((.8,1,1,1))@o.matrix_world
            else: o.matrix_world=Matrix.Translation((-.33*side-.2*cx,0,0))@o.matrix_world
        elif .9<cy<=2.0: o.matrix_world=Matrix.Translation((-.50*side-.32*cx,0,0))@o.matrix_world
# ---- floors, with a hole where a flight comes up
pal=['ecd0a6','e6c698','efd7b0','e2bf90']
def flags(x0,x1,y0,y1,holes=()):
    xs=[x0]+[v for h in sorted(holes) for v in h[:2]]+[x1]; [box(M_('d9b48c','stone'),(a+b)/2,(y0+y1)/2,-.2,b-a,y1-y0,.04,b=0) for a,b in zip(xs[::2],xs[1::2])]; [box(M_('d9b48c','stone'),(a+b)/2,(d+y1)/2,-.2,b-a,y1-d,.04,b=0) for a,b,d in holes]; y=y1
    while y>y0+.05:
        h=min(g.uniform(.6,.85),y-y0); x=x0
        while x<x1-.05:
            w=min(g.uniform(.7,1.5),x1-x)
            for a,b,d in holes:
                if y-h/2<d:
                    if a<=x<b-.01: x=b; w=min(w,x1-x)
                    elif x<a<x+w: w=a-x
            if x>=x1-.05: break
            box(M_(g.choice(pal),'stone'),x+w/2,y-h/2,-.14,w-.035,h-.035,.14,b=.03); x+=w
        y-=h
for t,T in enumerate(TERRACES): flags(col(T['cols'][0])-w4/2,col(T['cols'][1])+w4/2,T['south']-.3,FY,P.wells(t)); put('ground',0,t)
for x0,y0,x1,y1 in P.ALLEY: flags(x0,x1,y0,y1); put('ground',0,1)
for t,x,y,w,d,k in((0,-8.0,-.6,2.6,1.1,3),(0,1.8,-2.2,2.9,1.25,1),(0,-3.6,-1.2,2.2,1.1,0),(1,-9.6,-3.0,2.9,1.25,0),(1,8.6,-2.6,2.9,1.25,1),(1,-14.4,-1.4,2.4,1.1,2),(2,0,-1.2,2.8,1.4,3),(2,7.0,-1.6,2.6,1.1,0)): rug(tm((x,y,0)),w,d,RG[k]); put('ground',0,t)
# ---- the arcades: shops cut into them
COLS=['f0cf9a','e3a06c','f3dcae','d98b6a','eebf86','e3a06c','f0cf9a','d98b6a','eebf86']; INS=['4b5a7a','6b4668','7a4450','4b5a7a','5a4f6e','7a4450','6b4a3f','4f4a78']; have={(t,c) for _,t,c,_ in P.SHOPS}
STONE,LIGHT_,BROWN='stone','f3dfb6','c98f62'; HW=1.66
def band(top,w,y=FY):                  # the strip of star tiles along the top
    zb=top-.62; box(C(TI[0]),0,y-.20,zb,w,.06,.40,b=.005); n=int(w/.4)
    for i in range(n):
        X=-w/2+.2+(i+.5)*(w-.4)/n
        for r_ in(0,math.pi/4): prim('box',C(TI[2]),(X,y-.245,zb+.2),(0,r_,0),(.105,.012,.105),smooth=False)
        prim('box',C(TI[1] if i%2 else TI[3]),(X,y-.262,zb+.2),(0,math.pi/4,0),(.06,.012,.06),smooth=False)
    box(M_(LIGHT_,STONE),0,y-.08,zb+.42,w+.04,.5,.09,b=.02); box(M_(LIGHT_,STONE),0,y-.08,zb-.1,w+.04,.44,.08,b=.02)
def pier(m,x,w,top): box(m,x,FY,0,w,.36,top,b=.01); box(M_(LIGHT_,STONE),x,FY-.05,1.50,w+.12,.46,.12,b=.02); box(M_(BROWN,STONE),x,FY-.05,0,w+.1,.46,.32,b=.02)
def bay(k,top,ic,parapet):
    m=M_(k,STONE); n=36; bm=bmesh.new(); up=[]; lo=[]
    for i in range(n+1): X=-HW+2*HW*i/n; lo.append(bm.verts.new((X,FY,archz(X/HW)))); up.append(bm.verts.new((X,FY,top)))
    for i in range(n): bm.faces.new((lo[i],lo[i+1],up[i+1],up[i]))
    me=bpy.data.meshes.new('f'); bm.to_mesh(me); bm.free(); o=obj(me,m); q=o.modifiers.new('s','SOLIDIFY'); q.thickness=.35; q.offset=-1
    for q in(-1,1): pw=(w4-2*HW)/2; pier(m,q*(HW+pw/2),pw,top)
    for i in range(30):                # a rib of tiles round the arch
        P0,P1=[Vector((v*HW,FY-.21,archz(v))) for v in(-1+2*i/30,-1+2*(i+1)/30)]; d=P1-P0; nn=Vector((-d.z,0,d.x)).normalized(); prim('box',C([TI[0],TI[2],TI[1],TI[2]][i%4]),(P0+P1)/2+nn*.10,(0,-math.atan2(d.z,d.x),0),(d.length*.5,.05,.10),smooth=False)
    band(top,w4)
    box(M_(ic,'cloth'),0,4.75,0,w4,.1,2.5); [box(M_(ic,'cloth'),q*(HW+.05),3.8,0,.1,1.9,2.4) for q in(-1,1)]; box(W('a8703f'),0,3.7,0,2*HW,2.0,.2)
    if parapet: merlons(m,top)
def merlons(m,top):
    for i in range(int(w4/.5)): X=-w4/2+(i+.5)*w4/int(w4/.5); box(m,X,FY,top,.30,.30,.20,b=.02); prim('cyl',m,(X,FY,top+.20),(math.pi/2,0,0),(.15,.15,.15),n=20)
def steps():
    hw=P.SW; n=18; y0,y1=P.FOOT,P.HEAD
    for i in range(n): h=(i+1)*UP[1]/n; y=y0+(y1-y0)*i/n; box(M_(LIGHT_ if i%2 else 'e6c698',STONE),0,(y+y1)/2,0,2*hw,y1-y,h,b=0); box(C(TI[i%2]),0,y-.012,h-.17,2*hw,.02,.12,b=0)
def flight(k,top,c):
    m=M_(k,STONE); hw=P.SW; pw=(w4-2*hw)/2; y0,y1=P.FOOT,P.HEAD
    for q in(-1,1): pier(m,q*(hw+pw/2),pw,top); box(m,q*(hw+.12),4.2,0,.24,2.9,top,b=0); hung(q*(hw+pw/2+.03),FY-.32,3.0,.55,1.6,RG[(c+q)%4])
    for q in(-1,1): limb(BR(),(q*hw,y0,.95),(q*hw,FY-.2,1.0+(FY-y0)*UP[1]/(y1-y0)),.05,.05); limb(BR(),(q*hw,y0,0),(q*hw,y0,.95),.06,.06); ball(BR(),q*hw,y0,1.0,.10)
LC=['ffc95e','ff8a5a','7fe0d0','ffd98a','e79aff','8fb8ff','ffb04a','ff7f9a']
def doorway(w=1.):
    m=M_(LIGHT_,STONE); n=28; a_=lambda v:archz(v,1.15*w,2.15*w); hw=.72*w
    for q in(-1,1): box(m,q*(hw+.17),0,0,.34,.42,1.25*w); box(M_(BROWN,STONE),q*(hw+.17),-.02,0,.44,.52,.28); box(M_(BROWN,STONE),q*(hw+.17),-.02,1.12*w,.42,.48,.10)
    for i in range(n):
        P0,P1=[Vector((v*hw,0,a_(v))) for v in(-1+2*i/n,-1+2*(i+1)/n)]; d=P1-P0; nn=Vector((-d.z,0,d.x)).normalized(); r_=-math.atan2(d.z,d.x)
        prim('box',m,(P0+P1)/2+nn*.15,(0,r_,0),(d.length*.62,.19,.17),smooth=False); prim('box',C([TI[0],TI[2],TI[1],TI[2]][i%4]),(P0+P1)/2+nn*.13+Vector((0,-.20,0)),(0,r_,0),(d.length*.5,.03,.09),smooth=False)
    ball(M_('e8b23a','metal'),0,0,2.62*w if w<1.2 else 2.55*w,.10)
for t,T in enumerate(TERRACES):
    top=4.4 if t<2 else 4.55
    for c in range(T['cols'][0],T['cols'][1]+1):
        k=COLS[(c+2*t)%9]
        if (t,c) in have or (t,c)==P.ARCH: bay(k,top,INS[(c+3*t)%8],t==2)
        elif (t,c) in STAIRS: flight(k,top,c)
        else: m=M_(k,STONE); box(m,0,FY,0,w4,.36,top,b=.01); band(top,w4); hung(-.9,FY-.3,2.9,.8,1.9,RG[c%4]); hung(.9,FY-.3,2.9,.8,1.9,RG[(c+1)%4])
        put('front_%d'%t if (t,c) in STAIRS else None,col(c),t)
        FAR[0]=(t,c) not in STAIRS
        if (t,c) in STAIRS: steps()
        else: box(M_('e8c79a',STONE),0,4.3,top-.22,w4,2.7,.06,b=0)
        FAR[0]=False
        put('ground',col(c),t)
        strung((-w4/2,2.35,4.0),(w4/2,2.35,4.0),.22,6,lambda p,j:moon(p.x,p.y,p.z-.20,LC[(j*3+c)%8],j%4,.10,.06)); put('front_%d'%t,col(c),t)
for i,t,c,side in P.SHOPS: getattr(SH,i)(); over(side); put(None,col(c),t)
# the great arch: a niche of night-blue tiles and gold stars, one lamp in it
doorway(1.35); box(C('16305c'),0,.35,0,2.0,.06,3.0,b=0)
for k in range(26):
    u,v=((k*.618)%1-.5)*1.7,.25+2.3*((k*.377)%1); r_=.05+.05*((k*7)%3==0)
    for a in(0,math.pi/4): prim('box',C('f0c94a' if k%3 else TI[2]),(u,.30,v),(0,a,0),(r_,.012,r_),smooth=False)
box(M_(LIGHT_,STONE),0,-.25,0,2.3,.8,.12); moon(0,.05,1.75,'ffd98a',0,.22,.55); [pot(q*1.5,-.35,0,['1f5f9a','d8703a'][q>0],.62,.27,2) for q in(-1,1)]; put('front_2',col(P.ARCH[1]),2,2.5)
for k,(t,x,cs) in enumerate(((0,col(1)+2.1,('e8a62e','f0b840')),(0,col(4)-2.12,('7a9a3a','94ad4a')),(0,col(5)-2.12,('d8452a','c43020')),(1,col(1)-2.12,('8a3a5a','6a2f50')),(1,col(6)+2.12,('d8452a','c43020')),(2,col(3)-2.12,('e8a62e','f0b840')))):      # baskets between the shops
    turn(W('c08a4a'),0,1.5,0,[(.20,0),(.29,.16),(.27,.30),(.30,.34)],20); [ball(C(cs[j%2]),.15*math.cos(j*1.05)*(j<6),1.5+.15*math.sin(j*1.05)*(j<6),.36+.07*(j==6),.085) for j in range(7)]; put('front_%d'%t,x,t)
# ---- the low walls along each terrace's south side
def low(a,b,so,flowers=()):
    m=(a+b)/2; w=b-a; box(M_('eebf86',STONE),m,so-.35,0,w,.4,.72); box(M_(LIGHT_,STONE),m,so-.35,.72,w,.56,.12); box(C(TI[0]),m,so-.56,.22,w,.05,.34,b=.005); n=int(w/.475)
    for i in range(n): X=a+(i+.5)*w/n; prim('box',C(TI[2]),(X,so-.60,.39),(0,math.pi/4,0),(.10,.012,.10),smooth=False); prim('box',C(TI[1] if i%2 else TI[3]),(X,so-.615,.39),(0,math.pi/4,0),(.055,.012,.055),smooth=False)
    for k,X in enumerate(flowers): pot(X,so-.35,.84,['1f5f9a','d8703a','2f9a98'][k%3],.42,.24,1); [ball(C(['5f9a4a','4c8542','74ad54'][j%3]),X+.22*math.cos(j*2.4),so-.35+.16*math.sin(j*2.4),1.36+.14*(j%3),.19) for j in range(9)]; [ball(C(['e8557a','f6ecd2','f0912a'][k%3]),X+.26*math.cos(j*1.9),so-.55,1.36+.13*(j%4),.06) for j in range(7)]
FLOWERS=[(-14.6,-6.9,-2.6,8.4),(-20.9,-13.2,-7.4,-1.6,8.2,14.9),(-6.0,-3.2,3.2,6.0)]
WT=.76                                 # how wide the walls down the sides are (they stand just outside the floor)
def side(x,q,y0,y1):                   # the same wall down a side (q: 1 on the east): its tiles run along the top, since that is all you see of it
    X=x+q*WT/2; m=(y0+y1)/2; d=y1-y0; box(M_('eebf86',STONE),X,m,-.3,WT-.12,d,1.02); box(M_(LIGHT_,STONE),X,m,.72,WT,d,.12); box(C(TI[0]),X,m,.835,.34,d-.1,.02,b=.003); n=max(1,int(d/.62))
    for i in range(n): Y=y0+(i+.5)*d/n; box(C(TI[2]),X,Y,.85,.17,.24,.012,rot=(0,0,math.pi/4),b=0); box(C(TI[1] if i%2 else TI[3]),X,Y,.862,.09,.13,.012,rot=(0,0,math.pi/4),b=0)
def corner(x,q,y): X=x+q*WT/2; box(M_('eebf86',STONE),X,y,-.3,.84,.62,1.36); box(M_(LIGHT_,STONE),X,y,1.06,.98,.76,.13); ball(BR(),X,y,1.36,.19)
for t,T in enumerate(TERRACES):
    a,b=col(T['cols'][0])-w4/2,col(T['cols'][1])+w4/2
    for x,q in((a,-1),(b,1)): side(x,q,T['south']-.1,P.ALLEY[0][1]-.1 if (t,q)==(1,-1) else FY-.2)
    put('ground',0,t)
side(-27.4,-1,-3.7,7.2); side(-30.2,-1,7.1,10.4); put('ground',0,1)
for t,T in enumerate(TERRACES):
    a,b=col(T['cols'][0])-w4/2,col(T['cols'][1])+w4/2; xs=[a]+[v for h in sorted(P.wells(t)) for v in h[:2]]+[b]
    for u,v in zip(xs[::2],xs[1::2]): low(u,v,T['south'],[X for X in FLOWERS[t] if u<X<v])
    [corner(x,q,T['south']-.35) for x,q in((a,-1),(b,1))]
    if t==1: low(-27.4,-23.4,-3.6); corner(-27.4,-1,-3.95); corner(a,-1,-3.95)
    put('wall_%d'%t,0,t)
low(-30.2,-27.4,7.2); corner(-30.2,-1,6.85); put('wall_alley',0,1)
for i,(t,c) in enumerate(STAIRS):      # rails round each well
    for q in(-1,1): x=q*(P.SW+.12); y0,y1=TERRACES[t+1]['south'],P.HEAD-UP[0]; box(M_(LIGHT_,STONE),x,(y0+y1)/2,0,.24,y1-y0,.62); ball(BR(),x,y1,.75,.13)
    put('rails' if i==0 else '_',col(c),t+1)
# ---- what stands about
def tree():
    turn(C('1f5f9a'),0,0,0,[(.28,0),(.42,.35),(.36,.6),(.44,.66)]); cyl(C('6a4a34'),0,0,.55,.38,.06); limb(W('8a5a34'),(0,0,.6),(.05,0,1.35),.06,.05); [ball(C(['5f9a4a','4c8542','74ad54'][k%3]),.52*math.cos(k*2.4)*math.sqrt((k+1)/22),.42*math.sin(k*2.4)*math.sqrt((k+1)/22),1.75+.38*(1-(k/22)**2)-.1*(k%2),.26,n=12) for k in range(22)]; [ball(C('f0912a'),.48*math.cos(k*2.1),-.42-.1*(k%2),1.5+.55*(k%4)/4,.085) for k in range(7)]
def fountain():
    def octa(m,r,z,h_): prim('cyl',m,(0,0,z+h_/2),(0,0,math.pi/8),(r,r,h_/2),smooth=False,n=8)
    octa(M_(LIGHT_,STONE),1.62,0,.46); octa(C('1f5f9a'),1.46,.42,.06); octa(C('5cc4c4'),1.3,.45,.05)
    for k in range(8):
        a=k*math.pi/4
        for j in(-.42,0,.42): prim('box',C(TI[1] if j else TI[0]),Vector((0,0,.23))+Vector((math.cos(a),math.sin(a),0))*1.51+Vector((-math.sin(a),math.cos(a),0))*j,(0,0,a),(.015,.15,.14),smooth=False)
    turn(M_(LIGHT_,STONE),0,0,.4,[(.28,0),(.15,.25),(.15,.55),(.65,.72),(.70,.80),(.48,.80),(.10,.74),(.10,1.0),(.34,1.12),(.36,1.18),(.02,1.3)],16); cyl(C('5cc4c4'),0,0,1.13,.6,.04); cyl(C('5cc4c4'),0,0,1.54,.29,.03)
def tea():
    cyl(BR(),0,0,.36,.55,.05,1.06); cyl(W('7a4a2a'),0,0,0,.2,.36); teapot(-.05,.05,.41,1.); [cyl(C(['f3e6c4','2f9a98','d8452a'][k]),.3*math.cos(2.1*k-1),.26*math.sin(2.1*k-1),.41,.06,.09,1.2) for k in range(3)]; [ball(F(['b8352a','2f7f86','e8a62e','8a5a9a'][k]),(-1.15,1.15,-.55,.6)[k],(0,0,.72,.72)[k],.10,.34,(1,1,.4)) for k in range(4)]
def pitch(): [(ball(C(['f3b0c0','8fd0e0','e8a62e','a8e08a'][k]),-1.05+.7*k,0,.18,.15) if k%2 else pot(-1.05+.7*k,0,.05,['2f9a98','d8703a'][k//2],.36,.15,0)) for k in range(4)]; box(M_('2f3a40','paper'),1.7,.1,0,.4,.06,.5,rot=(-.2,0,0))
def nim():
    box(W('b8352a'),0,0,.45,1.7,.8,.3); box(W('f0c98a'),0,0,.75,1.8,.9,.05); [(prim('cyl',W('b57a45'),(q*.6,-.44,.34),(math.pi/2,0,0),(.34,.34,.04)),prim('cyl',W('f0c98a'),(q*.6,-.49,.34),(math.pi/2,0,0),(.10,.10,.03))) for q in(-1,1)]; [limb(W('8a5a34'),(q*.8,.3,.8),(q*.8,.3,2.1),.04,.04) for q in(-1,1)]
    [sheet_(F('f6ecd2' if k%2 else 'b8352a'),lambda u,v,k=k:(-1.0+.25*k+.25*u,.45-1.0*v,2.2-.35*v*v),2,6,.03) for k in range(8)]; [ball(M_(['8fd0e0','e8a62e','e79aff','c9943a'][k],'glass'),-.6+.4*k,-.1,.92,.13) for k in range(4)]
def barrow(): box(W('2f7f86'),0,0,.45,1.5,.75,.30); box(W('f0c98a'),0,0,.75,1.62,.86,.05); prim('cyl',W('b57a45'),(-.45,-.42,.34),(math.pi/2,0,0),(.34,.34,.04)); prim('cyl',W('f0c98a'),(-.45,-.47,.34),(math.pi/2,0,0),(.10,.10,.03)); limb(W('7a4a2a'),(.6,-.3,.45),(.6,-.3,0),.04,.04); [ball(C('f0912a'),-.1+(i-(4-l)/2)*.2,(j-(2-l)/2)*.2,.88+.15*l,.105) for l in range(3) for i in range(5-l) for j in range(3-l)]
def timber():
    for l in range(3): [(prim('cyl',W(['b57a45','9a6236'][(i+l)%2]),(0,-.55+.42*i+.21*l,.2+.36*l),(0,math.pi/2,0),(.2,.2,1.55)),[prim('cyl',W('f0cf9a'),(q*1.56,-.55+.42*i+.21*l,.2+.36*l),(0,math.pi/2,0),(.15,.15,.02)) for q in(-1,1)]) for i in range(4-l)]
def well(): cyl(M_(LIGHT_,STONE),0,0,0,.72,.62); cyl(C('2a6a80'),0,0,.55,.56,.08); [prim('box',C(TI[k%2]),(.70*math.cos(k*.524),.70*math.sin(k*.524),.34),(0,0,k*.524),(.03,.12,.12),smooth=False) for k in range(12)]; [box(W('8a5a34'),q*.66,0,.4,.1,.1,1.4) for q in(-1,1)]; [prim('box',C(TI[q>0]),(0,q*.3,1.95),(q*-.7,0,0),(.95,.42,.04),smooth=False) for q in(-1,1)]; rope(W('5a3a28'),[(0,0,1.75),(0,0,1.05)],[.02,.02]); turn(W('b57a45'),0,0,.82,[(.12,0),(.16,.24)],14)
def vats():
    [(turn(M_(LIGHT_,STONE),-.85+.85*k,-.1*(k%2),0,[(.36,0),(.40,.5),(.36,.55)]),cyl(C(['b8352a','1f5f9a','e8a62e'][k]),-.85+.85*k,-.1*(k%2),.5,.34,.05)) for k in range(3)]; [limb(W('8a5a34'),(q*1.35,.5,0),(q*1.35,.5,1.9),.04,.04) for q in(-1,1)]; rope(W('5a3a28'),[(-1.35,.5,1.86),(1.35,.5,1.86)],[.02,.02]); [sheet_(F(['b8352a','e8a62e','1f5f9a','8a5a9a'][k]),lambda u,v,k=k:(-1.2+.62*k+.5*u,.5+.04*math.sin(u*8),1.85-1.0*v),6,5,.03) for k in range(4)]
def bench(): box(W('b57a45'),0,0,.38,2.4,.5,.08); [box(W('8a5a34'),q*1.0,0,0,.1,.42,.38) for q in(-1,1)]; [ball(F(['b8352a','2f9a98'][k]),-.5+k,0,.5,.28,(1.1,.8,.3)) for k in(0,1)]
def lookout(): [ball(F(['e8a62e','b8352a','8a5a9a'][k]),-.9+.9*k,0,.2,.34,(1,.9,.45)) for k in range(3)]
def stage(): drum(-1.0,.2,.05,'d8452a',.3,.6); drum(1.1,.3,.05,'2f9a98',.26,.5); ball(F('e8a62e'),0,.1,.15,.36,(1,.9,.4))
RUGS=dict(tea=(3.3,2.0,2),pitch=(3.0,1.35,1),lookout=(2.9,1.0,3),stage=(3.6,1.8,0)); done=set()
for t,n,x,y,hw,hd in THINGS:
    if n in RUGS: w,d,k=RUGS[n]; rug(tm((0,0,0)),w,d,RG[k]); put('ground',x,t,y)
    globals()[n](); put('_' if n in done else n,x,t,y); done.add(n)
def post(): turn(C('1f5f9a'),0,0,0,[(.22,0),(.24,.10),(.12,.16),(.10,.34)]); limb(W('5a3a28'),(0,0,.2),(0,0,2.0),.05,.04); rope(W('5a3a28'),[(0,0,1.95),(.12,-.02,2.12),(.34,-.04,2.12),(.42,-.05,2.0)],[.035]*4); ball(BR(),0,0,2.05,.07); moon(.42,-.05,1.62,'ffc95e',1,.19,.18)
for k,(t,x,y) in enumerate(POSTS): post(); put('_' if k else 'post',x,t,y)
[limb(W('8a5a34'),(q*.6+a*.2,0,0),(q*.6,0,.6),.04,.04) for q in(-1,1) for a in(-1,1)]; box(W('d8a860'),0,0,.6,1.9,.2,.1); limb(M_('8a94a0','metal'),(.2,-.05,.74),(.7,-.05,.80),.04,.03); put('ground',-21.3,1,-1.1)
rug(tm((0,-.1,0)),2.2,1.2,RG[3]); put('ground',P.PORTAL[1],0,P.PORTAL[2]); doorway(); put('portal',P.PORTAL[1],0,P.PORTAL[2])
# the end of the alley: a stall long closed, and the drop of glass
box(W('8a6a4a'),0,0,0,1.9,.5,.70); box(F('8f7f6a'),0,-.02,.70,2.0,.6,.05); [limb(W('6a4a34'),(q*.9,.2,0),(q*.9,.2,2.0),.05,.05) for q in(-1,1)]; sheet_(F('a08a72'),lambda u,v:(-1.05+2.1*u,.35-1.0*v,2.05-.45*v-.12*math.sin(u*9.4)*v),12,5,.03); put('ground',-28.7,1,10.0)
box(F('5a4f6e'),0,0,0,.5,.34,.05); ball(M_('8fe0f0','glass'),0,0,.17,.12); put('drop',P.DROP[1],1,P.DROP[2]-.5)
# ---- the houses about, roof after roof
def wl(x0,y0,x1,y1,h,c='e3a06c'): box(M_(c,STONE),(x0+x1)/2,(y0+y1)/2,-6,x1-x0,y1-y0,h+6,b=.01); box(M_('e8c79a',STONE),(x0+x1)/2,(y0+y1)/2,h,x1-x0+.04,y1-y0+.04,.06,b=0)
def line(x0,x1,y,z):                   # washing
    [limb(W('6a4a34'),(q,y,z),(q,y,z+1.25),.035,.03) for q in(x0,x1)]; rope(W('5a3a28'),[(x0,y,z+1.2),((x0+x1)/2,y,z+1.12),(x1,y,z+1.2)],[.014]*3); n=int((x1-x0)/.62)
    for k in range(n): X=x0+.12+(k+.05)*(x1-x0-.2)/n; h=g.uniform(.5,.85); sheet_(F(g.choice(['f3e6c4','b8352a','2f9a98','e8a62e','1f5f9a','f0c98a','8a5a9a'])),lambda u,v,X=X,h=h:(X+.46*u,y+.05*math.sin(u*7+X)*v,z+1.15-h*v),5,5,.02)
def shrub(x,y,z,s_=1.):
    pot(x,y,z,g.choice(['1f5f9a','d8703a','2f9a98']),.42*s_,.26*s_,1); [ball(C(['5f9a4a','4c8542','74ad54'][j%3]),x+.24*s_*math.cos(j*2.4),y+.16*s_*math.sin(j*2.4),z+(.52+.16*(j%3))*s_,.21*s_,n=12) for j in range(9)]
def dome(x,y,z,c,r): cyl(M_(LIGHT_,STONE),x,y,z,r,.22); turn(C(c),x,y,z+.2,[(r*.92,0),(r*1.0,r*.35),(r*.8,r*.8),(r*.35,r*1.15),(.02,r*1.4)]); ball(M_('e8b23a','metal'),x,y,z+.2+r*1.45,.07)
def shade_(x,y,z,c): [limb(W('6a4a34'),(x+q*.9,y+p*.55,z),(x+q*.9,y+p*.55,z+1.1+.25*(p>0)),.035,.03) for q in(-1,1) for p in(-1,1)]; [sheet_(F(c if k%2 else 'f6ecd2'),lambda u,v,k=k:(x-1.0+.25*k+.25*u,y+.65-1.3*v,z+1.38-.27*v-.05*math.sin(v*3.1)),2,6,.02) for k in range(8)]; [ball(F(['b8352a','e8a62e'][k]),x-.4+.8*k,y,z+.12,.32,(1,.9,.4)) for k in(0,1)]
def life(x,y,z,w,d):                   # something on a roof
    k=g.random()
    if w<1.6: return shrub(x,y,z,.9) if k<.6 else None
    if k<.24: line(x-w*.38,x+w*.38,y,z)
    elif k<.44: [shrub(x-w*.32+q*w*.32,y+g.uniform(-.2,.2)*d,z,g.uniform(.8,1.15)) for q in range(3) if g.random()<.8]
    elif k<.60: shade_(x,y,z,g.choice(['b8352a','2f7f86','e8a62e','5a3f7a']))
    elif k<.74: rug(tm((x,y,z),g.uniform(-.15,.15)),min(w*.7,2.4),1.1,RG[g.randrange(4)]); [pot(x+w*.36,y-.3+.35*j,z,g.choice(['d8703a','2f9a98','f3e6c4']),.4,.17,j) for j in(0,1)]
    elif k<.86: dome(x,y,z,g.choice(['2f9a98','1f6f9a','e8c08a']),min(w*.3,.85))
    else: [turn(C(g.choice(['d8703a','b5653a','e8c08a'])),x-w*.25+.42*j,y+.1*(j%2),z,[(.14,0),(.22,.25),(.17,.5),(.1,.6),(.13,.68)]) for j in range(4)]
W_=wl; FAR[0]=True; GAP=1.5; L0,R0,L1,R1,L2,R2=[col(T['cols'][k])+(-1,1)[k]*(w4/2+(GAP,WT)[t==2]) for t,T in enumerate(TERRACES) for k in(0,1)]        # (a drop between each terrace and the houses beside it)
box(M_('8a6a8a',STONE),0,15,-7,90,90,.1,b=0); put('ground',0,0)
W_(-24.6,1.8,-23.4,12,3.0,'e3a06c'); W_(-30.4,10.4,-24.6,14,3.2,'d98b6a'); W_(-36,-10,-30.2-WT,14,3.4,'eebf86'); W_(-30.2-WT,-10,-27.4-GAP,6.6,-2.2,'f0cf9a'); W_(R1,-8,40,3.2,3.6,'d98b6a'); W_(R1,3.2,40,14,4.4,'e3a06c'); W_(-27.4,-9,L1,-4.3,-2.4,'eebf86'); put('ground',0,1)
W_(-23.4,5.2,L2,14,4.4,'eebf86'); W_(R2,5.2,col(7)+w4/2,14,4.4,'f0cf9a'); put('ground',0,1)
W_(-40,-14,L0,3,3.9,'d98b6a'); W_(R0,-14,40,3,3.7,'e3a06c'); W_(-40,-16,40,-10.95,-2.4,'e3a06c'); put('ground',0,0)
W_(-40,5.2,40,18,4.45,'e8c79a'); [W_(q*(w4*2.5)+min(0,q*30),2.95,q*(w4*2.5)+max(0,q*30),18,3.4,'e3a06c') for q in(-1,1)]; put('ground',0,2)
FAR[0]=False
for t,a,b,so in((0,col(0)-w4/2-WT,col(6)+w4/2+WT,-10.),(1,col(-1)-w4/2-WT,col(0)-w4/2,-6.9),(1,col(6)+w4/2,col(7)+w4/2+WT,-6.9),(1,-27.4-WT,col(-1)-w4/2,-3.6)): box(M_(BROWN,STONE),(a+b)/2,so-.58,-7,b-a,.3,7,b=0); put('ground',0,t)      # (what a terrace stands on, where there's no shop under it)
for t,x,y,z,c,r in((2,-9,3.9,4.5,'2f9a98',.7),(2,-4.4,3.9,4.5,'e8c08a',.6),(2,0,4.1,4.6,'1f6f9a',1.15),(2,4.6,3.9,4.5,'2f9a98',.6),(2,9,3.9,4.5,'e8c08a',.7)): dome(x,y,z,c,r); put('front_2',0,2)
FAR[0]=True
# (terrace, x0, x1, y0, y1, roof they stand on): houses to look at, none where anybody walks
for t,x0,x1,y0,y1,z in((2,-33,-11,8.6,14,3.4),(2,11,30,8.6,14,3.4),(2,-33,-11,3.2,8.4,3.4),(2,11,30,3.2,8.4,3.4),(1,-36,-31.1,-8,12,3.4),(1,16.4,30,-7,2.8,3.7),(1,17.2,30,3.4,9,4.4),(0,-34,-20.9,-13,2,3.8),(0,12.3,30,-13,2,3.7)):
    y=y1
    while y>y0+.6:
        x=x0; d=min(g.uniform(2.6,3.6),y-y0)
        while x<x1-.8:
            w=min(g.uniform(2.6,4.8),x1-x); h=g.uniform(.1,1.2); k=g.choice(COLS); box(M_(k,STONE),x+w/2,y-d/2,z,w-.1,d-.1,h,b=0); box(M_('e8c79a',STONE),x+w/2,y-d/2,z+h,w-.02,d-.02,.08,b=0)
            [box(M_(k,STONE),x+w/2,y-d/2+q*(d/2-.08),z+h+.08,w-.02,.12,.16,b=0) for q in(-1,1)]
            if h>.65: [(box(M_(g.choice(['4b5a7a','7a4450','2f7f86']),'cloth'),x+w*q,y-d+.03,z+h*.2,.42,.08,h*.55,b=0),box(M_(LIGHT_,STONE),x+w*q,y-d+.02,z+h*.16,.56,.14,.06,b=0)) for q in(.28,.72)]
            life(x+w/2,y-d/2,z+h+.08,w,d); x+=w
        y-=d
    put('ground',0,t)
# (over the shops of Makers' Row, either side of the High Terrace: roof gardens nobody can get to)
for x,y,k in((-21.6,-1.2,0),(-17.4,-1.6,1),(-13.2,-1.0,2),(-20.6,-4.3,1),(-16.2,-4.6,0),(-12.6,-4.2,3),(13.3,-1.3,0),(16.6,-1.0,1),(13.2,-4.4,1),(16.3,-4.3,2)):
    if k==0: line(x-1.4,x+1.4,y,0)
    if k==1: [shrub(x-1.+q,y+.2*(q%2),0,1.1) for q in range(3)]
    if k==2: shade_(x,y,0,'2f7f86'); rug(tm((x,y,0)),2.2,1.2,RG[0])
    if k==3: dome(x,y,0,'2f9a98',.8)
    put('ground',0,2)
FAR[0]=False
def cat(x,y,z,rz,act='walk',fr=3): critter('cat',tm((x,y,z),rz,1.7),{q:C(v) for q,v in dict(coat='6a6470',default='6a6470',cream='f3ead6',saddle='544f5c',sock='f3ead6',nose='d98a86',eyes='20160f').items()},act,fr)
cat(-14.9,3.1,4.42,1.2); put('ground',0,1)
# ---- light
world('ffffff',0)
light((0,0,0),'ffffff',3.14,.002,'SUN',(math.radians(36),0,math.radians(-28))); SPOTS=[(t,c) for _,t,c,_ in P.SHOPS]+[P.ARCH]
for t,c in SPOTS: [light((col(c)+q*.6,UP[0]*t+3.3,UP[1]*t+2.5),'ffffff',36,.03) for q in(-1,1)]
[o.__setitem__('look','day') for o in bpy.data.objects if o.type=='LIGHT']
for t,c in SPOTS: X,Y,Z=col(c),UP[0]*t,UP[1]*t; [light((X+q*.7,Y+3.35,Z+2.6),'ffffff',62,.25) for q in(-1,1)]; light((X,Y+.2,Z+2.3),'ffffff',46,.3)
for t,x,y in POSTS: light((x+.42,UP[0]*t+y-.35,UP[1]*t+1.7),'ffffff',36,.2)
for t,c in STAIRS: light((col(c),UP[0]*t+2.4,UP[1]*t+3.4),'ffffff',50,.3); light((col(c),UP[0]*t+4.6,UP[1]*t+5.2),'ffffff',36,.3)
for t,x,y in((0,-16.6,-4.6),(0,-14.6,-7.6),(0,5.9,-6.4),(0,-5.6,-7.4),(1,-20.4,-.6),(1,13.2,-5.8),(2,-7.6,-2.6)): light((x,UP[0]*t+y,UP[1]*t+1.7),'ffffff',26,.3)
[o.__setitem__('look','eve') for o in bpy.data.objects if o.type=='LIGHT' and 'look' not in o]
for o in placed: bpy.context.collection.objects.link(o)
bpy.context.view_layer.update(); names={}
for o in placed:
    if o.type in('MESH','CURVE','FONT'): names.setdefault(o['layer'],[]).append(o.name)
dg=bpy.context.evaluated_depsgraph_get()
for l,q in names.items():              # (one object a layer: eleven thousand are slow to draw)
    V=[]; I=[]; N=[]; K=[]; F_=[]; mats=[]; nv=0
    for n in q:
        o=bpy.data.objects[n].evaluated_get(dg); me=o.to_mesh(); k=len(me.vertices); m=len(me.polygons)
        if m:
            v=np.empty(k*3,'f'); me.vertices.foreach_get('co',v); M=np.array(o.matrix_world); V.append(v.reshape(-1,3)@M[:3,:3].T+M[:3,3]); i=np.empty(len(me.loops),'i'); me.loops.foreach_get('vertex_index',i); I.append(i+nv); nv+=k
            c=np.empty(m,'i'); me.polygons.foreach_get('loop_total',c); N.append(c); e=np.empty(m,'?'); me.polygons.foreach_get('use_smooth',e); F_.append(e); d=np.empty(m,'i'); me.polygons.foreach_get('material_index',d); w=[]
            for x in(me.materials or [None]):
                x=x and x.name
                if x not in mats: mats.append(x)
                w.append(mats.index(x))
            K.append(np.array(w,'i')[np.clip(d,0,len(w)-1)])
        o.to_mesh_clear()
    V,I,N,K,F_=[np.concatenate(z) for z in(V,I,N,K,F_)]; me=bpy.data.meshes.new(l); me.vertices.add(len(V)); me.vertices.foreach_set('co',V.astype('f').ravel()); me.loops.add(len(I)); me.loops.foreach_set('vertex_index',I); me.polygons.add(len(N)); me.polygons.foreach_set('loop_start',np.concatenate([[0],np.cumsum(N)[:-1]]).astype('i'))
    [me.materials.append(bpy.data.materials.get(x) if x else None) for x in mats]; me.polygons.foreach_set('material_index',K); me.polygons.foreach_set('use_smooth',F_); me.update(calc_edges=True); me.validate(); o=bpy.data.objects.new('L_'+l,me); bpy.context.collection.objects.link(o); o['layer']=l
bpy.data.batch_remove([o for o in bpy.data.objects if o.type!='LIGHT' and not o.name.startswith('L_')])
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT,'scene.blend'),compress=False); print(len(placed),'objects;',*sorted(names))
