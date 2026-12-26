"""Bakes the Bazaar's own people in the same line. The crowd and the keepers, a sheet each: standing, then eight steps, facing us, east and
away. keepers.png has every keeper behind their counter, two to a row in the order of layout.SHOPS: two ways of standing, bent down to fetch
their board, and holding it. sat.png: people sat down. Feet are 8 px above a cell's bottom edge; 3 texels a px. And boards.png, each
keeper's "back soon" (40 by 22 px, 6 texels a px, four to a row). Usage: python people.py <out dir> [sheet ...]"""
import sys,os
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
OUT=os.path.abspath(sys.argv[1]); WHICH=sys.argv[2:]
from kit import *
import cv2
TX=3; CW,CH,FOOT=44,50,8; S=25.
crowd=dict(
 a=dict(sc=1.42,a=('e8bd96','4a2a1c','2a5a9a','2a5a9a','f0c94a','scarf','f3e0b8')), b=dict(sc=1.44,a=('8a5a3c','20160f','e8a62e','e8a62e','8f2540','turb','f3e6c4')),
 c=dict(sc=1.12,a=('8a5a3c','20160f','c8553d'),k=dict(legs='3f6f73')), d=dict(sc=1.44,a=('f0c9a4','d9a040','8a5a9a','8a5a9a','f3e0b8'),k=dict(bun=True)),
 e=dict(sc=1.44,a=('c98f66','6a3a20','d8703a','d8703a','f3e0b8','scarf','2f9a98'),k=dict(carry='basket')), f=dict(sc=1.46,a=('d9a57c','4a2a1c','3f6f4a','e8d3ae','3f6f4a','fez','b8352a'),k=dict(beard='6a4a34')),
 g=dict(sc=1.44,a=('7a4a30','20160f','f0e0b8','f0e0b8','1f5f9a','turb','1f5f9a'),k=dict(op=True)), h=dict(sc=1.40,a=('7a4a30','20160f','b8352a','b8352a','f0c94a','turb','e8a62e')),
 i=dict(sc=1.46,a=('a86f48','2b1c16','5a3f7a','c9a06a','5a3f7a','turb','2f9a98'),k=dict(beard='2b1c16')), j=dict(sc=1.36,a=('f0c9a4','cfc6b8','2f7f86','2f7f86','f0c98a','scarf','8f2540')),
 k=dict(sc=1.14,a=('e8bd96','8a3f26','2f9a98'),k=dict(legs='6a4a34')), l=dict(sc=1.45,a=('5f3a26','20160f','e8a62e','f3e0b0','b8352a'),k=dict(bun=True,carry='basket')),
 nim=dict(sc=1.36,a=('e0a66f','9a948c','7a5a96','c9603d','d0a33a'),k=dict(bun=True,carry='basket')),                 # the far-road pedlar
 benedek=dict(sc=1.40,a=('c98f66','d8d2c6','c9603d','e8d3ae','8f2540'),k=dict(beard='d8d2c6',hat='wide')))         # who minds the oranges
UP1=(1,(.22,-.12,.52),(.14,-.27,.60)); UP2=(1,(.24,-.10,.55),(.30,-.22,.70)); OV1=(-1,(-.24,-.10,.55),(-.24,-.26,.66)); OV2=(-1,(-.24,-.08,.50),(-.16,-.25,.48))
HOLD={-1:((-.23,-.13,.52),(-.17,-.29,.50)),1:((.23,-.13,.52),(.17,-.29,.50))}; DOWN={-1:((-.20,-.16,.44),(-.12,-.26,.30)),1:((.20,-.16,.44),(.12,-.26,.30))}
keepers=dict(      # size, look, more, what's on their head, how they stand
 tea=(1.44,('8a5a3c','20160f','2f7f86','2f7f86','f0c94a'),dict(),('scarf','e8a62e'),(OV1,OV2)), baker=(1.42,('f0c9a4','cfc6b8','f3e6c4'),dict(legs='5a4636',apron='b8352a'),('turb','f6ecd2'),(OV2,OV1)),
 fishmonger=(1.52,('c98f66','20160f','1f5f9a'),dict(legs='3f4f5a',apron='d9e4e4',beard='20160f'),None,(UP1,UP2)), rods=(1.5,('7a4a30','cfc6b8','5f8f4a'),dict(legs='5a4636',beard='cfc6b8',hat='wide'),None,(UP2,UP1)),
 tinker=(1.44,('d9a57c','8a3f26','8f2540'),dict(legs='4a3a4a',apron='8a6a4a',bun=True),None,(OV1,UP1)), carpenter=(1.5,('5f3a26','20160f','e8a62e'),dict(legs='3f4f5a',apron='a8703f'),('scarf','b8352a'),(UP2,OV1)),
 potter=(1.46,('d9a57c','4a2a1c','c9772c'),dict(apron='f3e6c4',legs='4a3a4a'),None,(OV1,OV2)), glass=(1.46,('f0c9a4','d9a040','1f5f9a'),dict(legs='4a3a4a',apron='6a4a34',bun=True),None,(UP1,OV2)),
 lamps=(1.46,('f0c9a4','6a3320','2f9a98','2f9a98','e8a62e'),dict(),('scarf','f0c94a'),(OV1,UP2)), weaver=(1.5,('a86f48','2b1c16','8f2540','8f2540','f0c98a'),dict(beard='2b1c16'),('turb','3f6f4a'),(UP1,OV1)),
 tailor=(1.44,('c98f66','20160f','8a3a5a','8a3a5a','f0c94a'),dict(bun=True),None,(UP1,UP2)), hatter=(1.46,('8a5a3c','20160f','5a3f7a','e8a62e','5a3f7a'),dict(op=True),('fez','b8352a'),(OV1,UP1)),
 music=(1.46,('5f3a26','20160f','e8a62e','e8a62e','1f5f9a'),dict(),('turb','1f5f9a'),(UP2,OV2)), toys=(1.40,('e8bd96','8a3f26','d8452a'),dict(legs='1f5f9a',apron='f0c94a',hat='beanie'),None,(UP1,UP2)),
 odd=(1.48,('c98f66','cfc6b8','2a2f5a','2a2f5a','e8b23a'),dict(beard='cfc6b8'),('fez','5a3f7a'),(OV2,UP2)), gardener=(1.44,('7a4a30','20160f','6f9a4a'),dict(legs='5a4636',apron='f3e6c4',hat='wide'),None,(OV1,OV2)))
SHORT=dict(tea='for more water',baker='feeding someone',fishmonger='fish has come in',rods='testing a line',tinker='chasing a rattle',carpenter='choosing a plank',potter='looking at mud',glass='cooling down',lamps='lighting lamps',weaver='at the vats',tailor='matching thread',hatter='looking at hats',music='heard something',toys='playing',odd='or already',gardener='talking to plants')
sat=[(.3,1.42,'c98f66','cfc6b8','8f2540','2f7f86',('turb','f3e6c4','d8452a')),(-.4,1.40,'f0c9a4','4a2a1c','2f9a98','b8352a',('scarf','f0c94a')),(-.2,1.36,'d9a57c','cfc6b8','5a3f7a','e8a62e',('scarf','5a3f7a')),(.5,1.44,'5f3a26','20160f','e8a62e','8a5a9a',('fez','b8352a'))]
s=start(1,1); s.view_settings.view_transform='Standard'; s.cycles.use_denoising=False; s.cycles.max_bounces=0; vl=bpy.context.view_layer; vl.use_pass_normal=vl.use_pass_diffuse_color=vl.use_pass_z=True; world('ffffff',1)
up=Vector((0,math.sin(EL),math.cos(EL))); fw=Vector((0,-math.cos(EL),math.sin(EL)))
def shift(c,r,cols,rows): return Vector((((c+.5)-cols/2)*CW/S,0,0))+up*((rows/2-r)*CH/S-(CH-FOOT)/S)
def put(made,v):          # move what was just made to its own cell, straight across the picture
    bpy.context.view_layer.update()
    for o in bpy.data.objects:
        if o.name not in made and o.parent is None and o.type!='CAMERA': o.matrix_world=Matrix.Translation(v)@o.matrix_world
def shoot(name,cols,rows,cells):
    for o in list(bpy.data.objects): bpy.data.objects.remove(o)
    for (c,r),f in cells: made={o.name for o in bpy.data.objects}; f(); put(made,shift(c,r,cols,rows))
    cam(fw*30,(math.pi/2-EL,0,0),ortho=max(cols*CW,rows*CH)/S); s.render.resolution_x=cols*CW*TX; s.render.resolution_y=rows*CH*TX; s.cycles.samples=24
    p=os.path.join(OUT,'_'+name); get=exr(p); os.remove(p+'.exr'); a=np.clip(get('Combined','A')[...,0],0,1); q=np.maximum(a,1e-3)[...,None]
    enc=lambda c:np.where(c<=.0031308,c*12.92,1.055*np.clip(c,0,None)**(1/2.4)-.055)
    alb=enc(np.clip(get('Diffuse Color','RGB')/q,0,1)).astype('f'); n=(get('Normal','XYZ')/q).astype('f'); solid=a>.5; alb[~solid]=0; dep=np.where(solid,get('Depth','Z')[...,0],1e3)[...,None].astype('f')
    import ink as K
    in_=solid&~K.edge(solid[...,None].astype('f'),0,.1).astype(bool); fine=np.maximum(K.edge(alb,.09,.22)*.85,K.edge(n,.6,.95)*.6)*in_; far=K.edge(dep,.30,.5)
    f1=K.blur(fine,.5); f2=K.blur(cv2.dilate(far.astype('f'),K.el(2.4)),.5); e=np.clip(np.maximum(f1,f2),0,1)[...,None]*.94
    lum=K.blur((n@np.array([-.45,-.60,.66])*solid),1.0)/np.maximum(K.blur(solid,1.0),.05); d=np.clip((lum-.16)/.12,0,1)[...,None]; base=alb*[.70,.64,.84]*(1-d)+alb*d; line=np.array([.14,.08,.15])
    col=np.where(solid[...,None],np.clip(base+(base-base.mean(-1,keepdims=True))*.12,0,1)*(1-e)+line*e,line); al=np.maximum(solid,np.clip(f2,0,1))
    cv2.imwrite(os.path.join(OUT,name+'.png'),np.round(np.clip(np.dstack([col[...,::-1],al]),0,1)*255).astype('u1'))
sys.argv=['x','.','.']
for k,v in crowd.items():
    if WHICH and k not in WHICH: continue
    def one(dr,st,v=v): return lambda: who(0,0,[0,math.pi/2,math.pi][dr],v['sc'],*v['a'],step=st,**dict(v.get('k',{})))
    shoot('crowd_'+k,9,3,[((c,r),one(r,0 if c==0 else .5*math.sin((c-1)*math.pi/4))) for r in range(3) for c in range(9)])
import layout
IDS=[q[0] for q in layout.SHOPS]
def keeper(i,rz,step=0.,arm=None,bow=False):
    sc,a,k,h,_=keepers[i]; k=dict(k); e={o.name for o in bpy.data.objects}; who(0,0,rz,sc,*a,step=step,arm=arm,**k)
    if h: dict(turb=turb,scarf=scarf,fez=fez)[h[0]](0,0,0,rz,sc,h[1])
    if bow:
        bpy.context.view_layer.update()
        for o in bpy.data.objects:
            if o.name not in e and o.parent is None: o.matrix_world=Matrix.Translation((0,-.10,-.42))@Matrix.Rotation(.42,4,'X')@o.matrix_world
if not WHICH or 'keepers' in WHICH:
    shoot('keepers',8,8,[((4*(n%2)+j,n//2),(lambda i=i,j=j,n=n: keeper(i,.08*(-1)**n,0,(*keepers[i][4],DOWN,HOLD)[j],j==2))) for n,i in enumerate(IDS) for j in range(4)])
for i in IDS:
    if WHICH and 'keeper_'+i not in WHICH: continue
    shoot('keeper_'+i,9,3,[((c,r),(lambda c=c,r=r:keeper(i,[0,math.pi/2,math.pi][r],0 if c==0 else .5*math.sin((c-1)*math.pi/4)))) for r in range(3) for c in range(9)])
if not WHICH or 'sat' in WHICH:
    def one(q):
        rz,sc,skin,hair,top,cu,h=q; sit(0,0,rz,sc,skin,hair,top,cu); dict(turb=turb,scarf=scarf,fez=fez)[h[0]](0,0,-.12,rz,sc,*h[1:])
    shoot('sat',4,1,[((c,0),(lambda q=q:one(q))) for c,q in enumerate(sat)])
if not WHICH or 'boards' in WHICH:
    from PIL import Image,ImageDraw,ImageFont
    B=6*2; w,h=40*B,22*B; im=Image.new('RGBA',(w*4,h*4),(0,0,0,0)); d=ImageDraw.Draw(im); F_=lambda n:ImageFont.truetype(os.path.join(os.path.dirname(os.path.abspath(__file__)),'../../assets/fonts/SpaceGrotesk.ttf'),round(n*B)); ink_=(36,20,38,255); g=random.Random(4)
    for n,i in enumerate(IDS):
        x,y=(n%4)*w,(n//4)*h; q=lambda a,b,c,e,r,f,o=1.: d.rounded_rectangle((x+a*B,y+b*B,x+c*B,y+e*B),radius=r*B,fill=f,outline=ink_,width=round(o*B*.75))
        [q(k,17,k+2.4,21.4,.4,(122,74,42,255)) for k in(6,31.6)]; q(1,1,39,18.6,1.4,[(154,98,54,255),(181,122,69,255),(122,74,42,255)][n%3]); q(3,3,37,16.6,.8,(47,58,64,255),.7)
        for txt,yy,sz,c in(('BACK SOON',7.6,6.2,(246,236,210,255)),(SHORT[i],13.4,3.9,(240,201,74,255))):
            f=F_(sz)
            while d.textlength(txt,font=f)>31.5*B: sz-=.1; f=F_(sz)
            d.text((x+20*B,y+yy*B),txt,font=f,fill=c,anchor='mm')
    im.resize((w*2,h*2),Image.LANCZOS).save(os.path.join(OUT,'boards.png'))
