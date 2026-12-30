"""A stretch of the Lumen Mere's shore as a world of its own, always aglow, for trying it out (demo.gd): python spec.py"""
import json,math,os
H=os.path.dirname(os.path.abspath(__file__)); G=H+'/../../../'; d=json.load(open(G+'../server/priv/world_seeds/nocthollow.json'))
LO,HI=(-860,-470),(170,110); near=lambda p,m=60:LO[0]-m<p[0]<HI[0]+m and LO[1]-m<p[1]<HI[1]+m
PONDS=[(*p['center'],p['radius']) for p in d['ponds'][:5]]
def shore(x,y):                                   # (GlowPlanting.shore)
    e=1e6
    for a,b,r in PONDS: q=math.hypot(x-a,y-b)-r; h=min(1,max(0,.5+.5*(q-e)/46)); e=q*(1-h)+e*h-46*h*(1-h)
    return e+7*math.sin(x*.031+y*.017)+4*math.sin(x*.083-y*.05+1.3)
props=[]; put=lambda t,p,c=(1,1,1),**k:props.append(dict({'id':f'{t}_{len(props)}','type':t,'position':[round(p[0]),round(p[1])],'color':list(c),'upright':False,'shadow':0},**k))
TEAL,PINK,BLUE,GOLD,VIO=(.35,1,.86),(1,.43,.8),(.46,.67,1),(1,.8,.43),(.74,.54,1)
WALK=[(-860,-140),(-700,-160),(-655,-170),(-545,-188),(-440,-212),(-365,-234),(-310,-268)]; DOWN=[(-440,-212),(-385,-150),(-300,-120),(-180,-60),(-60,40),(-10,110)]
def off(x,y,W): return min(math.hypot(x-(a+(c-a)*t),y-(b+(e-b)*t)) for (a,b),(c,e) in zip(W,W[1:]) for t in [i/12 for i in range(13)])
free=lambda p,m:shore(*p)>m and min(off(*p,WALK),off(*p,DOWN))>m
for i,t in enumerate(d['trees']):
    if near(t) and shore(*t[:2])>10 and (len(t)<3 or t[2]=='bell_flower') and min(off(*t[:2],WALK),off(*t[:2],DOWN))>26: put('bell' if len(t)>2 else 'shroom',t,solid=True,collision_radius=6 if len(t)>2 else 9,**({'variant':1} if len(t)>2 and t[0]==-254 else {}))
NAME={'glow_moss':'moss','glowcaps':'caps','curl_fern':'fern','lily_light':'lily','lumen_bloom':'caps'}
for q in d['props']:
    if q['type'] in NAME and near(q['position']) and (q['type']=='lily_light' or free(q['position'],20)): put(NAME[q['type']],q['position'],q['color'])
for x,y in ((-470,-332),(-700,-20),(60,-40)): put('elder',(x,y),solid=True,collision_radius=13)
for x,y in ((-610,-60),(-820,-60),(-760,-250),(-90,-20),(20,70),(-250,20),(-430,40),(-560,60),(110,-150)): (put('shroom',(x,y),solid=True,collision_radius=9) if free((x,y),30) else 0)
for x,y in ((-60,-130),(-520,-60),(-720,-90)): (put('bell',(x,y),solid=True,collision_radius=6) if free((x,y),26) else 0)
for x,y,c in ((-470,-150,PINK),(-385,-110,TEAL),(-130,-120,BLUE),(-650,-130,VIO),(-560,-250,TEAL),(-30,-30,PINK)): put('caps',(x,y),c)
for x,y,c in ((-345,-88,VIO),(-600,-110,TEAL),(-215,-88,PINK),(-60,-90,TEAL),(-500,20,GOLD),(-160,40,TEAL)): put('moss',(x,y),c)
for x,y,c in ((-452,-262,BLUE),(-190,-120,TEAL),(-690,-110,PINK),(-330,30,TEAL)): put('fern',(x,y),c)
put('bench',(-300,-200),solid=True,collision_rect=[-326,-208,52,12])
walls=[]; step=16                                  # you stop at the water you see: a wall along its edge
F=lambda x,y:shore(x,y)-5
for y in range(LO[1]-40,HI[1]+40,step):
    for x in range(LO[0]-40,HI[0]+40,step):
        c=[(x,y),(x+step,y),(x+step,y+step),(x,y+step)]; v=[F(*p) for p in c]; cut=[]
        for i in range(4):
            a,b=v[i],v[(i+1)%4]
            if (a<0)!=(b<0): t=a/(a-b); p,q=c[i],c[(i+1)%4]; cut.append([round(p[0]+(q[0]-p[0])*t,1),round(p[1]+(q[1]-p[1])*t,1)])
        if len(cut)>=2: walls.append({'from':cut[0],'to':cut[1],'thickness':4})
C=[[LO[0]+40,LO[1]+20],[HI[0]-40,LO[1]+20],[HI[0]-40,HI[1]-30],[LO[0]+40,HI[1]-30]]; walls+=[{'from':C[i],'to':C[(i+1)%4],'thickness':16} for i in range(4)]
seg=lambda W:[{'from':a,'to':b,'color':[.06,.17,.25],'glow':True} for a,b in zip(W,W[1:])]
E={'ground':{'render':'glow'},'understory':{'render':'none','density':0},'portal':{'frame_tint':[.46,.46,.68]},'ambient_life':{'butterflies':{'count':0},'fireflies':{'count':0},'clouds':{'count':0},'leaves':{'rate':0}},
   'props':{'unseen':['bench'],'pictures':{k:k for k in ('moss','caps','fern','lily','elder','bench','shroom','bell')}}}
o={k:d[k] for k in ('collision','ground_color')}; o['collision']=dict(o['collision'],pond_blocks=False)
o.update(world_id='nocthollow',bounds={'min':list(LO),'max':list(HI)},camera_zoom=1.35,music=d.get('music'),regions=[],ponds=[{'center':[a,b],'radius':r,'color':[.06,.12,.26]} for a,b,r in PONDS],paths=seg(WALK)+seg(DOWN),path_meander=6,landmarks=[],portals=[],trees=[],props=props,player_spawn=[-640,-172],companion_spawn=[-668,-164],border={'enabled':False},fences=walls,
 seats=[{'id':'bench','at':[-300,-202],'face':[0,1],'off':[-300,-184],'pose_lift':9}],sit_lines=d.get('sit_lines',[]),art={'palette':d['art']['palette'],'light':d['art']['light'],'entities':E,'actor_look':{'glow':True},'daycycle':{'enabled':False}},
 atmosphere={'day_tint':[1,1,1],'vignette':{'strength':.42,'color':[.0,.0,.03]},'wind':{'strength':1.0,'speed':.6},'pollen':{'amount':0},'region_tint_alpha':0,'grass':{'max':0},'sparkles':{'count':0}})
json.dump(o,open(H+'/shore.json','w'),indent=1); print(len(props),'things',len(walls),'walls')
