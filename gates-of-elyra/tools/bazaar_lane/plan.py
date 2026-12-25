"""The whole Bazaar's layout, as a plan (docs/bazaar-revamp-design.md, "The layout"): three terraces up a hillside. No Blender needed.
Each terrace has its own floor: x east, y north from its own shopfronts' line, in the lane's units (layout.py: 25 px across). `python plan.py`
walks it: every shop reachable, nothing too tight, how far everything is. plan_model.py builds a draft of it to look at."""
import math, heapq, sys
S=25.; EL=math.radians(36); SY=S*math.sin(EL); SZ=S*math.cos(EL)
W=4.25; FY=2.75; GOODS=.95; UP=(10.2,4.4)                   # a bay; the shopfronts; how far each terrace is set back, and up
col=lambda c:(c-4)*W
#            name             first,last column  south edge
TERRACES=[dict(name='Fountain Square',cols=(0,6),south=-10.),dict(name="Makers' Row",cols=(-1,7),south=-6.9),dict(name='The High Terrace',cols=(2,6),south=-6.9)]
def px(t,x,y,z=0.): return (x*S,-(y+UP[0]*t)*SY-(z+UP[1]*t)*SZ)
# terrace, column, shop, keeper, the one thing it's for
SHOPS=[(0,0,'Tea and spice','Hessa'),(0,1,'Baker','Auntie Sefa'),(0,3,'Fishmonger','Oren'),(0,4,'Rods and nets','Hob'),(0,5,'Tinker','Tamsin'),
 (1,0,'Carpenter','Bryony'),(1,1,'Potter','Joss'),(1,2,'Glass-blower','Ruthie'),(1,3,'Lamp maker','Nell'),(1,5,'Weaver','Kasimir'),(1,6,'Tailor','Ilse'),(1,7,'Hatter','Zahra'),
 (2,2,'Music maker','Lio'),(2,3,'Toy maker','Pim'),(2,5,'Odd things','Emrys'),(2,6,'Gardener','Wren')]
STAIRS=[(0,2),(0,6),(1,4)]                                  # from this terrace up to the next, in this column
FOOT=1.15; HEAD=UP[0]-4.65; SW=1.35                         # where a flight starts and lands (from the lower terrace), its half width
ARCH=(2,4); PORTAL=(0,5.9,-5.5); SPAWN=(0,-.9,-3.3); DROP=(1,-28.9,9.3)
ALLEY=[(-27.4,-3.6,-23.4,1.8),(-27.4,1.8,-24.6,10.4),(-30.2,7.2,-24.6,10.4)]        # x0,y0,x1,y1 on Makers' Row's level: past the yard, north, then a corner
# terrace, what, x, y, half sizes
THINGS=[(0,'fountain',-5.6,-5.4,1.6,1.45),(0,'tea',-16.6,-3.6,1.5,.9),(0,'tea',-12.4,-6.7,1.5,.9),(0,'tea',-16.9,-8.1,1.5,.9),(0,'nim',-11.4,-3.2,.95,.5),(0,'pitch',-1.4,-8.6,1.5,.65),(0,'pitch',2.8,-8.6,1.5,.65),
 (0,'barrow',8.6,-7.6,.85,.45),(0,'tree',-13.2,-9.2,.45,.4),(0,'tree',-8.4,-9.2,.45,.4),(0,'tree',6.6,-9.3,.45,.4),
 (1,'timber',-21.3,1.0,1.7,1.0),(1,'bench',-15.2,-5.3,1.3,.45),(1,'well',-3.6,-4.4,.85,.75),(1,'vats',13.0,-4.9,1.3,.8),(1,'bench',3.6,-5.8,1.3,.45),(1,'tree',-19.6,-6.0,.45,.4),(1,'tree',5.6,-6.0,.45,.4),
 (2,'stage',-7.6,-1.9,0,0),(2,'pitch',-4.4,-5.2,1.5,.65),(2,'pitch',4.4,-5.2,1.5,.65),(2,'lookout',-8.4,-5.3,1.4,.45),(2,'lookout',8.4,-5.3,1.4,.45),(2,'tree',3.2,-2.6,.45,.4)]
SEATS=dict(fountain=8,tea=4,bench=2,lookout=3)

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
    for t,c in STAIRS:      # the well each flight comes up in: a rail on three sides (open to the north)
        a=px(t,col(c),HEAD,UP[1]); y1=px(t+1,0,TERRACES[t+1]['south'])[1]
        for q in(-1,1): X=col(c)*S+q*(SW*S+3); R.append((X-3,a[1],X+3,y1))
        f=px(t,0,FOOT)[1]; g=px(t,0,FY-GOODS)[1]
        for q in(-1,1): X=col(c)*S+q*(SW*S+3); R.append((X-3,g,X+3,f))
    p=px(PORTAL[0],*PORTAL[1:]); R+=[(p[0]-28,p[1]-5,p[0]-17,p[1]+5),(p[0]+17,p[1]-5,p[0]+28,p[1]+5)]
    return R
BODY=8.
def walk(goals):            # px walked from the arrival to each goal
    F,Q=floors(),solids(); G=4
    def free(x,y):
        if not any(a<=x<=c and b<=y<=d for a,b,c,d in F): return False
        for ox,oy in((BODY,0),(-BODY,0),(0,BODY),(0,-BODY)):
            if not any(a<=x+ox<=c and b<=y+oy<=d for a,b,c,d in F): return False
        return all(max(a-x,0,x-c)**2+max(b-y,0,y-d)**2>=BODY**2 for a,b,c,d in Q)
    memo={}; ok=lambda i,j:memo.setdefault((i,j),free(i*G,j*G)) if (i,j) not in memo else memo[i,j]
    s=px(SPAWN[0],*SPAWN[1:]); s=(round(s[0]/G),round(s[1]/G)); assert ok(*s); D={s:0.}; h=[(0.,s)]
    while h:
        d,(i,j)=heapq.heappop(h)
        if d>D[i,j]: continue
        for a in(-1,0,1):
            for b in(-1,0,1):
                n=(i+a,j+b)
                if (a or b) and ok(*n) and (not(a and b) or (ok(i+a,j) and ok(i,j+b))):
                    e=d+G*math.hypot(a,b)
                    if e<D.get(n,1e9): D[n]=e; heapq.heappush(h,(e,n))
    out={}
    for k,(x,y,r) in goals.items(): out[k]=min((D[i,j]+math.hypot(i*G-x,j*G-y) for i,j in D if math.hypot(i*G-x,j*G-y)<=r),default=None)
    return out,len(D)*G*G
if __name__=='__main__':
    g={n:(*px(t,col(c),FY-GOODS-.75),14) for t,c,n,_ in SHOPS}
    for k,(t,n,x,y,hw,hd) in enumerate(THINGS): g['%s %d'%(n,k)]=(*px(t,x,y),max(hw*S,hd*SY)+22)
    g['great arch']=(*px(ARCH[0],col(ARCH[1]),FY-GOODS-.75),14); g['way home']=(*px(PORTAL[0],PORTAL[1],PORTAL[2]-.8),14); g['the secret']=(*px(*DROP),40)
    D,area=walk(g); bad=[k for k,v in D.items() if v is None]
    for k,v in D.items(): print('%-16s %s'%(k,'CANNOT BE REACHED' if v is None else '%5d px  %4.1f s'%(v,v/118)))
    f=floors(); print('size px',min(r[0] for r in f),min(r[1] for r in f),max(r[2] for r in f),max(r[3] for r in f),' floor %d k sq px'%(area/1000)); print('seats',sum(SEATS.get(n,0) for _,n,*_ in THINGS)); sys.exit(bool(bad))
