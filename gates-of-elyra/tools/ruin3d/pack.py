"""The baked arrays (halls.py, wood.py, figures.py) as what the game reads, in assets/ruin_light/.

    python pack.py <bake dir> <room name> | python pack.py <figures dir> figures"""
import numpy as np, json, os, sys, base64, zlib
GAIN={'entrance':{'day':.65},'warren':{'sky':.78},'grove':{'day':.55,'sky':.55},**{w:{'day':.21,'sky':.42} for w in ('wood','wood_w','wood_e')}}          # how strongly a room's light is shown, where not as it was baked
from PIL import Image
from scipy import ndimage as nd
D,WHAT=sys.argv[1:3]; A=os.path.join(os.path.dirname(os.path.abspath(__file__)),'../../assets/ruin_light'); os.makedirs(A,exist_ok=True)
def save(n,*c,how=None):     # how=None: kept exactly, which anything but a colour picture has to be (the lossy kind smears its channels into each other)
    x=(np.clip(np.dstack(c),0,1)*255+.5).astype('u1'); im=Image.fromarray(x if x.shape[-1]>1 else x[...,0])
    im.save(f'{A}/{n}.webp',quality=how or 100,lossless=how is None,exact=True,method=5)
    # Alpha is a number here (water, or a fourth light), so Godot must not repaint what it takes for see-through, as it does unless told
    f=f'{A}/{n}.webp.import'; t=open(f).read() if os.path.exists(f) else '[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n\n[params]\n\nprocess/fix_alpha_border=true\ncompress/mode=%d\ncompress/lossy_quality=0.9\n'%(how is not None)
    open(f,'w').write(t.replace('process/fix_alpha_border=true','process/fix_alpha_border=false'))
unit=lambda n:n/np.maximum(np.linalg.norm(n,axis=-1,keepdims=True),1e-4)
if WHAT=='figures':
    J={}
    for f in sorted(os.listdir(D)):
        if not f.endswith('.npz'): continue
        k=f[:-4]; g=np.load(f'{D}/{f}'); a=np.clip(g['alpha'],0,1); far=nd.distance_transform_edt(~(a>.5),return_distances=False,return_indices=True); bleed=lambda x:x[far[0],far[1]]
        n=unit(bleed(g['normal'])); shade=bleed(g['shade']/np.maximum(a,1e-3)); keep=nd.binary_dilation(a>.004,iterations=3)
        save('figure_'+k,*(np.where(keep,q,0) for q in (n[...,0]*.5+.5,n[...,1]*.5+.5,shade,a)))
        p=np.where(g['part']>0,g['part'],0); far2=nd.distance_transform_edt(p==0,return_distances=False,return_indices=True); p=np.where(keep,p[far2[0],far2[1]],0); save('figure_'+k+'_part',p*16/255.)
        cw,ch,foot=(float(q) for q in g['cell']); J[k]=dict(cell=[cw,ch],foot=foot,cols=int(g['cols']),rows=int(g['rows']) if 'rows' in g else 5,wrap=8,parts=[str(q) for q in g['parts']])
    json.dump(J,open(A+'/figures.json','w'),indent=1)
else:
    R=json.load(open(D+'/room.json')); g=np.load(D+'/geo.npz'); l=dict(np.load(D+'/light.npz')); srgb=lambda x:np.clip(x,0,1)**(1/2.2); OUTSIDE='outside' in R
    even=lambda x:x[:x.shape[0]//2*2,:x.shape[1]//2*2]; halve=lambda x:(lambda y:(y[::2,::2]+y[1::2,::2]+y[::2,1::2]+y[1::2,1::2])/4)(even(x))
    n=unit(g['normal']); p=g['pos']; H=10. if OUTSIDE else 6.; w,(W,HH,YT)=g['wet'],g['floor']; MX=(R['view'][0]+R['view'][2])/2
    if not OUTSIDE:
        disc=np.hypot(*np.mgrid[-11:12,-11:12])<11.5; w=nd.gaussian_filter(nd.grey_dilation(nd.grey_erosion(w,footprint=disc),footprint=disc),2.)      # pools only: a mirror in a joint or a crack is just noise
    ix=((p[...,0]+W/2)/W*w.shape[1]).clip(0,w.shape[1]-1).astype(int); iy=((YT-p[...,1])/HH*w.shape[0]).clip(0,w.shape[0]-1).astype(int); wet=w[iy,ix]*(p[...,2]<.10)
    c=g['albedo']; green=np.clip((c[...,1]-np.maximum(c[...,0],c[...,2]))/np.maximum(c[...,1],1e-3),0,1)[...,None]      # moss and fern: old, not neon
    grey=(c@np.array([.3,.6,.1]))[...,None]; c=c+(grey*np.array([1.02,1.03,.80])-c)*np.clip(green*1.1,0,.40 if OUTSIDE else .62); c=c*(1-.25*green)
    if not OUTSIDE:                # the walls' tops sink into the dark
        r0=(R['room'][0]-MX)/28.; r1=(R['room'][2]-MX)/28.; side=np.clip(np.maximum(r0-.25-p[...,0],p[...,0]-r1-.25)/.5,0,1)*np.clip(p[...,2]-.4,0,1); c=c*(1-.45*side[...,None])
    save(WHAT+'_colour',srgb(even(c)),how=88)
    # heights for the mirror: smooth and exact (half floats), or a reflected wall comes out knitted. Only where there's water to need them.
    R['mirror']=bool((wet>.05).mean()>.0005)
    if R['mirror']:
        h=(np.round(nd.median_filter(p[...,2],13)[2::4,2::4]*256)/256).astype('<f2')
        json.dump(dict(w=h.shape[1],h=h.shape[0],halves=base64.b64encode(zlib.compress(h.tobytes(),9)).decode()),open(f'{A}/{WHAT}_height.json','w'))      # (LitRoom.heights_from; as a picture Godot would keep it four times over)
    few=lambda x,k:np.round(np.clip(x,0,1)*k)/k          # (half as fine as the colours, and in few enough steps to pack small: which way a stone faces is mostly told by its light)
    q=unit(halve(n)); save(WHAT+'_shape',few(q[...,0]*.5+.5,64),few(q[...,1]*.5+.5,64),few(halve(p[...,2])/H,127),few(halve(wet),32))
    names=[x['name'] for x in R['lights']]; scale=[max(float(np.percentile(l['room_'+i],99.7)),.02) for i in names]
    for tag in ('room','floor'):
        q=[np.sqrt(np.clip(l[f'{tag}_{i}']/m,0,1)) for i,m in zip(names,scale)]
        if tag=='floor': q=[nd.gaussian_filter(x,1.6) for x in q]
        else: q=[few(x,127) for x in q]
        q+=[np.zeros_like(q[0])]*(-len(q)%4); [save(f'{WHAT}_{tag}_light_{ab}',*q[k:k+4]) for ab,k in (('a',0),('b',4)) if k<len(q)]
    for q in R['lights']:
        if q['name'] in GAIN.get(WHAT,{}): q['gain']=GAIN[WHAT][q['name']]
    R['scale']=scale; R['height']=H; R['span']=[p.shape[1]/R['texel'],p.shape[0]/R['texel']]; json.dump(R,open(f'{A}/{WHAT}.json','w'),indent=1)
print({x:os.path.getsize(f'{A}/{x}')//1024 for x in sorted(os.listdir(A)) if x.endswith(('webp','_height.json')) and x.startswith(WHAT[:6])})
