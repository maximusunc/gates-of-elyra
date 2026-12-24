"""The Ruin's halls, built in 3D to the live world's own plan and baked for light that moves (docs/world-mediums-design.md, "The
Ruin, painted by light").

    python halls.py <out dir> <room> [draft] [geo | light | look | only=<light>,<light>..] [crop=l,t,r,b]      then  python pack.py <out dir> <room>

What a stone IS (its colour, which way it faces, how high it stands, where it is wet) goes in one set of pictures, and what each LIGHT
does goes in another, one grey layer to a light, so the game can flicker, light or put out each by itself. Walls, doors, columns, falls,
torches, sconces, carvings, pools and plants all stand where the world's spec has them: move one there and bake again. What a room has
beyond that (its niches, where its roof lets the day in, how much of it is under water) is in ROOMS below. Whatever moves or changes in
play (the wards' doors, the gaps, plates, the wedge, the lantern, lilies) isn't here: it is drawn live, from figures.py."""
import sys, os, json, time, zlib, base64; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
import stonework as SW
from stonework import *
T0=time.time(); OUT,NAME=sys.argv[1:3]; os.makedirs(OUT,exist_ok=True); say=lambda *a:print(*a,round(time.time()-T0),flush=True)
SPEC=json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)),'../../tests/world_fixtures/ruin.json')))
# rect: its floor. north/south: ways through those walls (x0,x1); west/east: (y0,y1). top: how high its north wall stands. rough: it has half
# come down. day: where the roof lets light in (x,y,how wide,how bright). sky: the grey that fills it. flood: how much floor is water.
ROOMS=dict(
 gallery=dict(rect=(512,192,1440,768),north=[(1136,1264)],west=[(416,512)],east=[(416,512)],pil=(608,896,1104,1360),niche=[(744,'wolf'),(1008,'cat')],day=[(1165,452,1,1)],flood=.5),
 threshold=dict(rect=(-448,192,448,768),south=[(-80,80)],west=[(448,544)],east=[(416,512)],pil=(-352,-112,112,352),niche=[(0,'fox')],day=[(196,640,.8,.8)],flood=.35),
 entrance=dict(rect=(-256,848,256,1088),north=[(-80,80)],south=[(-96,96)],pil=(),day=[],mouth=(0,1150),flood=.2),
 warren=dict(rect=(512,-432,1440,128),north=[(912,1024)],south=[(1136,1264)],west=[(-384,-304),(-240,-160),(-96,-16),(48,128)],pil=(640,1360),rough=1,day=[(1120,-20,.75,.7)],flood=.25),
 rockfall=dict(rect=(-448,-432,448,128),north=[(-128,16)],east=[(-384,-304),(-240,-160),(-96,-16),(48,128)],pil=(-352,352),rough=2,day=[(-150,-60,.7,.75)],flood=.3),
 cistern=dict(rect=(-448,-1088,448,-496),north=[(-64,64)],south=[(-128,16)],west=[(-768,-672)],pil=(-352,-128,128,352),day=[],flood=1.6),
 grove=dict(rect=(-1440,-1088,-512,-496),south=[(-1120,-992)],west=[(-848,-752)],east=[(-768,-672)],rough=2,pil=(),day=[],flood=-1,wild=1),
 paired_hall=dict(rect=(-1440,-432,-512,128),north=[(-1120,-992)],west=[(-224,-128)],pil=(-1376,-1184,-912,-704),niche=[(-1248,'rabbit'),(-800,'bird')],day=[(-976,-120,.7,.6)],flood=.1),
 sanctum=dict(rect=(-2272,-432,-1504,128),east=[(-224,-128)],pil=(-2176,-2048,-1920,-1792),day=[(-1700,-110,1.25,.55),(-2060,-60,1.1,.42)],flood=.1,wild=.45,sky=2.2),
 sp_thr=dict(rect=(-896,352,-512,656),east=[(448,544)],rough=1,pil=(),day=[],flood=.4),
 sp_gal=dict(rect=(1504,336,1856,624),west=[(416,512)],pil=(1536,1824),day=[(1620,470,.55,.7)],flood=.3),
 sp_warn=dict(rect=(768,-800,1184,-496),south=[(912,1024)],rough=2,pil=(),day=[],flood=.2),
 sp_cis=dict(rect=(-224,-1440,224,-1152),south=[(-64,64)],pil=(-192,192),day=[],flood=1.1),
 sp_grv=dict(rect=(-1856,-960,-1504,-640),east=[(-848,-752)],rough=2,pil=(),day=[(-1640,-760,.6,.6)],flood=.2,wild=.4))
R=ROOMS[NAME]; ROOM=R['rect']; ROUGH=R.get('rough',0); WILD=R.get('wild',0); seed=7 if NAME=='gallery' else zlib.crc32(NAME.encode())%1000
rng.seed(seed); nr=np.random.default_rng(seed-2)
VIEW=(ROOM[0]-80,ROOM[1]-132,ROOM[2]+80,ROOM[3]+68); MX,MY=(VIEW[0]+VIEW[2])/2,(VIEW[1]+VIEW[3])/2; LC,LS=UP.y,UP.z; PX=28.
at=lambda x,y:((x-MX)/PX,-(y-MY)/PX/LC)                  # a place in the world, in the room's units
TEX=70 if FULL else 28; UX,UV=(VIEW[2]-VIEW[0])/PX,(VIEW[3]-VIEW[1])/PX
s.render.resolution_x=round(UX*TEX/2)*2; s.render.resolution_y=round(UV*TEX/2)*2
CROP=[float(q) for a in sys.argv if a.startswith('crop=') for q in a[5:].split(',')]      # to look closely at a part (0..1)
if CROP: r_=s.render; r_.use_border=r_.use_crop_to_border=True; r_.border_min_x,r_.border_max_y,r_.border_max_x,r_.border_min_y=CROP[0],1-CROP[1],CROP[2],1-CROP[3]
inside=lambda x,y,m=8:ROOM[0]-m<x<ROOM[2]+m and ROOM[1]-m<y<ROOM[3]+m
trees=[(t[2],*at(t[0],t[1])) for t in SPEC['trees'] if inside(t[0],t[1])]; props=[p for p in SPEC['props'] if inside(*p['position'])]
of=lambda *k:[(x,y) for n,x,y in trees if n in k]
WX,NY=at(ROOM[0],ROOM[1]); EX,SY=at(ROOM[2],ROOM[3]); XS=lambda q:[(at(a,0)[0],at(b,0)[0]) for a,b in q]; YS=lambda q:[(at(0,b)[1],at(0,a)[1]) for a,b in q]     # (lower first)
NO,SO,WO,EO=XS(R.get('north',[])),XS(R.get('south',[])),YS(R.get('west',[])),YS(R.get('east',[]))
ST_=SPEC['stone']; MAT=np.frombuffer(zlib.decompress(base64.b64decode(ST_['mats'])),'u1').reshape(ST_['h'],ST_['w']); cell=lambda x,y:MAT[int((y-ST_['origin'][1])//16),int((x-ST_['origin'][0])//16)]
# ---- the floor
YT=VIEW[3]-VIEW[1]; YT=YT/PX/LC/2+.6; H=2*YT; W=UX+1.; q_=56 if FULL else 29; nx,ny=round(W*q_),round(H*q_); X,Y=np.meshgrid(np.linspace(-W/2,W/2,nx),np.linspace(YT,YT-H,ny)); px=W/nx
def fbm(f,o,seed,g=.55):
    r=np.random.default_rng(seed); t=np.zeros((ny,nx)); a=1
    for i in range(o):
        n=max(2,int(f*2**i)); q=r.random((n+3,int(n*W/H)+3)); t+=a*(nd.zoom(q,(ny/(n+1),nx/(q.shape[1]-2)),order=3)[:ny,:nx]-.5); a*=g
    return t/t.std()
n1,n2,wob=fbm(6,7,1),fbm(26,6,2),fbm(13,4,3); XX,YY=X+wob*.035,Y+np.roll(wob,200,1)*.04
def near(x0,x1,y0,y1): i0,i1=np.searchsorted(X[0],(x0,x1)); j0,j1=np.searchsorted(-Y[:,0],(-y1,-y0)); return slice(j0,j1),slice(i0,i1)
gap=np.full((ny,nx),9.); idx=np.zeros((ny,nx),int); P=[]; yy=YT-H-1; BIG=NAME in('paired_hall','sanctum')
while yy<YT+1:
    hh=2.05 if BIG else rng.choice((.7,.95,1.3,1.7,1.95))*rng.uniform(.92,1.08); xx=-W/2-2+rng.random()
    while xx<W/2+1:
        ww=rng.choice((2.05,2.05,2.05,1.02)) if BIG else rng.choice((.7,1.1,1.6,2.3,2.9))*rng.uniform(.9,1.1); w_=near(xx-.6,xx+ww+.6,yy-.6,yy+hh+.6); U,V=XX[w_],YY[w_]
        if U.size:
            q=(U>=xx)&(U<xx+ww)&(V>=yy)&(V<yy+hh); a,b=np.abs(U-xx-ww/2)-ww/2,np.abs(V-yy-hh/2)-hh/2; rc=.10
            sd=np.hypot(np.maximum(a+rc,0),np.maximum(b+rc,0))+np.minimum(np.maximum(a+rc,b+rc),0)-rc
            gap[w_]=np.where(q,-sd,gap[w_]); idx[w_]=np.where(q,len(P),idx[w_]); P.append((xx+ww/2,yy+hh/2))
        xx+=ww
    yy+=hh
P=np.array(P); T=nr.uniform(-1,1,(len(P),5))
def of_mat(*k,soft=.35):          # where the plan has these floors, their edges broken up
    jx=((XX*PX+MX-ST_['origin'][0])/16).clip(0,ST_['w']-1).astype(int); jy=((-YY*PX*LC+MY-ST_['origin'][1])/16).clip(0,ST_['h']-1).astype(int)
    m=nd.gaussian_filter(np.isin(MAT[jy,jx],k).astype('f'),soft/px); return ss(.35,.65,m+.10*n2+.05*n1)
h=ss(0,.09,gap+n2*.012)*.10+T[idx,0]*.022+T[idx,1]*.030*(X-P[idx,0])+T[idx,2]*.034*(Y-P[idx,1])+n1*.010+n2*.0045
PR=SPEC['ru_life']['procession'] if NAME=='gallery' else None; lost={0:.80,1:.55,2:.30}[ROUGH]
gone=np.array([T[k,4]>lost and not (PR and abs(P[k,1]-(at(0,480)[1]))<2.6 and abs(P[k,0])<15) for k in range(len(P))])[idx]&(gap>.02)      # and some slabs are gone: earth and grit
h=np.where(gone,h-.11*ss(.02,.12,gap)+.03*n2*ss(.02,.1,gap),h)
br=(T[idx,3]>(.35 if not ROUGH else -.1)); h-=br*np.exp(-(np.abs((X-P[idx,0])*.8+(Y-P[idx,1])*T[idx,4]*1.4+wob*.09)/.016))*.06     # some slabs have cracked right across
earth=of_mat(14,15,16) if WILD else np.zeros((ny,nx)); wild=np.maximum(earth,of_mat(12)*.75) if WILD else earth      # where the ground has come back over the stones
h=h*(1-earth)+earth*(.06+.045*n1+.018*n2); gap=np.where(earth>.5,np.minimum(gap+.1,1),gap)
pale=np.zeros((ny,nx))
def near2(cx,cy,r): return near(cx-r,cx+r,cy-r,cy+r)
def ring_(cx,cy,r,w,dp=.05): w_=near2(cx,cy,r+1); d=np.hypot(X[w_]-cx,(Y[w_]-cy)); h[w_]-=dp*np.exp(-((d-r)/w)**2)*(1-earth[w_])
def spokes(cx,cy,r0,r1,n,dp=.045):
    w_=near2(cx,cy,r1); a=np.arctan2(Y[w_]-cy,X[w_]-cx); d=np.hypot(X[w_]-cx,Y[w_]-cy); e=np.abs((a*n/6.2832)%1-.5)*6.2832/n*d; h[w_]-=dp*np.exp(-(e/.022)**2)*(d>r0)*(d<r1)
def paving(cx,cy,r,rings,n):    # a round of fitted stones, laid as one piece
    w_=near2(cx,cy,r+.2); d=np.hypot(X[w_]-cx,Y[w_]-cy); q=ss(r+.03,r-.03,d); h[w_]=h[w_]*(1-q)+q*(.095+n1[w_]*.008+n2[w_]*.004); gap[w_]=np.where(d<r,.4,gap[w_]); pale[w_]=np.maximum(pale[w_],q*(.55+.12*n1[w_])*(1-earth[w_])); [ring_(cx,cy,q_,.028) for q_ in rings]
    for a,b,k in zip([0]+rings[:-1],rings,n): spokes(cx,cy,a,b,k)
WET_IN=[]                         # pools: x, y, half as wide, half as deep, with a kerb or not
if NAME=='cistern': c=at(0,-768); paving(*c,4.3,[1.3,2.7,4.25],[1,10,18])
if NAME=='sanctum': c=at(-1760,-96); paving(*c,3.7,[1.1,2.4,3.65],[1,8,16])
if NAME=='paired_hall':           # an inlaid road up the hall's middle, from the plates to the door
    ya,yb=at(0,-216)[1],at(0,-136+0)[1]; ya,yb=at(0,-128)[1]-1.5,at(0,-128)[1]+1.5; w_=near(WX,at(-760,0)[0],ya,yb); pale[w_]=.7*(1-.4*ss(0,1.5,n1[w_])); [h.__setitem__(near(WX,at(-760,0)[0],e-.3,e+.3),h[near(WX,at(-760,0)[0],e-.3,e+.3)]-.05*np.exp(-((YY[near(WX,at(-760,0)[0],e-.3,e+.3)]-e)/.03)**2)) for e in (ya,ya+.35,yb-.35,yb)]
    for x_ in (-1120,-832): c=at(x_,-128); paving(*c,1.75,[1.2,1.7],[1,12])
if PR:                            # the Procession: two lanes of paired stones, a foot and a paw worn into each, with a cut line running down either side
    keep=ss(-2.2,-1.1,n1+.4); (x0,ya),(x1,yb)=at(PR['from_x'],PR['lanes'][0]),at(PR['to_x'],PR['lanes'][1])
    for e in (ya+1.02,yb-1.02,(ya+yb)/2):
        w_=near(x0-1,x1+1,e-.4,e+.4); h[w_]-=keep[w_]*.045*(np.exp(-((YY[w_]-e+.06)/.026)**2)+np.exp(-((YY[w_]-e-.06)/.026)**2))
    def dent(cx,cy,rx,ry,dp): w_=near(cx-rx*3,cx+rx*3,cy-ry*3,cy+ry*3); e=((X[w_]-cx)/rx)**2+((Y[w_]-cy)/ry)**2; h[w_]-=dp*np.exp(-e**2); pale[w_]*=1-.45*np.exp(-e**2)
    for i in range(int((PR['to_x']-PR['from_x'])/PR['step'])+1):
        for lane,cy in enumerate((ya,yb)):
            cx=x0+i*PR['step']/PX; rx,ry=.535,.575; w_=near(cx-1,cx+1,cy-1,cy+1); a,b=np.abs(XX[w_]-cx)-rx,np.abs(YY[w_]-cy)-ry; rc=.12; j,k,l=nr.uniform(-1,1,3)
            sd=np.hypot(np.maximum(a+rc,0),np.maximum(b+rc,0))+np.minimum(np.maximum(a+rc,b+rc),0)-rc; q=ss(.045,-.05,sd)
            h[w_]=h[w_]*(1-ss(.12,.02,sd))+(q*(.135+.012*j+.03*k*(X[w_]-cx)+.03*l*(Y[w_]-cy))+(n2[w_]*.004+n1[w_]*.006))*ss(.12,.02,sd)-.05*np.exp(-((sd+.14)/.022)**2)
            gap[w_]=np.where(sd<.06,np.abs(sd),gap[w_]); pale[w_]=np.maximum(pale[w_],q)
            f=-.21; dent(cx+f,cy+.05,.085,.17,.05); dent(cx+f,cy-.22,.070,.075,.045)                                   # a foot
            g=.21; dent(cx+g,cy-.09,.115,.105,.05); [dent(cx+g+.16*math.sin(a_),cy-.05+.21*math.cos(a_),.042,.058,.045) for a_ in (-.95,-.32,.32,.95)]     # and a paw
low=nd.gaussian_filter(fbm(5,3,21+seed-7),4); low+=(R['flood']-.5)*1.5*1.0
if PR: low-=1.4*np.exp(-((Y-(ya+yb)/2)/2.2)**2)*(np.abs(X)<15)
for p in props:                   # dry ground round anything that stands to be looked at or used
    if p['type'] in ('ember','brazier','plate','crystal'): x,y=at(*p['position']); low-=2.2*np.exp(-(((X-x)**2+(Y-y)**2)/(4.6 if p['type']!='brazier' else 9.)))
level=.050+.075*ss(.2,1.3,low); level[low<.18]=-9; level[(np.abs(X-(WX+EX)/2)>(EX-WX)/2-.3)|(Y>NY-.3)|(Y<SY+.2)]=-9; level[earth>.4]=-9
for p in props:
    if p['type']=='pool':
        x,y=at(*p['position']); big=p['id']=='grv_pool'; rx,ry=(3.35,3.5) if big else (2.5,2.3); w_=near2(x,y,6); d=np.hypot((X[w_]-x)/rx,(Y[w_]-y)/ry)*(1+.045*n1[w_]*(0 if big else 1)); dip=ss(1.06,.90,d); h[w_]=h[w_]*(1-dip)-dip*(.30*ss(1.,.3,d)); level[w_]=np.where(d<1.0,.015,level[w_]); WET_IN.append((x,y,rx,ry,big)); deepw=np.zeros((ny,nx)) if 'deepw' not in globals() else deepw; deepw[w_]=np.maximum(deepw[w_],dip)
wet=ss(-.004,.006,level-h); h=np.maximum(h,level)
grit=np.maximum(ss(.4,1.5,fbm(8,6,31)),gone*.95); grit=np.maximum(grit,of_mat(13)*ss(-.6,.8,n1+.5*n2)) if NAME!='gallery' else grit
for n,x,y in trees+[('ru_heap',*at(*p['position'])) for p in props if p['type'] in('rubble_heap','rubble_pile')]:      # the floor round what fell is all broken small
    r=dict(ru_heap=2.9,ru_block=1.6,ru_slab=2.4,ru_wallfall=2.5,ru_drums=2.2,ru_rubble=1.3).get(n,0)
    if r: w_=near(x-2*r,x+2*r,y-2*r,y+2*r); grit[w_]=np.maximum(grit[w_],np.exp(-(((X[w_]-x)/r)**2+((Y[w_]-y)/r/1.2)**2)**2)*np.clip(.6+.35*n2[w_],0,1))
mossm=np.clip(ss(.07,.0,gap)*ss(-.6,.6,fbm(9,5,9))+ss(.45,1.5,fbm(6,7,12))+(of_mat(12)*.6 if NAME!='gallery' else 0),0,1)*(1-wet)*(1-.7*pale)*.8; mossm=np.maximum(mossm,wild*ss(-1.2,.3,n1+.4*n2)*.85*(1-wet))
h+=mossm*(.02+.016*np.abs(n2))*.9
tone=(1+T[idx,1]*.13)[...,None]; base=dict(sanctum=(.245,.275,.235),paired_hall=(.158,.196,.190),cistern=(.140,.186,.178)).get(NAME,(.168,.212,.190)); col=np.stack([base[0]+.022*n1+.02*n2,base[1]+.022*n1+.02*n2,base[2]+.018*n1+.018*n2],-1)*tone
soil=np.stack([.088+.02*n1+.02*n2,.078+.018*n1+.018*n2,.050+.012*n1+.012*n2],-1); col=col*(1-earth[...,None])+soil*earth[...,None]
col=col*(1-pale[...,None])+np.stack([.285+.02*n1+.02*n2,.315+.02*n1+.02*n2,.27+.018*n1+.018*n2],-1)*pale[...,None]
col=col*(1-ss(.05,.0,gap)[...,None]*.75); col=col*(1-.35*grit[...,None])+np.array([.10,.085,.06])*.35*grit[...,None]
g_=np.stack([.066+.022*n2,.118+.032*n2,.042+.01*n2],-1); col=col*(1-mossm[...,None])+g_*mossm[...,None]; col=col*(1-.62*wet[...,None]); col=col*(1-.75*deepw[...,None]) if WET_IN else col; col=np.clip(col,.006,1)
i=np.arange(nx*ny).reshape(ny,nx); fl=np_mesh(np.stack([X,Y,h-.06],-1).reshape(-1,3),np.stack([i[:-1,:-1],i[1:,:-1],i[1:,1:],i[:-1,1:]],-1).reshape(-1,4),None)
for nm,d in (('col',col),('wet',np.repeat(wet[...,None],3,2))): fl.data.color_attributes.new(nm,'FLOAT_COLOR','POINT').data.foreach_set('color',np.concatenate([d,np.ones((ny,nx,1))],-1).astype('f').ravel())
fl.data.materials.append(rich('000000','000000',None,attr='col',wet='wet',scale=1.5,bump=.35,rough=.7,dirt=.5))
hz=lambda x,y: float(h[min(max(int((YT-y)/px),0),ny-1),min(max(int((x+W/2)/px),0),nx-1)])-.06
say('FLOOR')
# ---- what lies on it
def clear(x,y,r=0): return WX+r<x<EX-r and SY+r<y<NY-r
def pebbles(cx_,cy_,sx,sy,n,lo=.03,hi=.12):
    for _ in range(n):
        x,y,q=rng.gauss(cx_,sx),rng.gauss(cy_,sy),rng.uniform(lo,hi)*rng.random()**.5
        if clear(x,y,.1): hewn((x,y,hz(x,y)+q*.35),(q,q*rng.uniform(.6,1),q*.6),rng.choice((ST,DK,PA)),(rng.random(),rng.random(),rng.random()*6),n=3)
def tumbled(x,y,z,a,b,c,tilt=.22,m=None): hewn((x,y,z),(a,b,c),m or rng.choice((ST,ST,PA,DK)),(rng.gauss(0,tilt),rng.gauss(0,tilt),rng.random()*3),chip=.10)
def heap(x,y):              # a great mound of tumbled blocks, highest at the back
    for lift,n,rx,ry in ((.36,11,1.55,1.9),(1.02,7,1.05,1.2),(1.66,4,.62,.7),(2.2,1,.1,.1)):
        for k in range(n):
            a=k*6.283/n+rng.uniform(-.3,.3); q=rng.uniform(.62,1.) if n>1 else 0; b_=rng.uniform(.42,.74)
            tumbled(x+math.cos(a)*rx*q,y+.35*(lift>.5)+math.sin(a)*ry*q,lift+rng.uniform(-.08,.08),b_,b_*rng.uniform(.6,.9),rng.uniform(.28,.42))
    pebbles(x,y,1.3,1.6,46,.05,.19)
def block(x,y):             # one whole squared stone, and what broke off it
    hewn((x,y+.1,.52),(.86,.74,.56),PA if rng.random()<.5 else ST,(rng.gauss(0,.05),rng.gauss(0,.06),rng.uniform(-.35,.35)),chip=.09)
    for _ in range(3): a=rng.random()*6.28; tumbled(x+math.cos(a)*1.05,y+math.sin(a)*1.2,.16,.24,.19,.15,.4)
    pebbles(x,y-.5,.8,.8,20,.04,.13)
def rubble(x,y):
    for _ in range(5): tumbled(x+rng.gauss(0,.35),y+rng.gauss(0,.42),.17+.1*rng.random(),rng.uniform(.2,.38),rng.uniform(.17,.28),rng.uniform(.13,.22),.35)
    pebbles(x,y,.6,.7,18,.04,.13)
def drums(x,y):             # a column down, come apart into its drums
    for k,(dx,dy,t,l) in enumerate(((-1.05,.35,8,.82),(.05,.0,-6,.80),(1.12,-.45,-24,.72))):
        M=Matrix.Rotation(math.radians(t),4,'Z')@Matrix.Rotation(math.radians(90),4,'Y')
        lathe((x+dx-l/2*math.cos(math.radians(t)),y+dy-l/2*math.sin(math.radians(t)),.42),l,lambda z,a:.44-.035*np.abs(np.sin(a*9))**.6*ss(.02,.05,z)*ss(.98,.95,z)-.44*(ss(.012,.0,z)+ss(.988,1.,z)),PA if k==1 else ST,nz=70,na=140,M=M)
    hewn((x+1.75,y-1.05,.33),(.5,.5,.17),PA,(.35,.1,.6),chip=.10); pebbles(x,y,1.2,.9,30,.04,.15)
def fallen_vault(x,y):      # a coffered square of the vault, face up, one end propped on a block
    M=Matrix.Translation((x,y,.62))@Euler((-.10,.20,.16)).to_matrix().to_4x4()
    def cut(c,hs,m): o=hewn(c,hs,m,chip=.06); o.matrix_world=M
    cut((0,0,-.06),(1.52,1.66,.13),DK)
    for u in (-1.42,-.48,.48,1.42): cut((u,0,.13),(.17,1.72,.13),PA)
    for v in (-1.58,-.53,.53,1.58): cut((0,v,.14),(1.55,.17,.13),ST)
    for u in (-.95,0,.95):
        for v in (-1.05,0,1.05): o=lathe((u,v,.06),.09,lambda t,a:.23*(1-t**2)*(1+.18*np.cos(a*6)),PA,nz=20,na=48); o.matrix_world=M
    tumbled(x-1.0,y+.5,.32,.6,.5,.34,.1); tumbled(x-1.6,y-1.1,.2,.36,.3,.2); pebbles(x,y-.6,1.5,1.4,44,.04,.15)
def wallfall(x,y):          # a length of wall lying on its back, still in its courses
    M=Matrix.Translation((x,y,.32))@Euler((.05,-.05,-.12)).to_matrix().to_4x4(); v=-1.5
    while v<1.5:
        d=rng.uniform(.46,.62); u=-1.62+rng.uniform(0,.35)
        while u<1.55:
            w=rng.uniform(.55,1.1); w=min(w,1.75-u)
            if w>.2 and not (abs(u)>1.0 and abs(v)>1.1 and rng.random()<.6): o=hewn((u+w/2,v+d/2,rng.uniform(-.03,.05)+(.14 if rng.random()<.12 else 0)),(w/2-.015,d/2-.015,.27),rng.choice((ST,ST,DK,PA))); o.matrix_world=M
            u+=w
        v+=d
    pebbles(x,y,1.6,1.5,46,.04,.16)
def heap_r(x,y,r):          # the same, as wide as it has to be (r units), and not a square pile
    k=r/1.9
    for lift,n,q0 in ((.34,round(12*k)+3,1.),(.95,round(8*k)+2,.68),(1.5,round(5*k)+1,.4),(2.0,2,.15)):
        for j in range(n): a=j*6.283/n+rng.uniform(-.3,.3); q=q0*rng.uniform(.6,1.)*r*.82; b_=rng.uniform(.36,.70); tumbled(x+math.cos(a)*q,y+math.sin(a)*q*1.1+.2*(lift>.5),lift*min(1,k)+rng.uniform(-.08,.08),b_,b_*rng.uniform(.6,.95),rng.uniform(.26,.42),.3)
    pebbles(x,y,r*.7,r*.8,50,.05,.19)
for n,fn in dict(ru_heap=heap,ru_block=block,ru_rubble=rubble,ru_drums=drums,ru_slab=fallen_vault,ru_wallfall=wallfall).items():
    for x,y in of(n): fn(x,y)
of_type=lambda *k:[(p['id'],*at(*p['position'])) for p in props if p['type'] in k]
for i_,x,y in of_type('rubble_heap'): heap_r(x,y,next(p for p in props if p['id']==i_).get('collision_radius',46)/PX)
for i_,x,y in of_type('rubble_pile'): heap_r(x,y,.95)
CX,CY=(WX+EX)/2,(SY+NY)/2; RW,RD=EX-WX,NY-SY; AREA=RW*RD/680.
def rand_in(m=.4): return rng.uniform(WX+m,EX-m),rng.uniform(SY+m,NY-m)
for _ in range(int((420+300*ROUGH)*AREA)): pebbles(*rand_in(),0,0,1,.02,.085+.03*ROUGH)
inway=lambda x,y:any(a-.3<y<b+.3 for a,b in (WO if x<CX else EO)) if min(x-WX,EX-x)<1.6 else any(a-.3<x<b+.3 for a,b in (SO if y<CY else NO)) if min(y-SY,NY-y)<1.6 else False
for _ in range(int((64+50*ROUGH)*(RW+RD)/60)):         # along the foot of every wall, what has crumbled off it
    k=rng.random(); x,y=(rng.uniform(WX,EX),SY+rng.uniform(.2,1.0)) if k<.4 else (rng.choice((WX+rng.uniform(.2,.9),EX-rng.uniform(.2,.9))),rng.uniform(SY,NY)) if k<.85 else (rng.uniform(WX,EX),NY-rng.uniform(.2,.6))
    if inway(x,y): continue
    q=rng.uniform(.10,.30); tumbled(x,y,q*.6,q,q*rng.uniform(.6,1),q*rng.uniform(.5,.8),.35); pebbles(x,y,.4,.5,6,.03,.09)
DAYS=[(*at(a,b),r,k) for a,b,r,k in R['day']]; it=[]
for _ in range(int(420*AREA*(1+WILD))):
    x,y=rand_in()
    if DAYS and rng.random()<.6: q=rng.choice(DAYS); x,y=rng.gauss(q[0],2.6*q[2]),rng.gauss(q[1],3.0*q[2])
    a=rng.random()*6.28
    if clear(x,y,.3): it.append(((x,y,max(hz(x,y),0)+.03),(math.cos(a),math.sin(a),rng.uniform(-.1,.3)),(rng.gauss(0,.3),rng.gauss(0,.3),1),rng.uniform(.09,.17)))
if it: leaves(it,DRY)
def fern(x,y,k=9,L=.75):
    it=[]; z=hz(x,y)
    for j in range(k):
        a=j*6.28/k+rng.uniform(-.3,.3); l=L*rng.uniform(.7,1.1); up=rng.uniform(.75,1.2)
        for q in range(2,17):
            t=q/16; rr=l*t*.8; p=Vector((x+math.cos(a)*rr,y+math.sin(a)*rr,z+l*(up*t-.95*t*t))); d=Vector((math.cos(a),math.sin(a),up-1.9*t)).normalized(); sd=Vector((-math.sin(a),math.cos(a),0))
            for s_ in (-1,1): it.append((p,sd*s_+d*.45,Vector((0,0,1)),.24*l*(1-t)**.7+.02))
    leaves(it,FE)
GRASS=leafmat('6f9446','41692c',.7)
def tuft(x,y,n=16,k=1.):
    it=[]; z=hz(x,y)
    for _ in range(n): a=rng.random()*6.28; q=rng.random()*.16; it.append(((x+q*math.cos(a),y+q*math.sin(a),z),(math.cos(a)*.35,math.sin(a)*.35,1),(math.cos(a),math.sin(a),.2),rng.uniform(.22,.46)*k))
    leaves(it,GRASS,.38)
CAP=rich('b98a55','8d5f35',None,scale=5,bump=.2); BUSH=leafmat('3f7434','1d4522'); PETAL={k:leafmat(*v,.6) for k,v in dict(blue=('6f7fd0','4a56a4'),pink=('c58fb8','96608c'),white=('e6e4d4','bcbcae'),gold=('d9b64e','a9812c')).items()}
def mushrooms(x,y,n=6,k=1.):
    for _ in range(n): u,v,q=x+rng.gauss(0,.22*k),y+rng.gauss(0,.22*k),rng.uniform(.06,.12)*k; prim('cyl',PA,(u,v,q*1.2),s=(q*.3,q*.3,q*1.3),n=12); prim('ball',CAP,(u,v,q*2.4),s=(q,q,q*.6),n=20)
def bush(x,y,r=.62):
    it=[]; z=max(hz(x,y),0); lobes=[(rng.gauss(0,.35)*r,rng.gauss(0,.35)*r,rng.uniform(.35,.75)*r,rng.uniform(.55,.8)*r) for _ in range(5)]
    for _ in range(int(900*r)):
        u,v,w_,q=rng.choice(lobes); d=Vector((rng.gauss(0,1),rng.gauss(0,1),rng.gauss(.25,1))).normalized(); p=Vector((x+u,y+v,z+w_))+d*q*rng.uniform(.75,1.05); it.append((p,(rng.gauss(0,1),rng.gauss(0,1),-.3),d+Vector((0,0,.5)),rng.uniform(.13,.22)))
    leaves(it,BUSH)
def flowers(x,y,kind='blue',n=9,s_=.45,h_=.42):
    st_=[]; pt=[]
    for _ in range(n):
        u,v=x+rng.gauss(0,s_),y+rng.gauss(0,s_); z=max(hz(u,v),0) if clear(u,v) else 0; q=h_*rng.uniform(.7,1.2); a=rng.random()*6.28; st_+=[((u,v,z),(.15*math.cos(a),.15*math.sin(a),1),(math.cos(a),math.sin(a),.2),q*1.05)]+[((u,v,z),(math.cos(b),math.sin(b),.9),(math.cos(b),math.sin(b),-.6),q*.6) for b in (a+1,a+3,a+5)]
        k=5 if kind!='blue' else 3
        for j in range(k): b=j*6.283/k+a; pt.append(((u+.15*q*math.cos(a),v+.15*q*math.sin(a),z+q-(0 if kind!='blue' else .06*j)),(math.cos(b),math.sin(b),.25 if kind!='blue' else -.6),(0,0,1),.12 if kind!='blue' else .11))
    leaves(st_,FE); leaves(pt,PETAL[kind])
def foxglove(x,y):
    for _ in range(3):
        u,v=x+rng.gauss(0,.2),y+rng.gauss(0,.2); H_=rng.uniform(.8,1.2); rope(FE,[(u,v,0),(u+.03,v,H_*.6),(u+.05,v,H_)],[.02,.016,.008]); leaves([((u+.03,v,H_*(.4+.06*j)),(math.cos(j*2.4),math.sin(j*2.4),-.5),(0,0,1),.17*(1-.06*j)) for j in range(10)],PETAL['pink']); leaves([((u,v,.05),(math.cos(j*1.3),math.sin(j*1.3),.5),(0,0,1),.36) for j in range(5)],FE)
def tree(x,y,k=1.,sort='oak'):   # not many of these indoors: one or two have come in where the roof went
    pts=[Vector((x,y,-.1))]; d=Vector((rng.gauss(0,.10),rng.gauss(0,.10),1)); H_=3.1*k
    for j in range(8): d=(d+Vector((rng.gauss(0,.10),rng.gauss(0,.10),.1))).normalized(); pts.append(pts[-1]+d*H_/8)
    rope(BARK,pts,[.30*k*(1.5-j*.11 if j else 2.) for j in range(9)]); it=[]; top=pts[-1]
    for j in range(5): a=j*1.26+rng.random(); rope(BARK,[pts[0]+Vector((0,0,.25)),pts[0]+Vector((math.cos(a)*.6*k,math.sin(a)*.6*k,.12)),pts[0]+Vector((math.cos(a)*1.3*k,math.sin(a)*1.3*k,.02))],[.20*k,.13*k,.03])
    for j in range(9):
        a=j*2.4; e=Vector((math.cos(a)*rng.uniform(.7,1.5),math.sin(a)*rng.uniform(.7,1.5),rng.uniform(-.2,1.2)))*k; c=top+e; rope(BARK,[pts[5+j%4],(pts[5+j%4]+c)/2+Vector((0,0,.15)),c],[.11*k,.07*k,.03]); q=rng.uniform(.65,.95)*k
        for _ in range(230): n_=Vector((rng.gauss(0,1),rng.gauss(0,1),rng.gauss(.3,1))).normalized(); it.append((c+n_*q*rng.uniform(.6,1.),(rng.gauss(0,1),rng.gauss(0,1),-.4),n_+Vector((0,0,.6)),rng.uniform(.18,.30)))
    leaves(it,BUSH)
for n,x,y in trees:
    if n.startswith('vale_fern'): fern(x,y,10)
    elif n.startswith('vale_grass'): tuft(x,y); tuft(x+.25,y-.2,9)
    elif n.startswith('vale_mush'): mushrooms(x,y)
    elif n.startswith('vale_bush'): bush(x,y)
    elif n=='vale_bluebells': flowers(x,y,'blue')
    elif n=='vale_foxglove': foxglove(x,y)
    elif n in('vale_oak','vale_beech','vale_hawthorn'): tree(x,y,.9 if n!='vale_hawthorn' else .7)
for i_,x,y in of_type('mushrooms'): mushrooms(x,y,9,1.35)
for i_,x,y in of_type('wildflowers'): [flowers(x,y,k,7,.5,.4) for k in ('white','gold','pink','blue')]; tuft(x,y,12)
if WILD:                          # grass where the ground has come back
    ys,xs=np.nonzero(wild>.5); 
    for k in nr.choice(len(ys),int(2600*AREA*WILD),replace=False):
        x,y=float(X[0,xs[k]]),float(Y[ys[k],0])
        if clear(x,y,.2) and all(((x-a)/(rx+.2))**2+((y-b)/(ry+.2))**2>1 for a,b,rx,ry,_ in WET_IN): tuft(x,y,rng.randint(7,16),rng.uniform(.35,.8))
cor=[(WX+.7,NY-1.2),(WX+.8,SY+3.2),(EX-.8,SY+3.0),(EX-.7,NY-3.6),(WX+1,SY+1.2),(EX-1.2,SY+1.1),(CX-3,SY+.9),(CX+2.6,SY+.8)]
for x,y in cor:
    if not inway(x,y) and cell(x*PX+MX,-y*PX*LC+MY)>9: fern(x,y,rng.randint(8,11))
def roots(x,y,n=9,L0=9,L1=15,r=.15):      # breaking through the floor
    for k in range(n):
        a=k*6.283/n+rng.uniform(-.2,.2); d=Vector((math.cos(a),math.sin(a)*1.2,0)); q=Vector((x,y,.05)); pts=[q.copy()]; L=rng.randint(L0,L1)
        for j in range(L): d=(d+Vector((rng.gauss(0,.22),rng.gauss(0,.22),0))).normalized(); q=q+d*.17; pts.append(Vector((q.x,q.y,.10+.16*math.sin(j*.9+k)*(1-j/L)+.04)))
        rope(BARK,pts,[r*(1-j/(L+2))+.02 for j in range(L+1)])
for i_,x,y in of_type('roots'): roots(x,y)
def hanging(x,y,z,n=5,ln=2.2):            # and down a wall
    for k in range(n):
        p=Vector((x+rng.gauss(0,.5),y,z)); pts=[p.copy()]
        for j in range(12): p=p+Vector((rng.gauss(0,.07),rng.gauss(-.01,.03),-ln/12)); pts.append(p.copy())
        rope(BARK,pts,[.075*(1-j/13)+.012 for j in range(13)])
for i_,x,y in of_type('log'):
    pts=[Vector((x-1.05+.21*j,y+.05*math.sin(j*.9)-.12+.03*j,.27)) for j in range(11)]; rope(BARK,pts,[.27-.004*j for j in range(11)]); it=[((x+rng.uniform(-1,1),y+rng.gauss(0,.10),.50),(rng.gauss(0,1),rng.gauss(0,1),0),(0,0,1),rng.uniform(.10,.2)) for _ in range(130)]; leaves(it,IV); mushrooms(x+.6,y-.3,4,.8); fern(x-1.1,y+.4,7,.55)
WATER=rich('26382f','1a2a26',None,scale=3,bump=.05,rough=.1,dirt=.1)
CRY=rich('b9d6cf','8fb5b0',None,scale=3,bump=.2,rough=.25,dirt=.3)
def bowl(x,y,H_=.95,r=.62,water=True):
    lathe((x,y,0),H_,lambda t,a:np.interp(t,[0,.06,.12,.55,.62,.86,.93,1.,],[r*.75,r*.72,r*.40,r*.33,r*.42,r*.98,r*1.08,r*1.05])-.012*np.abs(np.sin(a*8))*(t>.2)*(t<.55),PA,nz=110,na=120)
    prim('cyl',DK,(x,y,H_-.05),s=(r*.98,r*.98,.05),n=60)
    if water: prim('cyl',WATER,(x,y,H_+.004),s=(r*.90,r*.90,.004),n=60)
for i_,x,y in of_type('basin'): bowl(x,y); [tumbled(x+rng.uniform(-1,1),y-rng.uniform(.6,.9),.1,.17,.14,.1) for _ in range(3)]
def urn(x,y,k=1.):
    lathe((x,y,0),1.25*k,lambda t,a:k*np.interp(t,[0,.05,.10,.2,.48,.70,.80,.86,.94,1.],[.26,.27,.19,.27,.46,.40,.24,.22,.33,.31])+.010*np.sin(a*14)*(t>.25)*(t<.62),PA,nz=130,na=130); lathe((x,y,1.21*k),.03,lambda t,a:.27*k*(1-t),DK,nz=6,na=40); hewn((x,y,.05),(.40*k,.40*k,.08),ST); pebbles(x,y-.5,.4,.25,8,.03,.08)
for x,y in of('ru_urn'): urn(x,y)
say('FALLS')
# ---- the north wall, course on course: pilasters where the plan has them, ways through, and niches
TOP=5.6 if not ROUGH else 4.9; pil=[at(x,0)[0] for x in R['pil']]; NICHE=[(at(x,0)[0],k) for x,k in R.get('niche',[])]
def stretch(a,b):
    if not ROUGH: courses(a,b,.42,TOP,NY+.42,.42,ST); return
    x=a                             # a wall that has half come down stands in ragged lengths
    while x<b-.05: w=min(rng.uniform(1.2,2.4),b-x); w=b-x if b-x-w<.5 else w; courses(x,x+w,.42,TOP-rng.uniform(0,.55*ROUGH+.5),NY+.42+rng.uniform(-.05,.05),.42,rng.choice((ST,ST,DK))); x+=w
def footing(a,b):
    while a<b-.05: w=min(rng.uniform(.6,1.0),b-a); hewn((a+w/2,NY+.30,.2),(w/2-.01,.52,.24),PA); a+=w
edge=[WX-2.4]+[e for q in NO for e in q]+[EX+2.4]
for a,b in zip(edge[::2],edge[1::2]): hewn(((a+b)/2,NY+3.0,3),((b-a)/2,.2,3.4),DK,n=4,chip=0)
CHOKE=[(x-1.15,x+1.15) for i_,x,y in of_type('nook') if next(p for p in props if p['id']==i_).get('wall')=='h']; cuts=sorted([e for x,_ in NICHE for e in (x-1.12,x+1.12)]+[e for q in NO+CHOKE for e in q]); cuts=[WX-2.4]+cuts+[EX+2.4]
for a,b in zip(cuts[::2],cuts[1::2]): stretch(a,b); footing(a,b)
def pilaster(k,x):
    courses(x-.60,x+.60,.42,TOP,NY-.38,.46,ST); [hewn((x+q,NY-.44,.2),(.34,.56,.24),PA) for q in (-.36,.36)]
    hewn((x,NY-.88,2.35),(.42,.08,.42),PA,chip=.02); bpy.ops.mesh.primitive_torus_add(major_radius=.30,minor_radius=.032,location=(x,NY-.97,2.35),rotation=(math.pi/2,0,0)); bpy.context.object.data.materials.append(PA); bpy.context.object.data.shade_smooth()
    if k%2: prim('ball',PA,(x,NY-.96,2.28),s=(.10,.05,.08)); [prim('ball',PA,(x+.11*math.sin(a),NY-.96,2.31+.155*math.cos(a)),s=(.033,.04,.046)) for a in (-.95,-.32,.32,.95)]
    else: prim('ball',PA,(x,NY-.96,2.26),s=(.078,.05,.082)); [limb(PA,(x+.065*math.sin(a),NY-.97,2.31),(x+.185*math.sin(a),NY-.97,2.31+.185*math.cos(a)),.022,.017) for a in (-1.2,-.4,-.05,.3,.62)]
for k,x in enumerate(pil): pilaster(k,x)
for k_,(x,who) in enumerate(NICHE):
    courses(x-1.3,x+1.3,0,5.2,NY+1.85,.3,DK); courses(x-1.14,x+1.14,4.2,TOP,NY+.46,.44,ST)
    for k in range(9): a=math.pi*k/8; hewn((x+math.cos(a)*1.20,NY+.30,2.85+math.sin(a)*1.20),(.24,.60,.30),PA if k==4 else ST,(0,math.pi/2-a,0))
    hewn((x,NY+.60,.18),(1.12,.80,.24),PA); hewn((x,NY+.85,.50),(.95,.62,.14),PA)
    keeper(x-.41,NY+.86,.62,1.52,math.radians(9-4*k_),1+3*k_+seed%5); critter(who,tm((x+.52,NY+.76,.62),math.radians(24),1.5 if who not in('bird','rabbit') else 1.9),{'default':PA},'idle',1)
def archway(a,b,choked=False):     # a thick arch, its passage going back into the dark
    mid,half=(a+b)/2,(b-a)/2; rise=min(1.45,half*.9); spring=2.95 if half>1.2 else 2.7
    for sx,e in ((-1,a),(1,b)):
        for y in (NY+.6,NY+1.75,NY+2.8): courses(e+(sx*.55)-.55,e+(sx*.55)+.55,0,min(TOP,5.6) if y<NY+1 else 3.4,y,.55,DK if y>NY+1 else ST)
        hewn((e+sx*.32,NY-.10,.24),(.42,.36,.28),PA)
    n=max(9,round(half*5.8)); n+=1-n%2
    for k in range(n): a_=math.pi*k/(n-1); hewn((mid+math.cos(a_)*(half+.20),NY+.20,spring+math.sin(a_)*rise),(.30*13/n*half/2.29 if half<2 else .30,.62,.37),PA if k==n//2 else ST,(0,math.pi/2-a_,0))
    if spring+rise+.3<TOP: courses(mid-half,mid+half,spring+rise+.3,TOP,NY+.42,.42,ST)
    if choked:
        for _ in range(46): z=rng.uniform(.2,2.9); q=rng.uniform(.26,.52); tumbled(mid+rng.uniform(-half+.2,half-.2),NY+.65+.35*rng.random()-z*.02,z,q,q*.8,q*.7,.4)
        pebbles(mid,NY-.4,half*.7,.3,30,.05,.16)
for a,b in NO: archway(a,b)
# ---- the carvings, cut deep into panels on the wall
def panel(x,z,w,h_,y=NY-.03):
    hewn((x,y+.02,z),(w,.05,h_),DK,chip=.0)
    for q in (-1,1): hewn((x,y-.08,z+q*h_),(w+.10,.11,.10),PA,chip=.03); hewn((x+q*w,y-.08,z),(.10,.11,h_),PA,chip=.03)
def cut(o,x,z,k,face=0,y=NY-.06): o.matrix_world=Matrix.Translation((x,y,z))@Matrix.Diagonal((1,.30,1,1))@Matrix.Rotation(math.radians(face),4,'Z')@Matrix.Scale(k,4)
SM={k:PA for k in ('skin','hair','top','legs','shoe','eye')}; I=Matrix.Identity(4)
def man(x,z,k=.75,face=90,step=.8): cut(person(I,SM,step=step),x,z,k,face)
def beast(n,x,z,k=.45,face=90,act='idle',fr=1): cut(critter(n,I,{'default':PA},act,fr),x,z,k,face)
flat_=lambda x,z,w,h_,d=.06,m=None,rot=0: hewn((x,NY-.09,z),(w,d,h_),m or PA,(0,rot,0),chip=.01)
def gate(x,z,open_=False):          # the great door, small
    [flat_(x+q*.36,z+.34,.07,.40) for q in (-1,1)]; [flat_(x+math.cos(a)*.36,z+.76+math.sin(a)*.26,.09,.06,rot=math.pi/2-a) for a in np.linspace(.2,math.pi-.2,6)]
    if open_: [limb(PA,(x+.10*math.cos(a),NY-.08,z+.45+.10*math.sin(a)),(x+.26*math.cos(a),NY-.08,z+.45+.30*math.sin(a)),.014,.008) for a in np.linspace(0,6.28,11)[:-1]]
    else: flat_(x-.14,z+.36,.13,.36,.03); flat_(x+.14,z+.36,.13,.36,.03); prim('ball',PA,(x,NY-.13,z+.42),s=(.05,.05,.05))
def lamp_(x,z,lit=True):
    prim('ball',PA,(x,NY-.10,z),s=(.07,.05,.09)); limb(PA,(x,NY-.10,z+.09),(x,NY-.10,z+.17),.012,.012)
    if lit: [limb(PA,(x+.12*math.cos(a),NY-.09,z+.12*math.sin(a)),(x+.20*math.cos(a),NY-.09,z+.20*math.sin(a)),.010,.006) for a in np.linspace(0,6.28,9)[:-1]]
def relief(kind,x,z=2.1):
    if kind=='procession': return
    if kind=='companions':        # rows of carved companions, and places where a hundred hands once touched
        panel(x,z,1.02,.98)
        for k,(a,q) in enumerate((('fox','trot'),('rabbit','hop'))): beast(a,x-.48+k*.98,2.42,.82,90,q,2)
        for k in range(4): beast(('cat','wolf','cat','wolf')[k],x-.72+k*.48,1.86,.44)
        for k in range(5): hx,hz_=x-.78+k*.39,1.42+.05*(k%2); prim('ball',PA,(hx,NY-.09,hz_),s=(.075,.045,.08)); [limb(PA,(hx+.05*math.sin(a),NY-.10,hz_+.05),(hx+.14*math.sin(a),NY-.10,hz_+.05+.14*math.cos(a)),.018,.013) for a in (-1.1,-.4,-.05,.3,.6)]
        return
    w=1.02 if kind in('tally','drowned','lamps_out') else .86; panel(x,z,w,.80); b=z-.68
    if kind=='pair_walk': man(x-.30,b,.98); beast('fox',x+.42,b,.62,90,'trot',3); flat_(x,b-.03,.8,.03)
    elif kind=='pair_door': gate(x,b); [man(x+q*.66,b,.70,-90*q) for q in (-1,1)]; beast('cat',x-.42,b,.30); beast('wolf',x+.42,b,.30,-90)
    elif kind=='door_open': gate(x,b,True); [man(x+q*.64,b,.70,180,.0) for q in (-1,1)]; flat_(x,b-.03,.8,.03)
    elif kind=='lamp_hands': man(x-.28,b,.95,90,0); lamp_(x+.12,b+.78); beast('wolf',x+.50,b,.55,-90); flat_(x,b-.03,.8,.03)
    elif kind=='lone': man(x-.10,b,1.05,-90,0); lamp_(x-.52,b+.55); [limb(PA,(x+.45+.12*k,NY-.09,b+.2),(x+.45+.12*k,NY-.09,b+1.1),.014,.014) for k in range(3)]
    elif kind=='lamps_out': [lamp_(x-.78+.39*k,b+1.05,k<2) for k in range(5)]; [man(x-.60+.42*k,b,.62-.05*k,90) for k in range(3)]; beast('cat',x+.68,b,.40)
    elif kind=='sealed': gate(x,b); [flat_(x+q*.60,b+.5,.08,.5) for q in (-1,1)]; [limb(PA,(x-.7,NY-.12,b+.3+.3*k),(x+.7,NY-.12,b+.42+.3*k),.022,.022) for k in range(2)]
    elif kind=='shrine': flat_(x,b+.16,.36,.16); lamp_(x,b+.62); beast('cat',x-.55,b,.45); beast('rabbit',x+.55,b,.55,-90); [flat_(x+math.cos(a)*.62,b+.66+math.sin(a)*.62,.06,.06) for a in np.linspace(.3,2.84,9)]
    elif kind=='drowned': [man(x-.68+.45*k,b+.05,.72,90) for k in range(3)]; beast('fox',x+.70,b+.05,.42,90,'trot',3); [rope(PA,[(x-.95+.095*j,NY-.13,b+.42+.18*k+.035*math.sin(j*1.3+k)) for j in range(21)],[.016]*21) for k in range(4)]
    elif kind=='tally': [limb(PA,(x-.86+.25*k+q*.09,NY-.08,b+.18+.45*r_),(x-.84+.25*k+q*.09,NY-.08,b+.48+.45*r_),.016,.012) for r_ in range(3) for k in range(8) for q in (0,1) if not(r_==0 and k>4)]
KINDS=json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)),'../../data/ru_pieces.json')))['reliefs']
for i_,x,y in of_type('carving','mural'): relief(KINDS.get(i_,'pair_walk'),x)
if PR:                            # the Rite of Two: pairs and their companions walking the hall
    x=at(1400,0)[0]+.06; panel(x,2.1,1.06,.86)
    for row,(z,k) in enumerate(((2.22,.72),(1.36,.72))): [man(x-.70+j*.62,z,k,90,.8 if j%2 else -.8) for j in range(3)]; beast(('fox','cat')[row],x+.76,z,.42,90,'trot' if row==0 else 'walk',3)
    hewn((x,NY-.10,2.16),(1.02,.10,.035),PA,chip=0)
# ---- the fires: torches, sconces, each an iron hand out of the wall
FL=[];LT=[]; IRON=rich('3a3f3f','23282a','6a4630',.30,scale=4,bump=.5,rough=.5,metal=.55); COAL=rich('2a1c14','120c08',None)
def lamp(name,p,e=90,r=.10,hue='fire',flame=None):
    if flame: FL.append([*flame,len(LT)])
    LT.append((name,p,e,r,hue))
def torch(name,x,z=1.62,cold=False):
    limb(IRON,(x,NY+.05,z+.15),(x,NY-.34,z-.02),.045,.04); hewn((x,NY-.04,z+.15),(.13,.06,.20),IRON,chip=0)
    limb(BARK,(x,NY-.34,z-.42),(x,NY-.40,z+.52),.055,.085); lathe((x,NY-.40,z+.34),.24,lambda t,a:.10+.06*t+.008*np.cos(a*10),IRON,nz=20,na=40); prim('ball',COAL,(x,NY-.40,z+.58),s=(.12,.12,.07))
    if not cold: lamp(name,(x,NY-.62,z+1.0),flame=[x,NY-.40,z+.64,.30])
def sconce(name,x,z=1.72):
    hewn((x,NY-.05,z-.02),(.15,.06,.30),IRON,chip=0); rope(IRON,[Vector((x,NY-.08,z-.18)),Vector((x,NY-.26,z-.24)),Vector((x,NY-.40,z-.12)),Vector((x,NY-.40,z+.02))],[.04]*4)
    lathe((x,NY-.40,z),.26,lambda t,a:.06+.19*np.sqrt(t)+.012*np.cos(a*8)*(t>.75)-.10*(t>.985),IRON,nz=36,na=64); prim('ball',COAL,(x,NY-.40,z+.23),s=(.17,.17,.05)); lamp(name,(x,NY-.62,z+.62),flame=[x,NY-.40,z+.26,.26])
for p in props:
    if p['type']=='torch': torch(p['id'],at(*p['position'])[0],cold=p.get('cold',False))
for q in SPEC['ru_life']['sconces']:
    if inside(q['at'][0],q['at'][1]+28): sconce(q['id'],at(*q['at'])[0])
if PR: x=at(1400,0)[0]; lamp('rite',(x-.25,NY-1.5,2.3),50,.25)       # the glow on the Rite, once it has been walked
for i_,x,y in of_type('ember'):   # a wide low bowl of old ash, one coal in it
    bowl(x,y,.52,.60,False); [prim('ball',COAL,(x+rng.gauss(0,.18),y+rng.gauss(0,.18),.55),s=(.10,.09,.06),n=12) for _ in range(9)]; lamp('ember',(x,y-.1,1.05),70,.12,'gold',[x,y,.60,.17])
for i_,x,y in of_type('brazier'):
    for k in range(3): a=k*2.094+.5; limb(IRON,(x+.62*math.cos(a),y+.62*math.sin(a),.02),(x+.36*math.cos(a),y+.36*math.sin(a),.82),.05,.045)
    lathe((x,y,.70),.50,lambda t,a:.10+.62*np.sqrt(t)+.02*np.cos(a*12)*(t>.8)-.12*(t>.985),IRON,nz=50,na=110); [prim('ball',COAL,(x+.42*math.cos(a)*q,y+.42*math.sin(a)*q,1.17+.05*rng.random()),s=(.14,.13,.09),n=14) for a,q in ((j*2.4,(j/14)**.5) for j in range(14))]
    lamp('brazier',(x,y-.1,2.15),260,.20,'fire',[x,y,1.20,.46])
for i_,x,y in of_type('crystal'):  # a cluster of pale stone that keeps a little light of its own
    for k in range(9): a=k*.7; q=.12+.05*k; L=rng.uniform(.35,.95)*(1.2-.08*k); d=Vector((math.cos(a)*.35*(k>0),math.sin(a)*.35*(k>0),1)).normalized(); limb(CRY,(x+q*math.cos(a)*(k>0),y+q*math.sin(a)*(k>0),0),Vector((x+q*math.cos(a)*(k>0),y+q*math.sin(a)*(k>0),0))+d*L,.12,.015)
    pebbles(x,y,.5,.5,16,.04,.10); lamp('glimmer',(x,y-.5,1.3),55,.3,'pale')
say('WALL')
# ---- the west and east walls, low and broken down by their doors, and a low one across the front
def tall(y): k=(y-SY)/(NY-SY); return .80+(2.9-.5*ROUGH)*max(0,min(1,(k-.45)/.55))**1.3
def side(sx,y0,y1):
    e=WX if sx<0 else EX; y=y0; n=max(1,round((y1-y0)/1.9)); d=(y1-y0)/n
    for k in range(n):
        h_=tall(y+d*(k+.5))+rng.uniform(-.12,.12)*(1+ROUGH)
        for q in range(2): hewn((e+sx*(.56+1.12*q),y+d*(k+.5),h_/2-.1),(.57,d/2-.015,h_/2+.1),DK if q else ST,n=9)
        hewn((e+sx*rng.uniform(.5,1.4),y+d*(k+.5)+rng.uniform(-.2,.2),h_+.10),(rng.uniform(.4,.7),min(d/2,rng.uniform(.35,.7)),.16),rng.choice((ST,PA)),(rng.gauss(0,.08),rng.gauss(0,.08),rng.gauss(0,.2)))
for sx,O in ((-1,WO),(1,EO)):
    e=WX if sx<0 else EX; ys=[SY-.9]+sorted(v for q in O for v in q)+[NY+1]
    for a,b in zip(ys[::2],ys[1::2]): side(sx,a,b)
    for a,b in O:
        for y in (b+.30,a-.30): hewn((e+sx*.45,y,tall(y)*.5+.08),(.52,.34,tall(y)*.5+.20),PA)      # the doors' jambs
        [tumbled(e-sx*rng.uniform(.4,1.2),(b if k%2 else a)+rng.uniform(-.2,.6)*(1 if k%2 else -1)*2,.16,.3,.24,.18) for k in range(3 if NAME!='warren' else 0)]
xs=[WX]+sorted(v for q in SO for v in q)+[EX]
for a,b in zip(xs[::2],xs[1::2]):
    x=a
    while x<b-.05: w=min(rng.uniform(.5,1.05),(b-x)/2); hewn((x+w,SY-.62,.10+rng.uniform(-.10,.14)),(w,.62,.34),ST); x+=2*w
for a,b in SO:                    # a doorway toward you: two jambs, and the sill worn in the middle
    for x,q in ((a,-1),(b,1)): hewn((x+q*.36,SY-.62,.36),(.38,.66,.52),PA)
# ---- what has come in through the walls: earth and boulders wherever the plan has rock inside the room
for j in range(round((ROOM[3]-ROOM[1])/16)):
    for i in range(round((ROOM[2]-ROOM[0])/16)):
        a,b=ROOM[0]+8+16*i,ROOM[1]+8+16*j
        if cell(a,b)>9 or any(abs(a-q)<17 and j<1 for q in R['pil']): continue
        deep=0
        while deep<4 and all(cell(a+u*16*(deep+1),b+v*16*(deep+1))<10 for u,v in ((1,0),(-1,0),(0,1),(0,-1))): deep+=1
        x,y=at(a,b); z=.30+.34*deep+(.5 if b-ROOM[1]<60 else 0); 
        for lift in np.arange(.22,z+.3,.42): q=rng.uniform(.36,.58); tumbled(x+rng.gauss(0,.12),y+rng.gauss(0,.16),lift,q,q*rng.uniform(.7,1),q*rng.uniform(.55,.8),.35)
        if rng.random()<.3: pebbles(x,y-.4,.4,.4,6,.04,.13)
# ---- columns and statues
cols=[(x,y) for x,y in of('ru_pillar')]; near_=[q for q in cols if q[1]<CY]; posts=[]
def stump(x,y,H_,sd):
    def rad(z,a):
        nn=np.vectorize(lambda t:N.noise((math.cos(t)*1.5+sd,math.sin(t)*1.5,sd)))(a[0]); r=.40-.05*z-.03*np.abs(np.sin(a*9))**.6*(z>.14)+.10*np.exp(-((z-.07)/.05)**4); return r*np.clip((1-z)/(.05+.12*np.abs(nn))[None,:],0,1)**.35
    lathe((x,y,.28),H_,rad,ST,nz=150,na=180); hewn((x,y,.14),(.66,.66,.22),PA); posts.append([x,y,.40,H_+.2])
for k,(x,y) in enumerate(sorted(q for q in cols if q[1]>=CY)): pillar(x,y,seed=k+1+seed-7,bite=(.05,0,.03,.0,.04)[k%5]); posts.append([x,y,.42,3.9])
for k,(x,y) in enumerate(sorted(near_)):
    if k%2==0: pillar(x,y,seed=k+6+seed-7,bite=(.03,0,.05,0,.02)[k%5]); posts.append([x,y,.42,3.9])
    else: stump(x,y,1.5 if k==1 else .95,8 if k==1 else 9)       # some of the near ones have long since broken off
for k,(x,y) in enumerate(of('ru_pillar_broken')): stump(x,y,1.9-.35*(k%3),10+k); [tumbled(x+rng.uniform(-1.3,1.3),y-rng.uniform(.5,1.1),.18,.3,.24,.2) for _ in range(3)]
for i_,x,y in of_type('broken_pillar'): stump(x,y,1.5,31)
for k,(x,y) in enumerate(of('ru_statue')):        # the two who stand at the hall's far end, and theirs beside them
    hewn((x,y+.1,.30),(.95,.80,.34),PA); hewn((x,y+.1,.70),(.80,.66,.12),ST); keeper(x-.18*(1-2*k),y+.15,.80,2.35,math.radians(12*(1-2*k)),2+k*3); critter(('wolf','fox')[k],tm((x+.55*(1-2*k),y-.25,.80),math.radians(20),1.35),{'default':PA},'idle',1); posts.append([x,y,.6,3.4])
for x,y,rx,ry,kerb in WET_IN:
    if kerb:                      # a ring of worn kerb stones round the grove's still water
        n=30
        for k in range(n):
            a=k*6.2832/n
            if rng.random()<.12: continue
            hewn((x+math.cos(a)*(rx+.22),y+math.sin(a)*(ry+.22),.06+rng.uniform(-.05,.05)),(.30,.36,.15),rng.choice((PA,PA,ST)),(rng.gauss(0,.05),rng.gauss(0,.05),a))
    for _ in range(9): a=rng.random()*6.28; fern(x+math.cos(a)*(rx+.9),y+math.sin(a)*(ry+.9),7,.5)
    pads=[]                       # and leaves lying on it
    for _ in range(26): a=rng.random()*6.28; q=rng.uniform(.45,.92); b=rng.random()*6.28; pads.append(((x+math.cos(a)*rx*q,y+math.sin(a)*ry*q,.02),(math.cos(b),math.sin(b),0),(0,0,1),rng.uniform(.12,.26)))
    leaves(pads,FE)
for q in SPEC.get('seats',[]):
    if inside(*q['at']): x,y=at(*q['at']); b=q['id'].endswith('bench'); hewn((x,y+.12,.17),(1.25 if b else .62,.34 if b else .42,.15),PA,(0,0,0 if b else rng.uniform(-.4,.4)),chip=.08); 
    if inside(*q['at']) and q['id'].endswith('bench'): [hewn((x+k*.9,y+.12,.06),(.22,.30,.12),ST) for k in (-1,1)]
tl=SPEC['ru_life']['tally']['at']
if inside(*tl):                   # the Wardens' tally stone, scored in pairs
    x,y=at(*tl); hewn((x,y,1.0),(.62,.24,1.05),PA,(-.06,.02,0),chip=.10); [limb(DK,(x-.42+.17*k+q*.055,y-.27-.0*r_,.42+.36*r_),(x-.41+.17*k+q*.055,y-.27,.66+.36*r_),.014,.012) for r_ in range(4) for k in range(6) for q in (0,1)]; fern(x+.9,y-.2,7,.5); posts.append([x,y,.5,2.0])
for q in CHOKE: archway(*q,True)
if NAME=='entrance':              # worn steps down out of the wood
    a,b=SO[0]
    for k in range(4): hewn(((a+b)/2,SY-.35-.62*k,.02+.10*k),((b-a)/2,.34,.10),PA if k%2 else ST,(0,0,rng.gauss(0,.01)),chip=.08)
    for q in (a-.5,b+.5): hanging(q,SY-1.2,1.0,2,.8)
if NAME in('rockfall','warren','sp_warn','grove','sp_grv'): [hanging(rng.uniform(WX+1,EX-1),NY-.12,TOP-.4,4,rng.uniform(1.4,3.2)) for _ in range(5)]
# ---- ivy down the wall, round a pillar or two, and over the tops of the low walls
it=[]; lush=.5+1.1*WILD+(.5 if NAME=='gallery' else .15)
for x in pil:
    for _ in range(round(5*lush)): ivy(it,(x+rng.uniform(-.55,.55),NY-.86,TOP-.1),(rng.uniform(-.2,.2),0,-1),rng.randint(8,26))
way=lambda x:any(a-.2<x<b+.2 for a,b in NO)
for _ in range(round(24*RW/33*lush)):
    x=rng.uniform(WX,EX)
    if not way(x): ivy(it,(x,NY-.06,TOP-.1),(0,0,-1),rng.randint(4,15+round(14*WILD)))
for k_,(x,y,r,h_) in enumerate(posts):
    if k_%3==0 and h_>1:
        for k in range(int(18*h_)): a=k*.21; q=r+.02; it.append(((x+q*math.cos(a),y+q*math.sin(a),.4+k*.036),(-math.sin(a),math.cos(a),rng.uniform(-.6,.2)),(math.cos(a),math.sin(a),.4),.19*rng.uniform(.7,1.2)))
for sx in (-1,1):
    e=WX if sx<0 else EX
    for _ in range(round(26*RD/30*lush)):
        y=rng.uniform(SY,NY-1)
        if any(a-.6<y<b+.6 for a,b in (WO if sx<0 else EO)): continue
        hh=tall(y)+.22; x=e+sx*rng.uniform(.0,1.2)
        for _ in range(26): it.append(((x+rng.gauss(0,.35),y+rng.gauss(0,.55),hh+rng.uniform(-.05,.12)),(rng.gauss(0,1),rng.gauss(0,1),-.2),(rng.gauss(0,.4),rng.gauss(0,.4)-.2,1),.19*rng.uniform(.6,1.25)))
for _ in range(round(16*RW/33*lush)):
    x=rng.uniform(WX,EX)
    if any(a-.6<x<b+.6 for a,b in SO): continue
    for _ in range(30): it.append(((x+rng.gauss(0,.6),SY-.55+rng.gauss(0,.3),.52+rng.uniform(-.05,.15)),(rng.gauss(0,1),rng.gauss(0,1),-.2),(rng.gauss(0,.4),rng.gauss(0,.4)-.2,1),.19*rng.uniform(.6,1.25)))
leaves(it,IV)
# ---- shafts of grey day where the vault came down, cut up by what is left of it
ax=Vector((-9.5,-15,-20)).normalized(); sx_=ax.cross(Vector((0,0,1))).normalized(); sy_=sx_.cross(ax); hid=[]; DAY=[]
for sunx,suny,wide,power in DAYS:
    A=Vector((sunx+9.5,suny+15,20)); B=Vector((sunx,suny,0))
    for i in range(42):
        a=(i*6.283/18+rng.uniform(-.1,.1)) if i<18 else rng.uniform(0,6.28); q=A.lerp(B,.52); r=2.9*wide+(.45 if i<18 else -.35); p=q+sx_*math.cos(a)*r+sy_*math.sin(a)*r; e=(q-p).normalized()
        if i<18: hid.append(prim('box',DK,p+e*rng.uniform(-.1,.45),(rng.random()*3,)*3,(rng.uniform(.95,1.35),rng.uniform(.8,1.2),.5)))
        else:
            d=(e+sx_*rng.uniform(-.6,.6)+sy_*rng.uniform(-.6,.6)).normalized(); pts=[p]; lv=[]
            for j in range(12):
                pts.append(pts[-1]+d*.24*wide); d=(d+sx_*rng.gauss(0,.25)+sy_*rng.gauss(0,.25)).normalized()
                for _ in range(3): lv.append((pts[-1]+sx_*rng.gauss(0,.13)+sy_*rng.gauss(0,.13),sx_*rng.gauss(0,1)+sy_*rng.gauss(0,1),ax+sx_*rng.gauss(0,.4),rng.uniform(.13,.24)))
            hid+=[rope(BARK,pts,[.05*(1-j/16) for j in range(13)]),leaves(lv,IV)]
    DAY.append(light(A,'ffffff',74000*power,.12,'SPOT',ax.to_track_quat('-Z','Y').to_euler(),spot_size=.40*wide,spot_blend=.05))
for o in hid: o.visible_camera=False
if 'mouth' in R:                  # daylight from the wood, up the passage
    x,y=at(*R['mouth']); DAY.append(light((x,y-1.0,2.6),'ffffff',420,2.6,'AREA',(Vector((0,1,-.42))).to_track_quat('-Z','Y').to_euler()))
if WILD==1: DAY.append(light((6,12,16),'ffffff',2600,5.,'AREA',(Vector((0,0,0))-Vector((6,12,16))).to_track_quat('-Z','Y').to_euler()))     # the whole roof is off: soft light over all of it
if not DAY: DAY.append(light((0,0,30),'ffffff',.001,1))
SKY=[light((-9,-16,14),'ffffff',900,7,'AREA',(Vector((0,2,0))-Vector((-9,-16,14))).to_track_quat('-Z','Y').to_euler())]
GROUPS=[('day',DAY,0),('sky',SKY,1.0)]+[(n,[light(p,'ffffff',e,r)],0) for n,p,e,r,_ in LT]; HUES=['day','sky']+[q[4] for q in LT]; assert len(GROUPS)<=8,[q[0] for q in GROUPS]
ONLY=[a[5:].split(',') for a in sys.argv if a.startswith('only=')]; TAG='_'+ONLY[0][0] if ONLY else ''
world('ffffff',0); bg=bpy.context.scene.world.node_tree.nodes['Background']
vl=bpy.context.view_layer; vl.use_pass_normal=vl.use_pass_position=vl.use_pass_diffuse_color=True
cam(BACK*50,(E_,0,0),ortho=max(UX,UV)); s.render.use_persistent_data=True; print('BUILT',round(time.time()-T0),flush=True)
if 'look' in sys.argv:              # one quick picture with everything lit, to judge a room by
    C=dict(day=(.62,.90,.68),sky=(.40,.62,.55),fire=(1.,.44,.14),gold=(1.,.62,.26),pale=(.55,.85,.80))
    for (n,q,w),hu in zip(GROUPS,HUES):
        for l in q: l.data.color=C[hu]
    bg.inputs[0].default_value=(.40,.62,.55,1); bg.inputs[1].default_value=.09; s.cycles.samples=5; s.cycles.max_bounces=1; s.render.resolution_percentage=80; s.view_settings.exposure=1.3; s.render.image_settings.file_format='JPEG'; s.render.filepath=OUT+'/look.jpg'; bpy.ops.render.render(write_still=True); say('LOOK'); sys.exit()
if 'light' not in sys.argv and not ONLY:
    s.cycles.use_denoising=False; s.cycles.max_bounces=0; s.cycles.samples=12 if FULL else 6; g=exr(OUT+'/geo'); p=g('Position','XYZ'); a=g('Combined','A')[...,0]
    np.savez_compressed(OUT+'/geo.npz',albedo=g('Diffuse Color','RGB').astype('f'),normal=to_cam(g('Normal','XYZ')).astype('f'),pos=p.astype('f'),alpha=a.astype('f'),wet=wet.astype('f'),floor=np.array([W,H,YT])); print('GEO',round(time.time()-T0),flush=True)
FM_=(round(RW+4),round(RD+5)); TOP_Y=NY+2.0; NEAR_X=0.
lights=[dict(name=n,pos=list(l[0].location),hue=q) for (n,l,_),q in zip(GROUPS,HUES)]
if NAME!='grove' and not CROP and R['day']: SHAFTS=[[a,b,c] for a,b,c,_ in DAYS]
else: SHAFTS=[]
if not ONLY: json.dump(dict(view=VIEW,room=ROOM,unit=28,texel=TEX,lean=47,sun=list(-ax),flames=FL,posts=posts[:18],floor=[*FM_,TOP_Y],shafts=SHAFTS,sky=R.get('sky',1.),lights=lights),open(OUT+'/room.json','w'))
if 'geo' in sys.argv: sys.exit()
for m in bpy.data.materials:                   # the same stones, all of one pale grey, to catch each light (and nothing finer than a texel)
    if not m.node_tree: continue
    for q in m.node_tree.nodes:
        if q.type=='TEX_NOISE': q.inputs['Detail'].default_value=min(q.inputs['Detail'].default_value,5)
    if 'Principled BSDF' in m.node_tree.nodes:
        p=m.node_tree.nodes['Principled BSDF']; t=m.node_tree
        for k,v in (('Base Color',(.6,.6,.6,1)),('Roughness',1.),('Metallic',0.),('Subsurface Weight',0.)):
            for l in list(p.inputs[k].links): t.links.remove(l)
            p.inputs[k].default_value=v
if FULL: s.render.resolution_x//=2; s.render.resolution_y//=2       # (light is soft: half as fine will do)
s.cycles.use_denoising=True; s.cycles.max_bounces=2; s.cycles.use_adaptive_sampling=True; s.cycles.adaptive_threshold=.04; s.cycles.adaptive_min_samples=8; s.cycles.samples=32 if FULL else 10
ALL=[l for _,q,_ in GROUPS for l in q]; o={}
def each(tag):
    for n,q,w in GROUPS:
        if ONLY and n not in ONLY[0]: continue
        for l in ALL: l.hide_render=l not in q
        bg.inputs[1].default_value=.09*w; o[tag+n]=exr(OUT+'/l'+TAG)('Combined','RGB').mean(-1).astype('f')/.6; print('LIGHT',tag+n,round(time.time()-T0),flush=True)
each('room_')
if CROP: np.savez_compressed(OUT+f'/light{TAG}.npz',**o); sys.exit()
# the light that reaches someone standing on the floor, looked down on from above: what lights the figures. 10 texels a unit.
for q in bpy.data.objects:
    if q.type in ('MESH','CURVE') and q is not fl: q.visible_camera=False
s.render.resolution_x,s.render.resolution_y=int(FM_[0]*10),int(FM_[1]*10); cam((0,TOP_Y-FM_[1]/2,50),(0,0,0),ortho=max(FM_)); each('floor_')
np.savez_compressed(OUT+f'/light{TAG}.npz',**o); print('BAKED',round(time.time()-T0))
