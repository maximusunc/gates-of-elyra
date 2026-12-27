"""Names on the plan: python plan_names.py plan.png plan_marks.json out.jpg"""
import sys,json
from PIL import Image,ImageDraw,ImageFont
im=Image.open(sys.argv[1]).convert('RGB'); m=json.load(open(sys.argv[2])); A=m['at']; A.update(foot=m['foot'],step=m['step']); k=im.width/m['size'][0]; S=im.width/2400; d=ImageDraw.Draw(im,'RGBA')
F=lambda n:ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf',int(n*S))
P=lambda x,y:(im.width/2+x*k,im.height/2+y*k)
def pill(at,t,n,bg,fg,dx=0,dy=0):
    x,y=P(*at); x+=dx*S; y+=dy*S; b=d.multiline_textbbox((x,y),t,font=F(n),anchor='mm',align='center'); q=n*.42*S; d.rounded_rectangle((b[0]-q*1.3,b[1]-q,b[2]+q*1.3,b[3]+q),q*1.2,fill=bg); d.multiline_text((x,y),t,font=F(n),anchor='mm',align='center',fill=fg)
place=lambda n,t,dx=0,dy=0:pill(A[n],t,34,(250,240,214,238),(58,40,28),dx,dy); thing=lambda n,t,dx=0,dy=0:pill(A[n],t,20,(38,52,44,215),(246,240,222),dx,dy); key=lambda n,t,dx=0,dy=0:pill(A[n],t,24,(168,72,46,240),(255,246,230),dx,dy)
for (cx,cy),t in(((A['gate'][0]-10,A['gate'][1]+58),'What one phone screen shows'),((A['wake'][0],A['wake'][1]-6),"A newcomer's first screen")):
    x,y=P(cx,cy); w,h=459*k/2,212*k/2; d.rounded_rectangle((x-w,y-h,x+w,y+h),10*S,outline=(255,255,255,235),width=max(2,int(4*S))); pill((cx,cy),t,19,(255,255,255,235),(40,40,40),0,h/S+22)
place('hollow','The Hollow',30,120); place('birch','The Birchwood',-20,-100); place('spring','The Spring',150,-10); place('overlook','The Overlook',40,-120); place('lake','The Lake',0,20); place('meadow','The Meadow',10,110)
key('gate','The Gateway',0,-128); key('door','Your home',-104,-30); key('wake','A newcomer wakes here',0,50)
thing('hearth','The hearth',-150,14); thing('bridge','Plank bridge',100,-36); thing('pool','Fishing pool',6,4); thing('rod','The rod',-62,0); thing('light','Warm light',70,-8); thing('log','Hollow log',10,-42); thing('stillpool','Still pool',-60,30); thing('ring','Red mushroom ring',0,44); thing('pillar','Leaning pillar',104,-4); thing('bench','Bench',-20,34); thing('basin','Stone basin',-6,40); thing('fallen','Fallen stone',112,-6); thing('humming','Humming stone',20,-52); thing('berry','Berry bush',50,-44); thing('mound','Loose earth',60,36); thing('foot','Footbridge',90,28); thing('step','Stepping stones',30,40)
im.save(sys.argv[3],quality=92)
