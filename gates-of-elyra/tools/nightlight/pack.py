"""Packs what pieces.py drew into the pictures the game uses: pack.py <pieces dir>
plants.png: red, how it's made (evenly lit); green, its own light (the root of an eighth of it), with the haze round it; blue, how solid it is.
things.png and things_glow.png: what keeps its own colours (a mushroom, a bell-lamp, the creatures), the same three. ground.png: moss (red), the way people
walk (green), ripples (blue). data/nh_glow.json says where each one is and where its foot goes."""
import sys, os, json, numpy as np, cv2, OpenEXR
from pieces_list import KINDS, LOW
P=sys.argv[1]; G=os.path.join(os.path.dirname(os.path.abspath(__file__)),'../../'); ART=G+'assets/sprites/glow/'; os.makedirs(ART,exist_ok=True); f32=np.float32
def exr(p):
    with OpenEXR.File(f'{P}/{p}.exr',separate_channels=True) as f: c=f.channels(); return np.stack([c['ViewLayer.Combined.'+k].pixels for k in 'RGBA'],-1).astype(f32)
def facing(n):
    """Which way each bit of it faces, as it's seen: right, up (0..1 each, .5 straight at us)."""
    with OpenEXR.File(f'{P}/{n}_soft.exr',separate_channels=True) as f: c={k:v for p in f.parts for k,v in p.channels.items()}; q=np.stack([c['ViewLayer.Normal.'+k].pixels for k in 'XYZ'],-1).astype(f32)
    q=q@CAM; return cv2.GaussianBlur(q/np.maximum(np.linalg.norm(q,axis=-1,keepdims=True),.2),(0,0),.6)
CAM=np.load(P+'/cam.npy').astype(f32)
luma=lambda a:a.mean(-1); root=lambda g:np.sqrt(np.clip(g/8,0,1))
def light(g,d):
    """Its light: the faint parts fainter still, the colour kept, and a little haze round what's bright."""
    L=g.mean(-1,keepdims=True); g=np.maximum(L+(g-L)*1.35,0)*np.minimum(1,(L/.16+1e-6)**.55); hot=np.minimum(g,4)
    for s,a in ((.55,.10),(2.4,.07),(5.,.035)): g=g+a*cv2.GaussianBlur(hot,(0,0),s*d)
    return g
def cut(n):
    """[how it's made, light, how solid], cut to what there is of it, and where its foot is in that."""
    k=n.split('_')[0]; wide,den,_=KINDS[k]; a,g=exr(n+'_soft'),light(exr(n+'_glow')[...,:3],den); h,w=a.shape[:2]; al=np.clip(a[...,3],0,1); m=(al>.02)|(g.max(-1)>.012); ys,xs=np.where(m); y0,y1,x0,x1=ys.min(),ys.max()+1,xs.min(),xs.max()+1
    fx,fy=w/2,h*(1-LOW.get(k,.14)); q=np.s_[y0:y1,x0:x1]; return a[...,:3][q],g[q],al[q],(fx-x0,fy-y0),den,facing(n+'')[q]
def shelves(items,W):
    x=y=row=0; at={}
    for n,(h,w) in sorted(items.items(),key=lambda v:-v[1][0]):
        if x+w+4>W: x,y,row=0,y+row,0
        at[n]=(x+2,y+2); x+=w+4; row=max(row,h+4)
    return at,y+row
names=lambda ks:[f'{k}_{i}' for k in ks for i in range(KINDS[k][2])]
index={}
def atlas(ks,W,put):
    C={n:cut(n) for n in names(ks)}; at,H=shelves({n:c[2].shape for n,c in C.items()},W); H=(H+3)//4*4; out={}
    for n,c in C.items():
        (x,y),(h,w)=at[n],c[2].shape; out[n]=np.s_[y:y+h,x:x+w]; index.setdefault(put,{'size':[W,H],'at':{}})['at'][n]=[x,y,w,h,round(float(c[3][0]),1),round(float(c[3][1]),1),c[4]]
    return C,out,(H,W)
u8=lambda a:(np.clip(a,0,1)*255+.5).astype('u1'); save=lambda n,a:cv2.imwrite(ART+n,a,[cv2.IMWRITE_PNG_COMPRESSION,9])
C,at,sz=atlas(('leafy','frond','grass','cups','fern','caps','moss','bits','reeds','lily','shard','puff','bloom','stars','fan'),1024,'plants'); I=np.zeros((*sz,3),f32); F=np.zeros((*sz,3),f32)+.5
face=lambda f:np.stack([f[...,0]*0+.5,f[...,1]*.5+.5,f[...,0]*.5+.5],-1)
for n,(a,g,al,_,_,f) in C.items(): s=luma(a)/np.maximum(al,.1); I[at[n]]=np.stack([al,root(luma(g)),np.sqrt(np.clip(s*al/.35,0,1))],-1); F[at[n]]=face(f)          # (written blue first)
save('plants.png',u8(I)); save('plants_n.png',u8(F)); print('plants',sz)
C,at,sz=atlas(('shroom','bell','elder','bench','crystal','stalk','moonstone','vent','star','pearl','hop','snail','jelly','whisk','ray'),2048,'things'); I=np.zeros((*sz,4),f32); J=np.zeros((*sz,3),f32); F=np.zeros((*sz,3),f32)+.5
for n,(a,g,al,_,_,f) in C.items(): I[at[n]]=np.concatenate([np.clip(a[...,::-1]/np.maximum(al[...,None],.04),0,1)**(1/2.2),al[...,None]],-1); J[at[n]]=root(g[...,::-1]); F[at[n]]=face(f)
save('things.png',u8(I)); save('things_glow.png',u8(J)); save('things_n.png',u8(F)); print('things',sz)
# ---- the ground: what repeats
def tile(a,n):
    """An n by n piece of it whose edges meet: its far edge is folded over its near one."""
    e=a.shape[0]-n; r=np.linspace(0,1,e)[:,None]; a=a.copy(); a[:e]=a[:e]*np.sqrt(r)+a[n:n+e]*np.sqrt(1-r); a=a[:n]; r=r.T; a[:,:e]=a[:,:e]*np.sqrt(r)+a[:,n:n+e]*np.sqrt(1-r); return a[:,:n]
rg=np.random.default_rng(4); m=luma(exr('tile_0_soft')); m=m/cv2.GaussianBlur(m,(0,0),60)-1; N=1024; m=cv2.resize(m,(1360,1360),interpolation=cv2.INTER_AREA); m=tile(m,N); m/=m.std()
wrap=lambda a,sx,sy:(lambda F:np.fft.irfft2(F*np.exp(-2*np.pi**2*((np.fft.rfftfreq(N)[None]*sx)**2+(np.fft.fftfreq(N)[:,None]*sy)**2)),s=(N,N)))(np.fft.rfft2(a)); unit=lambda a:(a-a.mean())/a.std()
rip=unit(wrap(rg.normal(size=(N,N)),26,2.0)); V=np.zeros((N,N),f32)                      # threads of light in the ground, along the way people walk
def thread(y,r,v,wob):
    x=np.arange(-8,N+9); p=y+sum(a*np.sin(2*np.pi*k*x/N+f) for k,a,f in wob); q=np.stack([x,p],-1); L=np.zeros((N,N),f32); [cv2.polylines(L,[(np.array([0,d])+q)[...,None,:].reshape(-1,1,2).__mul__(16).astype(int)],False,v,r,cv2.LINE_AA,4) for d in (-N,0,N)]; return L*(.35+.65*(np.sin(2*np.pi*(np.arange(N)/N*rg.integers(1,3)+rg.random()))[None]*.5+.5)**1.5)
for i in range(46): V=np.maximum(V,thread(float(rg.normal(N/2,N*.036)),1,float(rg.uniform(.3,1)),[(int(rg.integers(1,4)),float(rg.uniform(7,20)),rg.random()*6),(int(rg.integers(4,9)),float(rg.uniform(2,8)),rg.random()*6)]))
for i in range(170):                             # and little ones wandering off it
    x,y,a=rg.random()*N,rg.normal(N/2,N*.03),rg.random()*6.3; q=[]
    for z in range(26): q.append((x,y)); a+=rg.normal(0,.30); x+=np.cos(a)*9; y+=np.sin(a)*7
    L=np.zeros((N,N),f32); [cv2.polylines(L,[((np.array(q)+(d,e))*16).astype(int).reshape(-1,1,2)],False,float(rg.uniform(.15,.5)),1,cv2.LINE_AA,4) for d in (-N,0,N) for e in (-N,0,N)]; V=np.maximum(V,L)
V=cv2.GaussianBlur(V,(0,0),.7)*1.15+.7*cv2.GaussianBlur(V,(0,0),4.); save('ground.png',u8(np.stack([rip*.18+.4,V*.8,m*.16+.42],-1)))
json.dump(dict(_comment='Where each picture is in the glowing Nocthollow\'s sheets (tools/nightlight/pack.py): x, y, wide, high, its foot from there, texels a game px.',**index),open(G+'data/nh_glow.json','w'),separators=(',',':')); print({f:os.path.getsize(ART+f)//1024 for f in os.listdir(ART)})
