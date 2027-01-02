"""Put Loftreach's pictures (pack.py's) into the game: install.py <packed dir> [--godot <path>]

  assets/sprites/oil/<name>@3x.png   everything that stands or flies, 3 texels a game px (the bridges and below@2x.png, the country far down, 2)
  assets/sprites/oil/*.png           the paints, brushes and soft pictures the shaders lay the land and the sky from (pack.py brushes, ground, sky)
  assets/sprites/oil/dabs.scn        every stroke that belongs to a place, ready to draw: leaves, hanging grass, flowers (dabs.gd)
  data/lr_oil.json                   where the land lies, and where each picture's foot is (texels)

Pictures that other parts of the game stand up by their own rules (the way home, bushes, the shears' tufts, butterflies) are set on a canvas that suits them."""
import sys,os,json,math,glob,subprocess; import numpy as np,cv2
SRC=sys.argv[1]; GODOT=sys.argv[sys.argv.index('--godot')+1] if '--godot' in sys.argv else 'godot'
HERE=os.path.dirname(os.path.abspath(__file__)); GAME=os.path.dirname(os.path.dirname(HERE)); OUT=GAME+'/assets/sprites/oil'
TILES=('brushes','flow','flowers','ground','gusts','sky','skyc','under','way')
rd=lambda n:cv2.imread('%s/%s.png'%(SRC,n),-1)
def wr(n,im): cv2.imwrite('%s/%s.png'%(OUT,n),im,[cv2.IMWRITE_PNG_COMPRESSION,9])
def canvas(im,foot,w,h,at):
    """The picture on a canvas w x h texels, its foot at `at`."""
    o=np.zeros((h,w,4),'u1'); o[...,:3]=im[...,:3].reshape(-1,3)[im[...,3].reshape(-1)>200].mean(0); x,y=round(at[0]-foot[0]),round(at[1]-foot[1]); x0,y0,x1,y1=max(0,x),max(0,y),min(w,x+im.shape[1]),min(h,y+im.shape[0]); o[y0:y1,x0:x1]=im[y0-y:y1-y,x0-x:x1-x]; return o
feet={}; leaves={}; names=[n for n in sorted(os.path.basename(f)[:-5] for f in glob.glob(SRC+'/*.json')) if n not in('edge','post') and os.path.exists('%s/%s.png'%(SRC,n))]
os.makedirs(OUT,exist_ok=True)
for n in TILES:
    if os.path.exists('%s/%s.png'%(SRC,n)): wr(n,rd(n) if n!='ground' else cv2.resize(rd(n),None,fx=.5,fy=.5,interpolation=cv2.INTER_AREA))      # (the land is soft: paint is laid over all of it, and a quarter of the memory does)
flies=[]
for n in names:
    o=json.load(open('%s/%s.json'%(SRC,n))); im,f=rd(n),o['foot']
    if n.startswith('tuft_'):
        k=min(1,62/im.shape[1]); im=cv2.resize(im,None,fx=k,fy=k,interpolation=cv2.INTER_AREA); f=[v*k for v in f]; im,f=canvas(im,f,66,72,(33,66)),(33,66)
    elif n.startswith('understory_'): w=2*math.ceil(max(f[0],im.shape[1]-f[0]))+2; h=math.ceil(f[1])+15; im,f=canvas(im,f,w,h,(w/2,h-15)),(w/2,h-15)
    elif n=='gate': w=2*math.ceil(max(f[0],im.shape[1]-f[0]))+2; h=math.ceil(f[1])+12; im,f=canvas(im,f,w,h,(w/2,h-12)),(w/2,h-12); gate=(im,f)
    elif n.startswith('fly_'): flies.append((n,canvas(im:=cv2.resize(im,None,fx=.74,fy=.74,interpolation=cv2.INTER_AREA),(im.shape[1]/2,im.shape[0]/2),42,42,(21,21)))); continue
    elif n.startswith('bridge_'):                                             # (big, and a phone shows two dots to a game px: 2 is enough, its foot still said in 3s)
        h,w=(math.ceil(v/3)*3 for v in im.shape[:2]); im=canvas(im,(0,0),w,h,(0,0)); wr(n+'@2x',cv2.resize(im,(w//3*2,h//3*2),interpolation=cv2.INTER_AREA)); feet[n]=[round(float(v),1) for v in f]; continue
    if o.get('leaves'): leaves[n]=o['leaves']
    feet[n]=[round(float(v),1) for v in f]; wr(n+('@2x' if n=='below' else '@3x'),im)
if flies: wr('butterfly@3x',np.hstack([im for _,im in sorted(flies,reverse=True)]))
# what turns in the doorway: eight pictures of strokes going round, each passing into the next (PortalView dyes them)
B=rd('brushes').astype('f4')/255; B=B[...,[2,1,0,3]]; r=np.random.default_rng(5)
im,f=gate; H,W=im.shape[:2]; hole=(im[...,3]<30).astype('u1'); cx=W//2; col=hole[:,cx]; ys=[y for y in range(H) if col[y]]; runs=np.split(ys,np.nonzero(np.diff(ys)>1)[0]+1); run=max((q for q in runs if q[0]>3 and q[-1]<H-20),key=len); cy=(run[0]+run[-1])/2; ry=(run[-1]-run[0])/2; row=hole[int(cy)]; x0,x1=cx,cx
while row[x0] and x0>0: x0-=1
while row[x1] and x1<W-1: x1+=1
rx=(x1-x0)/2; cx=(x0+x1)/2; N=8; strokes=[(r.random()*6.28,math.sqrt(r.random()),r.integers(0,16),r.uniform(.80,1.12),r.uniform(.8,1.3)) for _ in range(190)]; frames=[]
for k in range(N):
    a=np.zeros((H,W,4),'f4'); yy,xx=np.mgrid[:H,:W]; inside=np.hypot((xx-cx)/(rx+5),(yy-cy)/(ry+5))<1; a[inside]=(.84,.86,.90,1)
    for t,q,b,tone,big in sorted(strokes,key=lambda s:-s[1]):
        t+=k/N*6.283/6*(1 if q>.0 else 1); p=(cx+math.cos(t)*q*rx,cy+math.sin(t)*q*ry); dx,dy=-math.sin(t)*rx-math.cos(t)*q*6,math.cos(t)*ry-math.sin(t)*q*6; an=math.atan2(dy,dx); L=(13+13*q)*big; w=L*.26; c,s=math.cos(an),math.sin(an); m=np.float32([[c*L/192,-s*w/40,p[0]-c*L/2+s*w/2],[s*L/192,c*w/40,p[1]-s*L/2-c*w/2]]); d=cv2.warpAffine(B[b*40:(b+1)*40],m,(W,H),flags=cv2.INTER_AREA); al=d[...,1:2]*inside[...,None]; lit=1+.5*((d[...,2:3]-.5)*-1+(d[...,3:4]-.5)*-1.1); cc=np.clip((tone*(1-.25*q)+(1-q)*.22+.16*(d[...,:1]-.5))*np.where(d[...,1:2]>.3,lit,1),0,1); a[...,:3]=a[...,:3]*(1-al)+cc*al
    frames.append(a)
wr('gate_swirl@3x',(np.hstack(frames)*255).astype('u1'))
# what an axe shakes out of a tree: one stroke of its leaves
for n,c in dict(round='7fc04e',birch='d6c04a',oak='5f9f46',pine='3f8a66',gold='f0a034',blossom='f6a8c0').items():
    c=np.array([int(c[i:i+2],16)/255 for i in(4,2,0)]); d=cv2.resize(B[3*40:4*40],(24,8),interpolation=cv2.INTER_AREA); lit=1-.6*((d[...,2:3]-.5)+(d[...,3:4]-.5)); wr('leaf_%s@3x'%n,(np.clip(np.dstack([c*lit*(.86+.28*d[...,:1]),d[...,1:2]]),0,1)*255).astype('u1'))
e=json.load(open(SRC+'/edge.json')); lim=lambda q:[round(float(v),1) for v in q]
json.dump(dict(_comment='Made by tools/oilpaint/install.py',rect=e['rect'],gate=dict(anchor=round(f[1]/3+8,1),opening=lim([(cx-W/2)/3,(cy-f[1])/3,rx/3,ry/3])),feet=feet),open(GAME+'/data/lr_oil.json','w'),separators=(',',':'))
json.dump(dict(fringe=e['fringe'],flowers=e['flowers'],leaves=leaves),open(SRC+'/dabs.json','w'))
subprocess.run([GODOT,'--headless','--path',GAME,'--script','res://tools/oilpaint/dabs.gd','--',os.path.abspath(SRC+'/dabs.json')],check=True,timeout=170)
print(len(feet),'pictures;',sum(os.path.getsize(f) for f in glob.glob(OUT+'/*') if not f.endswith('.import'))//1024,'KB; gate',json.load(open(GAME+'/data/lr_oil.json'))['gate'])
