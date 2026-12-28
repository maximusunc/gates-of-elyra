"""What a companion dreams of in the pillow wood: the places themselves, small, under a sewn night: python dreams.py <dir of things (stand.py)>"""
import sys,os,json; import numpy as np; from PIL import Image,ImageDraw,ImageFilter
D=sys.argv[1]; O=os.path.join(os.path.dirname(os.path.abspath(__file__)),'../../assets/sprites/pillow/'); N=56*3*2          # (drawn twice as big, then halved)
def sky(seed):
    y,x=np.mgrid[0:N,0:N]/N; v=y[...,None]; c=np.array([52,50,104])*(1-v)+np.array([150,128,190])*v; c=c+(np.random.default_rng(seed).normal(0,1,(N,N))[...,None]*1.5)
    p=Image.fromarray(np.clip(c,0,255).astype('u1')); d=ImageDraw.Draw(p); R=np.random.default_rng(seed)
    for _ in range(26):
        a,b,r=R.uniform(0,N),R.uniform(0,N*.62),R.uniform(1.6,3.6); d.ellipse([a-r,b-r,a+r,b+r],fill=(236,230,255))
    d.ellipse([N*.70,N*.12,N*.70+44,N*.12+44],fill=(250,244,226)); return p.convert('RGBA')
def thing(n):
    i=Image.open(f'{D}/{n}.png').convert('RGBA'); return i.crop(i.getchannel('A').point(lambda v:255*(v>8)).getbbox())
def dream(name,n,wide,foot,glow=None,also=()):
    p=sky(len(name)); g=Image.new('RGBA',(N,N)); d=ImageDraw.Draw(g); d.ellipse([-N*.35,N*.64,N*1.35,N*1.8],fill=(74,116,124,255)); d.ellipse([-N*.1,N*.70,N*1.1,N*1.7],fill=(86,132,134,255)); p.alpha_composite(g.filter(ImageFilter.GaussianBlur(3)))
    for m,w,x,f in [(n,wide,.5,foot),*also]:
        i=thing(m); k=N*w/i.width; i=i.resize((int(i.width*k),int(i.height*k)),Image.LANCZOS)
        a=Image.new('RGBA',(N,N)); a.paste((30,34,70,110),(int(N*x-i.width*.5)+8,int(N*f)-i.height+6),i.getchannel('A').point(lambda v:v*2//5)); p.alpha_composite(a.filter(ImageFilter.GaussianBlur(7)))
        a=Image.new('RGBA',(N,N)); a.paste(i,(int(N*x-i.width*.5),int(N*f)-i.height)); p.alpha_composite(a)
    if glow:
        q=np.asarray(p,'f').copy(); y,x=np.mgrid[0:N,0:N]/N; w=np.exp(-((x-glow[0])**2+(y-glow[1])**2)/glow[2]**2)[...,None]; q[...,:3]+=w*np.array(glow[3]); p=Image.fromarray(np.clip(q,0,255).astype('u1'))
    a=np.asarray(p,'f').copy(); y,x=np.mgrid[0:N,0:N]; r=np.hypot(x-N/2+.5,y-N/2+.5)/(N/2); a[...,:3]=a[...,:3]*.90+np.array([214,206,240])*.10; a[...,3]=255*np.clip((1-r)/.10,0,1)
    Image.fromarray(a.astype('u1')).resize((N//2,N//2),Image.LANCZOS).save(f'{O}dream_{name}@3x.png',optimize=True)
dream('crooked_arch','arch',.78,.92,(.5,.70,.13,(150,110,40)),[('dreamlamp',.13,.5,.88)])
dream('lantern_log','lantern_log',.84,.86,(.5,.70,.22,(70,48,14)))
dream('moon_hollow','moonhollow',.94,.92,(.5,.70,.24,(64,70,96)))
dream('sleeper_stone','sleeper',.84,.88)
dream('three_stones','still',.30,.94,None,[('still',.27,.24,.80),('still',.25,.76,.78)])
dream('toadstool_ring','toadring',.92,.90)
