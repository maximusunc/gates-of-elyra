import cairo,math,random,numpy as np,cv2
W,H=1600,900; S=cairo.ImageSurface(cairo.FORMAT_RGB24,W,H); c=cairo.Context(S); R=random.Random(3); P=math.pi
h=lambda s:tuple(int(s[i:i+2],16)/255 for i in(0,2,4))
LAP,VER,MAL,TUR,CRE,INK,PLUM,ROSE,OCH,SAF=map(h,'1f3f8f b8352a 2f7a57 3fa3a0 f3e6c8 2a1a1c 5b2a55 d98a86 c98a35 e8b23a'.split())
def gold():
    g=cairo.LinearGradient(0,0,340,240); g.set_extend(cairo.EXTEND_REFLECT)
    for o,k in((0,'b8862c'),(.3,'f0cf6a'),(.5,'d3a23c'),(.75,'fbe59a'),(1,'b8862c')): g.add_color_stop_rgb(o,*h(k))
    return g
GO=gold()
def src(k): c.set_source(k) if isinstance(k,cairo.Pattern) else c.set_source_rgb(*k)
def fs(f,s=INK,w=1.6):
    if f is not None: src(f); (c.fill_preserve() if s is not None else c.fill())
    if s is not None: src(s); c.set_line_width(w); c.stroke()
def rect(x,y,w,hh,f,s=INK,lw=1.6): c.rectangle(x,y,w,hh); fs(f,s,lw)
def rr(x,y,w,hh,r,f,s=INK,lw=1.6):
    c.new_sub_path(); c.arc(x+w-r,y+r,r,-P/2,0); c.arc(x+w-r,y+hh-r,r,0,P/2); c.arc(x+r,y+hh-r,r,P/2,P); c.arc(x+r,y+r,r,P,1.5*P); c.close_path(); fs(f,s,lw)
def el(x,y,a,b,f,s=INK,lw=1.4,rot=0):
    c.save(); c.translate(x,y); c.rotate(rot); c.scale(a,b); c.new_sub_path(); c.arc(0,0,1,0,2*P); c.restore(); fs(f,s,lw)
def poly(p,f,s=INK,lw=1.5):
    c.move_to(*p[0]); [c.line_to(*q) for q in p[1:]]; c.close_path(); fs(f,s,lw)
def blob(p,f,s=INK,lw=1.5,close=True):       # smooth closed curve
    n=len(p); g=lambda i:p[i%n]; c.move_to(*p[0])
    for i in range(n if close else n-1):
        a,b,d,e=(g(i-1),g(i),g(i+1),g(i+2)) if close else (p[max(i-1,0)],p[i],p[i+1],p[min(i+2,n-1)])
        c.curve_to(b[0]+(d[0]-a[0])/6,b[1]+(d[1]-a[1])/6,d[0]-(e[0]-b[0])/6,d[1]-(e[1]-b[1])/6,*d)
    if close: c.close_path()
    fs(f,s,lw)
def rosette(x,y,r,a,b,n=8):
    for i in range(n): el(x+r*.6*math.cos(i*2*P/n),y+r*.6*math.sin(i*2*P/n),r*.42,r*.22,a,None,rot=i*2*P/n)
    el(x,y,r*.27,r*.27,b,None)
def pattern(kind,x0,y0,x1,y1,a,b,st=26):
    j=0; y=y0
    while y<y1+st:
        x=x0-(st/2 if j%2 else 0)
        while x<x1+st:
            if kind=='star':
                for q in(0,P/4): c.save(); c.translate(x,y); c.rotate(q); rect(-st*.22,-st*.22,st*.44,st*.44,a,None); c.restore()
                el(x,y,st*.1,st*.1,b,None)
            if kind=='flower': rosette(x,y,st*.30,a,b,6)
            if kind=='dia': poly([(x,y-st*.3),(x+st*.3,y),(x,y+st*.3),(x-st*.3,y)],a,None); el(x,y,st*.08,st*.08,b,None)
            x+=st
        y+=st*.72; j+=1
def band(x,y,w,hh,a,b,d):         # an ornamented strip
    rect(x,y,w,hh,a,GO,2.4); n=max(1,round(w/(hh*1.5)))
    for i in range(n):
        xx=x+w*(i+.5)/n; poly([(xx-hh*.55,y+hh/2),(xx,y+hh*.18),(xx+hh*.55,y+hh/2),(xx,y+hh*.82)],b,None); el(xx,y+hh/2,hh*.13,hh*.13,d,None)
        el(x+w*i/n,y+hh/2,hh*.13,hh*.13,d,None)
def archpath(x,y,w,hh,spring,cusps=9):   # cusped, pointed; x centre, y floor
    L,Rr=x-w/2,x+w/2; ys=y-spring; top=y-hh; pts=[]
    c.move_to(L,y); c.line_to(L,ys)
    N=cusps
    def on(t):  # t 0..1 round the arch
        a=abs(2*t-1); s=-1 if t<.5 else 1; u=1-a; return (x+s*(w/2)*(1-u**1.7), ys-(ys-top)*(1-(1-u)**1.75))
    for i in range(N):
        a,b=on(i/N),on((i+1)/N); mx,my=(a[0]+b[0])/2,(a[1]+b[1])/2; cx,cy=x,ys-10; dx,dy=mx-cx,my-cy; q=1.0+.13
        c.curve_to(a[0]+(cx+dx*q-a[0])*.6,a[1]+(cy+dy*q-a[1])*.9,b[0]+(cx+dx*q-b[0])*.6,b[1]+(cy+dy*q-b[1])*.9,*b)
    c.line_to(Rr,y); c.close_path()
SK=['a86f48','f0c9a4','7a4a30','e3b48c','d9a57c','8a5a3c']
def face(x,y,r,skin,dirn=1,back=False):
    if back: return
    ex=x+dirn*r*.18
    for q in(-1,1):
        X=ex+q*r*.40; c.move_to(X-r*.20,y+r*.02); c.curve_to(X-r*.08,y-r*.17,X+r*.10,y-r*.17,X+r*.21,y+r*.02); src(INK); c.set_line_width(1.6); c.stroke(); el(X+dirn*r*.03,y+r*.0,r*.085,r*.10,INK,None)
        c.move_to(X-r*.2,y-r*.27); c.curve_to(X-r*.05,y-r*.38,X+r*.1,y-r*.36,X+r*.22,y-r*.26); src(INK); c.set_line_width(1.3); c.stroke(); el(X+q*r*.12,y+r*.30,r*.16,r*.10,tuple(np.array(skin)*.75+np.array(VER)*.25),None)
    c.move_to(ex+dirn*r*.04,y+r*.05); c.line_to(ex+dirn*r*.10,y+r*.24); c.line_to(ex-dirn*r*.02,y+r*.26); src(INK); c.set_line_width(1.1); c.stroke()
    c.move_to(ex-r*.13,y+r*.47); c.curve_to(ex-r*.04,y+r*.55,ex+r*.1,y+r*.55,ex+r*.17,y+r*.45); src(VER); c.set_line_width(2); c.stroke()
def person(x,y,sz,skin,hair,robe,trim,pat='dia',d=1,back=False,hat=None,hc=VER,hold=None,half=False,step=0,beard=False,under=CRE,long=False):
    """standing at (x,y) feet; sz = height"""
    skin=h(skin) if isinstance(skin,str) else skin; hair=h(hair); u=sz/100
    X=lambda a:x+a*u*d; Y=lambda a:y-a*u
    if not half:
        for q in(-1,1): blob([(X(q*7-5+q*step),Y(16)),(X(q*7+5+q*step),Y(16)),(X(q*7+5+q*step*1.5),Y(3)),(X(q*7+11+q*step*1.5),Y(1)),(X(q*7-5+q*step*1.5),Y(0))],hc if hc!=robe else PLUM)
    if long and not back: blob([(X(-16),Y(80)),(X(-19),Y(58)),(X(-12),Y(50)),(X(12),Y(50)),(X(18),Y(58)),(X(16),Y(80))],hair)
    hem=10 if not half else 14; pts=[(X(-10),Y(60)),(X(-15),Y(46)),(X(-15),Y(34)),(X(-21),Y(hem+3)),(X(-10),Y(hem)),(X(4),Y(hem-1)),(X(20),Y(hem+3)),(X(15),Y(34)),(X(15),Y(46)),(X(10),Y(60))]
    blob(pts,robe); c.save()
    n=len(pts); c.move_to(*pts[0]); [c.line_to(*q) for q in pts[1:]]; c.close_path(); c.clip(); pattern(pat,x-26*u,y-64*u,x+26*u,y,trim,GO,13*u); c.restore()
    c.move_to(X(-20.5),Y(hem+4)); c.curve_to(X(-8),Y(hem),X(8),Y(hem),X(19.5),Y(hem+4)); c.set_source(GO); c.set_line_width(3*u); c.stroke()
    poly([(X(-14.6),Y(39)),(X(14.6),Y(39)),(X(15),Y(33)),(X(-15),Y(33))],trim,INK,1.2)                    # sash
    # arms
    hx,hy=(X(22),Y(40)) if hold else (X(17),Y(27))
    for q in(-1,1):
        e=(X(q*19),Y(42)); f_=(hx,hy) if q==1 else (X(-15),Y(30))
        blob([(X(q*7),Y(60)),(X(q*13),Y(58)),(e[0]+3*u*q*d,e[1]),(f_[0]+3*u,f_[1]+2*u),(f_[0]-4*u,f_[1]+3*u),(X(q*12),Y(43)),(X(q*8),Y(50))],robe); el(f_[0],f_[1]+2*u,3.4*u,3.2*u,skin)
    if not back: poly([(X(-6),Y(61)),(X(6),Y(61)),(X(1),Y(50))],under,INK,1.1)
    hy_=Y(76); r=16.5*u
    if not back:
        el(x,hy_,r,r*.98,skin)
        blob([(x-r*1.05,hy_+r*.25),(x-r*1.05,hy_-r*.55),(x-r*.4,hy_-r*1.12),(x+r*.4,hy_-r*1.12),(x+r*1.05,hy_-r*.55),(x+r*1.05,hy_+r*.25),(x+r*.82,hy_-r*.30),(x+d*r*.15,hy_-r*.55),(x-r*.82,hy_-r*.30)],hair)
        face(x,hy_+r*.12,r,skin,d)
        if beard: blob([(x-r*.85,hy_+r*.35),(x-r*.35,hy_+r*.50),(x+r*.15*d,hy_+r*.42),(x+r*.45,hy_+r*.50),(x+r*.85,hy_+r*.35),(x+r*.55,hy_+r*1.15),(x+d*r*.1,hy_+r*1.55),(x-r*.5,hy_+r*1.15)],hair); c.move_to(x-r*.1,hy_+r*.66); c.line_to(x+r*.25*d,hy_+r*.66); src(VER); c.set_line_width(2); c.stroke()
    else: el(x,hy_-r*.05,r*1.05,r*1.05,hair); 
    if hat=='turban':
        blob([(x-r*1.15,hy_-r*.30),(x-r*1.2,hy_-r*.95),(x-r*.3,hy_-r*1.55),(x+r*.6,hy_-r*1.45),(x+r*1.2,hy_-r*.85),(x+r*1.12,hy_-r*.30),(x,hy_-r*.62)],hc)
        for q in(-.6,-.1,.4): c.move_to(x+q*r-r*.35,hy_-r*.5); c.curve_to(x+q*r,hy_-r*.9,x+q*r+r*.3,hy_-r*1.1,x+q*r+r*.45,hy_-r*1.35); c.set_source(GO); c.set_line_width(2); c.stroke()
        el(x+d*r*.1,hy_-r*.78,3.2*u,3.8*u,TUR if hc!=TUR else VER)
    if hat=='cap': blob([(x-r*1.02,hy_-r*.42),(x-r*.8,hy_-r*1.15),(x,hy_-r*1.5),(x+r*.8,hy_-r*1.15),(x+r*1.02,hy_-r*.42),(x,hy_-r*.68)],hc); c.move_to(x-r*1.0,hy_-r*.5); c.curve_to(x-r*.4,hy_-r*.75,x+r*.4,hy_-r*.75,x+r*1.0,hy_-r*.5); c.set_source(GO); c.set_line_width(3.5*u); c.stroke()
    if hat=='veil': blob([(x-r*1.1,hy_-r*.2),(x-r*.9,hy_-r*1.0),(x,hy_-r*1.32),(x+r*.9,hy_-r*1.0),(x+r*1.1,hy_-r*.2),(x+r*.85,hy_-r*.4),(x,hy_-r*.78),(x-r*.85,hy_-r*.4)],hc); [blob([(x-d*r*1.05,hy_-r*.3),(x-d*r*1.5,hy_+r*.8),(x-d*r*1.35,hy_+r*2.0),(x-d*r*.85,hy_+r*1.2)],hc)]
    if hat=='bun': el(x,hy_-r*1.25,r*.42,r*.38,hair); c.move_to(x-r*.4,hy_-r*1.0); c.line_to(x+r*.4,hy_-r*1.0); c.set_source(GO); c.set_line_width(3); c.stroke()
    if hold: hold(hx+2*u*d,hy,u)
# ------- sky & roofs
g=cairo.LinearGradient(0,0,0,170); g.add_color_stop_rgb(0,*h('f2d27a')); g.add_color_stop_rgb(1,*h('e9b95a')); src(GO); c.paint(); c.set_source_rgba(.95,.80,.45,.35); c.paint()
def cloud(x,y,s,k):
    for i,(dx,r) in enumerate(((-30,13),(-12,19),(10,16),(28,11))): el(x+dx*s,y-(r-10)*s*.4,r*s,r*s*.72,k,VER if i%2 else LAP,1.3)
cloud(330,34,1,CRE); cloud(1130,30,1.1,h('f0cdb8')); cloud(735,24,.8,h('cfe0dc'))
def dome(x,y,r,k,t):
    blob([(x-r*.78,y),(x-r,y-r*.45),(x-r*.62,y-r*1.05),(x,y-r*1.62),(x+r*.62,y-r*1.05),(x+r,y-r*.45),(x+r*.78,y)],k,INK,2); 
    for q in(-.5,0,.5): c.move_to(x+q*r*1.3,y); c.curve_to(x+q*r*1.9,y-r*.6,x+q*r*.9,y-r*1.1,x,y-r*1.6); c.set_source(GO); c.set_line_width(2); c.stroke()
    c.move_to(x,y-r*1.6); c.line_to(x,y-r*1.95); c.set_source(GO); c.set_line_width(3); c.stroke(); el(x,y-r*1.95,4,5,GO); band(x-r*.82,y-2,r*1.64,15,t,CRE,VER)
def cypress(x,y,s): blob([(x-13*s,y),(x-17*s,y-45*s),(x-8*s,y-95*s),(x,y-125*s),(x+8*s,y-95*s),(x+17*s,y-45*s),(x+13*s,y)],h('1f5a45'),INK,1.6); [blob([(x-9*s,y-k*s),(x,y-(k+9)*s),(x+9*s,y-k*s)],None,h('5fa06a'),1.6,False) for k in range(12,100,13)]
for x,s in((60,1.0),(430,.9),(1190,.95),(1555,1.)): cypress(x,150,s)
dome(215,112,44,TUR,LAP); dome(805,112,50,LAP,VER); dome(1010,116,30,ROSE,MAL); dome(1370,112,44,MAL,LAP); dome(590,116,30,OCH,VER)
rect(0,118,W,30,h('e2b48a')); band(0,120,W,26,LAP,TUR,SAF)
for i in range(41): x=i*40; poly([(x-15,120),(x-15,108),(x-8,98),(x,92),(x+8,98),(x+15,108),(x+15,120)],h('d98f6a'),INK,1.4); el(x,108,3.5,4.5,GO,None)
# ------- the street front
rect(0,146,W,330,h('e8b99a'),None); pattern('flower',0,160,W,470,h('d99a80'),h('b8604a'),24)
# ------- floor of tiles, tipped up toward you
rect(0,470,W,430,h('e9d9b8'),None)
t=58
for j in range(-1,9):
    for i in range(-1,29):
        x=i*t+(t/2 if j%2 else 0); y=478+j*t*.86+t/2
        poly([(x+t*.55*math.cos(q*P/3+P/6),y+t*.55*math.sin(q*P/3+P/6)) for q in range(6)],[h('efe0c0'),h('e6d2ac'),h('dfc9a4')][(i+2*j)%3],h('c9a678'),1.2)
        c.save(); c.translate(x,y); [ (c.rotate(P/3),poly([(0,-t*.27),(t*.055,-t*.10),(0,-t*.03),(-t*.055,-t*.10)],TUR if (i+j)%2 else h('c8694f'),None)) for q in range(6)]; c.restore(); el(x,y,3,3,GO,None)
# ------- shops
SX=[205,602,998,1395]; w=352; FL=478
JW=[(LAP,h('16306f'),SAF,TUR),(h('8f2540'),h('741a34'),h('d9727a'),SAF),(h('2a6a4c'),h('1f573d'),h('7fb56a'),ROSE),(PLUM,h('49204a'),h('a86aa0'),SAF)]
KP=[]
for i,x in enumerate(SX):
    a,b,p1,p2=JW[i]
    rect(x-w/2-14,160,w+28,FL-160,h('f0dcb4'),INK,2); band(x-w/2-10,164,w+20,30,[VER,LAP,PLUM,MAL][i],CRE,SAF)
    for q in(-1,1): band_x=x+q*(w/2-2)-10; rect(band_x,196,20,FL-196,[TUR,ROSE,SAF,TUR][i],GO,2); [el(band_x+10,206+k*20,4.5,6.5,[LAP,VER,MAL,PLUM][i],GO,1) for k in range(14)]
    c.save(); c.rectangle(x-w/2+12,196,w-24,FL-196); c.clip(); pattern('star',x-w/2,196,x+w/2,290,h('dcb77e'),VER,22); c.restore()
    archpath(x,FL,w-34,272,176); c.save(); c.clip_preserve(); src(b); c.fill(); pattern('flower',x-w/2,200,x+w/2,FL,a,p1,30); c.restore()
    archpath(x,FL,w-34,272,176); c.set_source(GO); c.set_line_width(6); c.stroke_preserve(); src(INK); c.set_line_width(1.2); c.stroke()
    for yy in(300,346): rect(x-w/2+22,yy,w-44,7,h('b8763f'),INK,1.2)
def jar(x,y,k,s=1,t=0):
    if t==0: blob([(x-5*s,y),(x-10*s,y-12*s),(x-4*s,y-22*s),(x-4*s,y-30*s),(x+4*s,y-30*s),(x+4*s,y-22*s),(x+10*s,y-12*s),(x+5*s,y)],k,INK,1.3); c.move_to(x-8*s,y-13*s); c.line_to(x+8*s,y-13*s); c.set_source(GO); c.set_line_width(2); c.stroke()
    if t==1: blob([(x-7*s,y),(x-12*s,y-16*s),(x-7*s,y-26*s),(x+7*s,y-26*s),(x+12*s,y-16*s),(x+7*s,y)],k,INK,1.3); [el(x+q*s,y-14*s,2*s,2.6*s,GO,None) for q in(-6,0,6)]
    if t==2: poly([(x-4*s,y),(x-4*s,y-18*s),(x-2*s,y-24*s),(x-2*s,y-32*s),(x+2*s,y-32*s),(x+2*s,y-24*s),(x+4*s,y-18*s),(x+4*s,y)],k,INK,1.2)
def lamp(x,y,k,s=1,L=26):
    c.move_to(x,y-L); c.line_to(x,y); src(INK); c.set_line_width(1.5); c.stroke()
    g=cairo.RadialGradient(x,y+14*s,2,x,y+14*s,46*s); g.add_color_stop_rgba(0,1,.86,.45,.75); g.add_color_stop_rgba(1,1,.8,.4,0); c.set_source(g); c.arc(x,y+14*s,46*s,0,2*P); c.fill()
    blob([(x-5*s,y),(x-13*s,y+12*s),(x-7*s,y+27*s),(x+7*s,y+27*s),(x+13*s,y+12*s),(x+5*s,y)],k,INK,1.4); [ (c.move_to(x+q*s*.5,y+1),c.curve_to(x+q*1.3*s,y+9*s,x+q*1.1*s,y+18*s,x+q*.6*s,y+26*s),c.set_source(GO),c.set_line_width(1.6),c.stroke()) for q in(-7,0,7)]; el(x,y+30*s,2.5*s,3*s,GO)
x=SX[0]
for k in range(11): jar(x-140+k*28,300,[TUR,VER,SAF,h('7fa8e0'),ROSE,h('7fc08a')][k%6],.85,2 if k%2 else 0)
for k in range(11): jar(x-140+k*28,346,[SAF,h('7fa8e0'),VER,h('7fc08a'),TUR,ROSE][k%6],.95,0 if k%2 else 2)
for k,(dx,yy) in enumerate(((-118,262),(-62,240),(0,226),(62,240),(118,262))): lamp(x+dx,yy,[SAF,VER,h('a8e0d0'),ROSE,SAF][k],1.05,30)
person(x,470,215,SK[0],'2b1c16',MAL,h('8fc79a'),'flower',1,hat='turban',hc=CRE,half=True,beard=True)
x=SX[1]
for r_,yy in enumerate((300,346)):
    for k in range(7):
        for q in range(3): rr(x-146+k*43,yy-12-q*11,36,11,4,[VER,SAF,TUR,h('b28ad0'),CRE,MAL][(k+r_*2+q*(k%2))%6],INK,1.1)
def coat(x,y,k,t):
    blob([(x-9,y),(x-26,y+10),(x-38,y+44),(x-27,y+50),(x-19,y+30),(x-24,y+78),(x+24,y+78),(x+19,y+30),(x+27,y+50),(x+38,y+44),(x+26,y+10),(x+9,y)],k,INK,1.6); c.move_to(x,y+2); c.line_to(x,y+76); c.set_source(GO); c.set_line_width(3); c.stroke(); [rosette(x+q,y+v,7,t,GO,6) for q in(-13,13) for v in(26,46,66)]
coat(x-112,226+34,LAP,TUR); coat(x+112,226+34,TUR,CRE)
person(x,470,212,SK[1],'8a3f26',SAF,VER,'dia',-1,hat='veil',hc=TUR,half=True)
x=SX[2]
for r_,yy in enumerate((300,346)):
    for k in range(8): jar(x-138+k*39.5,yy,[OCH,TUR,CRE,VER,h('7fa8e0'),SAF,ROSE,MAL][(k*3+r_)%8],1.0,(k+r_)%2)
lamp(x-70,238,SAF,1.05,34); lamp(x+70,238,ROSE,1.05,34)
for k,(kk,t_) in enumerate(((VER,SAF),(LAP,CRE),(SAF,VER))): rr(x+62+k*27,346-0,23,86,7,kk,INK,1.5); [poly([(x+73+k*27,356+q*20),(x+80+k*27,364+q*20),(x+73+k*27,372+q*20),(x+66+k*27,364+q*20)],t_,None) for q in range(4)]
rr(x-40,398,46,40,5,h('9a6236')); el(x-17,398,26,8,VER)      # the empty stool
x=SX[3]
for k in range(6):
    xx=x-132+k*22; c.move_to(xx,440); c.curve_to(xx+3,360,xx+10,300,xx+26,238+k*2); src([h('c79a55'),h('8a4a2a'),h('d9b070'),h('b8352a'),h('6fa070'),h('c79a55')][k]); c.set_line_width(5); c.stroke(); el(xx+1,412,6,6,GO)
for r_,yy in enumerate((300,346)):
    for k in range(4): (el(x+36+k*31,yy-11,10,11,[VER,TUR,SAF,CRE][(k+r_)%4]),el(x+36+k*31,yy-16,8,5,CRE,None)) if r_ else jar(x+36+k*31,yy,[SAF,h('9aa6a8'),OCH,TUR][k],.9,1)
lamp(x+92,250,SAF,1.0,30)
person(x+6,470,214,SK[2],'cfc6b8',VER,SAF,'star',-1,hat='cap',hc=TUR,half=True,beard=True)
# counters
for i,x in enumerate(SX):
    rect(x-w/2-6,436,w+12,16,h('e9cf98'),INK,1.8); rect(x-w/2-2,452,w+4,58,JW[i][0],INK,2); 
    n=6
    for k in range(n):
        xx=x-w/2+(k+.5)*w/n; archx=(w/n-10)
        rr(xx-archx/2,458,archx,46,10,JW[i][1],GO,2); rosette(xx,481,15,JW[i][2],JW[i][3],8)
    band(x-w/2-6,508,w+12,13,VER if i!=1 else LAP,SAF,CRE)
x=SX[0]; [jar(x-140+k*30,438,[SAF,TUR,VER][k],1.15,0) for k in range(3)]; lamp(x+128,408,SAF,1.0,0); lamp(x+92,410,h('a8e0d0'),.85,0)
x=SX[1]; [ (rr(x-150+k*24,414,20,24,6,[VER,CRE,TUR,SAF][k]),el(x-140+k*24,416,9,4,GO,INK,1)) for k in range(4)]; jar(x+124,438,CRE,1.2,1); el(x+124,404,15,8,VER)
x=SX[2]; poly([(x-86,398),(x+22,398),(x+26,440),(x-90,440)],CRE,VER,2.4); c.select_font_face('DejaVu Serif',0,1); c.set_font_size(15); src(VER); c.move_to(x-78,418); c.show_text('Back soon'); c.select_font_face('DejaVu Serif',1,0); c.set_font_size(12); src(LAP); c.move_to(x-74,433); c.show_text('gone for tea'); jar(x-128,438,OCH,1.2,1)
x=SX[3]; c.save(); c.translate(x-118,430); c.rotate(-.15); rr(-26,-4,34,8,2,h('b9c4c6')); rr(8,-6,24,12,4,h('9a6236')); c.restore(); jar(x-60,438,h('6f9a8a'),1.1,1); el(x+128,430,15,9,GO); el(x+128,429,11,6,CRE); c.save(); c.translate(x+86,430); c.rotate(-.2); rr(-26,-6,30,12,3,GO); rr(2,-8,24,16,4,VER); c.restore()
# awnings: flat scalloped cloths over each arch
for i,x in enumerate(SX):
    A,B=[(TUR,CRE),(VER,CRE),(MAL,h('f3e0b0')),(SAF,h('fbf0d4'))][i]; n=11; ww=w+20; x0=x-ww/2
    for k in range(n):
        a=x0+ww*k/n; b=a+ww/n; ta=x+(a-x)*.93; tb=x+(b-x)*.93; k_=A if k%2==0 else B
        c.move_to(ta,152); c.line_to(tb,152); c.line_to(b,196); c.curve_to(b-3,214,a+3,214,a,196); c.close_path(); fs(k_,INK,1.4); el((a+b)/2,201,3,3,GO if k%2==0 else VER,None)
    c.move_to(x0,194); c.line_to(x0+ww,194); c.set_source(GO); c.set_line_width(3); c.stroke()
# ------- the lane
def shade(x,y,a=30,b=8): c.save(); c.translate(x,y); c.scale(a,b); c.arc(0,0,1,0,2*P); c.restore(); c.set_source_rgba(.35,.15,.10,.22); c.fill()
# fountain, seen flat like a plan with its jets
x,y=165,724; 
for r,k in((132,h('e7c79c')),(114,LAP),(108,TUR)): poly([(x+r*math.cos(q*P/4+P/8),y+r*.72*math.sin(q*P/4+P/8)) for q in range(8)],k,GO if r==114 else INK,2.6)
for r in(88,66,44): 
    for q in range(16): a=q*P/8+(r%3); c.new_sub_path(); c.arc(x+r*math.cos(a),y+r*.7*math.sin(a),9,P*1.1,P*1.9); src(CRE); c.set_line_width(1.6); c.stroke()
blob([(x-20,y+12),(x-10,y-18),(x-8,y-40),(x+8,y-40),(x+10,y-18),(x+20,y+12)],h('e7c79c')); el(x,y-44,40,12,h('f0dcb4')); el(x,y-46,32,8,TUR)
for q in(-34,-18,0,18,34): c.move_to(x,y-50); c.curve_to(x+q*.3,y-104,x+q,y-94,x+q*1.25,y-52+abs(q)*.1); src(CRE); c.set_line_width(3); c.stroke()
def tea(hx,hy,u): el(hx+3,hy-3,7*u,5*u,CRE); [ (c.move_to(hx+3+q,hy-9),c.curve_to(hx+q-3,hy-16,hx+q+8,hy-20,hx+q+2,hy-28),src(CRE),c.set_line_width(1.6),c.stroke()) for q in(-2,4)]
def basket(hx,hy,u): rr(hx-6*u,hy+3*u,20*u,13*u,4,h('b8763f')); [el(hx-1*u+q*6*u,hy+2*u,4*u,4*u,k) for q,k in enumerate((VER,SAF,MAL))]
def folk(x,y,*a,**k): shade(x,y,34,8); person(x,y,*a,**k)
folk(520,650,148,SK[1],'c8803a',LAP,TUR,'star',1,back=True,hc=VER)
folk(612,640,134,SK[5],'20160f',SAF,VER,'flower',-1,back=True,hat='cap',hc=PLUM)
folk(1448,650,146,SK[1],'e6c06a',ROSE,VER,'dia',-1,back=True,hc=LAP,hat='bun')
folk(330,772,150,SK[4],'4a2a1c',MAL,SAF,'dia',-1,hat='turban',hc=VER,hold=tea)
folk(1190,738,150,SK[3],'6a3a20',h('c8603f'),SAF,'flower',-1,hat='veil',hc=CRE,hold=basket,step=4,long=True)
folk(742,790,154,SK[3],'5a3420',TUR,CRE,'dia',1,step=4,hc=PLUM)      # you
def fox(x,y,s):
    F_=h('d8702c'); shade(x,y+2,52*s,8*s)
    blob([(x-34*s,y-30*s),(x-62*s,y-42*s),(x-84*s,y-70*s),(x-80*s,y-92*s),(x-60*s,y-84*s),(x-42*s,y-58*s),(x-26*s,y-40*s)],F_,INK,1.8); blob([(x-84*s,y-70*s),(x-80*s,y-92*s),(x-62*s,y-85*s),(x-70*s,y-76*s)],CRE,INK,1.4)
    for q,l in((-28,-6),(-18,5),(16,-5),(27,7)): blob([(x+(q-5)*s,y-24*s),(x+(q+5)*s,y-24*s),(x+(q+l+4)*s,y-2*s),(x+(q+l-3)*s,y)],h('4a2620') ,INK,1.5)
    blob([(x-36*s,y-30*s),(x-28*s,y-46*s),(x,y-46*s),(x+24*s,y-52*s),(x+36*s,y-40*s),(x+30*s,y-22*s),(x,y-20*s),(x-28*s,y-19*s)],F_,INK,1.8); [rosette(x+q*s,y-34*s,6*s,h('f0a860'),GO,6) for q in(-20,0)]
    for q in(26,42): poly([(x+q*s,y-68*s),(x+(q+4)*s,y-90*s),(x+(q+13)*s,y-70*s)],F_,INK,1.6)
    blob([(x+20*s,y-58*s),(x+26*s,y-72*s),(x+44*s,y-74*s),(x+56*s,y-62*s),(x+74*s,y-50*s),(x+54*s,y-44*s),(x+34*s,y-42*s)],F_,INK,1.8); blob([(x+34*s,y-43*s),(x+52*s,y-54*s),(x+73*s,y-50*s),(x+54*s,y-44*s)],CRE,None); el(x+74*s,y-51*s,3.4*s,3*s,INK,None)
    c.move_to(x+42*s,y-61*s); c.curve_to(x+46*s,y-65*s,x+51*s,y-64*s,x+53*s,y-59*s); src(INK); c.set_line_width(2.4); c.stroke()
fox(890,806,.92)
# carpet and fruit
x0,y0,ww,hh=1010,784,330,100
rect(x0,y0,ww,hh,VER,INK,2); band(x0+5,y0+5,ww-10,14,LAP,SAF,CRE); band(x0+5,y0+hh-19,ww-10,14,LAP,SAF,CRE); c.save(); c.rectangle(x0+6,y0+20,ww-12,hh-40); c.clip(); pattern('flower',x0,y0+20,x0+ww,y0+hh-20,h('e8907a'),SAF,20); c.restore()
blob([(x0+ww/2-80,y0+50),(x0+ww/2-30,y0+28),(x0+ww/2,y0+23),(x0+ww/2+30,y0+28),(x0+ww/2+80,y0+50),(x0+ww/2+30,y0+72),(x0+ww/2,y0+77),(x0+ww/2-30,y0+72)],LAP,GO,3); rosette(x0+ww/2,y0+50,22,SAF,VER,10)
def fruit(x,y,k):
    for l in range(4):
        for q in range(6-l): el(x+(q-(5-l)/2)*17,y-l*13,9.5,9.5,k); el(x+(q-(5-l)/2)*17-3,y-l*13-3,2.4,2.4,CRE,None)
    poly([(x-58,y+4),(x+58,y+4),(x+46,y+42),(x-46,y+42)],h('b8763f')); band(x-52,y+14,104,12,MAL,SAF,CRE)
fruit(1440,770,VER); fruit(1560,780,SAF); fruit(1500,846,h('8fb04a'))
# ------- paper, and the age of it
S.flush(); im=np.ndarray((H,W,4),np.uint8,S.get_data())[...,:3].astype('f')/255
n=np.random.default_rng(1).normal(size=(H,W)).astype('f'); g=cv2.GaussianBlur(n,(0,0),1.1)*1.9+cv2.GaussianBlur(n,(0,0),14)*9
im=np.clip(im*(1+g[...,None]*.022),0,1); im=im*np.array([.965,.985,1.0],'f')
cv2.imwrite('jewel.png',(im*255).astype('u1'))
