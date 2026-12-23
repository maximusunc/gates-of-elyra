"""The baked arrays (gallery.py, figures.py) as the textures and room.json that ruin_light/ reads.   python pack.py <bake dir>"""
import numpy as np, json, os, sys
from PIL import Image
from scipy import ndimage as nd
D=sys.argv[1]; A=os.path.join(os.path.dirname(os.path.abspath(__file__)),'../../ruin_light/art'); os.makedirs(A,exist_ok=True)
save=lambda n,*c:Image.fromarray((np.clip(np.dstack(c),0,1)*255+.5).astype('u1')).save(f'{A}/{n}.png')
R=json.load(open(D+'/room.json')); g=np.load(D+'/geo.npz'); l=np.load(D+'/light.npz'); srgb=lambda x:np.clip(x,0,1)**(1/2.2)
n=g['normal']; n=n/np.maximum(np.linalg.norm(n,axis=-1,keepdims=True),1e-4); p=g['pos']; H=6.0
w,(W,HH)=g['wet'],g['floor']; ix=((p[...,0]+W/2)/W*w.shape[1]).clip(0,w.shape[1]-1).astype(int); iy=((HH/2-2-p[...,1])/HH*w.shape[0]).clip(0,w.shape[0]-1).astype(int)
wet=w[iy,ix]*(p[...,2]<.08)
c=g['albedo']; green=np.clip((c[...,1]-np.maximum(c[...,0],c[...,2]))/np.maximum(c[...,1],1e-3),0,1)[...,None]      # moss and fern: old, not neon
grey=(c@np.array([.3,.6,.1]))[...,None]; c=c+(grey*np.array([1.02,1.03,.80])-c)*np.clip(green*1.1,0,.62); c=c*(1-.25*green)
side=np.clip(np.maximum(-10.9-p[...,0],p[...,0]-11.5)/.5,0,1)*np.clip(p[...,2]-1,0,1); c=c*(1-.62*side[...,None])      # the walls' tops at either side sink into the dark
save('room_colour',srgb(c),wet)
# heights for the mirror: smooth and exact (half floats), or a reflected wall comes out knitted
h=nd.median_filter(p[...,2],13)[1::3,1::3].astype('f2'); import OpenEXR
with OpenEXR.File({'compression':OpenEXR.ZIP_COMPRESSION,'type':OpenEXR.scanlineimage},{'RGB':np.repeat(h[...,None],3,2).copy()}) as f_: f_.write(A+'/room_height.exr'); save('room_shape',n[...,0]*.5+.5,n[...,1]*.5+.5,p[...,2]/H)
names=[x['name'] for x in R['lights']]; scale=[]
for i in names:
    m=float(np.percentile(l['room_'+i],99.7)); scale.append(m)
for tag in ('room','floor'):
    q=[np.sqrt(np.clip(l[f'{tag}_{i}']/m,0,1)) for i,m in zip(names,scale)]
    if tag=='floor': q=[nd.gaussian_filter(x,1.6) for x in q]
    save(tag+'_light_a',*q[:4]); save(tag+'_light_b',*q[4:])
R['scale']=scale; R['height']=H; R['cells']=dict(you=[1.5,2.0,.5,9],fox=[2.0,1.6,.62,16]); json.dump(R,open(A+'/../room.json','w'),indent=1)
for f in ('you','fox'):
    g=np.load(f'{D}/{f}.npz'); a=np.clip(g['alpha'],0,1); s=a>.02
    def bleed(x): j=nd.distance_transform_edt(~(a>.5),return_distances=False,return_indices=True); return x[j[0],j[1]]
    n=g['normal']; n=n/np.maximum(np.linalg.norm(n,axis=-1,keepdims=True),1e-4); n=bleed(n); c=bleed(g['albedo']/np.maximum(a,1e-3)[...,None])
    save(f+'_colour',srgb(c),a); save(f+'_shape',n[...,0]*.5+.5,n[...,1]*.5+.5,a*0)
print({x:os.path.getsize(f'{A}/{x}')//1024 for x in sorted(os.listdir(A)) if x.endswith('png')})
