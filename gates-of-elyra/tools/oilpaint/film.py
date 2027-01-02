"""The painting, moving: film.py <dir> <first> <step> <frames> -> <dir>/o###.png, 24 a second. The same strokes from picture to picture, each going where the wind takes it.
How it moves is kept to what the game could do: every stroke is one small picture with a place, a turn and a life."""
import sys,json,math,os; ARG=sys.argv[2:]; sys.argv=sys.argv[:2]
import paint as Q; from paint import *
F0,STEP,N=map(int,ARG); FPS=24; FLOW=float(os.environ.get('FLOW','17')); LIFE=3.0; GUST=95.
rec=[]; lay_=Q.put
def grab(*a): rec.append([np.array(x) for x in a])
# ---- the still parts, once; and every stroke that is going to move, remembered
def coats(fn): rec.clear(); Q.put=grab; fn(); Q.put=lay_; return [np.concatenate([r[i] for r in rec]) for i in range(5)]
def still():
    coat(('sky',),4.,8.5,64,thick=1.1,dry=.2,bw=.9,taper=.4,jit=.03,K=17,thr=.6,two=.06); coat(('sky',),2.,5.2,44,thick=1.4,dry=.4,bw=.75,jit=.035,K=17,thr=.46,two=.08)
    coat(('sky',),2.4,3.4,16,thick=1.4,dry=.3,bw=.7,jit=.03,K=9,two=.06)
    coat(('rock',),4,6,22,thick=1.5,dry=.3,bend=.6,jit=.05,two=.16); coat(('rock',),2.6,3.4,15,thick=2.2,dry=.6,jit=.06,two=.2,bend=.6); coat(('grass','trail'),4.,5.5,30,thick=1.,dry=.3,jit=.035)
    for i in order:
        k=KIND[i]['kind'] if i else 'sky'
        if k in('sky','cloud','rock','grass','trail') or not (ID==i).any(): continue
        me=ID==i
        if k=='leaf': coat((k,),5,5.2,11,thick=1.2,dry=.2,bend=.5,jit=.04,pick=me,spill=2.)
        else: coat((k,),5,2.8,12,thick=1.2,dry=.2,pick=me,spill=.7,jit=.03,thr=.3); coat((k,),5,1.4,8,thick=1.7,dry=.45,pick=me,spill=.6,jit=.05,two=.14,thr=.25); coat((k,),4,.8,4.5,thick=1.6,dry=.4,pick=me,spill=.3,jit=.03,thr=.2,err=.2)
still(); RGB0,HT0=rgb.copy(),ht.copy()
def m_sky(): coat(('sky',),3.6,4.6,46,thick=2.0,dry=.55,bw=.7,jit=.045,K=15,two=.11); coat(('sky',),2.6,3.0,36,thick=2.6,dry=.7,bw=.6,jit=.05,K=15,two=.12); coat(('sky',),2.0,2.7,26,thick=3.4,dry=.6,jit=.02,K=15,pick=lum(REF)>.90,lift=.03,two=.03)
def m_grass(): coat(('grass','trail'),3.2,3.0,20,thick=1.4,dry=.6,jit=.05,two=.14); coat(('grass','trail'),2.4,1.6,13,thick=1.9,dry=.7,jit=.06,two=.16)
def m_leaf():
    for i in order:
        if i and KIND[i]['kind']=='leaf' and (ID==i).any(): me=ID==i; coat(('leaf',),3.4,3.2,8.5,thick=2.0,dry=.4,bend=.5,jit=.06,two=.15,pick=me,spill=2.6); coat(('leaf',),1.8,2.0,6,thick=2.8,dry=.5,jit=.06,two=.18,pick=me,spill=3.,lift=.02)
SK,GR,LF,FL=[coats(f) for f in(m_sky,m_grass,m_leaf,flowers)]
rec.clear(); Q.put=grab; ID0=ID.copy(); fringe(); Q.put=lay_; FR=[np.array(a) for a in rec[0]]; ID[:]=ID0; rock=[i for i in KIND if KIND[i]['kind']=='rock'][0]; IDF=np.where(KM=='grass',rock,ID0).astype('i4')
def split(s): P,g,A,B,par=s; K=P.shape[1]; c=P[:,K//2].copy(); L=np.hypot(*(np.diff(P,axis=1).transpose(2,0,1))).sum(1); r=np.random.default_rng(len(P)); return dict(c=c,L=L,g=g,A=A.astype('f4'),B=B.astype('f4'),par=par.astype('f4'),K=K,ph=r.random(len(P)),r=r.random(len(P)))
SK,GR,LF=split(SK),split(GR),split(LF); print('moving strokes',len(SK['c']),len(GR['c']),len(LF['c']),flush=True)
def trace(c,L,K,X,Y,bend=1.):
    n=len(c); h=L/(K-1); out=np.zeros((n,K,2),'f4'); m=K//2
    for sg in(-1,1):
        x,y=c[:,0].copy(),c[:,1].copy(); lx,ly=samp(X,x,y)*sg,samp(Y,x,y)*sg; out[:,m,0],out[:,m,1]=x,y
        for j in range(1,(m if sg<0 else K-1-m)+1):
            x=x+lx*h; y=y+ly*h; out[:,m+sg*j,0],out[:,m+sg*j,1]=x,y; ux,uy=samp(X,x,y),samp(Y,x,y); q=np.where(ux*lx+uy*ly<0,-1,1); lx,ly=lx*(1-bend)+ux*q*bend,ly*(1-bend)+uy*q*bend; d=np.hypot(lx,ly)+1e-6; lx,ly=lx/d,ly/d
    return out
# ---- the gusts: long soft bands running with the wind
r_=np.random.default_rng(77); GN=nd.gaussian_filter(r_.random((255,255)),1.6,mode='wrap').astype('f4'); GN=(GN-GN.min())/np.ptp(GN); Ug=gx*WIND[0]+gy*WIND[1]; Vg=-gx*WIND[1]+gy*WIND[0]
def gust(t): u=(Ug-GUST*t+18*np.sin(Vg/46))/34.; v=Vg/62.; return st(.50,.80,cv2.remap(GN,((u+400)%255).astype('f4'),((v+400)%255).astype('f4'),cv2.INTER_LINEAR,borderMode=cv2.BORDER_WRAP))
SEAIR=cv2.GaussianBlur(q_.astype('f4'),(0,0),.8*S); GRASS_TH=th.astype('f4'); BASE=dict(ID=ID0,KM=KM.copy(),REF=REF,DX=DX.copy(),DY=DY.copy(),KIND=KIND,RANK=RANK,order=order); warmc=hx('fff0a2')
def frame(k):
    t=k/FPS; rgb[:]=RGB0; ht[:]=HT0; f=min(71,k//2); J_=json.load(open('%s/f%03d.json'%(D,f))); c_={a:b for q in OpenEXR.File('%s/f%03d.exr'%(D,f),separate_channels=False).parts for a,b in q.channels.items()}; cb=c_[n_+'Combined'].pixels; lid=np.rint(c_[n_+'Object Index.X'].pixels).astype('i4'); LK={int(a):b for a,b in J_['ids'].items()}; lk=np.array(['sky']+[LK[i]['kind'] for i in range(1,len(LK)+1)])[lid]
    # the sky streams: each stroke is born, slides along the wind, and is painted over
    s=SK; a=(t/LIFE+s['ph'])%1; gen=np.floor(t/LIFE+s['ph']); jig=np.c_[np.sin(gen*12.9+s['r']*78),np.cos(gen*7.3+s['r']*41)]*7*S; c=(s['c']+jig).astype('f4'); go=(a-.5)*LIFE*FLOW*S; 
    for _ in range(6): c=c+np.c_[samp(FX,c[:,0],c[:,1]),samp(FY,c[:,0],c[:,1])]*(go/6)[:,None]
    env=st(0,.22,a)*st(1,.78,a); d=samp(SEAIR,c[:,0],c[:,1])-samp(REF,s['c'][:,0],s['c'][:,1]); par=s['par'].copy(); par[:,1]*=st(0,.5,env); par[:,0]*=.35+.65*env; lay_(trace(c,s['L']*(.55+.45*env)*.9,s['K'],SKX,SKY_),s['g'],np.clip(s['A']+d,0,1),np.clip(s['B']+d,0,1),par)
    # your shadow turns the grass blue; the gusts comb it and show its pale side
    who=np.isin(lk,('person','pal','eye','mouth')); sh=np.zeros((H,W),'f4')
    for ks in(('person','mouth'),('pal',)):
        m=np.isin(lk,ks)
        if m.any(): yb=np.nonzero(m.any(1))[0].max()-1.2*S; M_=np.array([[1,1.42,-1.42*yb],[0,1.05,yb-1.05*yb]],'f4'); M_=np.array([[1,-1.42,1.42*yb],[0,1.05,yb*(1-1.05)]],'f4'); sh=np.maximum(sh,cv2.warpAffine(m.astype('f4'),M_,(W,H)))
    g=gust(t); s=GR; x,y=s['c'][:,0],s['c'][:,1]; gg=samp(g,x,y); sd=samp(cv2.GaussianBlur(sh,(0,0),.8*S),x,y)[:,None]*(samp(lum(REF),x,y)>.42)[:,None]; tt=GRASS_TH*(1-.72*g)+g*.16*np.sin(t*9+Ug/17)+.05*np.sin(t*2.6+Ug/60+Vg/33)
    ys,xs=np.nonzero(np.isin(lk,('person',)))
    X,Y=np.cos(tt).astype('f4'),np.sin(tt).astype('f4'); blue=np.where(s['A'].mean(1,keepdims=True)>.5,1,.9)*hx('245f86'); tint=lambda c:np.clip((c+(gg[:,None]*.23)*(warmc-c*.55))*(1-.80*sd)+blue*.80*sd,0,1); P=trace((s['c']+np.c_[gg*WIND[0],gg*WIND[1]]*1.6*S).astype('f4'),s['L']*(1+.18*gg),s['K'],X,Y); lay_(P,s['g'],tint(s['A']),tint(s['B']),s['par'])
    P,gi,A,B,par=[z.copy() for z in FR]; e=samp(g,P[:,0,0],P[:,0,1]); w=np.linspace(0,1,P.shape[1])[None,:]; P[...,0]+=(w**1.5)*(e*5*S*WIND[0]+np.sin(t*5+P[:,0,0]*.05)*.7*S)[:,None]; P[...,1]+=(w**1.5)*(e*2.4*S*WIND[1])[:,None]; keep=ID.copy(); ID[:]=IDF; lay_(P,gi,A,B,par); ID[:]=keep
    P,gi,A,B,par=[z.copy() for z in FL]; e=samp(g,P[:,0,0],P[:,0,1]); P=P+np.stack([e*WIND[0]*2.2*S+np.sin(t*6+P[:,0,0]*.03)*.35*S,e*WIND[1]*1.6*S],-1)[:,None]; lay_(P,gi,A,B,par)
    s=LF; x,y=s['c'][:,0],s['c'][:,1]; e=samp(g,x,y); fl=np.sin(t*(2.6+2.8*s['r'])+s['ph']*6.28); off=np.c_[(e*2.0+.35*np.sin(t*1.7+x*.004))*S+fl*(.25+.6*e)*S,(-e*.7)*S+fl*.2*S]; an=fl*(.10+.35*e); X,Y=BASE['DX'],BASE['DY']; P=trace((s['c']+off).astype('f4'),s['L'],s['K'],X,Y,.5); m=P[:,s['K']//2][:,None]; q=P-m; ca,sa=np.cos(an)[:,None],np.sin(an)[:,None]; P=np.stack([q[...,0]*ca-q[...,1]*sa,q[...,0]*sa+q[...,1]*ca],-1)+m; lay_(P,s['g'],np.clip(s['A']+e[:,None]*.07,0,1),np.clip(s['B']+e[:,None]*.07,0,1),s['par'])
    gulls(t)
    # you, the fox and the kites: painted afresh, 12 pictures a second
    al=cb[...,3:]; sr=np.clip(cb[...,:3]/np.maximum(al,1e-3),0,1).astype('f4')**(1/2.2); lr=np.ascontiguousarray(plain(sr,lk).astype('f4')); keep=ID.copy(); ID[:]=lid; Q.KM=lk; o=[0]+sorted(LK,key=lambda i:LK[i]['y']); Q.RANK=np.zeros(len(LK)+1,int); Q.RANK[o]=np.arange(len(o)); Q.rng=np.random.default_rng(5+f%3)
    ey,ex=np.gradient(cv2.GaussianBlur(lum(lr*al),(0,0),1.1*S)); em=np.hypot(ex,ey)+1e-6; Q.DX,Q.DY=(-ey/em).astype('f4'),(ex/em).astype('f4')
    for i in o[1:]:
        kk=LK[i]['kind']; me=lid==i
        if not me.any(): continue
        if kk=='string': coat((kk,),14,.8,12,thick=1.6,dry=.1,pick=me,spill=0,jit=.02,two=.03,taper=.1,ref=lr)
        elif kk in('person','pal'): coat((kk,),7,2.6,7,thick=.9,dry=.1,pick=me,spill=.5,jit=.02,two=.07,thr=.28,ref=lr); coat((kk,),7,1.3,4.6,thick=1.3,dry=.25,pick=me,spill=.4,jit=.035,two=.10,thr=.22,ref=lr); coat((kk,),7,.62,2.6,thick=1.2,dry=.2,bw=.3,pick=me,spill=.15,jit=.02,two=.05,thr=.16,err=.16,ref=lr)
        elif kk in('eye','mouth'): coat((kk,),14,.8,1.6,thick=1.4,dry=0,pick=me,spill=.1,jit=.01,two=.02,ref=lr)
        else: coat((kk,),5,2.8,12,thick=1.2,dry=.2,pick=me,spill=.7,jit=.03,thr=.3,ref=lr); coat((kk,),5,1.4,8,thick=1.7,dry=.3,pick=me,spill=.6,jit=.05,two=.14,thr=.25,ref=lr); coat((kk,),4,.8,4.5,thick=1.6,dry=.2,pick=me,spill=.3,jit=.03,thr=.2,err=.2,ref=lr)
    ID[:]=keep; Q.KM=BASE['KM']; Q.RANK=BASE['RANK']; Q.DX,Q.DY=BASE['DX'],BASE['DY']; cv2.imwrite('%s/o%03d.png'%(D,k),(light()[...,::-1]*255+.5).astype('u1'))
SKX,SKY_=BASE['DX'],BASE['DY']
def gulls(t):
    P=[];R=[]
    for x,y,k,a,p in((-150,884,1.,.2,0),(-131,872,.85,-.1,1.1),(-165,900,.7,.3,2.),(-60,986,.75,0,.5),(-44,972,.6,.2,3.)):
        x+=t*13*WIND[0]+3*math.sin(t*.9+p); y+=t*13*WIND[1]+2*math.sin(t*1.3+p); fl=.55+.45*math.sin(t*7+p*2)*(1 if math.sin(t*1.1+p)>-.2 else .2)
        for sd in(-1,1): P.append([(x+sd*q*8*k*math.cos(a*sd+.2),y-math.sin(q*2.6)*4.2*k*fl+q*sd*a*5+q*(1-fl)*2.4*k) for q in np.linspace(0,1,9)]); R.append(1.5*k)
    P=(np.array(P)-[gx[0,0],gy[0,0]])*S; n=len(P); lay_(P,np.zeros(n),np.array([hx('fffdf4')]*n),np.array([hx('ffffff')]*n),np.stack([np.array(R)*S,np.full(n,.95),np.full(n,.9*S),np.full(n,.1),np.full(n,1.4),np.zeros(n)+.01,np.full(n,.85),np.arange(n)+3],1))
for k in range(F0,N,STEP): t0=time.time(); frame(k); print(k,round(time.time()-t0,1),flush=True)
