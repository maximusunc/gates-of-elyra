"""Put the pillow wood's pictures (stand.py, ground.py) into the game: python stand_pack.py <dir of things> <dir of the duvet>
Each is trimmed (evenly about its middle, so its foot stays under it), with which way it faces at half the size. data/dz_pillow.json says how far
below its foot each picture goes, and how big a shadow each sort of thing throws."""
import sys,json,os,glob,math; import numpy as np; from PIL import Image,ImageFilter
from pals_pack import spread
D,GR=sys.argv[1:3]; G=os.path.join(os.path.dirname(os.path.abspath(__file__)),'../../'); O=G+'assets/sprites/pillow/'; os.makedirs(O,exist_ok=True); feet={}
FT={}; [FT.update(json.load(open(f))) for f in glob.glob(D+'/*.foot.json')]
OLD={'garden','chimes','cap','three_stones'}          # (the first test view's own, and what's only in a dream's picture: dreams.py)
SHEETS={'cottage':(4,['cot_'+n for n in 'trunk crown_a crown_b crown_c lit tag back strip'.split()]),
 'nook':(7,['nook_'+n for n in 'armchair_lilac armchair_moss armchair_amber bench lamp_paper lamp_jar shelf curio pot_moss pot_sleepbud pot_fern hammock hammock_front plan'.split()]),
 'made':(13,['made_'+n for n in 'stand scarf beanie mittens throw fox cat rabbit bird wolf owl toadstool sleepwalker'.split()]),
 'hands':(11,['hand_'+n for n in 'block rough knife curl pile needle yarn knit cover pages leaf'.split()]),
 'moonflowers':(12,['moonf_'+n for n in 'moonpenny owl_lantern hushbell silver_yawn starmoss dreamthistle lullaby_lily night_candle mothwing sleepy_eye drift_poppy pillowcap'.split()]),
 'blooms':(5,[f'bloom_{k}_{i}' for k in 'moonbell starcup lampflower hushrose sleepwort'.split() for i in range(5)]),
 'walker':(3,[f'walker_{i}' for i in range(5)]),'tubes':(6,[f'chimetube_{i}' for i in range(6)]),'portal_frame':(1,['portal_frame']),'portal_ring':(1,['portal_ring'])}
def way(p,flat=(128,128,255)):
    z=np.array(Image.open(p).convert('RGBA')); v,m=spread(z[...,:3],z[...,3]); v[m==0]=flat; return np.clip(v,0,255).astype('u1')
def save(i,p): Image.fromarray(i).save(p,optimize=True)
def glow(p):
    """A lit window or doorway: a lamp somewhere inside, so its middle is brightest."""
    a=p[...,3]>128; d=np.zeros(a.shape,'f'); m=a.copy(); o=p.copy(); left=a.copy()
    while m.any(): d+=m; m=m&np.roll(m,1,0)&np.roll(m,-1,0)&np.roll(m,1,1)&np.roll(m,-1,1)
    while left.any():                                              # (one opening at a time)
        q=np.zeros(a.shape,bool); q[tuple(np.argwhere(left)[0])]=True; was=0
        while q.sum()!=was: was=q.sum(); q=(q|np.roll(q,1,0)|np.roll(q,-1,0)|np.roll(q,1,1)|np.roll(q,-1,1))&a
        k=np.array(Image.fromarray((np.where(q,np.clip(d/(d[q].max()*.9),0,1),0)*255).astype('u1')).filter(ImageFilter.GaussianBlur(5)))[q][:,None]/255.; k=k*k*(3-2*k); o[q,:3]=(1-k)*np.array([206,104,50])+k*np.array([255,214,142]); left&=~q
    o[(p[...,3]>0)&~a,:3]=(206,104,50); return o
def whole(p,a):
    """A willow's trunk is cut off under its crown, and its hollow top shows between the fronds: carry the bark up over it."""
    o=p.copy(); t=np.where((a>128).any(1))[0].min(); n=44; o[t:t+n]=p[t+n:t+2*n][::-1]; return o
def front(p):
    """A cottage's trunk, its near side only: the crown always covers the far side, but fades when you walk behind it, and then it would hide you."""
    o=p.copy(); h,w=p.shape[:2]; lum=p[...,:3].max(2); Y=np.zeros(w,int)
    for x in range(w):
        d=abs(x-w/2); y=int(345+33*np.clip((222-d)/57,0,1)) if d<222 else 0
        while 0<y<430 and (lum[y,x]<34 or p[y,x,3]<128): y+=1
        Y[x]=y
    for x in range(w): o[:(Y[x] if abs(x-w/2)<160 else int(Y[max(0,x-7):x+8].max()) if Y[x] else 0),x,3]=0
    return o
def sheet(n,across,L):
    """Pictures that share a frame, along the rows of one sheet (kept whole: the game says how big a frame is)."""
    I=[np.array(Image.open(f'{D}/{k}.png').convert('RGBA')) for k in L]; I=[glow(p) if k.endswith('_lit') else front(p) if k=='cot_trunk' else p for k,p in zip(L,I)]; h,w=I[0].shape[:2]; down=-(-len(L)//across); o=np.zeros((h*down,w*across,4),'u1'); q=np.zeros((h*down,w*across,3),'u1')+np.array([128,128,255],'u1')
    for i,(k,p) in enumerate(zip(L,I)):
        assert p.shape[:2]==(h,w),(k,p.shape); y,x=i//across*h,i%across*w; o[y:y+h,x:x+w]=p
        if os.path.exists(f'{D}/{k}_n.png'): q[y:y+h,x:x+w]=way(f'{D}/{k}_n.png')
    save(o,f'{O}{n}@3x.png'); Image.fromarray(q).resize((q.shape[1]//2,q.shape[0]//2),Image.BOX).save(f'{O}{n}_n.png',optimize=True)
for n,(a,L) in SHEETS.items(): sheet(n,a,L)
OLD|={k for _,L in SHEETS.values() for k in L}
names=sorted(n for n in (os.path.basename(f)[:-4] for f in glob.glob(D+'/*.png') if not f.endswith('_n.png')) if n not in OLD); groups={}
for n in names:
    k=n if n in FT else n.rsplit('_',1)[0]; groups.setdefault('flame' if n.startswith('flame_') else k,[]).append((n,k))
def level(I,F):
    """Pictures framed each its own way (the fire's), set on one canvas by their feet."""
    w=max(i.shape[1] for i in I); dn=max(math.ceil(f*3) for f in F); up=max(math.ceil(i.shape[0]-f*3) for i,f in zip(I,F)); o=[]
    for i,f in zip(I,F): c=np.zeros((up+dn,w,4),'u1'); y=up+round(f*3)-i.shape[0]; x=(w-i.shape[1])//2; c[y:y+i.shape[0],x:x+i.shape[1]]=i; o.append(c)
    return o,dn/3
for g,L in groups.items():
    I=[np.array(Image.open(f'{D}/{n}.png').convert('RGBA')) for n,_ in L]
    bark={n:i[...,3] for (n,_),i in zip(L,I) if n in ('willow_a_trunk','willow_b_trunk')}; I=[whole(i,bark[n]) if n in bark else i for (n,_),i in zip(L,I)]
    if g=='flame':
        I,d_=level(I,[FT[k] for _,k in L])
        for _,k in L: FT[k]=d_
    a=np.max([i[...,3] for i in I],0)>6; h,w=a.shape; y=np.where(a.any(1))[0]; x=np.where(a.any(0))[0]; r=max(w//2-x.min(),x.max()+1-w//2)+3; r=min(r+r%2,w//2); y0,y1=max(0,y.min()-3),min(h,y.max()+4); cut=h-y1
    cut-=cut%3; y1=h-cut; y0-=0
    for (n,k),i in zip(L,I):
        q=Image.fromarray(i[y0:y1,w//2-r:w//2+r],'RGBA'); q.save(f'{O}{n}@3x.png',optimize=True); feet[n]=round(FT[k]-cut/3,2)
        if os.path.exists(f'{D}/{n}_n.png'):
            q=way(f'{D}/{n}_n.png'); q=whole(q,bark[n]) if n in bark else q
            Image.fromarray(q[y0:y1,w//2-r:w//2+r]).resize((r,(y1-y0)//2),Image.BOX).save(f'{O}{n}_n.png',optimize=True)
for n in ('duvet','duvet_n'): Image.open(f'{GR}/{n}.png').convert('RGB').save(f'{O}{n}.png',optimize=True)
# how wide and how tall a shadow each throws; how far up from its foot what lies flat goes (so nothing on it is drawn under it)
SHADOWS={'round':[34,66],'oak':[42,74],'willow':[40,72],'great':[74,140],'fern_a':[12,8],'fern_b':[12,8],'mound_a':[24,12],'mound_b':[24,12],'lamp':[6,44],'cap_s':[9,8],'seat':[17,18],'log_back':[26,8],'log_sw':[26,8],'log_se':[26,8],
 'sleepy_a':[26,10],'sleepy_b':[26,10],'stone_a':[14,11],'stone_b':[14,11],'stone_old':[15,16],'still':[16,16],'sleeper':[36,30],'arch':[30,50],'lantern_log':[32,24],'hammock':[28,8],'floor':[86,120],'pit':[18,4],'chimeframe':[26,24],'dreamlamp':[8,12]}
FLAT=('floor','nap','moonhollow','toadring','bed','fire_rug','lily_a','lily_b')
FL={n:round(Image.open(f'{O}{n}@3x.png').height/3-feet[n]-1,1) for n in FLAT}
json.dump({'_comment':'Made by tools/softwood/stand_pack.py; read by Sewn, PillowGround and PillowWood.','feet':feet,'bulb':[14.7,-33.2],'flat':FL,'shadows':SHADOWS},open(G+'data/dz_pillow.json','w'),indent=1)
print(len(names),sum(os.path.getsize(O+f) for f in os.listdir(O))//1024,'KB')
def satin(n=8,W=192,H=240,S=2):
    """What hangs in the little doorway home: a sheet of satin, turning slowly, in greys (the game dyes it the doorway's colour)."""
    o=Image.new('RGBA',(W*n,H)); y,x=np.mgrid[0:H*S,0:W*S]/S+.5/S; u=(x-96)/52; v=(y-138)/80; inside=np.where(y<130,np.hypot((x-96)/54,(y-130)/60),np.abs(x-96)/54); inside=np.maximum(inside,(y-206)/12+.9); a=np.clip((1-inside)/.06,0,1)
    r=np.hypot(u,v*.9); t=np.arctan2(v,u)
    for i in range(n):
        p=i/n*2*math.pi; f=np.sin(3*t+7*r-p)+.45*np.sin(2*t-9*r+p+1)+.25*np.sin(5*t+15*r-2*p); s=.50+.20*f; s+=.38*np.clip(np.sin(f*2.6+.6),0,1)**6; s*=(1-.35*np.clip((inside-.6)/.4,0,1)); s+=.35*np.exp(-(r/.35)**2); s=np.clip(s,0,1)*255
        o.paste(Image.fromarray(np.dstack([s,s,s,a*245]).astype('u1')).resize((W,H),Image.LANCZOS),(i*W,0))
    o.save(f'{O}portal_satin@3x.png',optimize=True)
satin()
