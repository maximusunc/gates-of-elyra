"""Put an animal's pillow pictures (pals.py) together into the game's sheets, still undyed: python pals_pack.py <dir of the kinds' pictures> [kind ...]

A sheet has two halves. Above: how light it is (red) and how much of it is the second and the third cloth (green, blue). Below: which way
it faces (red, green) and how much is the fourth cloth (blue). The coats are four colours each, in data/pillow_pals.json; the game dyes
an animal as it draws it (assets/pillow_actor.gdshader), so every coat of a kind shares the one sheet. tone.py makes the shader's film."""
import sys,json,os; import numpy as np; from PIL import Image
G=os.path.join(os.path.dirname(os.path.abspath(__file__)),'../../')
def spread(n,a):
    """Carry what a picture says a little past its edge, so nothing at the rim says nothing."""
    n=n.astype('f'); m=(a>40).astype('f'); n=n*m[...,None]
    for _ in range(6):
        s=sum(np.roll(n,d,(0,1)) for d in ((0,1),(0,-1),(1,0),(-1,0))); k=sum(np.roll(m,d,(0,1)) for d in ((0,1),(0,-1),(1,0),(-1,0))); f=(m==0)&(k>0); n[f]=(s/np.maximum(k,1)[...,None])[f]; m[f]=1
    return n,m
def mix(a,b,k): return '#'+''.join('%02x'%round(k*int(a[i:i+2],16)+(1-k)*int(b[i:i+2],16)) for i in (1,3,5))
def cloths(kind,v):
    if kind=='bird': return [v['base'],v['breast'] if v['name']=='bluebird' else v['belly'],v['wing'],v['beak']]
    return [v['base'],v['cream'],mix(v['sock'],v['base'],.62) if 'sock' in v else v['saddle'],v['saddle']]
DEN=2; J=G+'data/pillow_pals.json'; O=G+'assets/pals/pillow/'
def pack(D,KIND):
    C=json.load(open(G+f'data/rig3d/{KIND}.json')); P=json.load(open(G+'data/rig3d/pillow_dolls.json'))[KIND]; W,H=P['cell'][0]*DEN,P['cell'][1]*DEN; N=len(C['facings']); size=json.load(open(G+'data/pals.json'))['species'][KIND].get('size',1.0)
    def sheet(name,cols,wrap,stand,out):
        n=sum(k for _,k in cols); bands=-(-n//wrap); half=H*N*bands; A=np.zeros((half*2,W*min(wrap,n),4),'u1')
        for i in range(n):
            q,p,r=[np.array(Image.open(f'{D}/{KIND}/{name}_{i:02d}{e}.png').convert('RGBA')) for e in ('','_p','_n')]; a=q[...,3]
            sh=q[...,:3].astype('f').mean(-1,keepdims=True); v=np.concatenate([sh,p[...,:3],r[...,:3]],-1); v,m=spread(v,a); v[...,4:]=.3*255+.7*v[...,4:]
            v=np.concatenate([v,a[...,None].astype('f')],-1); v=np.dstack([np.array(Image.fromarray(v[...,c]).resize((W*N,H),Image.LANCZOS)) for c in range(8)]).clip(0,255); al=np.where(v[...,7]<3,0,v[...,7]); v[al==0]=0
            x,y=i%wrap*W,i//wrap*N*H
            for k in range(N):
                b=v[:,k*W:k*W+W]; e=al[:,k*W:k*W+W]; A[y+k*H:y+k*H+H,x:x+W]=np.dstack([b[...,0],b[...,1],b[...,2],e]).round(); A[half+y+k*H:half+y+k*H+H,x:x+W]=np.dstack([b[...,4],b[...,5],b[...,3],e]).round()
                if k==0 and i==stand: top=int(np.where(e>128)[0].min())
        for y,L in ((0,(64,16,16,16)),(half,(32,32,16,16))):          # fewer steps in each, than anyone can see: half the download
            for c,s in enumerate(L): A[y:y+half,:,c]=np.round(np.round(A[y:y+half,:,c]/255*s)*255/s)
        A[A[...,3]==0]=0; Image.fromarray(A,'RGBA').save(O+out,optimize=True); print(out,A.shape[:2],os.path.getsize(O+out)//1024,'KB'); return dict(frame=[W,H],density=DEN,foot=P['foot']*DEN,wrap_rows=N,wrap=wrap,head_top=round(top/DEN/size,1))
    return dict(main=sheet('main',C['columns'],16,C['columns'][0][1],f'{KIND}.png'),poses=sheet('pose',C['poses']['columns'],20,4,f'{KIND}_poses.png'),coats=[cloths(KIND,v) for v in C['variants']])
if __name__=='__main__':
    from concurrent.futures import ProcessPoolExecutor
    D=sys.argv[1]; K=sys.argv[2:] or ['fox','cat','rabbit','wolf','bird']; idx=json.load(open(J)) if os.path.exists(J) else {}; idx={k:v for k,v in idx.items() if isinstance(v,dict) and 'coats' in v}
    with ProcessPoolExecutor(3) as ex: idx.update(zip(K,ex.map(pack,[D]*len(K),K)))
    json.dump({'_comment':"How the pillow animals' sheets are laid out, and each coat's four cloths (tools/softwood/pals_pack.py; read by PillowPals).",**idx},open(J,'w'),indent=1)
