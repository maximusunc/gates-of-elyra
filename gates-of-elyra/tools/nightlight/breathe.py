"""Nocthollow, always aglow (a sample). breathe.py <plates> <sprites> <out.mp4 or .png> [seconds, for one picture]
Everything has its own light and it comes and goes as slowly as breath; leaves sway; the moss warms under your feet and the plants you brush
brighten and settle. Nothing ever switches on or off. While you walk it is all dimmer; be still and it slowly brightens, outward from you, and what
lives here drifts nearer. PART=a,b makes a stretch of it."""
import os, sys, subprocess, numpy as np, OpenEXR, cv2
PL,SP,OUT=sys.argv[1:4]; ONE=float(sys.argv[4]) if len(sys.argv)>4 else None; f32=np.float32; A=lambda *v:np.array(v,f32)
PART=[float(v) for v in os.environ['PART'].split(',')] if 'PART' in os.environ else None
def exr(p):
    with OpenEXR.File(p+'.exr',separate_channels=True) as f: c=f.channels(); return np.stack([c['ViewLayer.Combined.'+k].pixels for k in 'RGBA'],-1).astype(f32)
wat=np.clip(exr(PL+'/water')[...,0],0,1); base=exr(PL+'/base'); H,W=wat.shape; fit=lambda a:a if a.shape[0]==H else cv2.resize(a,(W,H),interpolation=cv2.INTER_CUBIC).clip(0)
even,glow=fit(exr(PL+'/soft')[...,:3]),fit(exr(PL+'/glow')[...,:3]); CX,CY,CW=-330,-250,700; K=W/CW; X0,Y0=CX-CW/2,CY-CW*H/W/2; px=lambda x,y:((x-X0)*K,(y-Y0)*K); VW,VH=1280,720
rg=np.random.default_rng(4); nz=lambda s:(lambda q:q/q.std())(cv2.GaussianBlur(cv2.resize(rg.normal(size=(H//4+1,W//4+1)).astype(f32),(W,H)),(0,0),s)); yy,xx=np.mgrid[0:H,0:W].astype(f32); gx,gy=xx/K+X0,yy/K+Y0
thing=base[...,0]>1; bx=np.where(thing,base[...,0]*1000-4000,gx).astype(f32); by=np.where(thing,base[...,1]*1000-4000,gy).astype(f32)
sm=lambda a,b,x:(lambda q:q*q*(3-2*q))(np.clip((x-a)/(b-a),0,1))
# the light, with deep shade left between the clumps, and its colour kept
clump=.20+.95*sm(-.9,1.3,nz(26*K)*.75+.45*nz(9*K)); L=glow.mean(-1,keepdims=True); glow=np.maximum(L+(glow-L)*1.35,0)*clump[...,None]*np.minimum(1,(L/.16)**.55)
around=np.stack([cv2.GaussianBlur(np.minimum(glow[...,i],1.5),(0,0),26*K) for i in range(3)],-1)               # how much light there is to see somebody by
lum=even.mean(-1); blade=np.clip(lum/(cv2.GaussianBlur(lum,(0,0),3*K)+1e-4)-.8,0,2)**1.5*(1-wat)*(~thing); tall=cv2.GaussianBlur(np.clip(by-gy,0,70)*thing,(0,0),1.6*K); phase=cv2.GaussianBlur(bx*.045+by*.06,(0,0),1.5*K)
def flat(sx,sy): q=cv2.GaussianBlur(rg.normal(size=(H,W)).astype(f32),(0,0),sigmaX=sx*K,sigmaY=sy*K); return q/q.std()
RA,RB,DEEP=flat(6,.55),flat(9,.8),sm(-1.2,1.8,flat(34,13)); bank=cv2.GaussianBlur(1-wat,(0,0),16*K)*wat
def ripple(t,w): a=np.roll(RA,(int(t*4*K),int(t*7*K)),(0,1))[w]; b=np.roll(RB,(int(-t*2*K),int(-t*5*K)),(0,1))[w]; return np.clip(a*.6+b*.7-.35,0,3)**1.5
from scipy.interpolate import PchipInterpolator as Pc
WAY=A((-655,-170),(-545,-188),(-440,-212),(-365,-234),(-310,-268)); d=np.r_[0,np.cumsum(np.hypot(*np.diff(WAY,axis=0).T))]; fine=np.linspace(0,d[-1],400); way=np.c_[Pc(d,WAY[:,0])(fine),Pc(d,WAY[:,1])(fine)]; at=lambda s:np.array([np.interp(s,fine,way[:,i]) for i in (0,1)])
SPD=66.; STOP=d[-1]/SPD; GO=STOP+9.5; END=GO+4.6; pre=.6; FPS=24; DT=1/FPS
def me(t): return at(max(0,min(t,STOP)*SPD-max(t-GO,0)*SPD))+(np.array([t*SPD,0]) if t<0 else 0)
def fx(t): s=min(t,STOP)*SPD-34; q=at(max(s,0))+np.array([min(s,0),0])+A(0,11); q=q+(A(-343,-259)-q)*sm(STOP-.8,STOP+.2,t); return q+(at(STOP*SPD-40-(t-GO)*SPD)+A(0,9)-q)*sm(GO,GO+.9,t)
def bloom(t,r): return sm(STOP+.5,STOP+5.,t-r*.007)*(1-sm(GO,GO+3.2,t))            # how far it has brightened, r away from you
DIM=.34
STEPS=[]; k=-1.5
while k<END:
    if not STOP+.05<k<GO+.1: STEPS+=[(k,*(me(k)+A(0,2.2*(-1)**len(STEPS))),1.),(k+.15,*fx(k+.15),.6)]
    k+=.34
come=lambda age,i,o:np.clip(age/i,0,1)**2*(3-2*np.clip(age/i,0,1))*np.exp(-max(age-i,0)/o)
def feet(t,X,Y,R,i,o):                               # soft light where feet have been, in slowly and out more slowly
    s=np.zeros(np.shape(X),f32)
    for a,x,y,g in STEPS:
        v=come(t-a,i,o)*g if t>a else 0
        if v>.01: s=1-(1-s)*(1-.75*v*np.exp(-((X-x)**2+((Y-y)/.72)**2)/(R*R)))
    return s
S0=STOP; LIFE=[('hop_0',[(0,-392,-196),(S0+1.8,-392,-196),(S0+5.8,-341,-236),(S0+10,-341,-236),(S0+11.5,-344,-222)],A(1.,.55,.16),34,'hop'),('snail_0',[(-1,-243,-241),(S0+9,-268,-233)],A(.75,.75,.45),36,''),('jelly_0',[(-1,-190,-345),(S0+1,-222,-326),(S0+10,-284,-287)],A(1.,.25,.8),38,'float'),
 ('whisk_0',[(0,-168,-272),(99,-168,-272)],A(.12,.75,1.),52,'sway'),('hop_2',[(0,-232,-192),(S0+3.,-232,-192),(S0+7.,-300,-186)],A(.15,1.,.7),30,'hop'),('jelly_1',[(-1,-420,-372),(S0+10,-322,-322)],A(.15,.8,1.),36,'float'),('ray_0',[(-1,-560,-330),(S0+2,-420,-352),(S0+12,-150,-342)],A(.10,.55,1.),46,'fly'),
 ('hop_2',[(0,-585,-142),(99,-585,-142)],A(.15,1.,.7),30,''),('jelly_1',[(-1,-520,-232),(20,-470,-246)],A(.15,.8,1.),34,'float'),('snail_0',[(-1,-452,-176),(30,-425,-172)],A(.75,.75,.45),36,'')]
SPR={}; SIZE=dict(hop=.62,snail=.66,jelly=.70,whisk=.95,ray=.80)
def spr(n):
    if n not in SPR: a=exr(SP+'/'+n); w=int(round(128*K*SIZE.get(n.split('_')[0],1.))); SPR[n]=cv2.resize(a,(w,int(round(w*a.shape[0]/a.shape[1]))),interpolation=cv2.INTER_AREA)
    return SPR[n]
def dress(n,soft,under,own=0.):
    s=spr(n+'_soft').copy(); c=s[...,:3]*soft
    if under is not None: c=c+spr(n+'_under')[...,:3]*under
    if own: c=c+spr(n+'_glow')[...,:3]*own
    s[...,:3]=c; return s
STAR=np.zeros((H,W),f32); m=1500; STAR[rg.integers(0,H,m),rg.integers(0,W,m)]=rg.random(m)**4*9; STAR=cv2.GaussianBlur(STAR,(0,0),1.)*wat
NM=150; MO=np.c_[rg.uniform(X0,X0+CW,NM),rg.uniform(Y0,Y0+CW*H/W,NM),rg.uniform(.35,1.,NM),rg.uniform(0,6.28,(NM,3))]; MC=np.array([A(.35,.9,1.),A(.6,1.,.75),A(.85,.6,1.),A(1.,.8,.5)])[rg.choice(4,NM,p=(.5,.25,.17,.08))]
pipe=None if ONE is not None else subprocess.Popen(['ffmpeg','-y','-loglevel','error','-f','rawvideo','-pix_fmt','bgr24','-s','1280x720','-r',str(FPS),'-i','-','-c:v','libx264','-crf','18','-preset','medium','-pix_fmt','yuv420p',OUT],stdin=subprocess.PIPE)
MOON=A(.020,.034,.085)
for f in range(int((END+pre)*FPS)):
    t=f*DT-pre
    if (ONE is not None and abs(t-ONE)>DT*.51) or (PART and not PART[0]<=t<PART[1]): continue
    p,q=me(t),fx(t); still=lambda x,y:bloom(t,np.hypot(x-p[0],(y-p[1])/.72)); cam=p+(A(-296,-276)-p)*sm(STOP-1.6,STOP+2.4,t)*(1-sm(GO,GO+3.,t)); cx,cy=px(*cam); fx0,fy0=np.clip(cx-VW/2,2,W-VW-3),np.clip(cy-VH/2,2,H-VH-3); ix,iy=int(fx0),int(fy0); w=np.s_[iy:iy+VH,ix:ix+VW]; X,Y=gx[w],gy[w]
    sway=tall[w]*K*(.030*np.sin(t*.85+phase[w])+.012*np.sin(t*1.9+phase[w]*2.3)); mx,my=xx[w]+sway,yy[w]; take=lambda a:cv2.remap(a[iy:iy+VH],mx-0,my-iy,cv2.INTER_LINEAR,borderMode=cv2.BORDER_REPLICATE)
    U,G=take(even),take(glow); BX,BY,th=bx[w],by[w],thing[w]; wt=wat[w][...,None]; rp=ripple(t,w)[...,None]
    lev=DIM+(1.18-DIM)*still(BX,BY); lev=np.where(th,lev,.45+.55*lev); br=.80+.20*np.sin(t*.80+BX*.012+BY*.017)+.10*np.sin(t*1.27-BX*.021+BY*.008); touch=feet(t,BX,BY,46,.9,2.6)*th; under=feet(t,X,Y,15,.30,.85); pool=.5*np.exp(-((X-p[0])**2+((Y-p[1])/.72)**2)/34**2)+.25*np.exp(-((X-q[0])**2+((Y-q[1])/.72)**2)/24**2)
    img=U*MOON+G*(lev*br*(1+1.1*touch))[...,None]*.56
    sea=A(.03,.42,.95)*(1-.5*sm(-600,-300,X)[...,None])+A(.03,.80,.72)*.5*sm(-600,-300,X)[...,None]; img+=sea*((under*.85+pool*.55)*(blade[w]*1.5+.16)*(1-wt[...,0])*(1-th))[...,None]
    img+=wt*(A(.004,.020,.052)*(.35+1.1*DEEP[w][...,None])+A(.01,.16,.20)*bank[w][...,None]*(.35+rp*.5)+sea*(pool*.5)[...,None]*rp*.5)+STAR[w][...,None]*A(.5,.9,1.)*.5*((.75+.25*np.sin(t*1.1+X*.3+Y*.2))*(.6+.4*still(X,Y)))[...,None]
    pos=[]; lit=[]
    for i,(n,pa,c,R,b) in enumerate(LIFE):
        T=[v[0] for v in pa]; g=lambda z:np.array([Pc(T,[v[1] for v in pa])(np.clip(z,T[0],T[-1])),Pc(T,[v[2] for v in pa])(np.clip(z,T[0],T[-1]))]) if len(T)>2 else np.array([np.interp(z,T,[v[1] for v in pa]),np.interp(z,T,[v[2] for v in pa])])
        x,y=g(t); pos.append((x,y,np.hypot(*(g(t+.05)-g(t)))>.12)); lit.append((.32+.63*float(still(x,y)))*(.90+.10*np.sin(t*1.3+i*1.7))); r2=((X-x)**2+((Y-y)/.75)**2)/(R*R); img+=(U*(1-wt)+wt*.05*(rp*1.6+.3))*c*(lit[i]*1.1/(1+r2)**2)[...,None]
    def amb(x,y,me_=-1): u,v=px(x,y); s=around[int(np.clip(v,0,H-1)),int(np.clip(u,0,W-1))]*1.1*float(DIM+(1-DIM)*still(x,y)); return s+sum((l[2]*lit[i]*.42/(1+((x-pos[i][0])**2+((y-pos[i][1])/.75)**2)/(l[3]*1.5)**2) for i,l in enumerate(LIFE) if i!=me_),np.zeros(3,f32))
    draw=[]
    for i,(n,pa,c,R,b) in enumerate(LIFE):
        x,y,mvg=pos[i]; z=0.; nm=n
        if b=='hop': z=abs(np.sin(t*3.6))*7*mvg; nm=n if (t+i*.7)%3.4>.14 else n[:-1]+str(int(n[-1])+1)
        if b in('float','fly'): z=7+3.5*np.sin(t*1.1+i)+(14 if b=='fly' else 0)
        draw.append((y+(60 if b=='fly' else 18 if b=='float' else 0),dress(nm,A(.04,.055,.11)+amb(x,y,i)*.8,None,.10+1.05*lit[i]),(x,y-z)))
    walk=t<STOP or t>GO; back=t>GO; n1='you_%d'%(int((t+pre)*FPS*.30)%8 if walk else 8); n2='fox_%d'%(int((t+pre)*FPS*.38)%8 if t<STOP+.1 or t>GO else (8 if t<S0+3.4 or t>S0+7 else 9)); ed=.5+.5*(np.clip(1-(t-STOP)/1.5,0,1)+np.clip((t-GO)/1.,0,1))
    for n,(x,y) in ((n1,p),(n2,q)):
        draw.append((y,dress(n,A(.27,.29,.37)+amb(x,y)*1.25,A(.10,.60,1.)*.55*ed)[:,::-1 if back else 1],(x,y))); u,v=px(x,y); img*=1-.45*np.exp(-(((xx[w]-u)/(8*K))**2+((yy[w]-v)/(3.2*K))**2))[...,None]
    for yb,s,(x,y) in sorted(draw,key=lambda v:v[0]):
        fh,fw=s.shape[:2]; u,v=px(x,y); u,v=u-ix-fw/2,v-iy-(fh/2+.85*32*fw/128); a,b=int(np.floor(u)),int(np.floor(v)); s=cv2.warpAffine(s,A((1,0,u-a),(0,1,v-b)),(fw+1,fh+1)); j0,j1,i0,i1=max(b,0),min(b+fh+1,VH),max(a,0),min(a+fw+1,VW)
        if j0<j1 and i0<i1: z=np.s_[j0:j1,i0:i1]; front=cv2.GaussianBlur(((th[z])&(BY[z]>yb+3)).astype(f32),(0,0),.8)[...,None]; s=s[j0-b:j1-b,i0-a:i1-a]*(1-front); img[z]=img[z]*(1-s[...,3:])+s[...,:3]          # what stands in front of them stays in front
    air=np.zeros((VH,VW,3),f32)
    for (x,y,z,a,b,c),col in zip(MO,MC):              # light adrift in the air
        x=X0+(x-X0+t*3*z+9*np.sin(t*.31+a))%CW; y=Y0+(y-Y0-t*2.2*z+6*np.sin(t*.43+b))%(CW*H/W); u,v=px(x,y); u,v=u-ix,v-iy
        if 6<u<VW-6 and 6<v<VH-6: cv2.circle(air,(int(u*16),int(v*16)),int((1.1+1.7*z)*16),[float(e) for e in col*(1.6*z*(.55+.45*np.sin(t*.9+c)))],-1,cv2.LINE_AA,4)
    img=img+cv2.GaussianBlur(air,(0,0),1.1); hot=np.minimum(img,4)
    for sg,a in ((1.4,.10),(6,.09),(24,.10)): img=img+a*(cv2.GaussianBlur(hot,(0,0),sg*K/1.4) if sg<9 else cv2.resize(cv2.GaussianBlur(cv2.resize(hot,(VW//4,VH//4),interpolation=cv2.INTER_AREA),(0,0),sg*K/5.6),(VW,VH)))
    img*=(1-.42*np.clip((((np.arange(VW)[None]/VW-.5)*1.7)**2+((np.arange(VH)[:,None]/VH-.52)*1.6)**2),0,1))[...,None]
    img=1-np.exp(-1.7*np.maximum(img-.003,0)); img=np.clip(img,0,1)**(1/2.2); img=np.clip(img+np.random.default_rng(f).normal(size=(VH,VW,1)).astype(f32)*.005,0,1); u8=(img[...,::-1]*255+.5).astype('u1')
    if pipe: pipe.stdin.write(u8.tobytes())
    else: cv2.imwrite(OUT,u8); print('t',round(t,2),'stop',round(STOP,2),'end',round(END,2)); break
if pipe: pipe.stdin.close(); pipe.wait()
