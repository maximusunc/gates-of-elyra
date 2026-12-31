"""Sew two flat pieces together and blow them up: real cushions, creases and all. sew.py <out.npz>"""
import bpy,sys,math,time
import numpy as np
T0=time.time()
def poly(name):
    L=np.linspace(0,2*math.pi,400,endpoint=False); c,s_=np.cos(L),np.sin(L)
    if name=='square': r=1/((abs(c)**9+abs(s_)**9)**(1/9)); P=np.stack([r*c,r*s_],1)
    elif name=='round': P=np.stack([c,s_],1)
    elif name=='leaf': x=c; P=np.stack([1.5*x,np.sign(s_)*.62*np.sqrt(1-x*x)**1.35],1)
    elif name=='drop': k=np.clip(s_,0,1)**5; P=np.stack([.78*c*(1-.25*np.clip(s_,0,1)**2),.72*s_+.85*k],1)
    elif name=='tri': r=.62/np.cos(((L-math.pi/2+math.pi)%(2*math.pi/3))-math.pi/3); r=np.minimum(r,1.08); P=np.stack([r*c,r*s_],1)
    elif name=='petal': P=np.stack([.66*c*(1+.12*s_),1.0*s_],1)
    return P
POLY={}
def shape(name,a):
    if name not in POLY: P=poly(name); t=np.arctan2(P[:,1],P[:,0])%(2*math.pi); o=np.argsort(t); POLY[name]=(np.r_[t[o]-2*math.pi,t[o],t[o]+2*math.pi],np.tile(np.hypot(*P.T)[o],3))
    return float(np.interp(a%(2*math.pi),*POLY[name]))
def flat(name,n=26,m=112):
    """Two discs of rings, their rims the same points."""
    V=[];rest=[]
    for side in (1,-1):
        for i in range(n):                      # ring i: 0 is the middle
            r=i/n
            for j in range(m if i else 1): a=2*math.pi*j/m; q=shape(name,a)*r+(1-r)*r*.0; V.append((q*math.cos(a),q*math.sin(a),side*.012*(1-r))); rest.append(V[-1][:2])
    k=1+(n-1)*m; rim=2*k
    for j in range(m): a=2*math.pi*j/m; q=shape(name,a); V.append((q*math.cos(a),q*math.sin(a),0)); rest.append(V[-1][:2])
    F=[]
    for s_ in (0,1):
        at=lambda i,j:s_*k+(0 if i==0 else 1+(i-1)*m+j%m) if i<n else rim+j%m
        for j in range(m):
            f=[(at(0,0),at(1,j),at(1,j+1))]+[(at(i,j),at(i+1,j),at(i+1,j+1),at(i,j+1)) for i in range(1,n)]
            F+=f if s_==0 else [q[::-1] for q in f]
    return V,F,rest,list(range(rim,rim+m))
def bolster(n=40,m=48,L=2.2,cap=9):
    V=[];rest=[];rows=[]
    prof=[(r/cap,-L) for r in range(0,cap)]+[(1,-L+2*L*i/n) for i in range(n+1)]+[(r/cap,L) for r in range(cap-1,-1,-1)]
    for r,z in prof:
        row=[]
        for j in range(m if r>0 else 1): a=2*math.pi*j/m; V.append((r*math.cos(a),r*math.sin(a),z)); rest.append((a/6.283*4,z)); row.append(len(V)-1)
        rows.append(row)
    F=[]
    for A,B in zip(rows,rows[1:]):
        for j in range(m):
            q=[A[j%len(A)],A[(j+1)%len(A)],B[(j+1)%len(B)],B[j%len(B)]]; q=list(dict.fromkeys(q)); F.append(q)
    return V,F,rest,rows[cap]+rows[cap+n]
def puff(name,V,F,press,shrink,frames=38):
    bpy.ops.wm.read_factory_settings(use_empty=True); s=bpy.context.scene; s.frame_end=frames; s.gravity=(0,0,0)
    me=bpy.data.meshes.new('p'); r_=np.random.default_rng(len(V)+len(name)); V=[(x,y,z+(.02*math.sin(3.1*x+1.3*y+4*r_.random()*.1)+.006*r_.normal())*(1 if z>=0 else -1)) for x,y,z in V]; me.from_pydata(V,[],F); o=bpy.data.objects.new('p',me); bpy.context.collection.objects.link(o)
    c=o.modifiers.new('c','CLOTH').settings; c.quality=6; c.mass=.25; c.tension_stiffness=70; c.compression_stiffness=40; c.shear_stiffness=30; c.bending_stiffness=.06; c.tension_damping=c.compression_damping=6; c.air_damping=3
    c.use_pressure=True; c.uniform_pressure_force=press; c.shrink_min=shrink
    for f in range(1,frames+1): s.frame_set(f)
    e=o.evaluated_get(bpy.context.evaluated_depsgraph_get()); q=np.array([v.co for v in e.data.vertices]); print(name,q.min(0).round(2),q.max(0).round(2),round(time.time()-T0),flush=True); return q
out={}; ONE=sys.argv[2]
for n,p,sh in (('square',2.6,-.0),('round',2.4,0),('leaf',3.4,0),('drop',2.8,0),('tri',3.2,0),('petal',3.,0)):
    if n!=ONE: continue
    V,F,rest,rim=flat(n); out[n+'_v']=puff(n,V,F,p,sh); out[n+'_f']=np.array([list(f)+[-1]*(4-len(f)) for f in F]); out[n+'_r']=np.array(rest); out[n+'_rim']=np.array(rim)
if ONE=='bolster': V,F,rest,rim=bolster(); out['bolster_v']=puff('bolster',V,F,2.2,.03); out['bolster_f']=np.array([list(f)+[-1]*(4-len(f)) for f in F]); out['bolster_r']=np.array(rest); out['bolster_rim']=np.array(rim)
np.savez(sys.argv[1],**out)
