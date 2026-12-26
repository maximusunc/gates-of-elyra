"""Names on the plan: python plan_names.py plan.png plan_marks.json out.jpg"""
import sys,json
from PIL import Image,ImageDraw,ImageFont
im=Image.open(sys.argv[1]).convert('RGB'); m=json.load(open(sys.argv[2])); A=m['at']; A.update(foot=m['foot'],step=m['step']); k=im.width/m['size'][0]; S=im.width/2400; d=ImageDraw.Draw(im,'RGBA')
F=lambda n:ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf',int(n*S))
P=lambda x,y:(im.width/2+x*k,im.height/2+y*k)
def pill(at,t,n,bg,fg,dx=0,dy=0):
    x,y=P(*at); x+=dx*S; y+=dy*S; b=d.multiline_textbbox((x,y),t,font=F(n),anchor='mm',align='center'); q=n*.42*S; d.rounded_rectangle((b[0]-q*1.3,b[1]-q,b[2]+q*1.3,b[3]+q),q*1.2,fill=bg); d.multiline_text((x,y),t,font=F(n),anchor='mm',align='center',fill=fg)
place=lambda n,t,dx=0,dy=0:pill(A[n],t,34,(250,240,214,238),(58,40,28),dx,dy); thing=lambda n,t,dx=0,dy=0:pill(A[n],t,20,(38,52,44,215),(246,240,222),dx,dy); key=lambda n,t,dx=0,dy=0:pill(A[n],t,24,(168,72,46,240),(255,246,230),dx,dy)
x,y=P(0,-6); w,h=459*k/2,212*k/2; d.rounded_rectangle((x-w,y-h,x+w,y+h),10*S,outline=(255,255,255,235),width=max(2,int(4*S))); pill((0-6,-6),'What one phone screen shows',19,(255,255,255,235),(40,40,40),w/S-205,h/S-20)
place('hollow','The Hollow',30,150); place('birch','The Birchwood',-20,-120); place('spring','The Spring',150,-20); place('overlook','The Overlook',40,-150); place('lake','The Lake',0,20); place('meadow','The Meadow',10,122)
key('gate','The Gateway',0,-172); key('door','Your home',-112,-6); key('wake','You wake here',60,-58)
thing('hearth','The hearth',-30,72); thing('bridge','Plank bridge',10,58); thing('pool','Fishing pool',6,4); thing('rod','The rod',-66,-6); thing('light','Warm light',-120,16); thing('sign','Signpost',150,-62)
thing('log','Hollow log',10,-52); thing('stillpool','Still pool',0,46); thing('ring','Red mushroom ring',40,52); thing('pillar','Leaning pillar',118,-4); thing('bench','Bench',-92,-6); thing('basin','Stone basin',-6,50); thing('fallen','Fallen stone',128,-6); thing('humming','Humming stone',-6,-60); thing('berry','Berry bush',30,-58); thing('mound','Loose earth',20,40); thing('foot','Footbridge',106,34); thing('step','Stepping stones',30,46)
im.save(sys.argv[3],quality=92)
