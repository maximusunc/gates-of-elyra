"""The pictures a clip is painted from. film_scene.py <dir> <width> <samples> <x,y,w> plate | <first> <step> <count>: the place without anyone, or you, the fox and the kites, 12 a second."""
import sys; EXTRA=sys.argv[5:]; del sys.argv[5:]
from scene import *
import json as _j
def walk(t):
    """Where you two are at t seconds: in from the left, then stopping to look."""
    a,b=.25,3.05; f=lambda t:min(1,max(0,(t-a)/(b-a))); u=f(t); v=f(t-.22); x=128+118*u; fx=128-40+126*v
    you=dict(x=x,y=910-2*u,rz=84,act='walk',fr=(t*12)%8) if a<t<b else dict(x=x,y=910-2*u,rz=(70 if t<=a else max(6,84-(t-b)*330)),act='idle',fr=(t*8)%16)
    fox=dict(x=fx,y=919,rz=86,act='trot',fr=(t*13)%8) if a+.22<t<b+.22 else dict(x=fx,y=919,rz=80 if t<1 else max(30,86-(t-b-.22)*260),act='idle' if t<b+.6 else 'sit',fr=(t*6)%8 if t<b+.6 else 2)
    return you,fox
if __name__=='__main__':
    if EXTRA[0]=='plate': place(); light_and_look(); shoot('ref')
    else:
        light_and_look(); keep=set(bpy.data.objects); a,st,n=map(int,EXTRA)
        for k in range(a,n,st):
            for o in list(bpy.data.objects):
                if o not in keep: bpy.data.objects.remove(o)
            IDS.clear(); t=k/12; kites(t+.01); you,fox=walk(t); person(you['x'],you['y'],you['rz'],'bob',YOU,you['act'],you['fr']); pal(fox['x'],fox['y'],fox['rz'],fox['act'],fox['fr'],FOX); shoot('f%03d'%k)
