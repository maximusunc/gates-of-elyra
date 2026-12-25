"""Bakes the lane's own people in the same line: the crowd (one sheet each: standing, then eight steps, facing us, east and away) and the
keepers (one sheet: two poses each). Feet are 8 px above a cell's bottom edge; 3 texels a px. Usage: python people.py <out dir>"""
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
 g=dict(sc=1.44,a=('7a4a30','20160f','f0e0b8','f0e0b8','1f5f9a','turb','1f5f9a'),k=dict(op=True)), h=dict(sc=1.40,a=('7a4a30','20160f','b8352a','b8352a','f0c94a','turb','e8a62e')))
UP1=(1,(.22,-.12,.52),(.14,-.27,.60)); UP2=(1,(.24,-.10,.55),(.30,-.22,.70)); OV1=(-1,(-.24,-.10,.55),(-.24,-.26,.66)); OV2=(-1,(-.24,-.08,.50),(-.16,-.25,.48))
keepers=[(1.46,('d9a57c','4a2a1c','c9772c'),dict(apron='f3e6c4',legs='4a3a4a'),None,(OV1,OV2)),(1.5,('a86f48','2b1c16','e8d3ae'),dict(legs='4a3a4a',beard='2b1c16'),('turb','2f7f86'),(UP1,UP2)),
 (1.46,('f0c9a4','6a3320','2f9a98'),dict(legs='2f9a98'),('scarf','e8a62e'),(OV1,OV2)),(1.48,('7a4a30','cfc6b8','8a3f35'),dict(legs='3f4f5a',apron='e8d3ae',beard='cfc6b8'),('fez','b8352a'),(UP2,UP1)),
 (1.44,('c98f66','20160f','8a3a5a','8a3a5a','f0c94a'),dict(bun=True),None,(UP1,UP2)),(1.5,('e8bd96','8a3f26','f3e6c4'),dict(legs='5a4636',apron='b8352a',beard='8a3f26'),('turb','f6ecd2'),(OV2,OV1)),
 (1.44,('8a5a3c','20160f','3f6f4a','3f6f4a','e8a62e'),dict(),('scarf','c9772c'),(OV1,OV2))]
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
if not WHICH or 'keepers' in WHICH:
    def kp(i,j):
        sc,a,k,h,arms=keepers[i]
        def f():
            who(0,0,.08*(-1)**i,sc,*a,arm=arms[j],**dict(k))
            if h: dict(turb=turb,scarf=scarf,fez=fez)[h[0]](0,0,0,.08*(-1)**i,sc,h[1])
        return f
    shoot('keepers',7,2,[((i,j),kp(i,j)) for i in range(7) for j in range(2)])
