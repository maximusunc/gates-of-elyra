"""Paints ref.exr in oils. paint.py <dir> [out name]   Everything is strokes: where they go is the wind (sky, grass) or the form (all else)."""
import sys,os,json,ctypes,subprocess,time,math; import numpy as np,cv2,OpenEXR
from scipy import ndimage as nd
HERE=os.path.dirname(os.path.abspath(__file__)); D=sys.argv[1]; NAME=sys.argv[2] if len(sys.argv)>2 else 'oil.png'; T0=time.time()
so=D+'/stroke.so'; subprocess.check_call(['cc','-O3','-march=native','-ffast-math','-shared','-fPIC',HERE+'/stroke.c','-o',so,'-lm']); C=ctypes.CDLL(so)
J=json.load(open(D+'/ref.json')); ch={k:v for q in OpenEXR.File(D+'/ref.exr',separate_channels=False).parts for k,v in q.channels.items()}; n_='ViewLayer.'
CB=ch[n_+'Combined'].pixels.astype('f4'); ID=np.rint(ch[n_+'Object Index.X'].pixels).astype('i4'); NX,NY,NZ=[ch[n_+'Normal.'+k].pixels.astype('f4') for k in 'XYZ']; H,W=ID.shape; S=W/J['crop'][2]        # S: picture px to a game px
rng=np.random.default_rng(3); hx=lambda c:np.array([int(c[i:i+2],16)/255 for i in(0,2,4)],'f4')
gx,gy=np.meshgrid(np.arange(W)/S+J['crop'][0]-J['crop'][2]/2,np.arange(H)/S+J['crop'][1]-J['crop'][2]*H/W/2); gx=gx.astype('f4'); gy=gy.astype('f4')
KIND={int(k):v for k,v in J['ids'].items()}; kind=np.array(['sky']+[KIND[i]['kind'] for i in range(1,len(KIND)+1)]); KM=kind[ID]
def sun_dir():
    cx,sx,cy,sy=math.cos(math.radians(38)),math.sin(math.radians(38)),math.cos(math.radians(-46)),math.sin(math.radians(-46)); return np.array([sy*cx,-sx,cy*cx])      # toward the sun, as scene.py turns it
def noise(sc,seed,oc=4,wx=None,wy=None):
    """Smooth noise over the world: sc game px to a lump."""
    x,y=(gx if wx is None else wx)/sc+500,(gy if wy is None else wy)/sc+500; out=0; a=1; t=0; r=np.random.default_rng(seed)
    for o in range(oc):
        G=r.random((256,256)).astype('f4'); out=out+a*cv2.remap(G,((x*2**o)%256).astype('f4'),((y*2**o)%256).astype('f4'),cv2.INTER_CUBIC,borderMode=cv2.BORDER_WRAP); t+=a; a*=.5
    return out/t
def ramp(t,*stops):
    xs=[a for a,_ in stops]; cs=np.array([hx(c) for _,c in stops]); return np.stack([np.interp(t,xs,cs[:,k]) for k in range(3)],-1).astype('f4')
CROWN=dict(birch=((0,'5a3a5e'),(.22,'8f5a3e'),(.45,'cf8f2c'),(.7,'f3c53a'),(1,'fff3a8')),round=((0,'1a3a66'),(.2,'165f6c'),(.4,'208a5e'),(.6,'4db14c'),(.78,'a6d04a'),(.92,'ecec86'),(1,'fff8c4')),
    oak=((0,'1c3560'),(.2,'1d5a5a'),(.42,'2f7d44'),(.62,'6fa83c'),(.8,'bcc84a'),(.93,'f2e07c'),(1,'fff6c0')),pine=((0,'152a52'),(.25,'174e68'),(.5,'1f786a'),(.72,'4aa47a'),(.9,'a6d09a'),(1,'f2f4c8')),
    gold=((0,'4f2c5e'),(.22,'98402f'),(.45,'d9702a'),(.7,'f6a935'),(.9,'ffdb78'),(1,'fff4bc')),blossom=((0,'5a3f8c'),(.22,'9a4f98'),(.45,'d9719e'),(.68,'f5a3ba'),(.88,'ffdcd8'),(1,'fffaf0')))
PUFF=((0,'8f9fe0'),(.3,'b6bcf0'),(.5,'dccdf0'),(.68,'f8dcd8'),(.84,'fff0dc'),(1,'fffefa'))
lum=lambda c:(c*np.array([.3,.55,.15],'f4')).sum(-1); st=lambda a,b,x:(lambda t:t*t*(3-2*t))(np.clip((x-a)/(b-a),0,1)); mix=lambda a,b,t:a+(b-a)*t[...,None]
# ---- the wind: across, and round whatever is in its way, with eddies in the lee
WIND=np.array([.93,-.36]); solid=np.isin(KM,('grass','rock','trail'))|~np.isin(KM,('sky','cloud','bridge','string','kite'))
lab,_=nd.label(solid); big=np.argmax(np.bincount(lab.ravel())[1:])+1 if solid.any() else 0; land=nd.binary_fill_holes(lab==big) if solid.any() else solid; sdf=cv2.GaussianBlur(nd.distance_transform_edt(~land).astype('f4')/S,(0,0),5*S)
psi=-(WIND[0]*gy-WIND[1]*gx)
for x,y,r,a in(J['eddies'] if 'eddies' in J else ((-96,838,54,-56),(-150,968,46,46),(30,1010,38,-40),(-36,905,30,18),(-176,760,38,-42),(-70,1046,34,-36),(-8,770,27,-26))): psi=psi+a*np.exp(-((gx-x)**2+(gy-y)**2)/r**2)
psi=psi+26*(noise(70,4,3)-.5); psi=psi*(.97+.03*st(0,20,sdf))
FX,FY=(-np.gradient(psi,axis=0)).astype('f4'),np.gradient(psi,axis=1).astype('f4'); m_=np.hypot(FX,FY)+1e-6; FX/=m_; FY/=m_
def smear(img,n,step):
    """Dragged along the stream."""
    X,Y=np.meshgrid(np.arange(W,dtype='f4'),np.arange(H,dtype='f4')); acc=img.copy(); t=1.
    for s_ in(-1,1):
        x,y=X.copy(),Y.copy()
        for k in range(n):
            u=cv2.remap(FX,x,y,cv2.INTER_LINEAR,borderMode=cv2.BORDER_REPLICATE); v=cv2.remap(FY,x,y,cv2.INTER_LINEAR,borderMode=cv2.BORDER_REPLICATE); x+=s_*step*u; y+=s_*step*v; w=1-(k+1)/(n+1); acc+=w*cv2.remap(img,x,y,cv2.INTER_LINEAR,borderMode=cv2.BORDER_REFLECT); t+=w
    return acc/t
# ---- what colour everything is, before it is paint
def billow(sc,seed,X,Y):
    """Rounded heaps, like the tops of cumulus: 0 in the creases, 1 on top."""
    from scipy.spatial import cKDTree
    r=np.random.default_rng(seed); x0,x1,y0,y1=gx.min()-90,gx.max()+90,gy.min()-90,gy.max()+90; n=int((x1-x0)*(y1-y0)/sc**2*1.25); q=np.c_[r.uniform(x0,x1,n),r.uniform(y0,y1,n)]; z=r.uniform(.72,1.15,n); f=4 if S>2 else 2
    d,k=cKDTree(q).query(np.c_[X[::f,::f].ravel(),Y[::f,::f].ravel()],k=3); h=np.max(np.sqrt(np.clip(1-(d/(sc*z[k]*.95))**2,0,1))*z[k],1).reshape(X[::f,::f].shape).astype('f4'); return cv2.resize(h,(W,H),interpolation=cv2.INTER_LINEAR)
def clouds():
    X=gx+9*(noise(36,51,3)-.5)*2; Y=gy*1.30+9*(noise(36,52,3)-.5)*2; m=smear(noise(120,14,4),18,2.6*S); m=(m-m.min())/np.ptp(m); m=m+sum(a*np.exp(-(((gx-x)/rx)**2+((gy-y)/ry)**2)) for x,y,rx,ry,a in(() if 'eddies' in J else((-60,872,72,26,-.60),(-165,1010,60,22,-.45),(40,1050,40,30,-.35),(-190,800,30,18,-.3)))); big=st(.02,.30,m); h=big*(.62*billow(62,1,X,Y)+.36*billow(29,2,X,Y)+.20*billow(13,3,X,Y)+.25)+(1-big)*.18*billow(20,4,X,Y); return big,cv2.GaussianBlur(h,(0,0),.7*S)
CLOUD,CH=clouds()
def sky():
    g1,g2=[cv2.GaussianBlur(CH,(0,0),q*S) for q in(1.3,6)]; lit=0
    for g,k,w in((g1,15,.5),(g2,44,.72)): dy,dx=np.gradient(g); lit=lit+w*np.clip((-dx*.62-dy*.95)*S*k,-1,1)
    lit=np.clip(lit+.28*(st(.5,1.2,CH)-.4),-1,1); cv=0*CH; far=smear(noise(46,71,3),14,2.4*S)
    air=ramp(st(.25,.75,far),(0,'2f86d6'),(.5,'58aee8'),(1,'98d6f2')); body=ramp(.5+.5*lit,(0,'7189d6'),(.18,'92a2e4'),(.34,'b9b3ea'),(.46,'dcc2e2'),(.56,'f6d0cb'),(.68,'ffe2bf'),(.82,'fff2d6'),(1,'fffdf4')); col=mix(air,body,cv)
    sh=np.roll(np.roll(cv2.GaussianBlur(land.astype('f4'),(0,0),8*S),int(20*S),0),int(4*S),1); return mix(col,col*np.array([.66,.74,.95]),.5*sh)      # the island's own shadow, far down on the cloud
def plain(srgb,km):
    """Things and people: their own colours, blue in the shade, warm in the sun."""
    L=lum(srgb); o=srgb*1.10; o=mix(o,o*.55+hx('4a4f9c')*.42,st(.55,.12,L)*np.where(np.isin(km,('person','pal')),.26,.55)); o=np.clip(mix(o,o*np.array([1.1,1.03,.88]),st(.4,.8,L)),0,1); q=km=='eye'; o[q]=np.where(L[q][:,None]>.93,hx('fff6e6'),hx('241823')); return o
def ref():
    rgb=np.clip(CB[...,:3]/np.maximum(CB[...,3:],1e-3),0,4); srgb=np.clip(rgb,0,1)**(1/2.2); out=sky(); L=lum(srgb); g=np.isin(KM,('grass',))
    u_=gx*WIND[0]+gy*WIND[1]; v_=-gx*WIND[1]+gy*WIND[0]; b_=30*(noise(85,22,2)-.5); wave=noise(74,21,4,(u_+b_*1.6)*1.25,(v_+b_)*.85)
    lo,hi=(np.percentile(L[g],3),np.percentile(L[g],80)) if g.any() else (0,1); t=np.clip((L-lo)/(hi-lo),0,1.2)*.74+.24*st(.38,.66,wave)*st(.4,.9,np.clip((L-lo)/(hi-lo),0,1))
    G=ramp(t,(0,'214a7c'),(.16,'23667a'),(.34,'2c8a66'),(.56,'52ab45'),(.76,'8fc741'),(.93,'d3da58'),(1.1,'fff0a0')); G=mix(G,G*np.array([.86,1.02,1.12]),st(.45,.7,noise(90,5,3))*.6); out[g]=G[g]
    for dp in(1,0):
        q=(KM=='cloud')&np.isin(ID,[i for i in KIND if KIND[i].get('deep')==dp])
        if not q.any(): continue
        Q=lum(rgb); sl=np.clip(NX*SUN[0]+NY*SUN[1]+NZ*SUN[2],-1,1); lo,hi=np.percentile(Q[q],2),np.percentile(Q[q],97); t=np.clip((Q-lo)/(hi-lo),0,1)**.75; t=np.clip(.56*t+.42*(sl*.62+.38)-.05+.22*(noise(46,81,3)-.5)+.10*np.clip(U[...,1]*-1,-1,1),0,1.05)
        B_=ramp(t,(0,'5674cf'),(.18,'7f93e2'),(.34,'a9b0ee'),(.48,'d2c3ec'),(.61,'f6c6cc'),(.74,'ffd9b8'),(.88,'fff0d2'),(1.0,'fffdf3')); B_=mix(B_,np.broadcast_to(hx('74b9ec'),B_.shape),np.full(L.shape,.50*dp,'f4')); out[q]=B_[q]
    q=KM=='trail'; t=np.clip(L/.72,0,1); out[q]=ramp(t,(0,'5a4a7a'),(.45,'9a6a62'),(.8,'e6b36a'),(1,'ffe2a0'))[q]
    q=KM=='rock'; t=np.clip(L/np.percentile(L[q],97),0,1) if q.any() else L; dp=st(0,95,RD); R_=ramp(np.clip(t*(1.12-.55*dp)+.22*(noise(22,61,3,gx,gy*.45)-.5),0,1),(0,'33305f'),(.3,'574a86'),(.52,'93607a'),(.72,'cf8458'),(.88,'f0b36c'),(1,'ffe0a6')); out[q]=mix(R_,np.broadcast_to(hx('8fa3dc'),R_.shape),.55*st(.45,1.,dp))[q]
    q=KM=='leaf'
    
    for i in KIND:
        if KIND[i]['kind']!='leaf' or not (ID==i).any(): continue
        m=ID==i; lo,hi=np.percentile(L[m],4),np.percentile(L[m],96); yy=(gy-gy[m].min())/np.ptp(gy[m]); xx=(gx-gx[m].min())/np.ptp(gx[m]); t=np.clip((L-lo)/(hi-lo),0,1)**.8*.80+.34*np.clip(1.15-yy*.85-xx*.45,0,1)-.06
        R_=ramp(t,*CROWN.get(KIND[i].get('sp'),CROWN['round'])); out[m]=R_[m]
    q=~np.isin(KM,('sky','cloud','grass','trail','rock','leaf')); out[q]=plain(srgb,KM)[q]; q=KM=='puff'
    if q.any(): lo,hi=np.percentile(L[q],3),np.percentile(L[q],97); out[q]=ramp(np.clip((L-lo)/(hi-lo),0,1),*PUFF)[q]
    return np.clip(out,0,1).astype('f4')
U=np.stack([NX,NY*0.68-NZ*.73],-1); SUN=sun_dir()
RD=(nd.distance_transform_edt(KM!='grass') if (KM=='grass').any() else np.zeros((H,W))).astype('f4')/S
REF=ref(); AIR=np.isin(KM,('sky','cloud')); EDDY=[(x,y,r*1.25,-a*.031) for x,y,r,a in J['eddies']] if 'eddies' in J else ((-96,838,70,1.7),(-150,968,60,-1.6),(30,1010,46,1.5),(-176,760,50,1.3),(-36,905,34,-1.2),(-70,1046,44,1.4),(-8,770,34,1.2))
def curl():
    k=nd.distance_transform_edt(~AIR,return_distances=False,return_indices=True); base=cv2.GaussianBlur(REF[k[0],k[1]],(0,0),.6*S); x,y=gx.copy(),gy.copy()
    for cx,cy,r,a in EDDY: dx,dy=x-cx,(y-cy)*1.25; t=a*np.exp(-(dx*dx+dy*dy)/r**2*1.6); x,y=cx+dx*np.cos(t)-dy*np.sin(t),cy+(dx*np.sin(t)+dy*np.cos(t))/1.25
    return smear(cv2.remap(base,((x-gx[0,0])*S).astype('f4'),((y-gy[0,0])*S).astype('f4'),cv2.INTER_LINEAR,borderMode=cv2.BORDER_REFLECT),5,2.2*S)
q_=curl(); REF[AIR]=q_[AIR]; ID[AIR]=0; KM[AIR]='sky'; REF=np.ascontiguousarray(np.clip(REF,0,1).astype('f4')); cv2.imwrite(D+'/ref2.png',(REF[...,::-1]*255).astype('u1'))
# ---- which way the brush goes
sm=cv2.GaussianBlur(lum(REF),(0,0),1.1*S); ey,ex=np.gradient(sm); em=np.hypot(ex,ey)+1e-6; TX,TY=(-ey/em).astype('f4'),(ex/em).astype('f4')
DX,DY=FX.copy(),FY.copy()
sg_=np.where(TX*FX+TY*FY>=0,1,-1); k_=.45*np.clip(em*S*9,0,1); DX,DY=(FX*(1-k_)+TX*sg_*k_).astype('f4'),(FY*(1-k_)+TY*sg_*k_).astype('f4')
def way(mask,x,y): DX[mask]=np.broadcast_to(x,DX.shape)[mask]; DY[mask]=np.broadcast_to(y,DY.shape)[mask]
a=math.atan2(-WIND[1],WIND[0]); w_=noise(70,8,2); th=-a+(w_-.5)*2.6; g=np.isin(KM,('grass','trail')); near=st(16,0,nd.distance_transform_edt(land).astype('f4')/S); way(g,np.cos(th),np.sin(th))
r_=KM=='rock'; q=noise(30,9,3); way(r_,(q-.5)*1.5+.12,1.)
nl=np.hypot(U[...,0],U[...,1])+1e-5; sg=np.where(U[...,0]*0+(-U[...,1]*WIND[0]+U[...,0]*WIND[1])>0,1,-1); cl=KM=='cloud'; way(cl,(-U[...,1]/nl)*sg+FX*.30,(U[...,0]/nl)*sg+FY*.30); l_=KM=='leaf'; way(l_,(-U[...,1]/nl)*sg*.8+WIND[0]*.75,(U[...,0]/nl)*sg*.8+WIND[1]*.75)
o_=~np.isin(KM,('sky','cloud','grass','trail','rock','leaf')); way(o_,TX,TY)
m_=np.hypot(DX,DY)+1e-6; DX/=m_; DY/=m_
# ---- the canvas: a warm ground, then paint
rgb=np.ascontiguousarray(REF*.72+hx('b5744a')*.28).astype('f4'); rgb[AIR]=REF[AIR]; ht=np.zeros((H,W),'f4'); order=[0]+sorted(KIND,key=lambda i:KIND[i]['y']); RANK=np.zeros(len(KIND)+1,int); RANK[order]=np.arange(len(order)); total=0
samp=lambda im,x,y:im[np.clip(y,0,H-1).astype(int),np.clip(x,0,W-1).astype(int)]
WARM,COOL=hx('ffd27a'),hx('6a7ad8')
def coat(kinds,cover,r,ln,op=.96,thick=1.,dry=.5,bw=.55,spill=1.,taper=.5,jit=.05,two=.10,err=0,bend=1.,K=9,thr=None,lift=0,pick=None,ref=REF,flip=False):
    """One going over: strokes r wide and ln long (game px) over these kinds. err: only where the picture is still this far off."""
    global total; M_=np.isin(KM,kinds)
    if pick is not None: M_&=pick
    if err: d=np.abs(cv2.GaussianBlur(rgb,(0,0),max(.6,r*S*.35))-ref).sum(-1); M_&=d>err
    ys,xs=np.nonzero(M_); 
    if not len(ys): return
    n=int(len(ys)/(r*S*2*ln*S)*cover)+1; k=rng.integers(0,len(ys),n); x=xs[k]+rng.random(n); y=ys[k]+rng.random(n); gid=ID[ys[k],xs[k]]; R=r*S*rng.uniform(.7,1.25,n); Ls=ln*S*rng.uniform(.6,1.35,n); P=np.zeros((n,K,2),'f4'); px,py=x-0.,y-0.; half=Ls/(K-1); jx=rng.normal(0,.13,n)
    # start half a stroke back, so its middle is where it was asked for
    bx,by=px.copy(),py.copy()
    for j in range((K-1)//2): bx-=samp(DX,bx,by)*half; by-=samp(DY,bx,by)*half
    lx,ly=samp(DX,bx,by),samp(DY,bx,by); c0=samp(ref,x,y); alive=np.ones(n,bool)
    for j in range(K):
        P[:,j,0],P[:,j,1]=bx,by; ux,uy=samp(DX,bx,by),samp(DY,bx,by); s_=np.where(ux*lx+uy*ly<0,-1,1); ux=lx*(1-bend)+ux*s_*bend; uy=ly*(1-bend)+uy*s_*bend; q=np.hypot(ux,uy)+1e-6; ux/=q; uy/=q; vx,vy=ux-uy*jx*.35,uy+ux*jx*.35
        if thr is not None: alive&=~((np.abs(samp(ref,bx+vx*half,by+vy*half)-c0).sum(-1)>thr)&(samp(ID,bx+vx*half,by+vy*half)==gid)&(j>=(K-1)//2))
        bx=np.where(alive,bx+vx*half,bx); by=np.where(alive,by+vy*half,by); lx,ly=ux,uy
    A=c0+rng.normal(0,jit,(n,1))+rng.normal(0,jit*.55,(n,3))+lift; t=rng.random(n)[:,None]; tgt=np.where(t<.5,WARM,COOL); Bc=A*(1-two)+tgt*two+rng.normal(0,jit,(n,1)); off=c0-samp(ref,x+rng.normal(0,3*r*S,n),y+rng.normal(0,3*r*S,n)); Bc-=np.clip(off,-.18,.18)*.6
    par=np.stack([R,np.full(n,op),np.full(n,thick*S*.20)*rng.uniform(.6,1.3,n)*min(1.6,r**.5*.6),np.full(n,dry)*rng.uniform(.5,1.3,n),np.full(n,max(1.15,bw*S)),np.full(n,spill*S*.5),np.full(n,taper),rng.integers(1,1<<20,n)],1).astype('f4')
    o=np.argsort(RANK[gid],kind='stable') if len(kinds)>1 or len(np.unique(gid))>1 else np.arange(n); A,Bc=np.clip(A,0,1),np.clip(Bc,0,1); put(P[o],gid[o],A[o],Bc[o],par[o])
def put(P,g,A,B,par):
    global total; f=lambda a,t='f4':np.ascontiguousarray(a,dtype=t); P,A,B,par,g=f(P),f(A),f(B),f(par),f(g,'i4'); ptr=lambda a:a.ctypes.data_as(ctypes.c_void_p); C.lay(W,H,ptr(rgb),ptr(ht),ptr(ID),len(P),P.shape[1],ptr(P),ptr(g),ptr(A),ptr(B),ptr(par)); total+=len(P)
def scene():
    sk=('sky',); L=lum(REF)
    coat(sk,3.4,8.5,64,thick=1.2,dry=.2,bw=.9,taper=.4,jit=.03,K=17,thr=.6,two=.06); coat(sk,2.8,5.2,48,thick=1.8,dry=.5,bw=.75,jit=.04,K=17,thr=.46,two=.10); coat(sk,2.0,3.2,36,thick=2.3,dry=.7,bw=.6,jit=.05,K=15,thr=.36,two=.12); coat(sk,1.6,2.8,26,thick=3.4,dry=.6,jit=.02,K=13,pick=L>.90,lift=.03,two=.03,thr=.3)
    coat(('rock',),4,6,22,thick=1.5,dry=.3,bend=.6,jit=.05,two=.16); coat(('rock',),2.6,3.4,15,thick=2.2,dry=.6,jit=.06,two=.2,bend=.6)
    gr=('grass','trail'); coat(gr,3.4,5.5,30,thick=1.,dry=.3,jit=.035); coat(gr,3.0,3.0,20,thick=1.4,dry=.6,jit=.05,two=.14); coat(gr,2.2,1.6,13,thick=1.9,dry=.7,jit=.06,two=.16)
    fringe(); flowers(); birds()
    for i in order:
        k=KIND[i]['kind'] if i else 'sky'
        if k in('sky','cloud','rock','grass','trail'): continue
        me=ID==i
        if not me.any(): continue
        if k=='leaf': coat((k,),4,5.2,11,thick=1.2,dry=.2,bend=.5,jit=.04,pick=me,spill=2.); coat((k,),3.2,3.2,8.5,thick=2.0,dry=.4,bend=.5,jit=.06,two=.15,pick=me,spill=2.6); coat((k,),1.7,2.0,6,thick=2.8,dry=.5,jit=.06,two=.18,pick=me,spill=3.,lift=.02)
        elif k in('string',): coat((k,),14,.8,12,thick=1.6,dry=.2,pick=me,spill=0,jit=.02,two=.03,taper=.1)
        elif k in('person','pal'): coat((k,),6,2.6,7,thick=.9,dry=.1,pick=me,spill=.5,jit=.02,two=.07,thr=.28); coat((k,),7,1.3,4.6,thick=1.3,dry=.25,pick=me,spill=.4,jit=.035,two=.10,thr=.22); coat((k,),7,.62,2.6,thick=1.2,dry=.2,bw=.3,pick=me,spill=.15,jit=.02,two=.05,thr=.16,err=.16)
        elif k in('eye','mouth'): coat((k,),14,.8,1.6,thick=1.4,dry=0,pick=me,spill=.1,jit=.01,two=.02)
        else: coat((k,),5,2.8,12,thick=1.2,dry=.2,pick=me,spill=.7,jit=.03,thr=.3); coat((k,),5,1.4,8,thick=1.7,dry=.45,pick=me,spill=.6,jit=.05,two=.14,thr=.25); coat((k,),4,.8,4.5,thick=1.6,dry=.4,pick=me,spill=.3,jit=.03,thr=.2,err=.2)
def flowers():
    """Small thick dabs in the grass, in drifts: a dark one under, petals, a light touch on top."""
    g=(KM=='grass'); d=noise(38,31,3); ys,xs=np.nonzero(g&(d>.60)); n=int(g.sum()/S/S*.0062); k=rng.integers(0,len(ys),n); sp=noise(110,33,2)[ys[k],xs[k]]; pal_=[('f0452e','ff9a62','8a2348'),('fff4e2','ffffff','7c86c8'),('a47bea','dccbff','4a3a94'),('ffc72e','fff0a0','b8702a')]; which=np.clip(((sp-.3)/.4*4).astype(int)+rng.integers(-1,2,n)*(rng.random(n)<.25),0,3); sz=rng.uniform(.6,1.25,n); X=xs[k].astype(float); Y=ys[k].astype(float); gi=[i for i in KIND if KIND[i]['kind']=='grass'][0]; Pp=[];A=[];B=[];R=[]
    for q in np.argsort(Y):
        c=[hx(z) for z in pal_[which[q]]]; b=rng.random()*6.28
        for r_,(dx,dy),l,c1,c2 in [(1.3,(.5,.9),1.5,c[2],hx('2f6a4a'))]+[(1.15,(math.cos(b+a)*1.05,math.sin(b+a)*.8),1.5,c[0]*rng.uniform(.88,1.05),c[1]) for a in(0,2.1,4.2)]+[(.6,(-.4,-.5),1.,c[1],c[1])]:
            a=rng.random()*6.28; cx,cy=X[q]+dx*sz[q]*S,Y[q]+dy*sz[q]*S; h=l*sz[q]*S; Pp.append([(cx+math.cos(a)*h*t,cy+math.sin(a)*h*t) for t in(-1,-.5,0,.5,1)]); A.append(c1); B.append(c2); R.append(r_*sz[q]*S)
    m=len(R); put(np.array(Pp),np.full(m,gi),np.array(A),np.array(B),np.stack([np.array(R),np.full(m,1.),np.full(m,.42*S),np.full(m,.1),np.full(m,max(1.2,.4*S)),np.full(m,.5*S),np.full(m,.35),rng.integers(1,1<<20,m)],1))
def birds():
    """White birds far down over the cloud: the one thing that says how high this is."""
    sk=[]; A=[]; R=[]
    for x,y,k,a in ((-108,872,1.,.2),(-88,862,.85,-.1),(-122,888,.7,.3),(-116,968,.75,0),(-100,955,.6,.2),(-26,905,.6,-.2)):
        for sd in(-1,1): q=[(x+sd*t*8*k*math.cos(a*sd+.2),y-math.sin(t*2.6)*3.6*k+t*sd*a*5) for t in np.linspace(0,1,9)]; sk.append(q); A.append(hx('fffdf4')); R.append(1.5*k)
    P=(np.array(sk)-[gx[0,0],gy[0,0]])*S; n=len(P); U_=P+np.array([5*S,9*S]); f=lambda P,a,b,th:put(P,np.zeros(n),np.array([a]*n),np.array([b]*n),np.stack([np.array(R)*S,np.full(n,.95),np.full(n,th*S),np.full(n,.2),np.full(n,1.4),np.zeros(n)+.01,np.full(n,.85),rng.integers(1,1<<20,n)],1)); f(P,hx('fffdf4'),hx('ffffff'),.9)
def fringe():
    e=(KM=='grass')&nd.binary_dilation(KM=='rock',iterations=max(1,int(S))); ys,xs=np.nonzero(e); n=int(len(ys)/S/S*3); k=rng.integers(0,len(ys),n); l=rng.uniform(4,11,n)*S; b=rng.normal(.1,.35,n); P=np.stack([np.stack([xs[k]+b*l*t,ys[k]+l*(t-.3)],-1) for t in np.linspace(0,1,6)],1); c=REF[ys[k],xs[k]]*rng.uniform(.62,1.02,n)[:,None]
    keep=ID.copy(); i=[i for i in KIND if KIND[i]['kind']=='rock'][0]; g=[i for i in KIND if KIND[i]['kind']=='grass'][0]; ID[ID==g]=i; put(P,np.full(n,i),c,c*.8+hx('f3e27a')*.2,np.stack([rng.uniform(.8,1.7,n)*S,np.full(n,.97),np.full(n,.45*S),np.full(n,.4),np.full(n,1.6),np.zeros(n),np.full(n,.8),rng.integers(1,1<<20,n)],1)); ID[:]=keep
def light():
    """The paint stands up off the canvas; the room's light is up and to the left."""
    h=cv2.GaussianBlur(ht,(0,0),.55); y,x=np.gradient(h); k=.62; nx,ny=-x*k,-y*k; q=1/np.sqrt(nx*nx+ny*ny+1); l=np.array([-.48,-.56,.68]); l/=np.linalg.norm(l); d=(nx*l[0]+ny*l[1]+l[2])*q; hv=l+np.array([0,0,1]); hv/=np.linalg.norm(hv); s_=np.clip((nx*hv[0]+ny*hv[1]+hv[2])*q,0,1)**70; base=hv[2]**70
    o=rgb*(1+.62*(d-l[2]))[...,None]; o=o+np.clip(s_-base,0,1)[...,None]*.13*np.array([1,.97,.9]); return np.clip(o,0,1)
if __name__=='__main__': scene(); img=light(); cv2.imwrite(D+'/'+NAME,(img[...,::-1]*255+.5).astype('u1')); print('strokes',total,'secs',round(time.time()-T0,1))
