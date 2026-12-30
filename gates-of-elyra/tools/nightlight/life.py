"""You, your companion and Nocthollow's own creatures, each lit three ways so the picture can be lit as it plays.
life.py <out dir> <width> <samples> 0,0,128; WHO=you|fox|jelly|hop|whisk|ray|snail N=<pose> PASS=soft (evenly) | under (from the ground) | glow (by itself)."""
import os; from night import *
WHO=os.environ['WHO']; N=int(os.environ.get('N','0')); I=Matrix.Identity(4); F_=FOOT; hide=np.array([.20,.17,.34])
def eye(p,r,look=(0,-1,0),shut=0):
    if shut: tube(M('1a1430'),[p+V((math.cos(a)*r*.9,-.02,-math.sin(a)*r*.35)) for a in np.linspace(.2,2.94,9)],.012); return
    n=V(look).normalized(); lathe([(math.sin(t)*r,-math.cos(t)*r) for t in np.linspace(0,math.pi,14)],Matrix.Translation(p),(.004,.004,.012),(.0,.01,.02),22,m=WET); dot(p+n*r*.86+V((-r*.28,0,r*.36)),r*.24,(1.6,1.8,2.)); dot(p+n*r*.9+V((r*.25,0,-r*.25)),r*.11,(.7,.9,1.))
WET=stuff(.1,0,.6)
def egg(p,rx,ry,rz,col,em=(0,0,0),e2=None,n=40,m=None,rot=None):
    t=np.linspace(0,math.pi,22); u=(1-np.cos(t))/2; c=np.array([np.array(col)*(.7+.5*k) for k in u]); e=np.array([np.array(em)*(1-k)+np.array(em if e2 is None else e2)*k for k in u]); lathe([(math.sin(a),-math.cos(a)) for a in t],Matrix.Translation(p)@(rot or I)@Matrix.Diagonal((rx,ry,rz,1)),c,e,n,m=m)
def hop():
    """A glimmerhop: round, soft, all eyes, a lamp on a stalk."""
    g=GOLD if N<2 else TEAL; b=F_+V((0,0,.36)); o=ball(M('6a55a8'),b,.42,(1.08,.95,.86),.03); wool(o,dens=9000,length=.075,rad=.0032,lift=.45,curl=.6,jit=.16); egg(b+V((0,-.30,-.08)),.24,.13,.18,(.62,.50,.60))
    for sx in (-1,1): eye(b+V((sx*.17,-.36,.10)),.115,(sx*.15,-1,.1),N%2); egg(F_+V((sx*.17,-.12,.05)),.12,.15,.07,(.14,.10,.26)); egg(b+V((sx*.31,-.30,-.06)),.05,.02,.035,(.7,.3,.5),g*.02)
    T=smooth([b+V((0,0,.33)),b+V((.03,0,.55)),b+V((.12,-.05,.74)),b+V((.20,-.10,.70))],14); stem(T,.030,.018,hide,g*.10,8); dot(V(T[-1])+V((.02,-.02,-.02)),.085,(g*.8+.2)*11); lamp_(F_+V((.12,-1.25,.75)),g,30,.2); lamp_(V(T[-1])+V((.02,-.20,.02)),g,9,.1)
def snail():
    g=TEAL*.8+BLUE*.2; W_=GOLD; c=(.30,.24,.44); P=smooth([F_+V((-.62,0,.05)),F_+V((-.2,0,.10)),F_+V((.30,-.04,.11)),F_+V((.56,-.06,.22)),F_+V((.66,-.08,.40))],24); stem(P,np.concatenate([np.linspace(.03,.16,8),np.linspace(.16,.14,10),np.linspace(.13,.12,6)]),None,c,g*.012,18); h=F_+V((.68,-.08,.46)); egg(h,.14,.13,.13,c)
    for sy in (-1,1): stem([h+V((.02,sy*.05,.08)),h+V((.06,sy*.07,.22)),h+V((.05,sy*.09,.34))],.020,.014,c,g*.05,7); dot(h+V((.05,sy*.09,.36)),.035,g*6); 
    eye(h+V((.06,-.12,.03)),.05,(.4,-1,0))
    k=F_+V((-.16,0,.16)); r=[(.02,0),(.44,.0),(.47,.12),(.40,.34),(.27,.62),(.13,.84),(.001,.96)]; n=9        # its shell: a crystal with a slow warm light in it
    CR=stuff(.12,.6,.8); pr=np.array(r); lathe(r,Matrix.Translation(k)@turn('Y',-6),(.30,.55,.60),np.array([W_*(1.1-.9*z)*1.1+g*.22*z for z in np.linspace(0,1,7)]),n,m=CR)
    for i in range(n):
        a=i/n*6.283; tube(M('9fe8e0',glow=.9 if EMK else 0),[turn('Y',-6)@V((q[0]*math.cos(a)*1.01,q[0]*math.sin(a)*1.01,q[1]))+k for q in r[1:]],.010)
    lamp_(k+V((0,-.75,.35)),W_*.7+g*.4,34,.2)
def whisk():
    """A stiltwhisk, looking down to see who it is."""
    g=np.array([.12,.85,1.]); c=(.24,.23,.46); H=1.42; b=F_+V((0,0,H+.18)); egg(b,.44,.25,.26,c,rot=turn('Y',4)); 
    for i,(x,y) in enumerate(((-.27,-.10),(-.21,.10),(.23,-.10),(.29,.10))): f=(N-1)/6*6.283+(0,3.14,1.9,5.04)[i] if N else 0; q=F_+V((x*1.12+(.20*math.sin(f) if N else 0),y,max(0,math.cos(f))*.16 if N else 0)); stem(smooth([q,(q+b+V((x,y,-.08)))/2+V((.03+(.10*max(0,math.cos(f)) if N else 0),0,0)),b+V((x,y,-.08))],12),[.045,.034,.030,.030,.040,.048,.036,.032,.036,.045,.06,.08],None,c,g*.004,9); [dot(q+V((.02,-.04,H*z)),.018,g*2.2) for z in (.18,.34,.50,.66)]
    P=smooth([b+V((.34,0,.10)),b+V((.55,-.03,.42)),b+V((.74,-.08,.66)),b+V((.98,-.14,.60)),b+V((1.10,-.18,.36))],30); stem(P,np.linspace(.11,.055,30),None,c,g*.006,12); h=b+V((1.14,-.20,.26)); egg(h,.13,.12,.17,c,rot=turn('Y',-28)); eye(h+V((-.01,-.11,.03)),.052,(0,-1,0))
    for sy in (-1,1): stem([h+V((-.03,sy*.07,.14)),h+V((-.10,sy*.12,.30)),h+V((-.05,sy*.15,.42))],.020,.010,c,g*.1,6); dot(h+V((-.05,sy*.15,.44)),.036,g*7)
    for i in range(9): x=-.36+i*.09; dot(b+V((x,-.05,.255-.6*x*x)),.030,g*(3+4*(i%3==0)))
    for i in range(6): p=V(P[4+i*4]); dot(p+V((-.05,-.06,.06)),.022,g*5)
    T=smooth([b+V((-.40,0,.06)),b+V((-.62,0,.16)),b+V((-.72,0,.36))],10); stem(T,.045,.014,c,g*.05,7); dot(T[-1],.05,g*8); lamp_(b+V((.1,-.5,.35)),g,40,.3); lamp_(h+V((.1,-.35,.2)),g,16,.2)
def ray():
    g=np.array([.10,.60,1.]); c=np.array([.08,.14,.36]); z0=F_+V((0,0,.9)); nx,ny=41,21; v=[]; e=[]; co=[]
    for j in range(ny):
        for i in range(nx):
            x=i/(nx-1)*2-1; y=j/(ny-1)*2-1; w=(1-abs(x)**1.5)*.46+.02; v.append(z0+V((x*1.05,y*w-.10*abs(x),(.10+.36*math.sin(N/6*6.283-abs(x)*1.1))*abs(x)**1.7+.10*(1-abs(y)**2)*(1-abs(x))+.05*math.sin(x*5)))); q=max(abs(x)**3*.5,abs(y)**6)*(1-.2*abs(x)); e.append(g*.75*q); co.append(c*(1.1+.5*abs(x)))
    j=np.arange((ny-1)*nx).reshape(ny-1,nx)[:,:-1]; f=np.stack([j,j+1,j+nx+1,j+nx],-1).reshape(-1,4); add([tuple(p) for p in v],f,np.array(co),np.array(e))
    for sx in (-1,1):
        eye(z0+V((sx*.13,-.36,.09)),.045)
        for i in range(6): dot(z0+V((sx*(.22+i*.14),-.02*i,.13+.02*i)),.024-.002*i,g*7)
    T=smooth([z0+V((0,.40,.02)),z0+V((-.10,.75,-.02)),z0+V((.06,1.1,.05)),z0+V((-.02,1.45,.12))],26); stem(T,.040,.010,c,np.array([g*(.1+1.4*t) for t in np.linspace(0,1,26)]),7); lamp_(z0+V((0,-.2,-.6)),g,26,.4); lamp_(z0+V((0,-.3,.8)),g,22,.5)
def jelly():
    c=PINK*.6+VIO*.5; rng.seed(3); f=N/6*6.283; M_=Matrix.Translation(F_+V((0,0,.95)))@Matrix.Diagonal((1-.10*math.sin(f),1-.10*math.sin(f),1+.13*math.sin(f),1)); t=np.linspace(0,1.65,16); lathe([(.40*math.sin(a),.32*math.cos(a)) for a in t],M_,c*.3,np.array([c*(.10+.9*(a/1.65)**5) for a in t]),40)
    for i in range(13): a=i/13*6.283; q=M_@V((math.cos(a)*.34,math.sin(a)*.34,-.03)); l=rng.uniform(.5,.95); stem([q+V(((.05+.05*z)*math.sin(z*6-f+i*.5),0,-l*z*(1+.10*math.sin(f-1.2)))) for z in np.linspace(0,1,10)],.014,.004,c*.2,np.array([c*(1.3-z) for z in np.linspace(0,1,10)]),5)
    dot(M_@V((0,0,.08)),.10,(c+.3)*7)
    for sx in (-1,1): dot(M_@V((sx*.13,-.375,.05)),.030,(0,0,0),(.004,.004,.01))
if __name__=='__main__':
    if WHO=='you': you(F_.copy(),80,'walk',N) if N<8 else you(F_.copy(),(10,-150)[N-8] if N<10 else 10,'idle',0)
    elif WHO=='fox': fox(F_.copy(),80,'trot',N) if N<8 else fox(F_.copy(),(35,-60)[N-8],'sit',7)
    else: globals()[WHO]()
    if PASS=='soft': R.world('ffffff',.8); R.light(tuple(F_+V((-3,-4,7))),'ffffff',620,2.5)
    elif PASS=='under':
        R.world('000000',0)
        for a in range(6): R.light(tuple(F_+V((math.cos(a*1.047)*.95,math.sin(a*1.047)*.95-.15,.06))),'ffffff',11,.25)
        R.light(tuple(F_+V((0,-1.6,.3))),'ffffff',22,.6)
    else: R.world('000000',0)
    finish('%s_%d_%s'%(WHO,N,PASS),True)
