"""What the game paints Loftreach from: pack.py <what> <baked dir> <out dir> [name]. The game lays the strokes itself (assets/oil_*.gdshader); these are its
paints, its brushes and the soft picture under them.
  brushes  brushes.png: 16 single strokes, each told by what it's loaded with, where it covers and how it stands up (mix, cover, lean along, lean across)
           under.png: a square of grass strokes that repeats, every dot of it knowing the middle of the stroke it belongs to (x, y, tone, light): one picture
             makes a whole painted floor, whatever colours it is given
           way.png: which way the grass is brushed;  gusts.png: the gusts that run over it
  ground   ground.png: the islands' colours before they are paint; how solid in alpha (1 grass or path, 0.6 rock). edge.json: the grass hanging over, the flowers
  sky      sky.png: the cloud sea, painted, repeating;  skyc.png: its colours before they are paint;  flow.png: which way it streams
  thing    <name>.png, painted, with its own edge; and for a tree the strokes of its leaves that move (<name>.json)"""
import sys,os,json,math,shutil,tempfile; import numpy as np,cv2
WHAT,SRC,OUT=sys.argv[1:4]; WHO=sys.argv[4] if len(sys.argv)>4 else 'ref'; os.makedirs(OUT,exist_ok=True)
tmp=tempfile.mkdtemp()
for e in('.exr','.json'): os.symlink(os.path.abspath('%s/%s%s'%(SRC,WHO,e)),tmp+'/ref'+e)
sys.argv=[sys.argv[0],tmp]; import paint as Q; from paint import *
u8=lambda a:(np.clip(a,0,1)*255+.5).astype('u1')
def save(n,a): cv2.imwrite(OUT+'/'+n,u8(a[...,[2,1,0]+([3] if a.shape[-1]==4 else [])]) if a.ndim==3 else u8(a))
def lay(W,H,rgb,ht,idm,P,g,A,B,par):
    f=lambda a,t='f4':np.ascontiguousarray(a,dtype=t); P,A,B,par,g=f(P),f(A),f(B),f(par),f(g,'i4'); p=lambda a:a.ctypes.data_as(ctypes.c_void_p); C.lay(W,H,p(rgb),p(ht),p(idm),len(P),P.shape[1],p(P),p(g),p(A),p(B),p(par))
def relief(ht):
    h=cv2.GaussianBlur(ht,(0,0),.55); y,x=np.gradient(h); k=.62; nx,ny=-x*k,-y*k; q=1/np.sqrt(nx*nx+ny*ny+1); return nx*q,ny*q,q
LAMP=np.array([-.48,-.56,.68]); LAMP/=np.linalg.norm(LAMP)
def periodic(n,sig,seed,lo=5,hi=95):
    G=nd.gaussian_filter(np.random.default_rng(seed).random((n,n)),sig,mode='wrap'); a,b=np.percentile(G,lo),np.percentile(G,hi); return (G-a)/(b-a)
def params(n,r,R,op,thick,dry,bw,taper): return np.stack([R,np.full(n,op),np.full(n,thick)*r.uniform(.7,1.3,n),np.full(n,dry)*r.uniform(.6,1.3,n),np.full(n,bw),np.full(n,0.),np.full(n,taper),r.integers(1,1<<20,n)],1)
if WHAT=='brushes':
    r=np.random.default_rng(4); ROWS,w,h=16,192,40; A=np.zeros((ROWS*h,w,4),'f4')
    for k in range(ROWS):
        W_,H_=w*2,h*2; fine=k>=8; P=np.stack([np.linspace(4,W_-4,9),H_/2+np.r_[0,np.cumsum(r.normal(0,.9,8))]*.5],-1)[None]; i0=np.zeros((H_,W_),'i4'); res=[]
        for bg in(0.,1.):
            rgb_=np.full((H_,W_,3),bg,'f4'); ht_=np.zeros((H_,W_),'f4'); rr=np.random.default_rng(100+k); par=params(1,rr,np.array([H_/2-3.]),1.,7.,(.75 if k%2 else .45) if not fine else (.55 if k%2 else .3),(4.2 if fine else 3.4),.45 if not fine else .6); lay(W_,H_,rgb_,ht_,i0,P,[0],np.zeros((1,3)),np.ones((1,3)),par); res.append(rgb_[...,0])
        a=np.clip(1-(res[1]-res[0]),0,1); m=res[0]/np.maximum(a,.02); nx,ny,_=relief(ht_); im=np.stack([np.clip(m,0,1),a,.5+nx*.5,.5+ny*.5],-1); A[k*h:(k+1)*h]=cv2.resize(im.astype('f4'),(w,h),interpolation=cv2.INTER_AREA)
    save('brushes.png',A)
    # flowers: a dark touch under, three petals, a light one on top; a row for each of the four kinds
    cs,s3=30,3.; F_=np.zeros((4*cs,8*cs,4),'f4'); pal_=[('f0452e','ff9a62','8a2348'),('fff4e2','ffffff','7c86c8'),('a47bea','dccbff','4a3a94'),('ffc72e','fff0a0','b8702a')]
    for sp in range(4):
        for k in range(8):
            c=[hx(z) for z in pal_[sp]]; b=r.random()*6.28; L=[]; bri=r.uniform(.88,1.05,3)
            for r_,(dx,dy),l,c1,c2 in [(1.3,(.5,.9),1.5,c[2],hx('2f6a4a'))]+[(1.2,(math.cos(b+a)*1.1,math.sin(b+a)*.85),1.55,c[0]*bri[i],c[1]) for i,a in enumerate((0,2.1,4.2))]+[(.65,(-.4,-.5),1.,c[1],c[1])]:
                a=r.random()*6.28; L.append(([(cs/2*2+(dx*1.15+math.cos(a)*l*1.15*t)*s3*2,cs*.60*2+(dy*1.15+math.sin(a)*l*1.15*t)*s3*2) for t in(-1,-.5,0,.5,1)],c1,c2,r_*1.15*s3*2))
            res=[]
            for bg in(0.,1.):
                rgb_=np.full((cs*2,cs*2,3),bg,'f4'); ht_=np.zeros((cs*2,cs*2),'f4'); m=len(L); lay(cs*2,cs*2,rgb_,ht_,np.zeros((cs*2,cs*2),'i4'),np.array([q[0] for q in L]),np.zeros(m),np.array([q[1] for q in L]),np.array([q[2] for q in L]),np.stack([np.array([q[3] for q in L]),np.full(m,1.),np.full(m,2.2),np.full(m,.1),np.full(m,2.4),np.zeros(m),np.full(m,.35),np.arange(m)+k*9+sp*100+1],1)); res.append(rgb_)
            a=np.clip(1-(res[1]-res[0]).mean(-1),0,1); nx,ny,nz=relief(ht_); q=res[0]/np.maximum(a,.02)[...,None]*(1+.62*(nx*LAMP[0]+ny*LAMP[1]+nz*LAMP[2]-LAMP[2]))[...,None]; i=nd.distance_transform_edt(a<.1,return_distances=False,return_indices=True); q=q[i[0],i[1]]; F_[sp*cs:(sp+1)*cs,k*cs:(k+1)*cs]=cv2.resize(np.dstack([q,a]).astype('f4'),(cs,cs),interpolation=cv2.INTER_AREA)
    save('flowers.png',F_)
    T=512; way_=np.clip(periodic(128,5.5,8),0,1); save('way.png',way_); g=periodic(64,1.6,77,0,100); save('gusts.png',g)
    s_=2.5; n_=int(T*s_); pad=90; N=n_+2*pad; wb=cv2.resize(np.tile(way_,(3,3)).astype('f4'),None,fx=n_/128,fy=n_/128,interpolation=cv2.INTER_CUBIC)[n_-pad:2*n_+pad,n_-pad:2*n_+pad]; th_=-math.atan2(.36,.93)+(wb-.5)*1.5; top=np.full((N,N),-1,'i4'); rgb_=np.full((N,N,3),.5,'f4'); ht_=np.zeros((N,N),'f4'); i0=np.zeros((N,N),'i4'); cen=[]; C.note_top.argtypes=[ctypes.c_void_p,ctypes.c_int]
    for cover,R,L,thick,dry,jit,two in((3.4,5.5,30,1.,.3,.035,.10),(3.0,3.0,20,1.4,.6,.05,.14),(1.0,1.7,13,1.9,.6,.06,.16)):
        n=int(T*T/(4*R*L)*cover); c=r.uniform(0,n_,(n,2)); Rs=R*s_*r.uniform(.7,1.25,n); Ls=L*s_*r.uniform(.6,1.35,n); K=9; P=np.zeros((n,K,2),'f4'); P[:,4]=c; W=H=N; tc=.5+r.normal(0,jit,n)*2.4; td=tc+np.where(r.random(n)<.5,1,-1)*two*1.1; sd=params(n,r,Rs,.96,thick*s_*.2,dry,max(1.2,.55*s_),.5)
        for sg in(-1,1):
            q=c.copy()
            for j in range(1,5): a=th_[np.clip(q[:,1]+pad,0,N-1).astype(int),np.clip(q[:,0]+pad,0,N-1).astype(int)]; q=q+sg*np.c_[np.cos(a),np.sin(a)]*(Ls/8)[:,None]; P[:,4+sg*j]=q
        off=[(a,b) for a in(-n_,0,n_) for b in(-n_,0,n_)]; PP=np.stack([P+np.array(o)+pad for o in off],1).reshape(-1,K,2); cc=np.stack([c+np.array(o)+pad for o in off],1).reshape(-1,2); rep=lambda a:np.repeat(a,9,0); ok=((PP.min(1)<N+40)&(PP.max(1)>-40)).all(1); C.note_top(top.ctypes.data_as(ctypes.c_void_p),len(cen)); cen=np.concatenate([cen,cc[ok]]) if len(cen) else cc[ok]; o3=lambda a:np.repeat(a[:,None],3,1)
        lay(N,N,rgb_,ht_,i0,PP[ok],np.zeros(ok.sum()),o3(rep(tc)[ok]),o3(rep(td)[ok]),rep(sd)[ok])
    C.note_top(None,0); X,Y=np.meshgrid(np.arange(N),np.arange(N)); ct=np.where((top<0)[...,None],np.stack([X,Y],-1),cen[np.maximum(top,0)]); nx,ny,nz=relief(ht_); li=1+.62*((nx*LAMP[0]+ny*LAMP[1]+nz*LAMP[2])-LAMP[2]); o=np.stack([(ct[...,0]-X)/s_/64+.5,(ct[...,1]-Y)/s_/64+.5,rgb_[...,0],li*.5],-1)[pad:pad+n_,pad:pad+n_]; save('under.png',o); print('under',o.shape,'strokes',len(cen),'far',np.abs(o[...,:2]-.5).max())
elif WHAT=='ground':
    a=np.where(np.isin(KM,('grass','trail')),1.,np.where(KM=='rock',.6,0.)); k=nd.distance_transform_edt(a==0,return_distances=False,return_indices=True); c=cv2.bilateralFilter(REF[k[0],k[1]],-1,.08,1.6*S); save('ground.png',np.dstack([c,a])); x0,y0=float(gx[0,0]),float(gy[0,0]); o=dict(rect=[x0,y0,W/S,H/S])
    rec=[]; put_=Q.put; Q.put=lambda *a:rec.append([np.array(x) for x in a]); fringe(); P,_,A,B,par=rec.pop(); keep=np.random.default_rng(2).random(len(P))<.75; P=P[keep]/S+[x0,y0]; A=A[keep]; R=par[keep,0]/S
    o['fringe']=[[round(float(v),3) for v in(*p[0],*(p[-1]-p[0]),q,*a)] for p,a,q in zip(P,A,R)]
    g=KM=='grass'; d=noise(38,31,3); ys,xs=np.nonzero(g&(d>.60)); n=int(g.sum()/S/S*.0062); r=np.random.default_rng(9); k=r.integers(0,len(ys),n); sp=noise(110,33,2)[ys[k],xs[k]]; w=np.clip(((sp-.3)/.4*4).astype(int)+r.integers(-1,2,n)*(r.random(n)<.25),0,3)
    o['flowers']=sorted([[round(float(xs[i]/S+x0),1),round(float(ys[i]/S+y0),1),int(w[j]),round(float(r.uniform(.6,1.25)),2)] for j,i in enumerate(k)],key=lambda f:f[1]); json.dump(o,open(OUT+'/edge.json','w')); print('fringe',len(o['fringe']),'flowers',n,o['rect'])
elif WHAT=='sky':
    T=(1024,576); tw,th_=int(T[0]*S),int(T[1]*S); bx,by=int(190*S),int(110*S)
    def fold(a):
        o=a[:th_+by,:tw+bx].astype('f4').copy(); x=st(0,1,np.arange(bx)/bx).astype('f4').reshape(1,-1,*[1]*(a.ndim-2)); o[:,:bx]=o[:,:bx]*x+o[:,tw:tw+bx]*(1-x); y=st(0,1,np.arange(by)/by).astype('f4').reshape(-1,1,*[1]*(a.ndim-2)); o[:by]=o[:by]*y+o[th_:th_+by]*(1-y); return o[:th_,:tw]
    ref_=np.clip(fold(REF),0,1); fx,fy=fold(DX),fold(DY); m=np.hypot(fx,fy)+1e-6; fx/=m; fy/=m; flow=np.stack([fx,fy],-1); pad=int(70*S); w=lambda a:np.pad(a,((pad,pad),(pad,pad))+((0,0),)*(a.ndim-2),mode='wrap')
    Q.W,Q.H=tw+2*pad,th_+2*pad; Q.REF=np.ascontiguousarray(w(ref_)); Q.DX,Q.DY=w(fx),w(fy); Q.ID=np.zeros((Q.H,Q.W),'i4'); Q.KM=np.full((Q.H,Q.W),'sky'); Q.rgb=Q.REF.copy(); Q.ht=np.zeros((Q.H,Q.W),'f4'); put_=Q.put
    def wrapped(P,g,A,B,par):
        c=P[:,P.shape[1]//2]; q=(c[:,0]>=pad)&(c[:,0]<pad+tw)&(c[:,1]>=pad)&(c[:,1]<pad+th_); off=np.array([(a,b) for a in(-tw,0,tw) for b in(-th_,0,th_)],'f4'); PP=(P[q][:,None]+off[None,:,None]).reshape(-1,P.shape[1],2); rep=lambda a:np.repeat(np.asarray(a)[q],9,0); ok=((PP.min(1)<[Q.W+20,Q.H+20])&(PP.max(1)>-20)).all(1); put_(PP[ok],rep(g)[ok],rep(A)[ok],rep(B)[ok],rep(par)[ok])
    Q.put=wrapped; coat(('sky',),4.,8.5,64,thick=1.1,dry=.2,bw=.9,taper=.4,jit=.03,K=17,thr=.6,two=.06,ref=Q.REF); coat(('sky',),3.,5.2,44,thick=1.4,dry=.4,bw=.75,jit=.035,K=17,thr=.46,two=.08,ref=Q.REF); coat(('sky',),2.4,3.2,26,thick=1.8,dry=.5,bw=.7,jit=.04,K=13,two=.08,thr=.4,ref=Q.REF); im=Q.light()[pad:pad+th_,pad:pad+tw]
    save('sky.png',im); save('skyc.png',cv2.resize(cv2.GaussianBlur(np.tile(ref_,(3,3,1)),(0,0),.8*S)[th_:2*th_,tw:2*tw],(512,288),interpolation=cv2.INTER_AREA)); f=cv2.resize(flow,(256,144),interpolation=cv2.INTER_AREA); save('flow.png',np.dstack([f*.5+.5,np.zeros(f.shape[:2])])); print('sky',im.shape)
else:
    F=json.load(open(SRC+'/things.json'))[WHO]['foot']; x0,y0=float(gx[0,0]),float(gy[0,0]); solid_=ID>0; res=[]; inner=nd.binary_erosion(solid_,iterations=2)
    def paint_it():
        for i in order[1:]:
            k=KIND[i]['kind']; me=ID==i
            if not me.any(): continue
            if k=='leaf': coat((k,),4,5.2,11,thick=1.2,dry=.2,bend=.5,jit=.04,pick=me,spill=2.); coat((k,),3.2,3.2,8.5,thick=2.0,dry=.4,bend=.5,jit=.06,two=.15,pick=me,spill=2.6); coat((k,),1.7,2.0,6,thick=2.8,dry=.5,jit=.06,two=.18,pick=me,spill=3.,lift=.02)
            else: coat((k,),6,2.6,12,thick=1.2,dry=.1,pick=me,spill=.7,jit=.03,thr=.3); coat((k,),5,1.4,8,thick=1.7,dry=.45,pick=me,spill=.6,jit=.05,two=.14,thr=.25); coat((k,),4,.8,4.5,thick=1.6,dry=.4,pick=me,spill=.3,jit=.03,thr=.2,err=.2)
    for bg in(0.,1.): Q.rng=np.random.default_rng(3); Q.rgb[:]=bg; Q.rgb[inner]=REF[inner]; Q.ht[:]=0; paint_it(); res.append(Q.rgb.copy())
    e_=None
    a=np.clip(1-(res[1]-res[0]).mean(-1),0,1); a=st(.04,.9,a); Q.rgb[:]=np.clip(res[0]/np.maximum(a,.05)[...,None],0,1); im=Q.light(); b=np.nonzero(a>.02); m=3; y1,y2,x1,x2=max(0,b[0].min()-m),b[0].max()+m,max(0,b[1].min()-m),b[1].max()+m; foot=[(F[0]-x0)*S-x1,(F[1]-y0)*S-y1]; k=nd.distance_transform_edt(a<.05,return_distances=False,return_indices=True); im=im[k[0],k[1]]; save(WHO+'.png',np.dstack([im,a])[y1:y2,x1:x2]); o=dict(foot=[round(v,1) for v in foot],size=[int(x2-x1),int(y2-y1)])
    if any(KIND[i]['kind']=='leaf' for i in KIND):
        rec=[]; Q.put=lambda *a:rec.append([np.array(x) for x in a]); me=KM=='leaf'; Q.rng=np.random.default_rng(6); coat(('leaf',),2.4,3.4,9,thick=2.0,dry=.4,bend=.5,jit=.06,two=.15,pick=me); coat(('leaf',),1.3,2.1,6.5,thick=2.8,dry=.5,jit=.06,two=.18,pick=me,lift=.02)
        o['leaves']=[[round(float(v),3) for v in(*((p[len(p)//2]/S)+[x0-F[0],y0-F[1]]),*((p[-1]-p[0])/S),q[0]/S,*a)] for r_ in rec for p,a,q in zip(r_[0],r_[2],r_[4])]
    json.dump(o,open(OUT+'/'+WHO+'.json','w')); print(WHO,o['size'],o['foot'],len(o.get('leaves',[])))
shutil.rmtree(tmp)
