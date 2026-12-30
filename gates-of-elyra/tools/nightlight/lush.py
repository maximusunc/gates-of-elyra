"""The same shore, overgrown: broad leaves with light in their veins, fronds, sea-grass, cups, a Lumen Elder, and moss-veins showing the way.
night.py plants it when LUSH is set."""
from night import *
import night as NI
WALK=np.array([(-700,-160),(-655,-170),(-545,-188),(-440,-212),(-365,-234),(-310,-268)],float); wx=np.linspace(WALK[0,0],WALK[-1,0],200); wy=np.interp(wx,WALK[:,0],WALK[:,1])
clear=lambda x,y:np.hypot(wx-x,(wy-y)/.75).min()
def surface(mid,side,width,col,em,nu=9,m=None):
    """A leaf: mid: its middle line; side: which way is across; width along it. em(t,u): its light."""
    k=len(mid); P=np.array([tuple(p) for p in mid]); s_=np.array(side); up=np.cross(np.gradient(P,axis=0),s_); up/=np.linalg.norm(up,axis=1,keepdims=True)+1e-9; u=np.linspace(-1,1,nu); t=np.linspace(0,1,k)
    v=P[:,None]+s_[None,None]*(u[None,:]*np.asarray(width)[:,None])[...,None]+up[:,None]*((abs(u)[None]**1.5)*np.asarray(width)[:,None]*.28)[...,None]
    E=np.array([[em(a,b) for b in u] for a in t]).reshape(-1,3); i=np.arange(k-1)[:,None]*nu; j=np.arange(nu-1)[None]; add(v.reshape(-1,3),np.stack([i+j,i+j+1,i+nu+j+1,i+nu+j],-1).reshape(-1,4),col,E,m)
def leafy(x,y,c,L=.8,n=7,g=1.):
    p=on(x,y); r0=rng.random()*6
    for j in range(n):
        a=r0+j*6.283/n+rng.uniform(-.25,.25); d=V((math.cos(a),math.sin(a),0)); l=L*rng.uniform(.75,1.1); h=rng.uniform(.55,.95); mid=[p+d*l*(.08+.92*t)+V((0,0,l*h*math.sin(t*2.35)*.85)) for t in np.linspace(0,1,17)]; w=np.sin(np.linspace(.12,math.pi*.985,17))**.8*l*.25; ph=rng.random()*6
        surface(mid,d.cross(V((0,0,1))),w,np.array([.035,.10,.12])*(1-.4*c)+c*.05,lambda t,u:c*g*(.03+.85*math.exp(-abs(u)*11)*(1-.4*t)+.35*max(0,math.sin((t*7-abs(u)*1.6)*6.283))**10*(1-abs(u))+.55*abs(u)**10),13)
def frond(x,y,c,L=1.1,n=6,g=1.):
    p=on(x,y); r0=rng.random()*6
    for j in range(n):
        a=r0+j*6.283/n+rng.uniform(-.3,.3); d=V((math.cos(a),math.sin(a)*.95,0)); l=L*rng.uniform(.8,1.1); T=[p+d*l*t*.95+V((0,0,l*.95*math.sin(t*2.2))) for t in np.linspace(0,1,15)]; stem(T,.018,.006,(.03,.12,.13),c*.10*g,5); s_=d.cross(V((0,0,1)))
        for i in range(2,15):
            t=i/14; q=V(T[i]); w=l*.30*math.sin(math.pi*min(1,t*.95+.06))**.8
            for sd in (-1,1): e=q+s_*sd*w+d*w*.35-V((0,0,w*.25)); mid=[q,(q+e)/2+V((0,0,w*.10)),e]; surface(mid,(e-q).cross(V((0,0,1))).normalized(),(.012,.034*l,.006),(.03,.11,.13),lambda a_,u:c*g*(.02+.75*a_**2),3)
def grass(x,y,c,H=.8,n=15,g=1.):
    p=on(x,y)
    for j in range(n): a=rng.random()*6.28; h=H*rng.uniform(.5,1.1); d=V((math.cos(a),math.sin(a),0)); T=[p+d*(.05+.30*h*t*t)+V((0,0,h*(t-.18*t*t))) for t in np.linspace(0,1,9)]; stem(T,.020,.004,(.03,.11,.13),np.array([c*(.01+1.1*t**4)*g for t in np.linspace(0,1,9)]),5)
def cups(x,y,c,n=4,g=1.):
    for j in range(n):
        p=on(x+rng.gauss(0,7),y+rng.gauss(0,5)); h=rng.uniform(.28,.75); l=V((rng.uniform(-.14,.14),rng.uniform(-.1,.05),h)); stem([p,p+l*.5+V((0,0,.03)),p+l],.018,.013,(.04,.12,.14),c*.03*g,6); r=rng.uniform(.075,.135); M_=Matrix.Translation(p+l)@Matrix.Rotation(rng.uniform(.1,.5),4,V((1,rng.uniform(-.6,.6),0))); t=np.linspace(0,1,10)
        lathe([(.01+r*(z**.6+.35*z**5),r*1.5*z) for z in t],M_,c*.3+.03,np.array([c*g*(.03+.75*z**4+.5*(1-z)**3) for z in t]),18,.05); dot(M_@V((0,0,r*.7)),r*.26,(c*.7+.2)*3.2*g)
def elder(x,y,g=1.,H=3.3):
    """A Lumen Elder: a dark twisting tree, its crown trailing light."""
    p=on(x,y); bark=(.10,.085,.16); T=smooth([p-V((0,0,.1)),p+V((.16,0,H*.3)),p+V((-.14,.05,H*.65)),p+V((.05,.1,H))],30); stem(T,np.linspace(.36,.17,30)+.25*np.exp(-np.linspace(0,9,30)),None,bark,VIO*.004,22)
    for i in range(7): a=i*.9+.3; d=V((math.cos(a),math.sin(a),0)); stem(smooth([p+V((0,0,.35)),p+d*.45+V((0,0,.16)),p+d*rng.uniform(.8,1.2)-V((0,0,.05))],9),.15,.03,bark,(0,0,0),9)
    for k in range(5): a0=k*1.26; stem([V(q)+V((math.cos(a0+i*.13),math.sin(a0+i*.13),0))*(np.linspace(.36,.17,30)[i]*1.0+.012+.25*math.exp(-9*i/29)) for i,q in enumerate(T)],.014,.010,VIO*.3,(VIO*.6+TEAL*.4)*.55*g,5)
    top=p+V((.05,.1,H)); 
    for b in range(13):
        a=b*2.39996; R_=rng.uniform(.8,2.0); e=top+V((math.cos(a)*R_,math.sin(a)*R_*.9,rng.uniform(.05,.55)-.12*R_)); B=smooth([top-V((0,0,.3)),(top+e)/2+V((0,0,.38)),e],14); stem(B,.085,.018,bark,(VIO*.5+TEAL*.3)*.03*g,8)
        for i in range(3,14):
            for _ in range(3):
                q=V(B[i])+V((rng.uniform(-.09,.09),rng.uniform(-.09,.09),0)); l=rng.uniform(.6,1.9)*(.6+.4*i/13); c=(TEAL*.55+BLUE*.45) if (b*7+i)%5 else (VIO*.7+PINK*.4); Q=[q+V((.05*math.sin(z*5+i+b),0,-l*z)) for z in np.linspace(0,1,9)]; stem(Q,.010,.005,c*.12,np.array([c*g*(.05+.75*z**2) for z in np.linspace(0,1,9)]),4); dot(Q[-1],.020,c*3.4*g); 
                if _==0: dot(Q[5],.013,c*2.2*g)
    for a in (0,2.1,4.2): lamp_(top+V((math.cos(a)*1.1,math.sin(a)*.9-.2,-1.0)),TEAL*.5+BLUE*.5,34*g,.7)
def veins(g=1.):
    """Moss-veins: threads of light in the ground, thickest where people walk."""
    for i in range(46):
        o=rng.gauss(0,8); a=rng.randrange(0,150); b=min(199,a+rng.randrange(40,110)); f1,f2,ph=rng.uniform(.05,.12),rng.uniform(2,6),rng.random()*6; P=[on(wx[k],wy[k]+o+f2*math.sin(k*f1+ph),.045) for k in range(a,b,2)]; c=TEAL*.6+BLUE*.4 if i%4 else VIO; stem(P,.009,.005,c*.2,c*rng.uniform(.25,.7)*g,4)
    for i in range(120):
        k=rng.randrange(0,200); x,y=wx[k],wy[k]+rng.gauss(0,7); a=rng.random()*6.28; P=[]
        for z in range(14):
            if shore(x,y)<8: break
            P.append(on(x,y,.04)); a+=rng.gauss(0,.35); x+=math.cos(a)*4.2; y+=math.sin(a)*3.
        if len(P)>4: stem(P,.007,.002,TEAL*.1,(TEAL*.5+BLUE*.5)*rng.uniform(.10,.4)*g,4)
SPOTS=[(-392,-196),(-341,-236),(-243,-243),(-277,-252),(-168,-272),(-232,-192),(-300,-186),(-585,-142),(-452,-176),(-300,-200)]
def plant():
    import random; thin=random.Random(11); left=0
    veins(); BASE[:]=(-470/1000+4,-332/1000+4,1); elder(-470,-332); had=[tuple(t[:2]) for t in NH['trees']]+[tuple(q['position']) for q in NH['props']]+[(-470,-332)]; put_=[]; x0,y0=xy(VC); n=0
    hue_=lambda x,y:[TEAL*.55+BLUE*.45,VIO*.8+BLUE*.3,TEAL*.9,PINK*.6+VIO*.5,BLUE*.8+TEAL*.25][int(2.5+2.4*math.sin(x*.0125+y*.009+1)*math.cos(y*.016-x*.004)+rng.uniform(-.7,.7))%5]
    for _ in range(9000):
        x,y=x0+rng.uniform(-.55,.55)*VW*PX,y0+rng.uniform(-.55,.70)*VW*PX*9/16
        if shore(x,y)<13 or clear(x,y)<(24 if y<np.interp(x,wx,wy) else 37) or min(math.hypot(a-x,(b-y)/.8) for a,b in had)<19 or min(math.hypot(a-x,(b-y)/.8) for a,b in SPOTS)<21 or (put_ and min(math.hypot(a-x,(b-y)/.75) for a,b in put_)<17.5) or (abs(x+300)<50 and abs(y+205)<22): continue
        put_.append((x,y))
        if thin.random()>float(os.environ.get('COVER','.9')): left+=1; continue      # some room between them
        n+=1; c=hue_(x,y); BASE[:]=(x/1000+4,y/1000+4,1); near=clear(x,y); low=near<62 and y>np.interp(x,wx,wy) or x>-330 and y<-215 and y>-300; k=.62 if low else 1.; q=rng.random(); g=rng.uniform(.6,1.1)
        if q<.30: leafy(x,y,c,.72*k*rng.uniform(.8,1.3),g=g)
        elif q<.58: frond(x,y,c,.95*k*rng.uniform(.85,1.25),g=g)
        elif q<.88: grass(x,y,c,.80*k,g=g)
        else: cups(x,y,c,rng.choice((3,5,7)),g)
        if n%3==0: lamp_(on(x,y,.55*k)-V((0,.1,0)),c,3.2*g,.3)
    BASE[:]=(0,0,0); say('PLANTED',n,'left out',left)
