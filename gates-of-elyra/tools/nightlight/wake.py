"""Nocthollow, dark until it is touched (a sample). wake.py <plates> <sprites> <out.mp4 or .png> [seconds, for one picture]
Each step sends ONE ring out through the moss: what it passes lights and fades. Nothing is drawn behind you. Go quiet, and what lives here lights itself."""
import os, sys, subprocess, numpy as np, OpenEXR, cv2
PL,SP,OUT=sys.argv[1:4]; ONE=float(sys.argv[4]) if len(sys.argv)>4 else None; f32=np.float32; A=lambda *v:np.array(v,f32)
def exr(p):
    with OpenEXR.File(p+'.exr',separate_channels=True) as f: c=f.channels(); return np.stack([c['ViewLayer.Combined.'+k].pixels for k in 'RGBA'],-1).astype(f32)
even,glow=exr(PL+'/soft')[...,:3],exr(PL+'/glow')[...,:3]; wat=np.clip(exr(PL+'/water')[...,0],0,1); base=exr(PL+'/base'); H,W=wat.shape; CX,CY,CW=-330,-250,700; K=W/CW; X0,Y0=CX-CW/2,CY-CW*H/W/2; px=lambda x,y:((x-X0)*K,(y-Y0)*K); VW,VH=1280,720
rg=np.random.default_rng(4); nz=lambda s:(lambda q:q/q.std())(cv2.GaussianBlur(cv2.resize(rg.normal(size=(H//4+1,W//4+1)).astype(f32),(W,H)),(0,0),s)); yy,xx=np.mgrid[0:H,0:W].astype(f32); gx,gy=xx/K+X0,yy/K+Y0
thing=base[...,0]>1; bx=np.where(thing,base[...,0]*1000-4000,gx); by=np.where(thing,base[...,1]*1000-4000,gy)      # a plant lights all at once, from where it stands
lum=even.mean(-1); lo=cv2.GaussianBlur(lum,(0,0),3*K); blade=np.clip(lum/(lo+1e-4)-.85,0,2)**2*(1-wat)*(~thing)      # the tips of the moss
warp=5*nz(5*K)+3*nz(2*K); jit=np.abs(nz(1.2*K))*.05
pt=np.zeros((H,W),f32); n=int(W*H*.010); pt[rg.integers(0,H,n),rg.integers(0,W,n)]=rg.random(n)**5*2.6+.12; pt=cv2.GaussianBlur(pt,(0,0),.75)*3.2*(~thing); late=cv2.resize(rg.random((H//3+1,W//3+1)).astype(f32),(W,H),interpolation=cv2.INTER_NEAREST)
h=np.clip(.5+.5*np.sin(gx*.011+gy*.008)+.18*nz(30*K),0,1)[...,None]; SEA=A(.02,.30,1.)*(1-h)+A(.03,.85,.80)*h                # what the dark lights up as
def flat(sx,sy): q=cv2.GaussianBlur(rg.normal(size=(H,W)).astype(f32),(0,0),sigmaX=sx*K,sigmaY=sy*K); return q/q.std()
RA,RB=flat(6,.55),flat(9,.8)
def ripple(t,w):                                     # short broken glints, sliding over each other
    a=np.roll(RA,(int(t*5*K),int(t*9*K)),(0,1))[w]; b=np.roll(RB,(int(-t*3*K),int(-t*7*K)),(0,1))[w]; return np.clip(a*.6+b*.7-.35,0,3)**1.5
sm=lambda a,b,x:(lambda q:q*q*(3-2*q))(np.clip((x-a)/(b-a),0,1))
from scipy.interpolate import PchipInterpolator as Pc
PATH=A((-655,-170),(-545,-188),(-440,-212),(-365,-234),(-310,-268)); d=np.r_[0,np.cumsum(np.hypot(*np.diff(PATH,axis=0).T))]; fine=np.linspace(0,d[-1],400); way=np.c_[Pc(d,PATH[:,0])(fine),Pc(d,PATH[:,1])(fine)]; at=lambda s:np.array([np.interp(s,fine,way[:,i]) for i in (0,1)])
SPD=78.; STOP=d[-1]/SPD; GO=STOP+9.2; END=GO+2.6
def me(t): return at(max(0,min(t,STOP)*SPD))+(np.array([(t-GO)*SPD,(t-GO)*4]) if t>GO else 0)+(np.array([t*SPD,0]) if t<0 else 0)
def fx(t):
    s=min(t,STOP)*SPD-34; q=at(max(s,0))+np.array([min(s,0),0])+A(0,11); q=q+(A(-343,-259)-q)*sm(STOP-.7,STOP,t); return q+(np.array([(t-GO-.35)*SPD*1.02,(t-GO-.35)*5]) if t>GO+.35 else 0)
RING=[]; k=-.9                                       # one ring every other step
while k<END: 
    if k<STOP-.15 or k>GO+.05: RING.append((k,*me(k),1.)); RING.append((k+.28,*fx(k+.28),.45))
    k+=.62
RING.append((STOP+.02,*me(STOP),.8))
def woken(t,X,Y,fade,reach=92.,speed=120.,width=.10):
    o=np.zeros(np.shape(X),f32)
    for a,x,y,g in RING:
        if not 0<t-a<4.5: continue
        r=np.hypot(X-x,(Y-y)/.70); age=t-a-r/speed; f=g*np.clip(1-r/(reach*(.55+.45*g)),0,1)**.8; o=np.maximum(o,f*np.clip(age/width,0,1)*np.exp(-np.maximum(age,0)/fade)) if fade else o
    return o
# ---- who lives here: (which, path of (seconds, x, y), when it dares to light, its light's colour, how far its light falls, bob)
S0=STOP; LIFE=[('hop_0',[(0,-392,-196),(S0+3.4,-392,-196),(S0+5.8,-341,-236)],1.5,A(1.,.55,.16),34,'hop'),('snail_0',[(0,-243,-243),(S0+1.6,-243,-243),(S0+8,-277,-252)],2.3,A(.75,.75,.45),36,''),
 ('jelly_0',[(0,-214,-330),(S0+2.6,-214,-330),(S0+7.8,-282,-285)],3.0,A(1.,.25,.8),36,'float'),('whisk_0',[(0,-168,-272),(99,-168,-272)],3.9,A(.12,.75,1.),52,'sway'),('hop_2',[(0,-232,-192),(S0+4.8,-232,-192),(S0+7.4,-300,-186)],4.4,A(.15,1.,.7),30,'hop'),
 ('jelly_1',[(0,-398,-352),(S0+3.5,-398,-352),(S0+8.4,-338,-300)],4.2,A(.15,.8,1.),34,'float'),('ray_0',[(0,-560,-300),(S0+4.6,-560,-300),(S0+9.8,-150,-345)],5.0,A(.10,.55,1.),46,'fly'),
 ('hop_2',[(0,-585,-142),(99,-585,-142)],-9,A(.15,1.,.7),30,''),('jelly_1',[(0,-508,-236),(99,-500,-240)],-9,A(.15,.8,1.),34,'float'),('snail_0',[(0,-452,-176),(99,-452,-176)],-9,A(.75,.75,.45),36,'')]
lit=[1. if l[2]<0 else 0. for l in LIFE]
SPR={}; SIZE=dict(hop=.62,snail=.66,jelly=.70,whisk=.95,ray=.80)
def spr(n):
    if n not in SPR: a=exr(SP+'/'+n); w=int(round(128*K*SIZE.get(n.split('_')[0],1.))); SPR[n]=cv2.resize(a,(w,int(round(w*a.shape[0]/a.shape[1]))),interpolation=cv2.INTER_AREA)
    return SPR[n]
def put(buf,s,p,flip=False,gain=1.):
    s=s[:,::-1] if flip else s; fh,fw=s.shape[:2]; x,y=px(*p); x0,y0=x-fw/2,y-(fh/2+.85*32*fw/128); ix,iy=int(np.floor(x0)),int(np.floor(y0)); q=cv2.warpAffine(s,A((1,0,x0-ix),(0,1,y0-iy)),(fw+1,fh+1)); a,b,c,e=max(iy,0),min(iy+fh+1,H),max(ix,0),min(ix+fw+1,W)
    if a<b and c<e: q=q[a-iy:b-iy,c-ix:e-ix]; buf[a:b,c:e]=buf[a:b,c:e]*(1-q[...,3:])+q[...,:3]*gain
def dress(n,soft,under,own=0.):
    s=spr(n+'_soft').copy(); c=s[...,:3]*soft
    if under is not None: c=c+spr(n+'_under')[...,:3]*under
    if own: c=c+spr(n+'_glow')[...,:3]*own
    s[...,:3]=c; return s
STAR=np.zeros((H,W),f32); m=900; STAR[rg.integers(0,H,m),rg.integers(0,W,m)]=rg.random(m)**4*9; STAR=cv2.GaussianBlur(STAR,(0,0),.9)*wat
PART=[float(v) for v in os.environ['PART'].split(',')] if 'PART' in os.environ else None      # a stretch of it, so two can be made at once
FPS=24; DT=1/FPS; pre=1.; pipe=None if ONE is not None else subprocess.Popen(['ffmpeg','-y','-loglevel','error','-f','rawvideo','-pix_fmt','bgr24','-s','1280x720','-r',str(FPS),'-i','-','-c:v','libx264','-crf','18','-preset','medium','-pix_fmt','yuv420p','-movflags','+faststart',OUT],stdin=subprocess.PIPE)
MOON=A(.024,.040,.098)
for f in range(int((END+pre)*FPS)):
    t=f*DT-pre; p,q=me(t),fx(t); mv=t<STOP or t>GO; pos=[]
    for i,(n,pa,dare,c,R,b) in enumerate(LIFE):
        T=[v[0] for v in pa]; x,y=np.interp(t,T,[v[1] for v in pa]),np.interp(t,T,[v[2] for v in pa]); mvg=abs(np.interp(t+.05,T,[v[1] for v in pa])-x)>1e-3; pos.append((x,y,mvg)); near=np.hypot(p[0]-x,(p[1]-y)/.7)
        want=1. if (dare<0 and near>150) or (dare>=0 and S0+dare<t<GO+.12+near*.004) else 0.; lit[i]+=(want-lit[i])*(1-np.exp(-DT/(.55 if want else .16)))
    if ONE is not None and abs(t-ONE)>DT*.51: continue
    if PART and not PART[0]<=t<PART[1]: continue
    cam=p+(A(-296,-276)-p)*(sm(STOP-1,STOP+1.6,t)*(1-sm(GO-.2,GO+2.4,t))); cx,cy=px(*cam); ix,iy=int(np.clip(cx-VW/2,0,W-VW)),int(np.clip(cy-VH/2,0,H-VH)); w=np.s_[iy:iy+VH,ix:ix+VW]; X,Y=gx[w],gy[w]
    U=even[w]; G=glow[w]; rp=ripple(t,w)[...,None]; img=U*MOON+G*.10                # the dark: shapes you can find your way by, each plant with a little light of its own
    e1=woken(t,X+warp[w]*.2,Y+warp[w]*.15,.20)[...,None]; ef=woken(t,X+warp[w]*.2,Y+warp[w]*.15,.075,108.,120.,.05)[...,None]; e2=woken(t-0,X+warp[w]*.6,Y+warp[w]*.5,.85)[...,None]; e3=woken(t,bx[w],by[w],1.9,120.,120.,.16)[...,None]*thing[w][...,None]
    tw=np.clip(e2[...,0]*1.5-late[w]*.55,0,1)*(.7+.3*np.sin(t*9+late[w]*40)); sea=SEA[w]; wt=wat[w][...,None]
    img+=sea*((e1*.55+ef*2.9)*(blade[w][...,None]*1.5+U*.34*(1-wt)*(1-thing[w][...,None]))+pt[w][...,None]*tw[...,None]*2.6)+G*e3*2.6+U*(G/(G.max(-1,keepdims=True)+.02))*e3*.30
    img+=wt*(sea*(e2*.5+ef*1.6)*(rp*.5+.05)+A(.0016,.0035,.011))+STAR[w][...,None]*A(.8,.9,1.)*.5
    for i,(n,pa,dare,c,R,b) in enumerate(LIFE):              # their own light, on the ground round them
        if lit[i]>.01: x,y,_=pos[i]; r2=((X-x)**2+((Y-y)/.75)**2)/(R*R); img+=(U*1.0*(1-wt)+wt*.05*(rp*1.6+.3))*c*(lit[i]*1.35/(1+r2)**2)[...,None]
    full=np.zeros((H,W,3),f32); full[w]=img
    def amb(x,y):                                             # how much light there is to see somebody by
        s=np.zeros(3,f32)
        for i,l in enumerate(LIFE): r2=((x-pos[i][0])**2+((y-pos[i][1])/.75)**2)/(l[4]*1.5)**2; s=s+l[3]*lit[i]*.62/(1+r2)
        return s
    gl=lambda x,y:(lambda r:float(r))(woken(t,A(x),A(y),.55)[0]); draw=[]
    for i,(n,pa,dare,c,R,b) in enumerate(LIFE):
        x,y,mvg=pos[i]; z=0.; nm=n
        if b=='hop': z=abs(np.sin(t*4.4))*9*mvg; nm=n if (t*1.0+i*.7)%3.1>.14 else n[:-1]+str(int(n[-1])+1)
        if b in('float','fly'): z=6+3*np.sin(t*1.6+i)+(14 if b=='fly' else 0)
        if b=='fly' and lit[i]<.02 and t<S0+dare: continue
        a=A(.040,.055,.115)*1.3+sum((l[3]*lit[j]*.35/(1+((x-pos[j][0])**2+((y-pos[j][1])/.75)**2)/(l[4]*1.5)**2) for j,l in enumerate(LIFE) if j!=i),np.zeros(3,f32)); a=a*(1-.35*lit[i])+A(.02,.45,.9)*gl(x,y)*.35; pul=lit[i]*(.88+.12*np.sin(t*2.2+i*1.7)); draw.append((y+(40 if b=='fly' else 0),dress(nm,a,None,.035+1.15*pul),(x,y-z),False))
    k=int(f*.36)%8 if mv else 8; kf=int(f*.44)%8 if (t<STOP-.05 or t>GO+.35) else (8 if t<S0+3.2 or t>S0+6 else 9)
    for n,(x,y) in (('you_%d'%k,p),('fox_%d'%kf,q)):
        g=max(gl(x,y),.0); lift=A(.17,.19,.27); draw.append((y,dress(n,lift+amb(x,y),A(.10,.55,1.)*(.10+1.25*g)),(x,y),False))
        sx,sy=px(x,y); r=np.exp(-(((xx-sx)/(8*K))**2+((yy-sy)/(3.2*K))**2)); full*=1-.5*r[...,None]
    for _,s_,pp,fl in sorted(draw,key=lambda v:v[0]): put(full,s_,pp,fl)
    img=full[w]; hot=np.minimum(img,5)
    for sg,a in ((1.4,.10),(6,.07),(20,.055)): img=img+a*cv2.GaussianBlur(hot,(0,0),sg*K/1.4)
    img=1-np.exp(-1.85*np.maximum(img-.0035,0)); img=np.clip(img,0,1)**(1/2.2); img=np.clip(img+np.random.default_rng(f).normal(size=(VH,VW,1)).astype(f32)*.006,0,1); u8=(img[...,::-1]*255+.5).astype('u1')
    if pipe: pipe.stdin.write(u8.tobytes())
    else: cv2.imwrite(OUT,u8); print('t',round(t,2),'stop',round(STOP,2),'go',round(GO,2)); break
if pipe: pipe.stdin.close(); pipe.wait()
