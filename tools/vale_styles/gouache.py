"""The painted storybook: page.npz (scene.py page) repainted as opaque gouache: flat washes, leaf dabs, dry brush, coloured pencil."""
import numpy as np,cv2,os,sys
z=np.load('page.npz'); G=np.random.default_rng(3); k=np.rint(z['k'][...,0]).astype(int); H,W=k.shape; u=W/1600
enc=lambda c:np.where(c<=.0031308,c*12.92,1.055*np.clip(c,0,None)**(1/2.4)-.055)
alb=enc(np.clip(z['col'],0,1)).astype('f'); d=z['d'].mean(-1).astype('f'); n=z['n'].astype('f'); dep=z['z'][...,0].astype('f'); dep=np.where(dep>1e3,60,dep)
def fbm(sc,seed,ax=1,ay=1,o=4):
    g=np.random.default_rng(seed); t=np.zeros((H,W),'f'); a=1
    for i in range(o): h,w=max(2,int(H/(sc*u*ay))+2),max(2,int(W/(sc*u*ax))+2); t+=a*cv2.resize(g.normal(size=(h,w)).astype('f'),(W,H),interpolation=cv2.INTER_CUBIC); a*=.55; sc/=2
    return t/t.std()
# a hand's wobble in every edge
yy,xx=np.mgrid[0:H,0:W].astype('f'); wx,wy=fbm(60,1)*1.7*u,fbm(60,2)*1.7*u; wm=np.where(cv2.dilate((k==8).astype('u1'),np.ones((5,5)))>0,.25,1).astype('f'); wm=cv2.GaussianBlur(wm,(0,0),4*u)
W_=lambda a,i=cv2.INTER_NEAREST:cv2.remap(a,xx+wx*wm,yy+wy*wm,i,borderMode=cv2.BORDER_REFLECT)
alb,d,n,dep,kf=W_(alb),W_(d),W_(n),W_(dep),W_(k.astype('f')); k=kf.astype(int)
hsv=lambda c,s=1,v=1:np.clip((c-c.mean(-1,keepdims=True))*s+c.mean(-1,keepdims=True)*v,0,1)
cool=np.array([.62,.66,.84]); warm=np.array([1.07,1.03,.90])
dry=fbm(26,5,3.4,.5,3); soft=fbm(120,6); lit=cv2.GaussianBlur(d,(0,0),1.6*u)
t=lit+dry*.045+soft*.03
fg=(k==8)[...,None]; prt=(k==10)[...,None]; sh=np.where(prt,hsv(alb*1.04+.03,1.1),np.where(fg,alb*np.array([.80,.76,.88])+.03,np.where((k==6)[...,None],alb*np.array([.78,.79,.96])+.06,alb*cool+np.array([.03,.02,.07])))); md=hsv(alb,1.06); hi=hsv(alb*warm+.03,1.1)
q=lambda a,b:np.clip((t-a)/(b-a),0,1)[...,None]
out=sh*(1-q(.24,.29))+md*q(.24,.29); out=out*(1-q(.72,.78))+hi*q(.72,.78)
# broad washes: grass and path change colour the way a big brush leaves them
g=(k==1); pw=(k==2); wt=(k==3)
v1,v2=np.clip(soft*.5+dry*.22,-1,1)[...,None],np.clip(fbm(210,9,1.6,1)*.6+dry*.2,-1,1)[...,None]
out=np.where(g[...,None],out*(1+.07*v1)+np.array([.055,.02,-.05])*np.clip(v2,0,1)+np.array([-.05,.0,.04])*np.clip(-v2,0,1),out)
out=np.where(pw[...,None],out*(1+.06*v1)+np.array([.03,.0,-.02])*v2,out)
ys=np.linspace(0,1,H)[:,None,None]; out=np.where(wt[...,None],out*(.88+.10*v1)+np.array([.10,.13,.12])*np.clip(dry*.6-.35+fbm(60,12,6,.6)*.5,0,1)[...,None],out)
out=np.where((k==0)[...,None],np.array([.52,.66,.56]),out)
# far things pale a little, like the back of a stage
far=np.clip((dep-31)/9,0,1)[...,None]*.38; out=out*(1-far)+np.array([.80,.87,.76])*far
can=np.clip(out,0,1).astype('f')
# ---- dabs
def dab(L,w,seed,leaf=True):
    r=np.random.default_rng(seed); n_=int(L+3); y,x=np.mgrid[-n_:n_+1,-n_:n_+1].astype('f'); s=np.clip((x+L)/(2*L),0,1); half=w*(np.clip(np.sin(np.pi*s**.8),0,1)**.7 if leaf else np.clip(1.15-s*.9,0,1)**.6*np.clip(s*9,0,1)); m=np.clip(half-np.abs(y)+.5,0,1)*((x>-L)&(x<L)); st=cv2.resize(r.random((2*n_+1,3)).astype('f'),(2*n_+1,2*n_+1),interpolation=cv2.INTER_LINEAR); return m*np.clip(1.25-np.clip(s-.55,0,1)*1.6*st,0,1)
def bank(sizes,leaf,NA=32):
    B=[]
    for i,(L,w) in enumerate(sizes): b=dab(L*u,max(1.1,w*u),i,leaf); c=b.shape[0]//2; B.append([cv2.warpAffine(b,cv2.getRotationMatrix2D((c,c),-a*360/NA,1),b.shape[::-1]) for a in range(NA)])
    return B
def stamp(B,i,a,x,y,c,al):
    b=B[i][int(round(a/(2*np.pi)*32))%32]; r=b.shape[0]//2; x0,x1,y0,y1=max(0,x-r),min(W,x+r+1),max(0,y-r),min(H,y+r+1)
    if x1<=x0 or y1<=y0: return
    m=b[y0-y+r:y1-y+r,x0-x+r:x1-x+r,None]*al; v=can[y0:y1,x0:x1]; v+=(c-v)*m
def pick(mask,step): p=np.argwhere(mask); return p[G.permutation(len(p))[:int(len(p)/(step*u)**2)]]
base=can.copy()
# crowns: dark leaves first, light ones last, each lying the way the crown turns
LB=bank([(7,3.0),(9,3.8),(11,4.4),(6,2.6)],True); nx,ny=n[...,0],-(n[...,2]*.81-n[...,1]*.59)*-1
for lo,hi_,st,tone in((-9,.30,7.5,0),(.18,.70,7.2,1),(.55,9,6.4,2),(.80,9,11,3)):
    p=pick((k==4)&(lit>lo)&(lit<hi_),st); p=p[np.argsort(p[:,0]+G.normal(size=len(p))*60)]
    for y,x in p:
        c=base[y,x]*(.90,1.0,1.05,1.12)[tone]*(1+G.normal()*.05)+np.array([[-.03,-.02,.05],[0,0,0],[.03,.02,-.03],[.09,.07,-.02]][tone])*(1+G.normal()*.5)
        a=np.arctan2(.65-ny[y,x]*.5,nx[y,x]*1.1)+G.normal()*.55; stamp(LB,G.integers(4),a%(2*np.pi),x+int(G.normal()*2*u),y+int(G.normal()*2*u),np.clip(c,0,1),.93)
# grass: loose upright strokes in drifts
GB=bank([(8,1.5),(11,1.8),(6,1.3)],False); drift=fbm(130,20)
for y,x in pick(g&(drift>.35),10):
    c=base[y,x]*(1.13 if G.random()<.6 else .84)+np.array([.03,.03,-.02]); [stamp(GB,G.integers(3),(-1.57+j*.38+G.normal()*.12)%(2*np.pi),int(x+j*3*u),y,np.clip(c,0,1),.8) for j in(-1,0,1)]
SB=bank([(26,2.6),(34,3.2),(20,2.2)],True)
for m,st in((pw,24),(wt,26)):
    for y,x in pick(m,st): stamp(SB,G.integers(3),(G.normal()*.10)%(2*np.pi),x,y,np.clip(base[y,x]*(1+G.choice([-.06,.07]))+.01,0,1),.55)
for y,x in pick((k==5)|(k==11),9): stamp(GB,1,(1.57+G.normal()*.15)%(2*np.pi),x,y,np.clip(base[y,x]*G.choice([.80,1.2]),0,1),.6)
for y,x in pick(k==6,11): stamp(GB,1,(G.normal()*.5)%(2*np.pi),x,y,np.clip(base[y,x]*G.choice([.90,1.1]),0,1),.6)
# ---- coloured pencil: a darker line of each thing's own colour, broken where the hand lifts
def edge(a,t0,t1,r=1):
    e=np.zeros((H,W),'f')
    for dy,dx in((0,r),(r,0)): e=np.maximum(e,np.abs(a-np.roll(a,(dy,dx),(0,1))).max(-1))
    return np.clip((e-t0)/(t1-t0),0,1)
solid=~np.isin(k,(1,2,3,0)); o=np.where(np.isin(k,(4,)),0,1)
e=np.maximum(edge(k[...,None].astype('f'),.3,.6),edge(alb,.10,.25))*np.maximum(solid,np.roll(solid,1,0)); e=np.maximum(e,np.where(np.isin(k,(6,8,11,10)),edge(n,.55,.9)*.8,0)); fig=cv2.dilate((k==8).astype('u1'),np.ones((3,3)))>0
e=cv2.GaussianBlur(cv2.dilate(e.astype('f'),np.ones((2,2)) if u<.8 else np.ones((3,3))),(0,0),.7*u); br=np.clip(.75+fbm(34,30)*.35,0,1); br=np.where(fig,1,br); gr=np.clip(.8+fbm(3,31,o=1)*.22,0,1)
wt_=np.where(k==4,.0,np.where(fig,.60,.62)); pc=can*np.array([.42,.36,.40]); can=can*(1-(e*br*gr*wt_)[...,None])+pc*(e*br*gr*wt_)[...,None]
# pencil hatching in the shade of the ground
hat=np.clip(np.sin((xx*.8+yy*1.0)/(3.1*u)+fbm(80,33)*.9)*2.2-1.25,0,1)*np.clip((.35-lit)/.2,0,1)*(g|pw)*np.clip(.6+fbm(12,34)*.4,0,1); can=can*(1-.30*hat[...,None])+np.array([.24,.30,.42])*.30*hat[...,None]
# paper: tooth, and a white border where the paint stops short
tooth=fbm(3.2,40,o=2); can=can*(1+.022*tooth[...,None])+.0
gapy=np.clip((dry>2.15)*1.0,0,1); gapy=cv2.GaussianBlur(gapy.astype('f'),(0,0),.7*u)*np.isin(k,(1,2)); pap=np.array([.975,.955,.91]); can=can*(1-.45*gapy[...,None])+pap*.45*gapy[...,None]
b=np.minimum.reduce([xx,W-xx,yy,H-yy])/u+fbm(50,41)*3.2+fbm(9,42,o=2)*1.1; b=np.clip((b-20)/2.5,0,1)[...,None]; can=can*b+pap*(1+.012*tooth[...,None])*(1-b)
cv2.imwrite('gouache.png',(np.clip(can,0,1)[...,::-1]*255).astype('u1'))
