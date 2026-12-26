"""Where everything in the Bazaar stands (docs/bazaar-revamp-design.md, "The layout"): three terraces up a hillside, each built on the
roofs of the shops below it. No Blender needed: the scene is built from this (terraces.py), and so is the world (tools/gen_bazaar_world.py),
so what you see and what stops you agree. `python layout.py` walks it: every shop reachable, nothing too tight, how far everything is.
Units: x east, y north from a terrace's own shopfronts' line, z up from its floor; a unit is 25 px across the screen. The camera looks down 36
degrees, so a unit of ground is about 15 px down it and one of height 20."""
import math, heapq, sys
S=25.; EL=math.radians(36); SY=S*math.sin(EL); SZ=S*math.cos(EL)
W=4.25; FY=2.75; GOODS=.95; UP=(10.2,4.4)                   # a bay; the shopfronts; how far each terrace is set back, and up
VIEW=(-800.,-700.,1236.,872.)                               # all there is to see, px: x, y, w, h
col=lambda c:(c-4)*W
#            name             first,last column  south edge
TERRACES=[dict(name='Fountain Square',cols=(0,6),south=-10.),dict(name="Makers' Row",cols=(-1,7),south=-6.9),dict(name='The High Terrace',cols=(2,6),south=-6.9)]
def px(t,x,y,z=0.): return (x*S,-(y+UP[0]*t)*SY-(z+UP[1]*t)*SZ)
# id (server/priv/shops/), terrace, column, which end of the counter the keeper comes out by (1: east)
SHOPS=[('tea',0,0,1),('baker',0,1,1),('fishmonger',0,3,-1),('rods',0,4,1),('tinker',0,5,-1),
 ('carpenter',1,0,1),('potter',1,1,-1),('glass',1,2,1),('lamps',1,3,1),('weaver',1,5,-1),('tailor',1,6,1),('hatter',1,7,-1),
 ('music',2,2,1),('toys',2,3,-1),('odd',2,5,1),('gardener',2,6,-1)]
KEEPER=3.3; GAP=1.30                                        # where a keeper stands behind the counter, and where they step out past its end
BOARD=(-.33,2.16,.76)                                       # their "back soon" board, on the counter (x times the side)
STAIRS=[(0,2),(0,6),(1,4)]                                  # from this terrace up to the next, in this column
FOOT=1.15; HEAD=UP[0]-4.65; SW=1.35                         # where a flight starts and lands (from the lower terrace), its half width
ARCH=(2,4); PORTAL=(0,5.9,-5.5); SPAWN=(0,-.9,-3.3); DROP=(1,-28.9,9.3)
ALLEY=[(-27.4,-3.6,col(-1)-W/2,1.8),(-27.4,1.8,-24.6,10.4),(-30.2,7.2,-24.6,10.4)]        # x0,y0,x1,y1 on Makers' Row's level: past the yard (exactly to the edge of its floor: the least gap is a fence), north, then a corner
# terrace, what, x, y, half sizes
THINGS=[(0,'fountain',-5.6,-5.4,1.6,1.45),(0,'tea',-16.6,-3.6,1.5,.9),(0,'tea',-12.4,-6.7,1.5,.9),(0,'tea',-16.9,-8.1,1.5,.9),(0,'nim',-11.4,-3.2,.95,.5),(0,'pitch',-1.4,-8.6,1.5,.65),(0,'pitch',2.8,-8.6,1.5,.65),
 (0,'barrow',8.6,-7.6,.85,.45),(0,'tree',-13.2,-9.2,.45,.4),(0,'tree',-8.4,-9.2,.45,.4),(0,'tree',6.6,-9.3,.45,.4),
 (1,'timber',-21.3,1.0,1.7,1.0),(1,'bench',-15.2,-5.3,1.3,.45),(1,'well',-3.6,-4.4,.85,.75),(1,'vats',13.0,-4.9,1.3,.8),(1,'bench',3.6,-5.8,1.3,.45),(1,'tree',-19.6,-6.0,.45,.4),(1,'tree',5.6,-6.0,.45,.4),
 (2,'stage',-7.6,-1.9,0,0),(2,'pitch',-4.4,-5.2,1.5,.65),(2,'pitch',4.4,-5.2,1.5,.65),(2,'lookout',-8.4,-5.3,1.4,.45),(2,'lookout',8.4,-5.3,1.4,.45),(2,'tree',3.2,-2.6,.45,.4)]
POSTS=[(0,-18.3,-6.2),(0,-9.9,-5.4),(0,-1.8,-6.4),(0,4.0,-5.6),(0,9.8,-4.6),(0,-4.,-9.4),(0,.7,-9.4),(1,-23.0,-3.2),(1,-17.4,-6.4),(1,-11.6,-6.4),(1,-5.6,-6.4),(1,1.6,-6.4),(1,11.0,-6.4),(1,-2.4,-1.4),(2,-6.4,-6.4),(2,-2.2,-6.4),(2,2.2,-6.4),(2,6.4,-6.4)]
WELL=lambda c:(col(c)-SW,col(c)+SW,HEAD-UP[0])              # the hole a flight comes up through, on the terrace above: x0, x1, its north edge
def wells(t): return [WELL(c) for a,c in STAIRS if a==t-1]
at=lambda q:next((t,col(c),s) for i,t,c,s in SHOPS if i==q)

def floors():               # what there is to stand on, px: x0,y0,x1,y1
    R=[]
    for t,T in enumerate(TERRACES):
        a,b=px(t,col(T['cols'][0])-W/2,FY-GOODS),px(t,col(T['cols'][1])+W/2,T['south']); R.append((a[0],a[1],b[0],b[1]))
    for x0,y0,x1,y1 in ALLEY: a,b=px(1,x0,y1),px(1,x1,y0); R.append((a[0],a[1],b[0],b[1]))
    for t,c in STAIRS: a=px(t,col(c)-SW,HEAD,UP[1]); b=px(t,col(c)+SW,FOOT-1.); R.append((a[0],a[1]-2,b[0],b[1]))
    return R
def solids():
    R=[]
    for t,_,x,y,hw,hd in THINGS:
        if hw: p=px(t,x,y); R.append((p[0]-hw*S,p[1]-hd*SY,p[0]+hw*S,p[1]+hd*SY))
    for t,x,y in POSTS: p=px(t,x,y); R.append((p[0]-3,p[1]-2,p[0]+3,p[1]+2))
    for t,c in STAIRS:      # the well each flight comes up in: a rail on three sides (open to the north)
        a=px(t,col(c),HEAD,UP[1]); y1=px(t+1,0,TERRACES[t+1]['south'])[1]
        for q in(-1,1): X=col(c)*S+q*(SW*S+3); R.append((X-3,a[1],X+3,y1))
        f=px(t,0,FOOT)[1]; g=px(t,0,FY-GOODS)[1]
        for q in(-1,1): X=col(c)*S+q*(SW*S+3); R.append((X-3,g,X+3,f))
    p=px(PORTAL[0],*PORTAL[1:]); R+=[(p[0]-28,p[1]-5,p[0]-17,p[1]+5),(p[0]+17,p[1]-5,p[0]+28,p[1]+5)]
    return R
class Walk:                 # where a body of `r` px can go, on a grid of G px
    G=4
    def __init__(s,r=8.): s.F,s.Q,s.r,s.memo=floors(),solids(),r,{}
    def free(s,x,y):
        for ox,oy in((0,0),(s.r,0),(-s.r,0),(0,s.r),(0,-s.r)):
            if not any(a<=x+ox<=c and b<=y+oy<=d for a,b,c,d in s.F): return False
        return all(max(a-x,0,x-c)**2+max(b-y,0,y-d)**2>=s.r**2 for a,b,c,d in s.Q)
    def ok(s,i,j):
        if (i,j) not in s.memo: s.memo[i,j]=s.free(i*s.G,j*s.G)
        return s.memo[i,j]
    def near(s,p):
        i,j=round(p[0]/s.G),round(p[1]/s.G); return min(((a,b) for a in range(i-12,i+13) for b in range(j-12,j+13) if s.ok(a,b)),key=lambda q:math.hypot(q[0]*s.G-p[0],q[1]*s.G-p[1]))
    def flood(s,a,b=None):  # px walked from a to everywhere (or until b)
        a=s.near(a); b=b and s.near(b); D={a:0.}; H=[(0.,a)]; frm={}
        while H:
            d,(i,j)=heapq.heappop(H)
            if (i,j)==b: break
            if d>D[i,j]: continue
            for p in(-1,0,1):
                for q in(-1,0,1):
                    n=(i+p,j+q)
                    if (p or q) and s.ok(*n) and (not(p and q) or (s.ok(i+p,j) and s.ok(i,j+q))):
                        e=d+s.G*math.hypot(p,q)
                        if e<D.get(n,1e9): D[n]=e; frm[n]=(i,j); heapq.heappush(H,(e,n))
        return D,frm,b
    def clear(s,a,b):
        n=max(1,int(math.dist(a,b)/3)); return all(s.free(a[0]+(b[0]-a[0])*k/n,a[1]+(b[1]-a[1])*k/n) for k in range(n+1))
    def way(s,a,b):         # a tidy path from a to b, px, both ends as given
        D,frm,e=s.flood(a,b); assert e in D,('no way',a,b); P=[e]
        while P[-1] in frm: P.append(frm[P[-1]])
        P=[(i*s.G,j*s.G) for i,j in P[::-1]]; out=[P[0]]; k=0
        while k<len(P)-1: k=next(m for m in range(len(P)-1,k,-1) if m==k+1 or s.clear(P[k],P[m])); out.append(P[k])
        return [tuple(a)]+out[1:-1]+[tuple(b)]
if __name__=='__main__':
    g={i:(*px(t,col(c),FY-GOODS-.75),14) for i,t,c,_ in SHOPS}
    for k,(t,n,x,y,hw,hd) in enumerate(THINGS): g['%s %d'%(n,k)]=(*px(t,x,y),max(hw*S,hd*SY)+22)
    g['great arch']=(*px(ARCH[0],col(ARCH[1]),FY-GOODS-.75),14); g['way home']=(*px(PORTAL[0],PORTAL[1],PORTAL[2]-.8),14); g['the secret']=(*px(*DROP),40)
    w=Walk(); D=w.flood(px(SPAWN[0],*SPAWN[1:]))[0]; bad=0
    for k,(x,y,r) in g.items():
        v=min((D[i,j]+math.hypot(i*w.G-x,j*w.G-y) for i,j in D if math.hypot(i*w.G-x,j*w.G-y)<=r),default=None); bad+=v is None; print('%-16s %s'%(k,'CANNOT BE REACHED' if v is None else '%5d px  %4.1f s'%(v,v/118)))
    f=floors(); print('size px',[round(m(r[i] for r in f)) for i,m in enumerate((min,min,max,max))],' floor %d k sq px'%(len(D)*w.G**2/1000)); sys.exit(bool(bad))
