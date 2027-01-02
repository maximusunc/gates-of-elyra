"""Makes the clay Riverbank's pictures out of what bake.py photographed (with the same Python, for OpenCV):  python pack.py <bake's out dir>
-> assets/sprites/clay/: floor_0..3 (the land), things (all that stands or floats, in one sheet), shades (the shadows of what can go away, in another), and a file
   each for what the game wants by itself: the gate, its swirl, a butterfly, leaves, what the shears cut; bends.exr, how the river's ropes lie
-> data/rb_clay.json: where each is in its sheet, where its foot is, and where everything goes (plan.py)
ropes.png and brook.png are made again only if they have been photographed again."""
import sys,os,json,math,numpy as np,cv2,OpenEXR
from PIL import Image,ImageFilter
H=os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0,H); import plan as P
I=sys.argv[1]+'/'; G=H+'/../../'; O=G+'assets/sprites/clay/'; os.makedirs(O,exist_ok=True); T=3.
CX,CY=(0,.03,.5,.85,1),(0,.02,.56,.96,1)
def curve():                         # a smooth curve through those: how the photographs are developed
    x=np.linspace(0,1,256); h=np.diff(CX); d=np.diff(CY)/h; m=np.r_[d[0],[2*a*b/(a+b) for a,b in zip(d,d[1:])],d[-1]]; i=np.clip(np.searchsorted(CX,x,'right')-1,0,3); t=(x-np.array(CX)[i])/h[i]; a,b=np.array(CY)[i],np.array(CY)[i+1]
    return np.clip((a*(1+2*t)*(1-t)**2+m[i]*h[i]*t*(1-t)**2+b*t*t*(3-2*t)+m[i+1]*h[i]*t*t*(t-1))*255+.5,0,255).astype('u1')
LUT=curve()
def load(n): a=np.asarray(Image.open(I+n+'.png').convert('RGBA')).copy(); a[...,:3]=LUT[a[...,:3]]; return a
def spread(a):                       # colour past the edges, so that they don't darken when it's drawn smaller
    a=a.copy(); known=a[...,3]>8; c=a[...,:3].astype('f4')
    for _ in range(6):
        w=sum(np.roll(known,s,ax).astype('f4') for s in(1,-1) for ax in(0,1)); t=sum(np.roll(np.where(known[...,None],c,0),s,ax) for s in(1,-1) for ax in(0,1)); new=(~known)&(w>0); c[new]=t[new]/w[new][:,None]; known|=new
    a[...,:3]=c; return a
def soft(m): return np.asarray(Image.fromarray(m).filter(ImageFilter.GaussianBlur(.6)))
def put(a,n,**k): Image.fromarray(a).save(O+n+'.png',optimize=True,**k)
def buried(a):                       # what was photographed from under the ground is pitch black: not there
    k=cv2.morphologyEx((a[...,:3].max(2)<9).astype('u1'),cv2.MORPH_OPEN,np.ones((3,3),'u1')); k=cv2.dilate(k,np.ones((3,3),'u1')); a[...,3]=np.where(k>0,0,a[...,3]); a[...,3]=np.minimum(a[...,3],soft(a[...,3])); return a
def healed(a):                       # ...and where something stands in it, the ground is black right under it: a shadow will do
    m=(cv2.GaussianBlur(a[...,:3],(0,0),1).max(2)<26).astype('u1'); m=cv2.dilate(m,np.ones((7,7),'u1')); c=cv2.inpaint(a[...,:3],m,4,cv2.INPAINT_TELEA); k=cv2.GaussianBlur(m*255,(0,0),3)[...,None]/255.*.42; a[...,:3]=c*(1-k); return a
M=json.load(open(I+'things.json')); cut={}; shade={}
for n,t in M.items():
    a=load(n)
    if t['sort'] not in('flat','cut','swirl'): a[...,3]=np.minimum(a[...,3],soft(load(n+'_cut')[...,3]))
    else: a=buried(a)
    cut[n]=(spread(a),[(t['at'][i]-t['box'][i])*T for i in(0,1)],t['sort'])
    if 'shade' in t:                   # how much darker the bare clay is for it: the shadow alone, and how strong
        a=load(n+'_shade')[...,:3].astype('f4').mean(2); a=cv2.GaussianBlur(a,(0,0),.8); h,w=a.shape; e=np.r_[a[2:6].ravel(),a[-6:-2].ravel(),a[:,2:6].ravel(),a[:,-6:-2].ravel()]; k=1-np.clip(a/np.percentile(e,60)+.015,0,1)
        y,x=np.mgrid[0:h,0:w]; k*=np.clip(np.minimum(np.minimum(x,w-1-x),np.minimum(y,h-1-y))/9.,0,1); k=np.minimum(k,.66); shade[n]=(np.clip(k/.90*255,0,255).astype('u1'),[(t['at'][i]-t['shade'][i])*1.5 for i in(0,1)])
def about(a,f,w,h,up=None,k=1.):     # on a canvas w x h with its foot at the middle of the bottom (or `up` texels above that)
    i=Image.fromarray(a); i=i.resize((round(i.width*k),round(i.height*k)),Image.LANCZOS) if k!=1 else i; o=Image.new('RGBA',(w,h)); o.paste(i,(round(w/2-f[0]*k),round(h-(up or 0)-f[1]*k))); return np.asarray(o)
# ---- by themselves
ga,gf,_=cut['gate']; half=int(max(gf[0],ga.shape[1]-gf[0]))+1; gh=ga.shape[0]; put(about(ga,gf,half*2,gh,gh-gf[1]),'gate@3x'); put(np.concatenate([about(cut['swirl_%d'%f][0],cut['swirl_%d'%f][1],half*2,gh,gh-gf[1]) for f in range(8)],1),'gate_swirl@3x')
put(np.concatenate([about(a,(f[0],f[1]-.5*32*math.cos(math.radians(43))*T),42,42,21,.62) for a,f,_ in(cut['butterfly_%d'%i] for i in range(3))],1),'butterfly@3x')
for k in('round','gold','pine'): a,f,_=cut['leaf_'+k]; ys,xs=np.nonzero(a[...,3]>40); a=a[ys.min():ys.max()+1,xs.min():xs.max()+1]; i=Image.fromarray(a); i.thumbnail((24,16),Image.LANCZOS); put(np.asarray(i),'leaf_%s@3x'%k)
for n in[n for n in cut if n.startswith('cut_')]:
    a,f,_=cut[n]; b=about(a,f,120,160,6); w=np.nonzero(b[...,3].any(0))[0]; k=min(1,66/(2*max(60-w[0],w[-1]-59)),65/(154-np.nonzero(b[...,3].any(1))[0][0])); put(about(a,f,66,72,6,k),'tuft_%s@3x'%n[4:])
# ---- in sheets
def sheet(parts,W,ch):
    x=y=row=0; place={}
    for n in sorted(parts,key=lambda n:(-parts[n].shape[0],n)):
        h,w=parts[n].shape[:2]
        if x+w+4>W: x=0; y+=row+4; row=0
        place[n]=[x,y,w,h]; x+=w+4; row=max(row,h)
    s=np.zeros((y+row+4,W)+ch,'u1')
    for n,(x,y,w,h) in place.items(): s[y:y+h,x:x+w]=parts[n]
    return s,place
parts={}; feet={}
for n,(a,f,s) in cut.items():
    if n.startswith(('cut_','gate','swirl','butterfly','leaf_')): continue
    al=a[...,3]>6; ys,xs=np.nonzero(al.any(1))[0],np.nonzero(al.any(0))[0]; y0,y1,x0,x1=max(0,ys[0]-2),ys[-1]+3,max(0,xs[0]-2),xs[-1]+3; parts[n]=a[y0:y1,x0:x1]; feet[n]=[round(f[0]-x0,1),round(f[1]-y0,1)]
things,at=sheet(parts,1536,(4,)); put(things,'things'); dark,sat=sheet({n:a for n,(a,_) in shade.items()},1024,()); put(np.dstack([np.full(dark.shape,c,'u1') for c in(14,24,34)]+[dark]),'shades')
for i in range(P.TILES):
    if os.path.exists(I+'floor_%d.png'%i): put(spread(healed(load('floor_%d'%i))),'floor_%d'%i)
# ---- how the ropes lie: for each spot of the river, how far up or down it would be if the river ran straight; how lit it is; how far from a gap beside a rock
X,Y=np.meshgrid(np.arange(-200+2,2640,4.),np.arange(20+1,210,2.)); edge=np.vectorize(P.bank)(X[0])[None]; b=Y.copy(); gap=np.full(Y.shape,9.)
for r in reversed([r for r in P.ROCKS if r['wet']]):
    (x,y),w=r['at'],r['r']*1.12+2; near=np.abs(X-x)<90; part=np.maximum(0,w*w*.60*np.exp(-((X-x)/(1.15*w))**2*.62)-9)*near; o=b-y-4
    gap=np.where(near&(part>2),np.minimum(gap,np.abs(o)-np.sqrt(part)),gap); b=np.where(near,y+4+np.where(o>=0,1,-1)*np.sqrt(np.maximum(o*o-part,0)),b)
q=b.copy()
for _ in range(3): q=b-3*np.sin(X*.020+q*.05)-1.6*np.sin(X*.047-q*.11)
b=np.minimum(q,P.FIRST+(Y-edge-3)*4); l=np.clip((Y-edge+3)/16,0,1); q=np.dstack([b-Y,l*l*(3-2*l),gap]).astype('f2')
with OpenEXR.File({'compression':OpenEXR.ZIP_COMPRESSION,'type':OpenEXR.scanlineimage},{k:np.ascontiguousarray(q[...,i]) for i,k in enumerate('RGB')}) as f: f.write(O+'bends.exr')
# ---- where everything goes
d=dict(_comment='Made by tools/riverbank_look/pack.py',floor=[P.X0,P.Y0,P.TILE,P.Y1-P.Y0],tiles=P.TILES,bends=[-200,20,2840,190],rocks=[[*r['at'],r['r'],int(r['wet'])] for r in P.ROCKS],brook=P.BROOK,bridge=P.BRIDGE,places=P.PLANTS,
    gate=dict(at=P.GATE,anchor=round(gf[1]/T+8,1)),things={n:at[n]+feet[n]+[cut[n][2]] for n in at},shades={n:sat[n]+[round(v,1) for v in shade[n][1]] for n in sat})
open(G+'data/rb_clay.json','w').write('{\n'+',\n'.join(' %s: %s'%(json.dumps(k),json.dumps(v)) for k,v in d.items())+'\n}\n')
def loop(a,n):                       # the last stretch fades into the first, so it can go round for ever
    f=np.linspace(0,1,a.shape[1]-n)[None,:,None]; o=a[:,:n].astype('f4'); o[:,:a.shape[1]-n]=a[:,:a.shape[1]-n]*f+a[:,n:]*(1-f); return (o+.5).astype('u1')
if os.path.exists(I+'ropes.png'): put(loop(load('ropes')[...,:3],1024),'ropes'); put(loop(load('brook')[...,:3].transpose(1,0,2),1024).transpose(1,0,2),'brook')
print({f:os.path.getsize(O+f)//1024 for f in sorted(os.listdir(O)) if not f.endswith('.import')},things.shape,dark.shape)
