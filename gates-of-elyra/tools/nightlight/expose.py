"""Develops night.py's pictures as a long exposure. expose.py <plates dir> <sprites dir> <out.mp4 or .png> [seconds, for one picture]
One number runs everything: how long the shutter has been open. Walk and it is short: a dim, grainy world, you clear at the head of your own streak.
Stand and it opens: the ground fills with light outward from you, whatever drifts draws longer threads, and the stars in the lake turn into rings."""
import os, sys, subprocess, numpy as np, OpenEXR, cv2
PL,SP,OUT=sys.argv[1:4]; ONE=float(sys.argv[4]) if len(sys.argv)>4 else None; f32=np.float32
def exr(p):
    with OpenEXR.File(p+'.exr',separate_channels=True) as f: c=f.channels(); return np.stack([c['ViewLayer.Combined.'+k].pixels for k in 'RGBA'],-1).astype(f32)
plate,rest=exr(PL+'/plate')[...,:3],exr(PL+'/rest')[...,:3]; wat=np.clip(exr(PL+'/water')[...,0],0,1); H,W=wat.shape; got=cv2.GaussianBlur((rest.max(-1)>0).astype(f32),(0,0),14); hole=rest.max(-1)<=0; rest[hole]=plate[hole]; got=np.clip(got*2-1,0,1)[...,None]; rest=plate*(1-got)+rest*got; CX,CY,CW=[float(v) for v in os.environ.get('VIEW','-330,-250,900').split(',')]; K=W/CW; X0,Y0=CX-CW/2,CY-CW*H/W/2; px=lambda x,y:((x-X0)*K,(y-Y0)*K); VW,VH=min(W,int(640*K)),min(H,int(360*K))
def sprite(n): a=exr(SP+'/'+n); w=int(round(90*K)); return cv2.resize(a,(w,int(round(w*a.shape[0]/a.shape[1]))),interpolation=cv2.INTER_AREA)
walk,trot=[sprite('walk_%d'%i) for i in range(8)],[sprite('fox_%d'%i) for i in range(8)]; jel=sprite('jelly_0'); fh,fw=walk[0].shape[:2]; FOOT=(fw/2,fh/2+.62*32*K)
rg=np.random.default_rng(3); nz=lambda n,s:cv2.GaussianBlur(rg.normal(size=(H,W)).astype(f32),(0,0),s)*s*3.5
PATH=np.array([(-655,-170),(-545,-188),(-440,-212),(-365,-234),(-310,-268)],float); d=np.r_[0,np.cumsum(np.hypot(*np.diff(PATH,axis=0).T))]; fine=np.linspace(0,d[-1],400); from scipy.interpolate import PchipInterpolator as Pc; way=np.c_[Pc(d,PATH[:,0])(fine),Pc(d,PATH[:,1])(fine)]
at=lambda s:np.array([np.interp(s,fine,way[:,i]) for i in (0,1)]); SPD=98.; STOP=d[-1]/SPD
yy,xx=np.mgrid[0:H,0:W].astype(f32); gx,gy=xx/K+X0,yy/K+Y0
# ---- the sky, lying in the lake: rings round one still point
POLE=(-196,-452); r=np.hypot(gx-POLE[0],(gy-POLE[1])/.74); th=np.arctan2((gy-POLE[1])/.74,gx-POLE[0])/(2*np.pi)%1; hs=lambda i,k:np.modf(np.abs(np.sin(i*12.9898+k*78.233)*43758.5453))[0]
RINGS=[]
for k,w in enumerate((2.6,4.1,7.3)):
    i=np.floor(r/w); a=np.exp(-((r/w-i-.5)*w*1.7)**2); on=(hs(i,k+3)<(.62,.7,.8)[k]); z=hs(i,k+11)[...,None]; c=np.where(z<.5,[.28,.62,1.],np.where(z<.7,[1.,.62,.28],np.where(z<.85,[1.,.35,.72],[.35,1.,.80])))*.8+.2; c=c/c.max(-1,keepdims=True); RINGS.append(((hs(i,k)).astype(f32),(a*on*(.10+1.1*hs(i,k+7)**5)*(1,1.2,1.7)[k]).astype(f32)*wat,c.astype(f32)))
def stars(open_):
    out=np.zeros((H,W,3),f32)
    for a0,amp,c in RINGS:
        u=(th-a0)%1; L=.004+open_; head=np.exp(-np.minimum(u,1-u)*2*np.pi*np.maximum(r,4)*.9)      # a point, and the line it has drawn
        out+=(amp*(1.6*head+np.where(u>1-L,.75*(1-.55*(1-u)/L),0)))[...,None]*c
    return out
silk=np.exp(.5*nz(1,26*K)+.3*nz(1,9*K)); silk=(silk[...,None]*np.array([.003,.011,.030],f32)+np.clip(nz(1,40*K),0,3)[...,None]*np.array([.016,.004,.026],f32))*wat[...,None]
# ---- things adrift
S=64; sp=np.c_[rg.uniform(-760,100,S),rg.uniform(-480,-20,S)]; sv=rg.uniform(0,6.28,(S,4)); sc=np.array([(.2,1,.75),(1,.3,.7),(1,.75,.3),(.4,.6,1),(.7,.45,1)])[rg.integers(0,5,S)]; sk=rg.uniform(.5,1.4,S)
def spore(t): return np.c_[sp[:,0]+15*np.sin(t*.42*sk+sv[:,0])+t*7*np.cos(sv[:,1]), sp[:,1]+7*np.sin(t*.61*sk+sv[:,2])-t*6*sk]
def jelly(t,k): return (np.array([-470+t*9,-330+9*np.sin(t*1.5)]),np.array([-120-t*11,-395+8*np.sin(t*1.7+2)]))[k]
def put(buf,s,p,k=1.,over=True):
    x,y=px(*p); x0,y0=x-FOOT[0],y-FOOT[1]; ix,iy=int(np.floor(x0)),int(np.floor(y0)); q=cv2.warpAffine(s,np.array([[1,0,x0-ix],[0,1,y0-iy]],f32),(fw+1,fh+1)); a,b,c,e=max(iy,0),min(iy+fh+1,H),max(ix,0),min(ix+fw+1,W)
    if a>=b or c>=e: return
    q=q[a-iy:b-iy,c-ix:e-ix]; buf[a:b,c:e]=(buf[a:b,c:e]*(1-q[...,3:]) if over else buf[a:b,c:e])+q[...,:3]*k
def line(buf,a,b,c,w): 
    cv2.line(buf,tuple(int(v*16) for v in a),tuple(int(v*16) for v in b),tuple(float(v) for v in c),w,cv2.LINE_8,4)
FPS=24; DT=1/FPS; END=STOP+7.; smear=np.zeros((H,W,3),f32); thread=np.zeros((H,W,3),f32); sm=lambda a,b,x:(lambda q:q*q*(3-2*q))(np.clip((x-a)/(b-a),0,1))
pipe=None if ONE else subprocess.Popen(['ffmpeg','-y','-loglevel','error','-f','rawvideo','-pix_fmt','bgr24','-s','1280x720','-r',str(FPS),'-i','-','-c:v','libx264','-crf','17','-preset','medium','-pix_fmt','yuv420p','-movflags','+faststart',OUT],stdin=subprocess.PIPE)
dist=lambda p:np.hypot(gx-p[0],(gy-p[1])/.7); D=None; pre=1.4; N=int((END+pre)*FPS); lastm=None; star=None
for f in range(N):
    t=f*DT-pre; mv=t<STOP; still=max(0,t-STOP); s=SPD*max(-60/SPD,min(t,STOP)); p=at(max(s,0))+(np.array([t*SPD,0]) if t<0 else 0); bk=s-40; q=at(max(bk,0))+np.array([min(bk,0),0])+np.array([0,9]); q=q+(np.array([-346,-262])-q)*sm(STOP-.8,STOP,t)
    op=sm(0,5.5,still); tau=.42+5.*op; smear*=np.exp(-DT/(.55+.5*op)); thread*=np.exp(-DT/tau); k=int(f*.42)%8; w,x=walk[k],trot[int(f*.5)%8]
    if mv:                                 # your own colours, drawn out behind you
        for sc_,(b,g) in enumerate(((x,q),(w,p))): b2=b.copy(); m=b2[...,:3].mean(-1,keepdims=True); b2[...,:3]=np.clip(m+(b2[...,:3]-m)*1.7,0,None); put(smear,b2,g,.17,False)
        m=[px(p[0]+dx,p[1]+dy-1.5*abs(np.sin(f*.42*np.pi/4))) for dx,dy in ((4,-20.5),(-6,-27))]+[px(q[0]+dx,q[1]+dy-1.2*abs(np.sin(f*.5*np.pi/4))) for dx,dy in ((13,-11),(-15,-10))]
        if lastm: [line(thread,a,b,np.array(c)*1.1,1) for a,b,c in zip(lastm,m,((1,.75,.5),(1,.4,.25),(1,.85,.6),(1,.6,.25)))]
        lastm=m
    A,B=spore(t-DT),spore(t)
    for i in range(S): line(thread,px(*A[i]),px(*B[i]),sc[i]**1.4*(.10+.30*sk[i]),1)
    for i in (0,1):
        a,b=jelly(t-DT,i),jelly(t,i)
        for dx in (-6,-2,2,6): o=np.array([dx+1.5*np.sin(t*5+dx),-9-2*np.cos(t*1.5)]); o2=np.array([dx+1.5*np.sin((t-DT)*5+dx),-9-2*np.cos((t-DT)*1.5)]); line(thread,px(*(a+o2)),px(*(b+o)),np.array((1,.35,.95) if i==0 else (.4,.7,1))*.30,1)
    if .0<still-3.6<.45:                   # a star comes down, once
        u=(still-3.6)/.45; b=np.zeros((H,W,3),f32); v=np.linspace(0,u,40)
        for a0,a1 in zip(v,v[1:]): line(b,px(-60-230*a0,-436+52*a0),px(-60-230*a1,-436+52*a1),np.array((1.,.93,.75))*2.6*np.sin(np.pi*a1)**1.3,1)
        thread=np.maximum(thread,b)
    if ONE is not None and abs(t-ONE)>DT*.51: continue
    # ---- develop, only what is on the screen
    cam=p+(np.array([-300,-272])-p)*sm(STOP-1,STOP+1.5,t); cx,cy=px(*cam); ix,iy=int(np.clip(cx-VW/2,0,W-VW)),int(np.clip(cy-VH/2,0,H-VH)); w_=np.s_[iy:iy+VH,ix:ix+VW]
    fr=sm(STOP-.05,STOP+.25,t); base=plate[w_]*(1-fr)+rest[w_]*fr; dd=dist(p)[w_]; near=1-sm(40,190,dd); R_=40+still*105; o=np.maximum(sm(0,150,R_-dd)*sm(0,1.2,still),near*.35); o=o[...,None]
    img=base*(.62+.75*o); L=img.max(-1,keepdims=True); img=img*(1+(.25+1.0*o)*np.exp(-L*7)); img=cv2.GaussianBlur(img,(0,0),1.15*K/2)*(1-o)+img*o
    img+=stars(.004+.30*sm(0,7,still)**1.2)[w_]*(.75+.7*o)+silk[w_]*(.7+.9*o); img+=smear[w_]*(1 if mv else np.exp(-still*1.2))*1.05+cv2.GaussianBlur(thread[w_],(0,0),.7)*1.5
    fig=np.zeros((H,W,3),f32)
    full=np.zeros((H,W,3),f32); full[w_]=img; 
    for i,g in ((0,.9),(1,.75)): put(full,jel if i==0 else jel[...,[2,1,0,3]]*np.array([.7,1.6,1.,1],f32),jelly(t,i),4.5*g,False)
    if fr<1:
        for b,g in ((x,q),(w,p)): b2=b.copy(); b2*=(1-fr); put(full,b2,g,1.7)
    img=full[w_]; hot=np.minimum(img,7)
    for sg,a in ((1.6,.10),(6,.075),(22,.06)): img=img+a*cv2.GaussianBlur(hot,(0,0),sg*K)
    vg=1-.38*(((np.arange(VW)-VW/2)/(VW/2))[None]**2*.6+((np.arange(VH)-VH/2)/(VH/2))[:,None]**2*.6)[...,None]
    img=1-np.exp(-1.5*np.maximum(img*vg-.004,0)); img=np.clip(img,0,1)**(1/2.2); g=np.random.default_rng(f).normal(size=(VH//1,VW//1,3)).astype(f32); g=cv2.GaussianBlur(g,(0,0),.7)*1.8; g=g.mean(-1,keepdims=True)*.8+g*.5; img=img+g*(.030-.022*o)*(1-.6*img); img=np.clip(img,0,1)
    u8=(img[...,::-1]*255+.5).astype('u1'); u8=u8 if ONE and VW>1280 else cv2.resize(u8,(1280,720),interpolation=cv2.INTER_CUBIC)
    if pipe: pipe.stdin.write(u8.tobytes())
    else: cv2.imwrite(OUT,u8); print('t',round(t,2),'stop',round(STOP,2)); break
if pipe: pipe.stdin.close(); pipe.wait()
