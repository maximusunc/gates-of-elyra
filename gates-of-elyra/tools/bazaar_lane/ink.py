"""Turns what lane.py baked into the pictures the game stacks: for each layer <name>.png, its flat colours with the ink line drawn on (4
texels a game px), and <name>_light.png (2 texels): red how much sun is on it, green how much lamplight, blue what shines by itself (or, at
a quarter, that it's the ground, whose shade is lighter). lane.json says where each goes. Usage: python ink.py <baked dir> <out dir>, and
"preview" after it for the whole lane put together, by day and by evening."""
import numpy as np, cv2, sys, os, json, math
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from layout import *
IN,OUT=sys.argv[1:3]; TX=4
ORDER=['ground','back','front','fountain','tree_w','portal','post','carpet_cushions','carpet_pots','tea','barrow','tree_e','tree_m','wall']
enc=lambda c:np.where(c<=.0031308,c*12.92,1.055*np.clip(c,0,None)**(1/2.4)-.055)
el=lambda q:cv2.getStructuringElement(cv2.MORPH_ELLIPSE,(max(2,round(q)),)*2)
blur=lambda a,r:cv2.GaussianBlur(a.astype('f'),(0,0),r)
FLAGS=np.array([[int(q[i:i+2],16)/255 for i in(0,2,4)] for q in('ecd0a6','e6c698','efd7b0','e2bf90','d9b48c')]); SLATE=np.array([0x2f,0x3a,0x40])/255
def edge(a,t0,t1):
    e=np.zeros(a.shape[:2],'f')
    for dy,dx in((0,1),(1,0),(1,1),(1,-1)):
        b=np.roll(a,(dy,dx),(0,1)); q=np.abs(a-b).max(-1)
        if dy: q[0]=0
        if dx>0: q[:,0]=0
        if dx<0: q[:,-1]=0
        e=np.maximum(e,q)
    return np.clip((e-t0)/(t1-t0),0,1)
def layer(name):
    z=np.load(os.path.join(IN,name+'.npz')); em=z['emit']; hot=em.max(-1)>.05; a=np.clip(z['a'],0,1); solid=a>.5
    q=np.maximum(a,1e-3)[...,None]; alb=enc(np.where(hot[...,None],np.clip(em/np.maximum(em.max(-1,keepdims=True),1e-6),0,1),np.clip(z['col']/q,0,1))).astype('f'); alb[~solid]=0
    n=(z['n']/q).astype('f'); dep=np.where(solid,z['z'],1e3)[...,None].astype('f'); gr=np.zeros(a.shape,'f')
    if name=='ground': gr=(np.abs(alb[:,:,None]-FLAGS).max(-1).min(-1)<.02).astype('u1'); gr=cv2.erode(cv2.morphologyEx(gr,cv2.MORPH_CLOSE,el(7)),el(5)).astype('f')
    in_=solid&~edge(solid[...,None].astype('f'),0,.1).astype(bool)
    fine=np.maximum(edge(alb,.09,.22)*.85,edge(n,.55,.9)*.8)*in_; far=edge(dep,.35,.6)
    bd=(np.abs(alb-SLATE).max(-1)<.03).astype('u1'); bd=cv2.erode(cv2.morphologyEx(bd,cv2.MORPH_CLOSE,el(26)),el(6)); fine=fine*np.where(gr>.5,.45,1)*(1-bd)
    f1=blur(cv2.dilate(fine.astype('f'),el(1.6)),.55); f2=blur(cv2.dilate(far,el(3.2)),.6)*np.where(gr>.5,0,1)
    ink=np.where(gr[...,None]>.5,np.array([.66,.46,.34]),np.array([.16,.09,.16])); ink=np.where(f2[...,None]>f1[...,None],np.array([.14,.08,.15]),ink)
    e=np.clip(np.maximum(f1,f2),0,1)[...,None]*.94; sat=np.clip(alb+(alb-alb.mean(-1,keepdims=True))*.12,0,1)
    col=np.where(solid[...,None],sat*(1-e)+ink*e,ink); al=np.clip(np.maximum(solid,f2),0,1)
    def light(k,r):       # (spread over what is there only, so that nothing dark bleeds in from outside)
        v=np.minimum(z[k]/np.maximum(a,1e-3),3)*solid; return blur(v,r)/np.maximum(blur(solid,r),.02)
    day=np.clip((light('day',{'back':7,'front':2.4}.get(name,1.6))-.16)/.30,0,1); eve=np.clip(light('eve',5)/.8,0,1); eve=np.sqrt(eve); own=np.where(hot,1.,np.where(gr>.5,.25,0)).astype('f')
    if name=='ground': own=cv2.dilate(own,el(5))
    sm=lambda v:cv2.resize(v.astype('f'),(a.shape[1]//2,a.shape[0]//2),interpolation=cv2.INTER_AREA)
    L=np.stack([sm(day),sm(eve),sm(cv2.dilate(own,el(3)) if name!='ground' else own)],-1)
    cv2.imwrite(os.path.join(OUT,name+'.png'),np.round(np.clip(np.dstack([col[...,::-1],al]),0,1)*255).astype('u1')); cv2.imwrite(os.path.join(OUT,name+'_light.png'),np.round(L[...,::-1]*255).astype('u1'))
    return z['rect'],(hot[...,None]*alb*solid[...,None]).astype('f'),solid
def shade(c,L,t):            # what assets/line_light.gdshader does, for the preview
    st=lambda v,a,b:np.clip((v-a)/(b-a),0,1)[...,None]; L=cv2.resize(L,(c.shape[1],c.shape[0]),interpolation=cv2.INTER_LINEAR)/255.
    own=st(L[...,2],.5,.7); d=np.maximum(st(L[...,0],.42,.58),.38*st(L[...,2],.12,.2)); g=L[...,1]**2*.8
    day=(c*[.66,.60,.80]+[.02,0,.05])*(1-d)+c*d; dark=c*[.36,.38,.66]+[.02,.02,.09]; mid=c*[.78,.62,.66]+[.03,.01,.03]; lit=c*[1.06,.95,.78]; a=st(g,.05,.09); b=st(g,.30,.38)
    eve=dark*(1-a)+mid*a*(1-b)+lit*b; return np.clip((day*(1-t)+eve*t)*(1-own)+c*own,0,1)
def doorway():            # what shines in the way home: bands the shape of its arch, going slowly in (grey: the game tints it)
    w,h,n=48,72,8; T=3; X,Y=np.meshgrid((np.arange(w*T)+.5)/T-w/2,(np.arange(h*T)+.5)/T-(66-8)); cy=-1.15*S*math.cos(EL); F=[]
    d=np.where(Y<cy,np.hypot(X/18,(Y-cy)/21),np.maximum(np.abs(X)/18,.0)); d=np.where(Y>cy,np.maximum(d,(Y-cy)/(-cy+1)*0+np.abs(X)/18),d); inside=(d<1)&(Y<1)
    for f in range(n):
        v=np.floor(((d+0.025*np.sin(Y*.35+f*2*np.pi/n))*4+f/n)%1*3)/3; g=.62+.38*v; g[d>.93]=.35; F.append(np.dstack([g,g,g,inside*1.]))
    cv2.imwrite(os.path.join(OUT,'portal_swirl@3x.png'),np.round(np.clip(np.hstack(F),0,1)*255).astype('u1')); cv2.imwrite(os.path.join(OUT,'portal_frame@3x.png'),np.zeros((h*T,w*T,4),'u1'))
if __name__=='__main__':
    os.makedirs(OUT,exist_ok=True); doorway(); where={}; H,W_=round(VIEW[3]),round(VIEW[2]); glow=np.zeros((H,W_,3),'f')
    for name in ORDER:
        if not os.path.exists(os.path.join(IN,name+'.npz')): print('no',name); continue
        r,hot,solid=layer(name); where[name]=[float(v) for v in r]; x,y,w,h=[round(v) for v in(r[0]-VIEW[0],r[1]-VIEW[1],r[2],r[3])]
        s_=cv2.resize(solid.astype('f'),(w,h),interpolation=cv2.INTER_AREA)[...,None]; q=glow[y:y+h,x:x+w]; hh=cv2.resize(hot,(w,h),interpolation=cv2.INTER_AREA); m=min(q.shape[0],h); q[:m]=(q*(1-s_[:q.shape[0]])+hh[:q.shape[0]])[:m]
    for X,Y in POSTS: p=px(X+.42,Y-.05,1.68); q=(round(p[0]-VIEW[0]),round(p[1]-VIEW[1])); cv2.circle(glow,q,4,(1.,.79,.37),-1)
    glow=np.clip(blur(glow,4.5)*1.1+blur(glow,12)*.9,0,.6); cv2.imwrite(os.path.join(OUT,'glow.png'),np.round(cv2.resize(glow,(W_//2,H//2),interpolation=cv2.INTER_AREA)[...,::-1]*255).astype('u1'))
    json.dump(dict(view=VIEW,layers=where),open(os.path.join(OUT,'lane.json'),'w'),indent=1)
    if 'preview' in sys.argv:
        for look,t in(('day',0.),('eve',1.)):
            P=np.zeros((H*TX,W_*TX,3))
            for name,off in [(n,(0,0)) for n in where if n not in('wall','post')]+[('post',(POSTS[k][0]-POSTS[0][0],POSTS[k][1]-POSTS[0][1])) for k in range(len(POSTS))]+[('wall',(0,0))]:
                if name not in where: continue
                c=cv2.imread(os.path.join(OUT,name+'.png'),-1)/255.; L=cv2.imread(os.path.join(OUT,name+'_light.png'))[...,::-1].astype('f'); x,y=[round((where[name][i]-VIEW[i]+px(*off)[i])*TX) for i in(0,1)]
                q=P[y:y+c.shape[0],x:x+c.shape[1]]; c=c[:q.shape[0],:q.shape[1]]; L=L; a=c[...,3:]; q[:]=q*(1-a)+shade(c[...,2::-1],L,t)*a
            if t: P=1-(1-P)*(1-cv2.resize(glow,(P.shape[1],P.shape[0])))
            cv2.imwrite(os.path.join(IN,'preview_%s.png'%look),(np.clip(P,0,1)[...,::-1]*255).astype('u1'))
