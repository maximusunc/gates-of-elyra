import numpy as np, cv2, sys
LOOK=sys.argv[1]; z=np.load('souk_%s.npz'%LOOK); S=lambda a:np.clip(a,0,1); night=LOOK=='dusk'
col=z['col']; n=z['n']; d=z['d']; em=z['emit']; dep=z['z'][...,0]; H,W=col.shape[:2]; k=W/1920
enc=lambda c:np.where(c<=.0031308,c*12.92,1.055*np.clip(c,0,None)**(1/2.4)-.055)
hot=em.max(-1)>.05; alb=enc(np.where(hot[...,None],S(em/np.maximum(em.max(-1,keepdims=True),1e-6)),S(col))).astype('f')
el=lambda q:cv2.getStructuringElement(cv2.MORPH_ELLIPSE,(max(2,round(q*k)),)*2)
pal=np.array([[int(q[i:i+2],16)/255 for i in(0,2,4)] for q in('ecd0a6','e6c698','efd7b0','e2bf90','d9b48c')]); gr=(np.abs(alb[:,:,None]-pal).max(-1).min(-1)<.02).astype('u1'); gr=cv2.erode(cv2.morphologyEx(gr,cv2.MORPH_CLOSE,el(7)),el(5)).astype('f')
lum=cv2.GaussianBlur(np.minimum(d.mean(-1),3).astype('f'),(0,0),(5 if night else 1.3)*k); st=lambda a,b:np.clip((lum-a)/(b-a),0,1)[...,None]
sat=lambda c,q:np.clip(c+(c-c.mean(-1,keepdims=True))*q,0,1)
if night:
    dark=alb*np.array([.36,.38,.66])+np.array([.02,.02,.09]); mid=alb*np.array([.78,.62,.66])+np.array([.03,.01,.03]); lit=sat(alb*np.array([1.06,.95,.78]),.12)
    a=st(.05,.09); b=st(.30,.38); out=dark*(1-a)+mid*a*(1-b)+lit*b
else:
    sh=alb*np.array([.66,.60,.80])+np.array([.02,.0,.05]); a=st(.28,.34); flr=gr[...,None]*.38; sh=sh*(1-flr)+alb*flr; out=sat(sh,.1)*(1-a)+sat(alb,.14)*a
out=np.where(hot[...,None],sat(alb,.1),out)
if night:   # light round every lamp
    gl=cv2.GaussianBlur((hot[...,None]*alb).astype('f'),(0,0),26*k)*1.1+cv2.GaussianBlur((hot[...,None]*alb).astype('f'),(0,0),70*k)*.9; out=1-(1-np.clip(out,0,1))*(1-np.clip(gl,0,.6))
def edge(a,t0,t1):
    e=np.zeros((H,W),'f')
    for dy,dx in((0,1),(1,0),(1,1),(1,-1)): e=np.maximum(e,np.abs(a-np.roll(a,(dy,dx),(0,1))).max(-1))
    return np.clip((e-t0)/(t1-t0),0,1)
fine=np.maximum(edge(alb,.09,.22)*.85,edge(n.astype('f'),.55,.9)*.8); far=edge(dep[...,None].astype('f'),.35,.6)
bd=(np.abs(alb-np.array([0x2f,0x3a,0x40])/255).max(-1)<.03).astype('u1'); bd=cv2.erode(cv2.morphologyEx(bd,cv2.MORPH_CLOSE,el(26)),el(6)); fine=fine*np.where(gr>.5,.45,1)*(1-bd); f1=cv2.GaussianBlur(cv2.dilate(fine,el(1.3)),(0,0),.5*k); f2=cv2.GaussianBlur(cv2.dilate(far,el(3.0)),(0,0),.6*k)
ink=np.where(gr[...,None]>.5,np.array([.66,.46,.34]),np.array([.16,.09,.16])); e=np.maximum(f1,f2*np.where(gr>.5,.0,1))[...,None]*.94; ink=np.where(f2[...,None]>f1[...,None],np.array([.14,.08,.15]),ink)
if night: ink=ink*.7
out=out*(1-e)+ink*e; cv2.imwrite('souk_%s.png'%LOOK,(np.clip(out,0,1)[...,::-1]*255).astype('u1'))
