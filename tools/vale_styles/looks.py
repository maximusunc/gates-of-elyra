"""hollow.npz repainted: python looks.py morning|evening|pencil|diorama|middle|finding|golden|dusk|phone_<n> -> <look>.png"""
import numpy as np,cv2,sys
LOOK=sys.argv[1]; EVE=LOOK in('evening','dusk'); GOLD=LOOK=='golden'; z=np.load({'evening':'evening.npz','dusk':'evening.npz'}.get(LOOK,(LOOK if LOOK in('finding','golden','plan') or LOOK.startswith('phone') else 'hollow')+'.npz')); G=np.random.default_rng(3); k=np.rint(z['k'][...,0]).astype(int); H,W=k.shape; u=float(z['ppu'])*16.6/1600; f=lambda a:a.astype('f')
enc=lambda c:np.where(c<=.0031308,c*12.92,1.055*np.clip(c,0,None)**(1/2.4)-.055).astype('f')
lit=np.clip(f(z['lit'][...,:3]),0,40); alb=enc(np.clip(f(z['col']),0,1)); n=f(z['n']); em=f(z['em']); dep=f(z['z'][...,0]); dep=np.where(dep>1e3,48,dep) if LOOK!='plan' else np.full_like(dep,30); yy,xx=np.mgrid[0:H,0:W].astype('f'); B=lambda a,s:cv2.GaussianBlur(a,(0,0),max(.3,s*u))
def fbm(sc,seed,ax=1,ay=1,o=4):
    g=np.random.default_rng(seed); t=np.zeros((H,W),'f'); a=1
    for i in range(o): h,w=max(2,int(H/(sc*u*ay))+2),max(2,int(W/(sc*u*ax))+2); t+=a*cv2.resize(g.normal(size=(h,w)).astype('f'),(W,H),interpolation=cv2.INTER_CUBIC); a*=.55; sc/=2
    return t/t.std()
def tone(c,e=1.0): c=c*e; c=c*(1+c/16)/(1+c*.62); return enc(np.clip(c,0,1))
sat=lambda c,s:np.clip(c.mean(-1,keepdims=True)+(c-c.mean(-1,keepdims=True))*s,0,1)
scr=lambda a,b:1-(1-np.clip(a,0,1))*(1-np.clip(b,0,1))
glow=np.clip(em,0,3); portal=(k==10)[...,None]*np.clip(em,0,1.4)
def morning(base,haze=.55,rays=.5,hc=(.93,.90,.72)):   # mist in the back of the wood, sun coming down through it, light round every lamp
    far=np.clip((dep-29.5)/9.5,0,1)**1.3; far=B(far,5)*(.85+.15*fbm(240,3)); o=base*(1-haze*far[...,None])+np.array(hc,'f')*haze*far[...,None]
    a=(xx*.80+yy*.60)/u; sh=np.zeros((H,W),'f'); r=np.random.default_rng(8)
    for i in range(15): c=r.uniform(120,1500); w=r.uniform(12,62); sh+=np.exp(-((( xx-yy*-.0)/u*.88-(yy/u)*.62-c+260)/w)**2)*r.uniform(.3,1)
    sh=B(sh,8)*np.clip(1.15-yy/H*1.15,0,1)**1.1*np.clip(.75+.3*fbm(180,4),0,1.3); o=scr(o,np.array([1,.90,.62],'f')*(rays*.42*sh)[...,None])
    gl=(1.5 if EVE else 1)*sum(B(glow*w_,s)for s,w_ in((7,.30),(26,.34),(80,.30)))+B(portal,60)*.16; o=scr(o,gl*np.array([1.,.80,.52],'f')*.95)
    x_,y_=(xx/W-.5),(yy/H-.5); return o*(1-(.30 if not EVE else .5)*np.clip((x_*x_*1.5+y_*y_*1.6)*1.7-.12,0,1)[...,None]*np.array([1,.85,.7],'f'))
def dab(L,w,seed,leaf=True):
    r=np.random.default_rng(seed); n_=int(L+3); y,x=np.mgrid[-n_:n_+1,-n_:n_+1].astype('f'); s=np.clip((x+L)/(2*L),0,1); half=w*(np.clip(np.sin(np.pi*s**.8),0,1)**.7 if leaf else np.clip(1.15-s*.9,0,1)**.6*np.clip(s*9,0,1)); m=np.clip(half-np.abs(y)+.5,0,1)*((x>-L)&(x<L)); st=cv2.resize(r.random((2*n_+1,3)).astype('f'),(2*n_+1,2*n_+1)); return (m*np.clip(1.25-np.clip(s-.55,0,1)*1.6*st,0,1)).astype('f')
def bank(sizes,leaf): 
    o=[]
    for i,(L,w) in enumerate(sizes): b=dab(L*u,max(1.1,w*u),i,leaf); c=b.shape[0]//2; o.append([cv2.warpAffine(b,cv2.getRotationMatrix2D((c,c),-a*360/32,1),b.shape[::-1]) for a in range(32)])
    return o
def stamp(can,Bk,i,a,x,y,c,al):
    b=Bk[i][int(round((a%(2*np.pi))/(2*np.pi)*32))%32]; r=b.shape[0]//2; x0,x1,y0,y1=max(0,x-r),min(W,x+r+1),max(0,y-r),min(H,y+r+1)
    if x1>x0 and y1>y0: m=b[y0-y+r:y1-y+r,x0-x+r:x1-x+r,None]*al; v=can[y0:y1,x0:x1]; v+=(np.clip(c,0,1).astype('f')-v)*m
def pick(mask,step): p=np.argwhere(mask); return p[G.permutation(len(p))[:int(len(p)/(step*u)**2)]]
def kuwa(c,r,q=6):   # smooths into soft brushed patches, edges kept
    r=max(2,int(r*u)); best=np.full((H,W),1e9,'f'); o=np.zeros_like(c); W0=np.zeros((H,W),'f'); acc=np.zeros_like(c)
    for a in np.arange(8)*np.pi/4:
        K=np.zeros((2*r+1,2*r+1),'f'); y,x=np.mgrid[-r:r+1,-r:r+1]; d=np.hypot(x,y); an=np.abs((np.arctan2(y,x)-a+np.pi)%(2*np.pi)-np.pi); K[(d<=r)&((an<np.pi/6)|(d<1))]=1; K/=K.sum(); m=cv2.filter2D(c,-1,K,borderType=cv2.BORDER_REFLECT); v=(cv2.filter2D(c*c,-1,K,borderType=cv2.BORDER_REFLECT)-m*m).sum(-1); w=1/(1+(np.sqrt(np.clip(v,0,None))*60)**q); acc+=m*w[...,None]; W0+=w
    return acc/W0[...,None]
save=lambda o:cv2.imwrite(LOOK+'.png',(np.clip(o,0,1)[...,::-1]*255).astype('u1'))
fig=cv2.dilate((np.isin(k,(8,13))).astype('u1'),np.ones((3,3)))>0
if LOOK=='diorama': o=morning(sat(tone(lit,1.6),1.08)**.95,.40,.42,(.95,.94,.80)); far=np.clip(np.abs(yy/H-.60)*2.4-.75,0,1)[...,None]; o=o*(1-far)+B(o,4.5)*far; save(o)
if LOOK in('morning','evening'):   # a hand-painted background: soft gouache, wet light
    b=sat(tone(lit,1.75),1.10)**.92; b=b*np.array([1.02,1.0,.93],'f')+np.array([.030,.045,.055],'f')
    if EVE: b=sat(tone(lit,2.7),1.10)*np.array([1.0,.97,1.02],'f')+np.array([.035,.05,.10],'f')
    s1=kuwa(b,7); s2=kuwa(b,3); base=np.where(fig[...,None],s2*.4+b*.6,s1); can=base.copy(); big=kuwa(b,11); Lf=B(b.mean(-1),2)
    LB,GB,WB=bank([(6,2.7),(8,3.4),(10,4.1),(5,2.2)],True),bank([(9,1.4),(13,1.7),(7,1.2)],False),bank([(24,3.0),(34,3.8),(18,2.4)],True)
    lv=np.isin(k,(4,)); 
    for lo,hi,st,g_ in((-1,9,7,.86),(.18,9,7.5,1.05),(.34,9,8.5,1.20),(.48,9,12,1.30)):
        p=pick(lv&(Lf>lo)&(Lf<hi),st); p=p[np.argsort(p[:,0]+G.normal(size=len(p))*50)]
        for y,x in p: c=big[y,x]*g_*(1+G.normal()*.05)+(np.array([.03,.02,-.02]) if g_>1 else np.array([-.01,.0,.02])); stamp(can,LB,G.integers(4),1.2+G.normal()*.8,x,y,c,.88)
    gr=(k==12)|((k==1)&(alb[...,1]>alb[...,0]*1.04)); den=fbm(120,20)
    for lo,st,g_ in((-9,9,.92),(-.3,8,1.10),(.5,9,1.24)):
        for y,x in pick(gr&(den>lo),st): stamp(can,GB,G.integers(3),-1.57+G.normal()*.42,x,y,big[y,x]*g_*(1+G.normal()*.05)+(np.array([.02,.02,-.01]) if g_>1 else 0),.72)
    for m,st,al in((k==3,17,.5),(k==5,12,.35),(k==6,13,.35)):
        for y,x in pick(m,st): stamp(can,WB,G.integers(3),G.normal()*.10+(1.57 if al==.35 and k[y,x]==5 else -.9 if k[y,x]==3 else .2),x,y,big[y,x]*G.choice([.90,1.13]),al)
    keep=np.isin(k,(8,9,10,13,14,11,6,7)); a=B(keep.astype('f'),.8)[...,None]*.85; can=can*(1-a)+base*a
    o=morning(can,.55,.50,(.95,.94,.80)) if not EVE else morning(can,.50,.0,(.36,.44,.62)); t=fbm(3,40,o=2); o=o*(1+.012*t[...,None])*(1+.018*fbm(40,41,3,.5,3)[...,None]); save(o)
if LOOK=='pencil':   # soft coloured pencil on warm cream paper
    b=sat(tone(lit,1.9),.92)**.88; b=morning(b,.70,.0,(.97,.94,.84)); sm=np.where(fig[...,None],kuwa(b,2),kuwa(b,5)); pap=np.array([.985,.958,.895],'f'); tooth=fbm(2.4,50,o=2); tooth=(tooth-tooth.mean())/tooth.std()
    gm=B(sm.mean(-1),2.5); gx_,gy_=cv2.Sobel(gm,cv2.CV_32F,1,0),cv2.Sobel(gm,cv2.CV_32F,0,1); J=[B(q,9) for q in(gx_*gx_,gx_*gy_,gy_*gy_)]; th=.5*np.arctan2(2*J[1],J[0]-J[2])+np.pi/2; coh=np.sqrt((J[0]-J[2])**2+4*J[1]**2)/(J[0]+J[2]+1e-5)
    c2,s2=np.cos(2*th)*coh+np.cos(2*-1.05)*.9*(1-coh),np.sin(2*th)*coh+np.sin(2*-1.05)*.9*(1-coh); c2,s2=B(c2,7),B(s2,7); th=.5*np.arctan2(s2,c2)
    def lic(seed,t,L=13,sc=1.15):   # pencil strokes run along the shape
        n0=np.random.default_rng(seed).normal(size=(int(H/(sc*u))+1,int(W/(sc*u))+1)).astype('f'); n0=cv2.resize(n0,(W,H)); vx,vy=np.cos(t),np.sin(t); a=n0.copy()
        for q in(-1,1):
            px,py=xx.copy(),yy.copy(); dx,dy=vx*q,vy*q
            for i in range(int(L*u)): px+=dx*1.2; py+=dy*1.2; ix,iy=np.clip(px,0,W-1).astype(int),np.clip(py,0,H-1).astype(int); ddx,ddy=vx[iy,ix],vy[iy,ix]; sg=np.where(ddx*dx+ddy*dy<0,-1,1); dx,dy=ddx*sg,ddy*sg; a+=n0[iy,ix]
        return a/a.std()
    can=np.ones((H,W,3),'f')*pap; dark=1-sm.max(-1); chroma=sm/np.maximum(sm.max(-1,keepdims=True),.05); need=np.clip(1-sm.min(-1),0,1)
    def lay(col,cov,st,sharp=1.6):   # one pencil: how hard it's pressed, broken by the paper's tooth
        global can
        m=np.clip((cov*3.4-1.55)+st*.42+tooth*.36,0,1)**.9; m=np.minimum(m,np.clip(cov*1.8,0,.93)); can=can*(1-m[...,None])+can*np.clip(col,0,1)*m[...,None]
    chroma=sat(chroma,.74); light_=np.clip(chroma*.62+.38,0,1); s_1,s_2,s_3=lic(1,th),lic(2,th+.45),lic(4,th-.35)
    lay(light_,np.clip(need*1.55,0,1),s_1); lay(np.clip(chroma*.80+.12,0,1),np.clip(need*1.18-.12,0,1),s_2); lay(np.clip(chroma*.50+np.array([.18,.17,.26],'f'),0,1),np.clip(dark*1.30-.26,0,1),s_3); lay(np.array([.46,.44,.60],'f'),np.clip(dark*1.5-.72,0,1),s_1)
    # a soft brown line round things
    def edge(a,t0,t1): return np.clip((np.maximum(np.abs(a-np.roll(a,1,0)).max(-1),np.abs(a-np.roll(a,1,1)).max(-1))-t0)/(t1-t0),0,1)
    kk=k.copy(); kk[kk==12]=1; e=np.maximum(edge(kk[...,None].astype('f'),.3,.6)*np.where(np.isin(k,(4,)),.35,.8),edge(np.where(np.isin(k,(8,6,11,14))[...,None],alb,0),.10,.3)*.8); e=np.maximum(e,np.where(np.isin(k,(6,8,11,5)),edge(n,.45,.9)*.7,0)); e=np.where(kk==1,e*.4,e); e=B(cv2.dilate(e.astype('f'),np.ones((2,2),'u1')),.75)*np.clip(.85+.28*tooth+.2*fbm(40,60),0,1); can=can*(1-e[...,None]*.72)+can*np.array([.50,.38,.33],'f')*e[...,None]*.72
    gl=(B(glow,18)*.30+B(glow,55)*.25)*np.array([1,.72,.36],'f'); can=scr(can*(1-.10*np.clip(gl.max(-1,keepdims=True),0,1)),gl*.55)
    d=np.minimum.reduce([xx,W-xx,yy,H-yy])/u; v=np.clip((d-16+s_2*6+fbm(70,61)*7)/22,0,1)[...,None]; can=can*v+pap*(1-v); save(can*(1+.010*tooth[...,None]))
if LOOK in('middle','finding','golden','dusk','plan') or LOOK.startswith('phone'):   # the model's detail, painted by hand: soft light and far trees, crisp where you walk
    b=sat(tone(lit,1.72),1.10)**.93; b=b*np.array([1.02,1.0,.94],'f')+np.array([.022,.034,.042],'f')
    if EVE: b=sat(tone(lit,2.7),1.10)*np.array([1.0,.97,1.02],'f')+np.array([.035,.05,.10],'f')
    if GOLD: b=sat(tone(lit,2.35),1.10)**.92*np.array([1.03,.98,.96],'f')+np.array([.035,.028,.050],'f')
    near=1-np.clip((dep-31)/8,0,1); near=B(near,8)[...,None]
    s1=kuwa(b,2.2,5); s2=kuwa(b,6); base=(b*.34+s1*.66)*near+s2*(1-near); base=np.where(fig[...,None],b*.6+s1*.4,base); can=base.copy(); fine=s1*near+s2*(1-near); big=kuwa(b,8); Lf=B(b.mean(-1),1.5)
    LB,GB,WB=bank([(4.5,2.0),(6,2.6),(7.5,3.0),(3.8,1.7)],True),bank([(7,1.0),(10,1.2),(5.5,.9)],False),bank([(12,1.5),(18,1.8),(9,1.2)],True)
    lv=(k==4)
    for lo,hi,st,g_ in((-1,9,7.5,.90),(.22,9,8,1.08),(.40,9,8.5,1.22),(.56,9,13,1.32)):
        p=pick(lv&(Lf>lo)&(Lf<hi),st); p=p[np.argsort(p[:,0]+G.normal(size=len(p))*50)]
        for y,x in p: c=(fine[y,x]*.6+big[y,x]*.4)*g_*(1+G.normal()*.05)+(np.array([.03,.02,-.02]) if g_>1 else np.array([-.01,.0,.02])); stamp(can,LB,G.integers(4),1.2+G.normal()*.9,x,y,c,.80)
    gr=(k==12)|((k==1)&(alb[...,1]>alb[...,0]*1.04)); den=fbm(120,20)
    for lo,st,g_ in((-9,8.5,.93),(-.3,8,1.10),(.4,9,1.22)):
        for y,x in pick(gr&(den>lo),st): stamp(can,GB,G.integers(3),-1.57+G.normal()*.42,x,y,(fine[y,x]*.65+big[y,x]*.35)*g_*(1+G.normal()*.05)+(np.array([.02,.02,-.01]) if g_>1 else 0),.55)
    for m,st,al,an in((k==3,12,.42,-.9),(k==5,10,.30,1.57),(k==6,11,.25,.2),((k==1)&~gr,13,.28,0.)):
        for y,x in pick(m,st): stamp(can,WB,G.integers(3),G.normal()*.14+an,x,y,fine[y,x]*G.choice([.90,1.12]),al)
    keep=np.isin(k,(6,7,8,9,10,11,13,14)); a=B(keep.astype('f'),.6)[...,None]*.92; can=can*(1-a)+base*a
    # a brush-drawn darker edge, in each thing's own colour, on what you'd walk up to
    kk=k.copy(); kk[(kk==12)|(kk==1)]=0; e=np.maximum(np.abs(kk-np.roll(kk,1,0)),np.abs(kk-np.roll(kk,1,1)))>0; own=np.isin(k,(5,6,8,11,14)); e=np.maximum(e&own,np.where(np.isin(k,(6,11,8)),np.clip((np.maximum(np.abs(n-np.roll(n,1,0)).max(-1),np.abs(n-np.roll(n,1,1)).max(-1))-.5)/.4,0,1)*.7,0)).astype('f'); e=B(cv2.dilate(e,np.ones((2,2),'u1')),.7)*near[...,0]*np.clip(.8+fbm(30,61)*.25,.3,1); can=can*(1-e[...,None]*.42)+can*np.array([.38,.30,.34],'f')*e[...,None]*.42
    d=can-B(can,2.2); can=np.clip(can+d*.35*near,0,1)
    o=morning(can,.50,.0,(.36,.44,.62)) if EVE else morning(can,.52,.0,(1.0,.80,.58)) if GOLD else morning(can,.52,.40*(not LOOK.startswith('p')),(.95,.94,.80)); t=fbm(3,40,o=2); o=o*(1+.010*t[...,None])*(1+.014*fbm(40,41,3,.5,3)[...,None]); save(o)
