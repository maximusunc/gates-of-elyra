"""What the rest of Nocthollow grows, past the Mere's shore: crystals, spore-stalks, moonstones, breathing vents, puffballs, the lumen blooms and what's
small between them. A plant is of no colour yet, lit white: the world tints it (pieces.py)."""
from night import *
from lush import surface
import night as NI
WHITE=np.array([1.,1.,1.]); GLASS=stuff(.16,.45,.7); STONE=stuff(.85,0,.2)
def prism(p,d,L,r,col,em,n=6,m=None,tip=.24,turn_=0.):
    """A crystal: flat faces, brightest at its root and along its edges."""
    d=V(d).normalized(); a=d.orthogonal().normalized(); b=d.cross(a); ring=lambda h,q:[V(p)+d*h+(a*math.cos(turn_+i/n*6.283)+b*math.sin(turn_+i/n*6.283))*q for i in range(n)]
    A,B,C=ring(0,r*.86),ring(L*(1-tip),r),V(p)+d*L; e0,e1,e2=np.asarray(em)*.85,np.asarray(em)*.22,np.asarray(em)*.55
    for i in range(n):
        j=(i+1)%n; k=.7+.6*((i*7)%5)/4; mid=[(A[i]*(1-t)+B[i]*t,A[j]*(1-t)+B[j]*t) for t in (0,.35,.7,1)]
        v=[tuple(q) for pr in mid for q in pr]; add(v,[(z*2,z*2+1,z*2+3,z*2+2) for z in range(3)],np.array(col)*k,np.repeat([e0*k,e1*1.3*k,e1*.7*k,e1*k],2,0),m or GLASS)
        add([tuple(B[i]),tuple(B[j]),tuple(C)],[(0,1,2)],np.array(col)*k*1.15,np.array([e1*k,e1*k,e2*k]),m or GLASS)
        stem([A[i],A[i]*.5+B[i]*.5,B[i]],.012,.010,(.2,.2,.2),np.array([np.asarray(em)*q for q in (1.7,.7,1.0)]),4); stem([B[i],B[i]*.5+C*.5,C],.010,.006,(.2,.2,.2),np.asarray(em)*1.5,4)
def crystal(x,y,c,n):
    p=on(x,y,-.12); R0=[((0,0,1),2.75,.27),((-.30,-.10,1),1.75,.20),((.36,.05,1),1.95,.21),((.62,-.35,1),1.05,.15),((-.66,-.2,1),.95,.14),((.05,-.62,1),.80,.13)] if n==0 else [((.12,0,1),2.2,.33),((-.42,.1,1),2.3,.22),((.55,-.2,1),1.35,.19),((-.75,-.35,1),.85,.14),((.1,-.7,1),.75,.13)] if n==1 else [((-.1,0,1),3.15,.22),((.22,.1,1),2.35,.20),((-.38,-.1,1),1.45,.16),((.5,-.3,1),1.1,.14),((0,-.6,1),.65,.11),((-.75,-.4,1),.6,.10)]
    for i,(d,L,r) in enumerate(R0): prism(p+V((d[0]*.55,d[1]*.55-.04*i,0)),d,L,r,c*.18+.05,c*(1.-.05*i),turn_=i*1.3)
    for i in range(16): a=rng.random()*6.28; q=rng.uniform(.35,.95); prism(on(x,y,-.05)+V((math.cos(a)*q,math.sin(a)*q*.8,0)),(math.cos(a)*.5,math.sin(a)*.5,1),rng.uniform(.12,.34),.045,c*.2+.05,c*.9,5)
def shard(x,y,c,n):
    p=on(x,y,-.05)
    for i,(a,L) in enumerate((((.0,-.1),.62),((-.45,-.1),.44),((.5,.0),.40),((.2,-.6),.28),((-.2,-.7),.22))[:(5,3,4)[n]]): prism(p+V((a[0]*.22,a[1]*.16,0)),(a[0]*(1 if n!=1 else -1)+(n-1)*.12,a[1],1),L*(1,.85,1.2)[n],.075,c*.25+.05,c*1.1,5,turn_=i)
    for i in range(7): dot(p+V((rng.uniform(-.5,.5),rng.uniform(-.3,.2),.07)),rng.uniform(.012,.022),c*rng.uniform(2,6))
def stalk(x,y,c,n):
    """A spore-stalk: a tall bare stem, and a head of light like a seed-clock's."""
    p=on(x,y); H=(2.45,2.05)[n]; T=smooth([p,p+V((.10,0,H*.4)),p+V((-.06,0,H*.78)),p+V((.05,-.02,H))],30); t=np.linspace(0,1,30); stem(T,.075-.04*t+.06*np.exp(-t*12),None,(.10,.16,.22),(c*.05)[None]*(.3+3*t[:,None]**4),12)
    for i in range(5): z=.18+i*.13; q=V(T[int(z*29)]); a=i*2.4; d=V((math.cos(a),math.sin(a),0)); surface([q,q+d*.16+V((0,0,.12)),q+d*.34+V((0,0,.10)),q+d*.46-V((0,0,.02))],d.cross(V((0,0,1))),(.02,.075,.06,.004),(.05,.16,.18),lambda a_,u:c*(.03+.5*abs(u)**6),7)
    q=V(T[-1])+V((0,0,.05)); R_=(.46,.40)[n]; lathe([(math.sin(a)*R_*.42,-math.cos(a)*R_*.42) for a in np.linspace(0,math.pi,14)],Matrix.Translation(q),c*.4,np.array([c*(.5+.9*k) for k in np.linspace(1,0,14)]),24)
    for i in range(150):
        z=1-2*(i+.5)/150; r=math.sqrt(1-z*z); a=i*2.39996; d=V((r*math.cos(a),r*math.sin(a),z)); l=R_*rng.uniform(.86,1.08); stem([q+d*R_*.40,q+d*l],.006,.003,c*.3,c*.32,3); dot(q+d*l,rng.uniform(.014,.024),c*rng.uniform(1.5,4.5))
    lamp_(q-V((0,.2,.5)),c,30,.3)
def moonstone(x,y,c,n):
    """A standing stone, older than what grows here, cut with rings that hold the light."""
    p=on(x,y,-.15); W,D,H=((.44,.26,1.72),(.56,.30,1.24))[n]; nz,na=40,48; v=[]; co=[]; s0=rng.random()*20
    from mathutils import noise as MN
    for i in range(nz+1):
        z=i/nz; w=(1-.30*z)*max(1-(max(0,z-.66)/.345)**2,.0)**.5
        for j in range(na): a=j/na*6.283; e=1+.09*MN.noise(V((math.cos(a)*1.3+s0,math.sin(a)*1.3,z*3.2)))+.03*MN.noise(V((math.cos(a)*5+s0,math.sin(a)*5,z*13))); q=2/2.7; cx=math.copysign(abs(math.cos(a))**q,math.cos(a)); sy=math.copysign(abs(math.sin(a))**q,math.sin(a)); v.append(tuple(p+V((cx*W*w*e+z*(.10,-.07)[n],sy*D*w*e,z*H)))); co.append(np.array([.15,.15,.21])*(.75+.5*MN.noise(V((a*2+s0,z*9,0)))+.25*z))
    i=np.arange(nz)[:,None]*na; j=np.arange(na)[None]; add(v,np.stack([i+j,i+(j+1)%na,i+na+(j+1)%na,i+na+j],-1).reshape(-1,4),np.array(co),(0,0,0),STONE); top=len(v)-na; add([v[k] for k in range(top,top+na)],[tuple(range(na))],(.22,.22,.29),(0,0,0),STONE)
    F=lambda u,z:p+V((u*W*(1-.30*z)+z*(.10,-.07)[n],-D*(1-.30*z)*(1-.30*u*u)-.035,z*H))
    for r in ((.16,.11),(.33,.225),(.50,.34)): stem([F(math.cos(a)*r[0],.62+math.sin(a)*r[1]*W*1.7/H) for a in np.linspace(0,6.283,50)],.013,.013,c*.2,c*1.5,5)
    dot(F(0,.62),.04,c*7); [stem([F(u,.34),F(u*1.05,.20+.04*abs(u))],.012,.008,c*.2,c*1.2,5) for u in (-.4,-.2,0,.2,.4)]
    for i in range(22): a=rng.random()*6.28; q=on(x,y,.02)+V((math.cos(a)*W*1.2,math.sin(a)*D*1.6,0)); dot(q+V((0,0,rng.uniform(.02,.14))),rng.uniform(.012,.022),c*rng.uniform(1,4))
    lamp_(p+V((0,-.9,.9)),c,7,.3)
def vent(x,y,c,n):
    """A breathing hole: a low cone of old crust, warm light down its throat."""
    k=(1.,.78)[n]; p=on(x,y,-.03); r=np.array([(1.02,0),(.86,.10),(.66,.26),(.50,.40),(.40,.46),(.31,.44),(.24,.32),(.17,.10),(.10,-.1)])*k; e=np.array([0,0,.01,.05,.35,.9,1.6,2.4,3.])[:,None]; lathe(r,Matrix.Translation(p),np.array([[.13,.12,.19]]*5+[[.3,.25,.3]]*4),c*e,44,.05,STONE)
    for i in range(9): a=i*.7+.2; T=[p+V((math.cos(a+.1*z)*(.40+.55*z)*k,math.sin(a+.1*z)*(.40+.55*z)*k,(.47-.44*z**.8)*k+.012)) for z in np.linspace(0,1,9)]; stem(T,.013,.004,c*.2,np.array([c*(1.6*(1-z)**1.5+.05) for z in np.linspace(0,1,9)]),4)
    for i in range(20): a=rng.random()*6.28; q=rng.uniform(.75,1.15)*k; cap_(Matrix.Translation(p+V((math.cos(a)*q,math.sin(a)*q,.05))),rng.uniform(.04,.09),.045,c*.8+.1,.9,1.2,0)
    lamp_(p+V((0,-.05,.62*k)),c,9,.15)
def puff(x,y,c,n):
    for i in range((3,1,5)[n]):
        r=(.24,.40,.16)[n]*rng.uniform(.75,1.1); a=i*2.4; p=on(x,y)+V((math.cos(a)*r*1.25*(i>0),math.sin(a)*r*(i>0),0)); h=r*rng.uniform(.7,1.3); stem([p,p+V((0,0,h))],r*.22,r*.16,(.10,.14,.18),c*.05,8); q=p+V((0,0,h+r*.8)); t=np.linspace(0,math.pi,18)
        lathe([(math.sin(z)*r,-math.cos(z)*r*.9) for z in t],Matrix.Translation(q),c*.35,np.array([c*(.06+.30*math.exp(-(z*.9)**2)+.30*(1-math.cos(z))**2*.12) for z in t]),30,.02)
        for j in range(26): z=1-1.7*(j+.5)/26; e=math.sqrt(1-z*z); b=j*2.39996; dot(q+V((e*math.cos(b),e*math.sin(b),z*.9))*r*1.0,r*rng.uniform(.03,.07),c*rng.uniform(.8,3.))
def bloom(x,y,c,n):
    """A lumen bloom: broad petals round a heart of light. Touch it and it answers."""
    p=on(x,y); H=(.42,.52)[n]; stem(smooth([p,p+V((.03,0,H*.6)),p+V((0,0,H))],10),.05,.04,(.06,.15,.17),c*.03,8); q=p+V((0,0,H))
    for i in range(3): a=i*2.1+.6; d=V((math.cos(a),math.sin(a),0)); surface([p,p+d*.25+V((0,0,.16)),p+d*.55+V((0,0,.13)),p+d*.72],d.cross(V((0,0,1))),(.03,.13,.11,.01),(.04,.13,.15),lambda a_,u:c*(.02+.4*math.exp(-abs(u)*12)),7)
    for ring,(m,l,up) in enumerate(((8,.66,.42),(7,.50,.85),(5,.32,1.2))):
        for i in range(m):
            a=(i+ring*.5)/m*6.283; d=V((math.cos(a),math.sin(a),0)); mid=[q+d*l*(.06+.94*t)*math.cos(up*(1-.5*t))+V((0,0,l*t*math.sin(up)*(1.1-.35*t))) for t in np.linspace(0,1,13)]; w=np.sin(np.linspace(.35,math.pi*.96,13))**.75*l*.30
            surface(mid,d.cross(V((0,0,1))),w,c*.20+.03,lambda t,u:c*(.10+.9*(1-t)**3+.5*math.exp(-abs(u)*9)*(1-.6*t)+.55*abs(u)**8+.5*t**6),11)
    for i in range(12): a=i*2.4; r=.02*i**.8; e=q+V((math.cos(a)*r*1.3,math.sin(a)*r*1.3,.30+.02*(i%3))); stem([q,e],.006,.005,c*.3,c*.7,4); dot(e,.026,c*7)
    lamp_(q+V((0,-.1,.34)),c,9,.15)
def stars(x,y,c,n):
    """Little five-pointed flowers on threads."""
    for j in range((5,8,4,6)[n]):
        p=on(x+rng.gauss(0,8),y+rng.gauss(0,5)); h=rng.uniform(.14,.42); q=p+V((rng.uniform(-.07,.07),0,h)); stem([p,(p+q)/2+V((.01,0,.02)),q],.009,.007,(.05,.14,.14),c*.03,5); r=rng.uniform(.085,.14); M_=Matrix.Translation(q)@Matrix.Rotation(rng.uniform(.25,.7),4,'X')@Matrix.Rotation(rng.random()*1.2,4,'Z')
        for i in range(5): a=i/5*6.283; d=V((math.cos(a),math.sin(a),0)); surface([M_@(d*r*t+V((0,0,.22*r*math.sin(t*3)))) for t in np.linspace(.05,1,6)],(M_.to_3x3()@d.cross(V((0,0,1)))),np.array([.05,.24,.30,.24,.13,.01])*r,c*.3+.03,lambda t,u:c*(.18+.8*(1-t)**2+.4*abs(u)**4),5)
        dot(M_@V((0,0,.02)),r*.17,c*8)
    for j in range(7): a=rng.random()*6.28; p=on(x+rng.gauss(0,8),y+rng.gauss(0,5)); stem([p,p+V((math.cos(a)*.05,0,.10)),p+V((math.cos(a)*.13,math.sin(a)*.1,.16))],.012,.003,(.04,.13,.14),c*.05,4)
def fan(x,y,c,n):
    """A lace of fine branches, all in one plane, as a sea-fan grows."""
    p=on(x,y); W_=rng.uniform(-.25,.25)
    def grow(q,a,l,r,k):
        e=q+V((math.sin(a)*l,math.sin(a)*l*W_,math.cos(a)*l)); m=(q+e)/2+V((math.cos(a)*l*.08,0,0)); stem([q,m,e],r,r*.75,(.06,.12,.16),np.array([c*(.02+.05*k),c*(.04+.10*k),c*(.06+.14*k)]),5)
        if k>=5: dot(e,.016,c*4.); return
        for s_ in (-1,1): grow(e,a+s_*rng.uniform(.20,.46),l*rng.uniform(.70,.86),r*.72,k+1)
    for i in range((1,2,1)[n]): grow(p+V((i*.12-.05,0,0)),(-.05,.35,.12)[n]-i*.75,(.32,.26,.27)[n],.040,1)
def star(x,y,c,n):
    """A star that came down: still hot."""
    p=on(x,y,.16); c=np.array([1.,.80,.46])
    for i in range(12): z=1-2*(i+.5)/12; r=math.sqrt(1-z*z); a=i*2.39996; prism(p,(r*math.cos(a),r*math.sin(a),z),.24 if i%2 else .34,.075,(.8,.7,.5),c*3.2,4,tip=.75)
    dot(p,.10,c*12)
def pearl(x,y,c,n):
    """The Mere's pearl, in the cup that kept it."""
    p=on(x,y); w=np.array([.86,.92,1.]); v=np.array([.42,.55,1.])
    for i in range(9): a=i/9*6.283+.2; d=V((math.cos(a),math.sin(a),0)); surface([p+d*(.10+.30*t)+V((0,0,.05+.30*t*t)) for t in np.linspace(0,1,9)],d.cross(V((0,0,1))),np.sin(np.linspace(.5,2.9,9))*.13,(.20,.24,.42),lambda t,u:v*(.10+.8*t**5+.5*abs(u)**7),7)
    q=p+V((0,0,.27)); t=np.linspace(0,math.pi,20); lathe([(math.sin(a)*.20,-math.cos(a)*.20) for a in t],Matrix.Translation(q),(.8,.8,.86),np.array([w*(.55+.8*(1-math.cos(a))/2) for a in t]),36); dot(q+V((-.06,-.12,.13)),.035,w*7); lamp_(q+V((0,-.1,.35)),w,8,.1)
def gate(x,y,c,n):
    """The way home: old roots that grew up either side and wound together overhead, with light running in them."""
    import lush
    from mathutils import noise as MN
    p=on(x,y,-.05); M=90; th=np.linspace(0,math.pi,M); mid=np.stack([-.84*np.sign(np.cos(th))*np.abs(np.cos(th))**.80+.07*np.sin(th*3.1),np.zeros(M),2.85*np.sin(th)**.74],1); d=np.gradient(mid,axis=0); d/=np.linalg.norm(d,axis=1,keepdims=True); up=np.array([0,1.,0]); out_=np.cross(d,up)
    bark=np.array([.22,.18,.36]); glow=[TEAL*.7+BLUE*.4,VIO*.8+BLUE*.35,TEAL]; foot=np.exp(-np.minimum(th,math.pi-th)*3.2)
    for k in range(9):
        big=k<5; a=k/5*6.283+th*((2.9,2.3,-2.5,3.3,2.7)[k%5] if big else (-5.5 if k%2 else 6.5))+.5*np.array([MN.noise(V((t*2.2,k*3.1,0))) for t in th]); r=(.13+.10*foot) if big else (.23+.05*foot); w=((.095,.12,.075,.10,.085)[k%5]*(.62+.75*foot+.28*np.array([MN.noise(V((t*4.5,k*5.3,2))) for t in th]))) if big else np.full(M,.026)
        q=[p+V(tuple(m+(o*math.cos(b)+up*math.sin(b))*e+np.array([MN.noise(V((t*3,k,5))),0,MN.noise(V((t*3,k,9)))])*.07)) for m,o,b,e,t in zip(mid,out_,a,np.broadcast_to(r,M),th)]
        stem(q,w,w,bark*(.7+.12*(k%5)),(glow[k%3]*.03)[None]*np.ones((M,1)),10)
        if big:                                  # the light in it, coming and going along the side we see
            v=[z+V((0,-1,.3)).normalized()*float(e)*.98 for z,e in zip(q,w)]; b=np.array([max(0,MN.noise(V((t*5,k*2.7,1)))*1.8+.35) for t in th]); stem(v,.004+.006*b,None,(.2,.2,.2),glow[k%3][None]*(2.2*b[:,None]),5)
    for s_ in (-1,1):
        for i in range(6):                      # its feet
            a=i/6*6.283+.3; o=p+V((s_*.86,0,.05)); e=V((math.cos(a),math.sin(a)*.8,0)); L=rng.uniform(.35,.62); stem(smooth([o+V((0,0,.42)),o+e*.17+V((0,0,.17)),o+e*L*.7+V((0,0,.06)),o+e*L+V((0,0,-.04))],12),np.linspace(.10,.03,12),None,bark,(glow[i%3]*.03),8)
        for i in range(5): o=p+V((s_*(.92+rng.uniform(-.06,.16)),-.20,.35+.34*i+rng.uniform(-.08,.08))); cap_(Matrix.Translation(o)@Matrix.Rotation(.3*s_,4,'Y'),(.20,.11,.16,.08,.12)[i],.08,(GOLD*.8+PINK*.2) if i%2 else TEAL,.8,1.,3)
    for i in range(26):                          # threads hanging from the crown
        j=int(rng.uniform(.24,.76)*M); o=p+V(tuple(mid[j]))+V((0,-.13,-.05)); l=rng.uniform(.14,.62)*(.5+abs(math.cos(th[j]))); stem([o,o+V((.01,0,-l*.5)),o+V((0,0,-l))],.007,.004,(.1,.2,.2),glow[i%3]*.5,4); dot(o+V((0,0,-l)),rng.uniform(.018,.028),glow[i%3]*5)
    for i in range(40): j=rng.randrange(M); o=p+V(tuple(mid[j]))+V((rng.uniform(-.2,.2),-.2,rng.uniform(-.1,.2))); dot(o,rng.uniform(.010,.020),glow[i%3]*rng.uniform(2,6))
    for q in ((-54,3,VIO*.7+BLUE*.4,.55),(-33,-9,TEAL*.7+BLUE*.4,.42),(40,-8,VIO*.6+PINK*.5,.45),(56,2,TEAL,.55)): lush.leafy(x+q[0]*.62,y-q[1]*.6,q[2],q[3],6)
