"""Put the pillow wood's pictures (stand.py, ground.py) into the game: python stand_pack.py <dir of things> <dir of the duvet>
Each is trimmed (evenly about its middle, so its foot stays under it), with which way it faces at half the size. data/dz_pillow.json says how far
below its foot each picture goes, and how big a shadow each sort of thing throws."""
import sys,json,os,glob,math; import numpy as np; from PIL import Image
from pals_pack import spread
D,GR=sys.argv[1:3]; G=os.path.join(os.path.dirname(os.path.abspath(__file__)),'../../'); O=G+'assets/sprites/pillow/'; os.makedirs(O,exist_ok=True); feet={}
FT={}; [FT.update(json.load(open(f))) for f in glob.glob(D+'/*.foot.json')]
names=sorted(os.path.basename(f)[:-4] for f in glob.glob(D+'/*.png') if not f.endswith('_n.png')); groups={}
for n in names:
    k=n if n in FT else n.rsplit('_',1)[0]; groups.setdefault('flame' if n.startswith('flame_') else k,[]).append((n,k))
def level(I,F):
    """Pictures framed each its own way (the fire's), set on one canvas by their feet."""
    w=max(i.shape[1] for i in I); dn=max(math.ceil(f*3) for f in F); up=max(math.ceil(i.shape[0]-f*3) for i,f in zip(I,F)); o=[]
    for i,f in zip(I,F): c=np.zeros((up+dn,w,4),'u1'); y=up+round(f*3)-i.shape[0]; x=(w-i.shape[1])//2; c[y:y+i.shape[0],x:x+i.shape[1]]=i; o.append(c)
    return o,dn/3
for g,L in groups.items():
    I=[np.array(Image.open(f'{D}/{n}.png').convert('RGBA')) for n,_ in L]
    if g=='flame':
        I,d_=level(I,[FT[k] for _,k in L])
        for _,k in L: FT[k]=d_
    a=np.max([i[...,3] for i in I],0)>6; h,w=a.shape; y=np.where(a.any(1))[0]; x=np.where(a.any(0))[0]; r=max(w//2-x.min(),x.max()+1-w//2)+3; r=min(r+r%2,w//2); y0,y1=max(0,y.min()-3),min(h,y.max()+4); cut=h-y1
    cut-=cut%3; y1=h-cut; y0-=0
    for (n,k),i in zip(L,I):
        q=Image.fromarray(i[y0:y1,w//2-r:w//2+r],'RGBA'); q.save(f'{O}{n}@3x.png',optimize=True); feet[n]=round(FT[k]-cut/3,2)
        if os.path.exists(f'{D}/{n}_n.png'):
            z=np.array(Image.open(f'{D}/{n}_n.png').convert('RGBA'))[y0:y1,w//2-r:w//2+r]; v,m=spread(z[...,:3],z[...,3]); v[m==0]=(128,128,255); Image.fromarray(np.clip(v,0,255).astype('u1'),'RGB').resize((r,(y1-y0)//2),Image.BOX).save(f'{O}{n}_n.png',optimize=True)
for n in ('duvet','duvet_n'): Image.open(f'{GR}/{n}.png').convert('RGB').save(f'{O}{n}.png',optimize=True)
U=lambda v:round(v*32)
json.dump({'_comment':'Made by tools/softwood/stand_pack.py; read by PillowWood.','feet':feet,'bulb':[14.7,-33.2],'shadows':{'round':[34,66],'oak':[42,74],'willow':[40,72],'fern':[12,8],'mound':[24,12],'lamp':[6,44],'cap':[15,16],'cap_s':[9,8],'log_back':[26,8],'log_sw':[26,8],'log_se':[26,8],'garden':[44,4],'chimes':[20,30],'flower_a':[7,8],'flower_b':[6,8],'flower_c':[9,8],'bush_a':[24,14],'bush_b':[24,14]}},open(G+'data/dz_pillow.json','w'),indent=1)
print(len(names),sum(os.path.getsize(O+f) for f in os.listdir(O))//1024,'KB')
