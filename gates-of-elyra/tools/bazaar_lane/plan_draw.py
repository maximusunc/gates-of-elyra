"""Inks plan_model.py's draft of the whole Bazaar and writes the names on it. Usage: python plan_draw.py <baked dir> <out dir>"""
import numpy as np, cv2, sys, os
from PIL import Image, ImageDraw, ImageFont
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
IN,OUT=sys.argv[1:3]; sys.argv=[sys.argv[0],IN,OUT]
import ink, plan as P
z=dict(np.load(os.path.join(IN,'plan.npz'))); TX=float(z['tx']); VX,VY,VW,VH=[float(v) for v in z['rect']]
enc,edge,blur,el=ink.enc,ink.edge,ink.blur,ink.el
em=z['emit']; hot=em.max(-1)>.05; a=np.clip(z['a'],0,1); q=np.maximum(a,1e-3)[...,None]
alb=enc(np.where(hot[...,None],np.clip(em/np.maximum(em.max(-1,keepdims=True),1e-6),0,1),np.clip(z['col']/q,0,1))).astype('f'); n=(z['n']/q).astype('f'); dep=np.where(a>.5,z['z'],1e3)[...,None].astype('f')
gr=(np.abs(alb[:,:,None]-ink.FLAGS).max(-1).min(-1)<.02).astype('u1'); gr=cv2.erode(cv2.morphologyEx(gr,cv2.MORPH_CLOSE,el(4)),el(3)).astype('f')
fine=np.maximum(edge(alb,.09,.22)*.8,edge(n,.55,.9)*.7); far=edge(dep,.35,.6); fine*=np.where(gr>.5,.3,.8); f2=far*np.where(gr>.5,0,1); f1=blur(fine,.45); f2=blur(cv2.dilate(f2,el(1.6)),.4)
e=np.clip(np.maximum(f1,f2),0,1)[...,None]*.85; k=np.where(gr[...,None]>.5,np.array([.66,.46,.34]),np.array([.16,.09,.16])); sat=np.clip(alb+(alb-alb.mean(-1,keepdims=True))*.12,0,1); c=sat*(1-e)+k*e
day=np.clip((blur(np.minimum(z['day']/q[...,0],3),1.2)-.16)/.30,0,1); eve=np.sqrt(np.clip(blur(np.minimum(z['eve']/q[...,0],3),2.6)/.8,0,1)); own=np.where(hot,1.,np.where(gr>.5,.25,0)).astype('f'); L=np.dstack([day,eve,own])*255
def names(im,plan=True):
    d=ImageDraw.Draw(im,'RGBA'); s=im.width/VW; F=lambda n:ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf',round(n*s))
    at=lambda t,x,y,h=0.:tuple((v-o)*s for v,o in zip(P.px(t,x,y,h),(VX,VY)))
    def tag(p,txt,size=8.6,bg=(20,44,66,232),fg=(240,248,240,255)):
        f=F(size); b=d.multiline_textbbox((0,0),txt,font=f,align='center'); w,h=b[2]-b[0],b[3]-b[1]; m=3.2*s; x=min(max(p[0],w/2+m*2),im.width-w/2-m*2); d.rounded_rectangle((x-w/2-m,p[1]-h/2-m,x+w/2+m,p[1]+h/2+m),radius=4*s,fill=bg); d.multiline_text((x-w/2-b[0],p[1]-h/2-b[1]),txt,font=f,fill=fg,align='center')
    x0,y0=at(0,*P.SPAWN[1:]); sw,sh=474*s,267*s; y0-=.1*sh; d.rectangle((x0-sw/2,y0-sh/2,x0+sw/2,y0+sh/2),outline=(255,255,255,255),width=round(1.6*s))
    for i,(t,c_,n,_) in enumerate(P.SHOPS): tag(at(t,P.col(c_),P.FY,3.95),n)
    G=(150,62,40,235)
    tag(at(*P.PORTAL,3.1),'You arrive here',8,G); tag(at(2,0,P.FY,4.4),'The great arch',8.6,G); tag(at(1,-28.0,10.6,1.6),'The quiet alley',8,G)
    for t,n,x,y in((0,'Stairs up',P.col(2),1.2),(0,'Stairs up',P.col(6),1.2),(1,'Stairs up',P.col(4),1.2)): tag(at(t,x,y,-.2),n,7,(60,60,60,225))
    for t,n,x,y,h in((0,'Fountain',-5.6,-7.6,0),(0,'Tea tables',-14.9,-9.6,0),(0,"Nim's barrow",-11.4,-4.4,0),(0,"Travellers' pitches",.7,-9.9,0),(0,'Oranges',8.6,-8.6,0),(1,'Wood yard',-21.3,-2.1,0),(1,'Well',-3.6,-5.7,0),(1,'Dye vats',12.6,-6.2,0),(2,'Music rug',-7.6,-3.4,0),(2,'Lookout',-8.6,-7.2,0),(2,'Lookout',8.6,-7.2,0),(2,'Pitch',-4.6,-6.9,0),(2,'Pitch',4.4,-6.9,0)): tag(at(t,x,y,h),n,6.6,(60,60,60,215))
    for t,T in enumerate(P.TERRACES): p=at(t,0,0); tag(((-745-VX if t==0 else -775-VX if t==1 else -520-VX)*s,[at(0,0,-3)[1],at(1,0,-10.3)[1],at(2,0,-2)[1]][t]),T['name'].replace(' ','\n',1) if t!=2 else 'The High\nTerrace',11.5,(246,236,210,240),(60,34,30,255))
    tag((x0-sw/2+56*s,y0+sh/2-9*s),'What one screen shows',6.6,(255,255,255,235),(40,40,50,255))
    return im
os.makedirs(OUT,exist_ok=True)
for look,t in(('day',0.),('evening',1.)):
    p=np.clip(ink.shade(c,L.astype('f'),t),0,1)
    if t: g=(hot[...,None]*alb).astype('f'); p=1-(1-p)*(1-np.clip(blur(g,3*TX)*1.0+blur(g,9*TX)*.9,0,.6))
    im=Image.fromarray(np.round(p*255).astype('u1')); im.save(os.path.join(OUT,'whole_%s.jpg'%look),quality=88)
    if not t: names(im).save(os.path.join(OUT,'whole_named.jpg'),quality=90)
