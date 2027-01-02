"""Makes the clay Riverbank's pictures out of what bake.py photographed:  python pack.py <bake's out dir>
-> assets/sprites/clay/: floor.png, things.png (all that stands, in one sheet) + things.json, ropes.png, brook.png"""
import sys,os,json,numpy as np
from PIL import Image,ImageFilter
I=sys.argv[1]+'/'; O=os.path.dirname(os.path.abspath(__file__))+'/../../assets/sprites/clay/'; os.makedirs(O,exist_ok=True)
CX,CY=(0,.03,.5,.85,1),(0,.02,.56,.96,1)
def curve():                         # a smooth curve through those: what the clip was developed with
    x=np.linspace(0,1,256); h=np.diff(CX); d=np.diff(CY)/h; m=np.r_[d[0],[2*a*b/(a+b) for a,b in zip(d,d[1:])],d[-1]]; i=np.clip(np.searchsorted(CX,x,'right')-1,0,3); t=(x-np.array(CX)[i])/h[i]; a,b=np.array(CY)[i],np.array(CY)[i+1]
    return np.clip((a*(1+2*t)*(1-t)**2+m[i]*h[i]*t*(1-t)**2+b*t*t*(3-2*t)+m[i+1]*h[i]*t*t*(t-1))*255+.5,0,255).astype('u1')
LUT=curve()
def load(n): a=np.asarray(Image.open(I+n+'.png').convert('RGBA')).copy(); a[...,:3]=LUT[a[...,:3]]; return a
def spread(a):                       # colour past the edges, so that they don't darken when it's drawn smaller
    a=a.copy(); known=a[...,3]>8; c=a[...,:3].astype('f4')
    for _ in range(6):
        w=sum(np.roll(known,s,ax).astype('f4') for s in(1,-1) for ax in(0,1)); t=sum(np.roll(np.where(known[...,None],c,0),s,ax) for s in(1,-1) for ax in(0,1)); new=(~known)&(w>0); c[new]=t[new]/w[new][:,None]; known|=new
    a[...,:3]=c; return a
def cv_(m): return np.asarray(Image.fromarray(m).filter(ImageFilter.GaussianBlur(.6)))
M=json.load(open(I+'things.json')); cut={}
for n,t in M['things'].items():
    a=load(n); a[...,3]=np.minimum(a[...,3],cv_(load(n+'_cut')[...,3])); k=a.shape[1]/(np.ceil((t['box'][2]-t['box'][0])*3/2)*2)*3; al=a[...,3]>6; ys,xs=np.nonzero(al.any(1))[0],np.nonzero(al.any(0))[0]; y0,y1,x0,x1=max(0,ys[0]-2),ys[-1]+3,max(0,xs[0]-2),xs[-1]+3
    cut[n]=(spread(a[y0:y1,x0:x1]),[round((t['at'][0]-t['box'][0])*k-x0,2),round((t['at'][1]-t['box'][1])*k-y0,2)],t['sort'])
W=1024; x=y=row=0; place={}
for n in sorted(cut,key=lambda n:-cut[n][0].shape[0]):
    h,w=cut[n][0].shape[:2]
    if x+w+4>W: x=0; y+=row+4; row=0
    place[n]=(x,y); x+=w+4; row=max(row,h)
sheet=np.zeros((y+row+4,W,4),'u1')
for n,(x,y) in place.items(): a=cut[n][0]; sheet[y:y+a.shape[0],x:x+a.shape[1]]=a
Image.fromarray(sheet).save(O+'things.png',optimize=True); json.dump({n:dict(at=[*place[n],cut[n][0].shape[1],cut[n][0].shape[0]],foot=cut[n][1],sort=cut[n][2]) for n in cut},open(O+'things.json','w'),indent=0)
def loop(a,n):                       # the last stretch fades into the first, so it can go round for ever
    f=np.linspace(0,1,a.shape[1]-n)[None,:,None]; o=a[:,:n].astype('f4'); o[:,:a.shape[1]-n]=a[:,:a.shape[1]-n]*f+a[:,n:]*(1-f); return (o+.5).astype('u1')
r=load('ropes')[...,:3]; Image.fromarray(loop(r,1024)).save(O+'ropes.png',optimize=True)
b=load('brook')[...,:3].transpose(1,0,2); Image.fromarray(loop(b,1024).transpose(1,0,2)).save(O+'brook.png',optimize=True)
if os.path.exists(I+'floor.png'): Image.fromarray(spread(load('floor'))).save(O+'floor.png',optimize=True)
print({f:os.path.getsize(O+f)//1024 for f in os.listdir(O) if f.endswith('.png')},sheet.shape)
