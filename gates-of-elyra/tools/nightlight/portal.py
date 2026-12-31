"""The way home of the glowing Nocthollow, from what pieces.py drew (gate_0), as PortalView wants it: portal.py <pieces dir>
portal_frame@3x.png: the arch by its own light (it never goes dark: it's how you find your way). portal_ring@3x.png: only its lights, white, for the portal's
colour to breathe in. portal_swirl@3x.png: eight pictures of what turns in the doorway, white."""
import sys, os, numpy as np, cv2
os.environ.setdefault('OPENCV_IO_ENABLE_OPENEXR','1')
P=sys.argv[1]; ART=os.path.join(os.path.dirname(os.path.abspath(__file__)),'../../assets/sprites/glow/')
import OpenEXR
from pieces_list import KINDS, LOW
def exr(p):
    with OpenEXR.File(f'{P}/{p}.exr',separate_channels=True) as f: c=f.channels(); return np.stack([c['ViewLayer.Combined.'+k].pixels for k in 'RGBA'],-1).astype('f4')
a,g=exr('gate_0_soft'),exr('gate_0_glow')[...,:3]; h,w=a.shape[:2]; al=np.clip(a[...,3],0,1)
L=g.mean(-1,keepdims=True); g=np.maximum(L+(g-L)*1.35,0)*np.minimum(1,(L/.16+1e-6)**.55); hot=np.minimum(g,4)
for s,k in ((.55,.10),(2.4,.07),(5.,.035)): g=g+k*cv2.GaussianBlur(hot,(0,0),s*3)
shown=lambda v:(1-np.exp(-1.7*np.maximum(v-.003,0)))**(1/2.2)
c=shown(a[...,:3]*np.array([.30,.42,.62])*.62+g*1.1); haze=shown(g*1.1+.03)-shown(np.float32(.03)); q=np.clip(np.maximum(al,haze.max(-1)*(1-al)+al),0,1); rgb=np.where(al[...,None]>.02,c*al[...,None]+haze*(1-al[...,None]),haze)/np.maximum(q[...,None],1e-3)
ys=np.where(q.max(1)>.02)[0]; y0=max(0,ys[0]-3); y1=min(h,ys[-1]+4); xs=np.where(q.max(0)>.02)[0]; half=int(max(w/2-xs[0],xs[-1]-w/2))+3; x0,x1=w//2-half,w//2+half; cut=np.s_[y0:y1,x0:x1]; H,W=y1-y0,x1-x0
def save(n,rgb,q): cv2.imwrite(ART+n+'@3x.png',(np.clip(np.concatenate([rgb[...,::-1],q[...,None]],-1),0,1)*255+.5).astype('u1'),[cv2.IMWRITE_PNG_COMPRESSION,9])
save('portal_frame',rgb[cut],q[cut]); l=np.clip(shown(np.maximum(g.mean(-1)-.12,0)*.7),0,1); save('portal_ring',np.ones((H,W,3)),l[cut]*.55)
CX,CY,RX,RY=w/2+7,h*(1-LOW['gate'])-86,66,98                     # the doorway, in the picture
y,x=np.mgrid[y0:y1,x0:x1]; u,v=(x-CX)/RX,(y-CY)/RY; r=np.hypot(u,v)+1e-4; th=np.arctan2(v,u); edge=np.clip((1-r)/.16,0,1); edge=edge*edge*(3-2*edge); rng=np.random.default_rng(4); star=rng.random((46,4)); out=[]
for f in range(8):
    t=f/8*2*np.pi; s=np.zeros((H,W))
    for arms,wind,thin,k in ((3,5.2,26,.55),(5,-3.4,40,.30),(4,7.5,60,.34)):
        ph=arms*th+wind*np.log(r)*(1 if wind>0 else 1)-t*(1 if wind>0 else -1)+.5*np.sin(3*r*6+arms); s+=k*np.exp(-thin*(1-np.cos(ph))*r**.5)*(.35+.65*(1-r).clip(0,1))
    s+=.20*np.exp(-(r/.62)**2)+.5*np.exp(-(r/.20)**2)+.07
    for a_,b,z,o in star: R=.12+.80*a_**.6; X=CX+RX*R*np.cos(b*6.283); Y=CY+RY*R*np.sin(b*6.283); s+=(.3+.7*(.5+.5*np.cos(t+o*6.283)))*np.exp(-((x-X)**2+(y-Y)**2)/(1.2+2.2*z)**2)
    out.append(np.clip(s,0,1)*edge)
s=np.concatenate(out,1); save('portal_swirl',np.ones((*s.shape,3)),s)
print('frame',W,H,'anchor_y',round((h*(1-LOW['gate'])-y0)/3+4,1),'opening',[round((CX-w/2)/3,1),round((CY-h*(1-LOW['gate']))/3+4,1),round(RX/3,1),round(RY/3,1)])
