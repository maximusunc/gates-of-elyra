import numpy as np,cv2,sys
src,dst=sys.argv[1:3]
im=cv2.imread(src).astype('f')/255; H,W=im.shape[:2]; rng=np.random.default_rng(5)
# brushes: bristle streaks along x, rounded ends; one height, one mask
def brush(L,w,seed):
    r=np.random.default_rng(seed); y,x=np.mgrid[-w:w+1,-L:L+1].astype('f'); b=cv2.GaussianBlur(r.normal(size=(2*w+1,1)).astype('f'),(1,3),0)[:,:1]
    end=L-w*.8+cv2.GaussianBlur(r.normal(size=(2*w+1,1)).astype('f'),(1,3),0)*w*.5; m=np.clip((end-np.abs(x))/(w*.35+1),0,1)*np.clip((w-np.abs(y))/1.2,0,1)
    hgt=(.6+.5*b)*(1-.35*(x/L))+.35*(np.abs(y)/w)**3; return m,hgt
can=cv2.GaussianBlur(im,(0,0),30)*.75; ht=np.zeros((H,W),'f')
def layer(R,L,step,thr,al,jit):
    global can,ht
    ref=cv2.bilateralFilter(im,0,.12,R*.55) if R<9 else cv2.GaussianBlur(im,(0,0),R*.45); g=cv2.cvtColor(cv2.GaussianBlur(im,(0,0),max(1.2,R*.35)),cv2.COLOR_BGR2GRAY)
    gx,gy=cv2.Sobel(g,cv2.CV_32F,1,0),cv2.Sobel(g,cv2.CV_32F,0,1); s=max(2.,R*.8); J=[cv2.GaussianBlur(q,(0,0),s) for q in(gx*gx,gx*gy,gy*gy)]
    th=.5*np.arctan2(2*J[1],J[0]-J[2])+np.pi/2; coh=np.sqrt((J[0]-J[2])**2+4*J[1]**2)/(J[0]+J[2]+1e-6); st=np.sqrt(J[0]+J[2])
    ys,xs=np.meshgrid(np.arange(0,H,step),np.arange(0,W,step),indexing='ij'); p=np.stack([ys.ravel(),xs.ravel()],1)+rng.uniform(-step/2,step/2,(ys.size,2)); p[:,0]=p[:,0].clip(0,H-1); p[:,1]=p[:,1].clip(0,W-1); rng.shuffle(p)
    err=cv2.GaussianBlur(np.abs(can-ref).mean(-1),(0,0),max(1,R*.4)); NB=48; B={}
    for k in range(3):
        m,h=brush(L,R,k*7+R)
        for a in range(NB):
            A=a*np.pi/NB; n=int(L+R)+2; M=cv2.getRotationMatrix2D((L,R),-np.degrees(A),1); M[:,2]+=(n-L,n-R); B[k,a]=[cv2.warpAffine(q,M,(2*n+1,2*n+1)) for q in(m,h)]+[n]
    cnt=0
    for y,x in p.astype(int):
        if err[y,x]<thr: continue
        a=th[y,x] if coh[y,x]>.25 and st[y,x]>.01 else .25*np.sin(x*.006)+.35*np.cos(y*.011); a+=rng.normal()*.12
        m,h,n=B[rng.integers(3),int(round((a%np.pi)/np.pi*NB))%NB]; y0,y1,x0,x1=max(0,y-n),min(H,y+n+1),max(0,x-n),min(W,x+n+1); q=m[y0-y+n:y1-y+n,x0-x+n:x1-x+n]*al; hh=h[y0-y+n:y1-y+n,x0-x+n:x1-x+n]
        c=ref[y,x]*(1+rng.normal()*jit)+rng.normal(size=3)*jit*.35; v=can[y0:y1,x0:x1]; v+= (c-v)*q[...,None]; w=ht[y0:y1,x0:x1]; w+=(hh*R**.5-w)*q; cnt+=1
    print(R,cnt,flush=True)
layer(20,70,15,-1,.95,.07); layer(10,38,8,.012,.92,.06); layer(5,19,4,.018,.9,.045); layer(3,10,3,.028,.9,.03); layer(2,6,2,.040,.92,.015)
gy,gx=np.gradient(cv2.GaussianBlur(ht,(0,0),.7)); l=(-gx*.6-gy*.8); l=np.clip(l,-1.2,1.2)
out=can*(1+.13*l[...,None])+.05*np.clip(l,0,1)[...,None]*can.max(-1,keepdims=True)
out=np.clip(out,0,1); g=out.mean(-1,keepdims=True); out=np.clip(g+(out-g)*1.12,0,1); cv2.imwrite(dst,(out*255).astype('u1'))
