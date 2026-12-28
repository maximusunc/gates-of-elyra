"""Put an animal's pillow pictures (pals.py) together into the game's sheets: python pals_pack.py <dir of pictures> <kind> <coat>"""
import sys,json,os; import numpy as np; from PIL import Image
G=os.path.join(os.path.dirname(os.path.abspath(__file__)),'../../')
def spread(n,a):
    """Carry each way of facing a little past the edge, so nothing at the rim faces nowhere."""
    n=n.astype('f'); m=(a>40).astype('f'); n=n*m[...,None]
    for _ in range(6):
        s=sum(np.roll(n,d,(0,1)) for d in ((0,1),(0,-1),(1,0),(-1,0))); k=sum(np.roll(m,d,(0,1)) for d in ((0,1),(0,-1),(1,0),(-1,0))); f=(m==0)&(k>0); n[f]=(s/np.maximum(k,1)[...,None])[f]; m[f]=1
    return n,m
if __name__=='__main__':
    D,KIND,COAT=sys.argv[1:4]; C=json.load(open(G+f'data/rig3d/{KIND}.json')); P=json.load(open(G+'data/rig3d/pillow_dolls.json'))[KIND]; DEN=2; W,H=P['cell'][0]*DEN,P['cell'][1]*DEN; N=len(C['facings'])
    def sheet(name,cols,wrap,out):
        n=sum(k for _,k in cols); bands=-(-n//wrap); A=Image.new('RGBA',(W*min(wrap,n),H*N*bands*2)); tops=[]; half=H*N*bands
        for i in range(n):
            q=Image.open(f'{D}/{name}_{i:02d}.png').convert('RGBA'); r=np.array(Image.open(f'{D}/{name}_{i:02d}_n.png').convert('RGBA')); v,m=spread(r[...,:3],r[...,3]); a=np.array(q)[...,3]
            v=(.3*255+.7*v); v=Image.fromarray(np.dstack([np.clip(v,0,255),np.where(m>0,a,0)]).astype('u1'),'RGBA')
            q,v=[x.resize((W*N,H),Image.LANCZOS) for x in (q,v)]
            for k in range(N):
                at=(i%wrap*W,(k+i//wrap*N)*H); box=(k*W,0,k*W+W,H); A.paste(q.crop(box),at); A.paste(v.crop(box),(at[0],at[1]+half))
                if k==0: y=np.where(np.array(q.crop(box))[...,3]>128)[0]; tops.append(int(y.min()))
        A.save(out,optimize=True); print(out,A.size,os.path.getsize(out)//1024,'KB'); return tops,bands
    os.makedirs(G+'assets/pals/pillow',exist_ok=True); J=G+'data/pillow_pals.json'; idx=json.load(open(J)) if os.path.exists(J) else {'_comment':'How the pillow animals\' sheets are laid out (tools/softwood/pals_pack.py; read by PillowPals).'}
    size=json.load(open(G+'data/pals.json'))['species'][KIND].get('size',1.0); base=dict(frame=[W,H],density=DEN,foot=P['foot']*DEN,wrap_rows=N)
    t,_=sheet('main',C['columns'],16,f'{G}assets/pals/pillow/{KIND}_{COAT}.png'); st=C['columns'][0][1]; idx[f'{KIND}_{COAT}']=dict(base,wrap=16,head_top=round(t[st]/DEN/size,1))
    w=C['poses']['wrap']
    if os.path.exists(f'{D}/pose_{sum(k for _,k in C["poses"]["columns"])-1:02d}_n.png'):
        w=20; t,_=sheet('pose',C['poses']['columns'],w,f'{G}assets/pals/pillow/{KIND}_{COAT}_poses.png'); idx[f'{KIND}_{COAT}_poses']=dict(base,wrap=w,head_top=round(t[4]/DEN/size,1))
    json.dump(idx,open(J,'w'),indent=1)
