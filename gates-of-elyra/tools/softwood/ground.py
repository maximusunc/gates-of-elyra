"""The duvet, as a square of cloth that goes on for ever: how it looks by the wood's own light, which way it faces, and how high it is.
    ground.py <out dir> [samples]      One quilted diamond is 72 px across and 48 down; the tile holds 4 x 6 of them (288 px a side), at 3 texels a px."""
import sys,os; A=sys.argv[1:]; OUTD=A[0]; SPP_=A[1] if len(A)>1 else '32'
sys.argv=[sys.argv[0],OUTD,'600',SPP_,'250,782,320']; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__))); import pillow as P; from pillow import *; import base
import cv2
base.seen=lambda P,m=.4: np.ones(len(P),bool)           # (wool all over: the picture is square, not the wide view the samples have)
QX,QY=72.,48.; T_=288; N=8                              # (N: how many wrinkle-noise cells to a tile: whole numbers, so it closes on itself)
sx=lambda X:X*PX; sy=lambda Y:Y*PX*LS                    # game px, y up
def tiled(x,y,c,k): return np.array(vn(x/T_*c,y/T_*c,c,k))
def vn(x,y,c,k):
    g_=np.random.default_rng(k*31+c).random((c,c)); i,j=np.floor(x).astype(int),np.floor(y).astype(int); u,v=x-i,y-j; u,v=u*u*(3-2*u),v*v*(3-2*v); g=lambda a,b:g_[(j+b)%c,(i+a)%c]
    return (g(0,0)*(1-u)+g(1,0)*u)*(1-v)+(g(0,1)*(1-u)+g(1,1)*u)*v-.5
def seams(X,Y): a,b=sx(X)/QX+sy(Y)/QY,sx(X)/QX-sy(Y)/QY; return a,b
def puff(X,Y): a,b=seams(X,Y); return (np.abs(np.sin(np.pi*a))*np.abs(np.sin(np.pi*b)))**.5
def height(X,Y):
    a,b=seams(X,Y); q=1.5; da,db=np.abs(a-np.round(a))*q,np.abs(b-np.round(b))*q; x,y=sx(X),sy(Y)
    fold=np.exp(-da/.22)*(1-np.exp(-da/.04))*vn((x-y*1.5)/T_*16*1.,y*0+np.round(a)%4,48,2)+np.exp(-db/.22)*(1-np.exp(-db/.04))*vn((x+y*1.5)/T_*16*1.,y*0+np.round(b)%4,48,3)
    return .42*puff(X,Y)-.30+.17*fold+.05*vn(x/T_*7,y/T_*7,7,5)+.025*vn(x/T_*17,y/T_*17,17,6)
hx=hy=T_*.5
def go():
    s.render.resolution_x=s.render.resolution_y=(T_+96)*3; cam=s.camera; cam.data.ortho_scale=(T_+96)/PX; cam.location=BACK*30; w=(T_+130)/2/PX; h=w/LS; st=.02; nx,ny=int(2*w/st),int(2*h/st); X,Y=np.meshgrid(np.linspace(-w,w,nx),np.linspace(-h,h,ny)); Z=height(X,Y)
    i=np.arange(nx*ny).reshape(ny,nx); me=bpy.data.meshes.new('g'); q=np.stack([i[:-1,:-1],i[:-1,1:],i[1:,1:],i[1:,:-1]],-1).reshape(-1,4).astype('i'); me.vertices.add(nx*ny); me.vertices.foreach_set('co',np.stack([X,Y,Z],-1).astype('f').ravel()); me.loops.add(q.size); me.loops.foreach_set('vertex_index',q.ravel()); me.polygons.add(len(q)); me.polygons.foreach_set('loop_start',np.arange(0,q.size,4,dtype='i')); me.update(calc_edges=True); me.shade_smooth()
    me.materials.append(soft('447a70',sheen=.6,vary=0,bump=None)); o=link(bpy.data.objects.new('g',me)); wool(o,dens=4200,length=.034,rad=.0014,lift=.7,curl=1.,jit=.05,cap=1200000)
    t=M('8fb8ab',sheen=.2); stp=2.7                      # px along x between stitches; a seam runs 72 by 48
    for sg in (1,-1):
        for k in range(-16,17):
            for v in range(-150,150):
                a=[((v+e)*stp,sg*(v+e)*stp*QY/QX+k*QY) for e in (0,.35,.7)]
                if abs(a[0][0])<w*PX and abs(a[0][1])<w*PX: tube(t,[(x/PX,y/PX/LS,float(height(np.array([x/PX]),np.array([y/PX/LS]))[0])+(.016 if e==1 else .004)) for e,(x,y) in enumerate(a)],.011)
    R.world('b3aae0',.80); R.light((0,0,9),'ece2f4',3.0,.35,'SUN',rot=(math.radians(-12),math.radians(-38),0)); tubes(); bpy.context.view_layer.update(); fibres()
    s.render.image_settings.file_format='PNG'; s.cycles.samples=int(SPP_); s.render.filepath=OUTD+'/duvet_big.png'; bpy.ops.render.render(write_still=True)
    from stand_normal import NRM; hair=[o for o in bpy.data.objects if o.type=='CURVES']
    for o in hair: o.hide_render=True
    s.view_settings.view_transform='Raw'; s.view_settings.look='None'; s.cycles.samples=4; s.cycles.use_denoising=False; bpy.context.view_layer.material_override=NRM(); s.render.filepath=OUTD+'/duvet_big_n.png'; bpy.ops.render.render(write_still=True)
def close(n):
    """Cut one tile out, its edges eased into what comes round again."""
    q=cv2.imread(f'{OUTD}/{n}.png').astype('f'); S_=T_*3; m=(q.shape[0]-S_)//2; e=60; t=q[m:m+S_,m:m+S_].copy(); r=np.linspace(0,1,e)
    t[:, :e]=t[:, :e]*r[None,:,None]+q[m:m+S_,m+S_:m+S_+e]*(1-r)[None,:,None]; q2=q[m+S_:m+S_+e,m:m+S_].copy(); q2[:, :e]=q2[:, :e]*r[None,:,None]+q[m+S_:m+S_+e,m+S_:m+S_+e]*(1-r)[None,:,None]; t[:e]=t[:e]*r[:,None,None]+q2*(1-r)[:,None,None]; cv2.imwrite(f'{OUTD}/{n.replace("_big","")}.png',t)
go(); close('duvet_big'); close('duvet_big_n'); say('DUVET')
