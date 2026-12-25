import numpy as np, cv2, sys
from scipy import ndimage as nd
z=np.load('line.npz'); S=lambda a:np.clip(a,0,1)
col=z['col']; n=z['n']; d=z['d']; em=z['emit']; H,W=col.shape[:2]; k=W/1920
enc=lambda c:np.where(c<=.0031308,c*12.92,1.055*np.clip(c,0,None)**(1/2.4)-.055)
hot=em.max(-1)>.05
alb=enc(np.where(hot[...,None],S(em/np.maximum(em.max(-1,keepdims=True),1e-6)),S(col)))
# light: two flat tones, the shadow leaning blue
lum=d.mean(-1); lum=cv2.GaussianBlur(lum.astype('f'),(0,0),1.6*k); lit=np.clip((lum-.30)/.06,0,1)[...,None]; lit=np.where(hot[...,None],1,lit)
sh=alb*np.array([.60,.60,.80])+np.array([.0,.01,.05])
hsv=alb+(alb-alb.mean(-1,keepdims=True))*.12
out=np.clip(hsv*1.02,0,1)*lit+np.clip(sh,0,1)*(1-lit)
# pen: where the colour or the facing jumps
def edge(a,t0,t1):
    e=np.zeros((H,W),'f')
    for dy,dx in((0,1),(1,0),(1,1),(1,-1)): e=np.maximum(e,np.abs(a-np.roll(a,(dy,dx),(0,1))).max(-1))
    return np.clip((e-t0)/(t1-t0),0,1)
e1=edge(alb.astype('f'),.07,.20); e2=edge(n.astype('f'),.55,.9)
e=np.maximum(e1,e2*.9)
pal=enc(np.array([[int(q[i:i+2],16)/255 for i in(0,2,4)] for q in ('f0d9a8','ecd29c','f3deb2','e9cd98','e6c88e')]))*0+np.array([[int(q[i:i+2],16)/255 for i in(0,2,4)] for q in ('f0d9a8','ecd29c','f3deb2','e9cd98','e6c88e')])
gr=(np.abs(alb[:,:,None]-pal).max(-1).min(-1)<.02).astype('u1'); el=lambda q:cv2.getStructuringElement(cv2.MORPH_ELLIPSE,(q,q))
gr=cv2.erode(cv2.morphologyEx(gr,cv2.MORPH_CLOSE,el(max(3,round(7*k)))),el(max(3,round(5*k)))).astype('f')
fat=cv2.dilate(e,cv2.getStructuringElement(cv2.MORPH_ELLIPSE,(max(2,round(2.2*k)),)*2)); e=cv2.GaussianBlur(fat,(0,0),.55*k)
ink=np.where(gr[...,None]>.5,np.array([.72,.56,.40]),np.array([.13,.10,.17]))
e=e*np.where(gr>.5,.55,1)
out=out*(1-e[...,None]*.92)+ink*e[...,None]*.92
cv2.imwrite('line_out.png',(np.clip(out,0,1)[...,::-1]*255).astype('u1'))
