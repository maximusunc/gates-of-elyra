"""The Hollow Fire's corner of Dozewood as a world of its own, dressed in pillows, for trying it out (demo.gd): python spec.py"""
import json,os,random
H=os.path.dirname(os.path.abspath(__file__)); G=H+'/../../../'; d=json.load(open(G+'../server/priv/world_seeds/dozewood.json')); I=json.load(open(G+'data/dz_pillow.json')); F=I['feet']; A='res://assets/sprites/pillow/'
LO,HI=(-150,470),(680,1010); near=lambda p,m:LO[0]-m<p[0]<HI[0]+m and LO[1]-m<p[1]<HI[1]+m; R=random.Random(4)
tree=lambda k,vs,sway:{'render':'sprite','sway':sway,'see_through':True,'shadow':0,'foot':F[f'{k}_{vs[0]}_trunk'],'variants':[{'trunk':f'{A}{k}_{v}_trunk@3x.png','canopy':f'{A}{k}_{v}_canopy@3x.png','foot':F[f'{k}_{v}_trunk']} for v in vs]}
E={'round':tree('round','abc',.05),'oak':tree('oak','ab',.05),'willow':tree('willow','ab',.10),'ground':{'render':'pillow','art':A,'fire':[250,786]},'understory':{'render':'none','density':0},'water':{'render':'sprite','tile':'res://assets/sprites/dz_pond.png','world_tile':64},
   'portal':{'frame_tint':[.8,.76,1.0]},'ambient_life':{'butterflies':{'count':0},'fireflies':{'count':14,'always':True,'color':[1.0,.92,.62]},'clouds':{'count':0},'leaves':{'rate':0}},'props':{'prefix':A,'feet':{k:v for k,v in F.items()}},}
E['tree']=E['round']
props=[]; put=lambda t,x,y,**k:props.append(dict({'id':f'{t}_{len(props)}','type':t,'position':[x,y],'upright':True,'shadow':0,'color':[1,1,1]},**k))
for p in d['props']:
    t,(x,y)=p['type'],p['position']
    if not near((x,y),260): continue
    if t=='dz_fern_clump': put(R.choice(['fern_a','fern_b']),x,y)
    elif t=='dz_moss_mound': put(R.choice(['mound_a','mound_b']),x,y)
    elif t=='dz_hanging_lamp': put('lamp',x,y,label='a paper lamp',lore='A pillow of light on a string. It is warm when you lean on it.')
    elif t=='dz_cap_seat': put('cap',x,y)
for t,x,y in (('log_back',250,737),('log_sw',202,811),('log_se',298,811),('chimes',172,764),('cap',100,880),('cap_s',117,889)): put(t,x,y)
put('garden',366,797,solid=True,collision_rect=[318,772,96,30])
T=[t for t in d['trees'] if near(t,300)]; T=[t for t in T if tuple(t[:2])!=(289,877)]
for i in range(60):
    x,y=R.uniform(LO[0]-150,HI[0]+150),R.uniform(LO[1]-120,HI[1]+120)
    if ((x-250)**2+((y-786)*1.4)**2)**.5<120 or abs(x-366)<75 and abs(y-790)<45 or any(abs(x-t[0])<46 and abs(y-t[1])<26 for t in T) or any(abs(x-p['position'][0])<36 and abs(y-p['position'][1])<20 for p in props): continue
    put(R.choice(['flower_a','flower_b','flower_c','flower_a','bush_a','bush_b']),round(x),round(y))
o={k:d[k] for k in ('collision','ground_color')}
o.update(world_id='dozewood',bounds={'min':list(LO),'max':list(HI)},camera_zoom=1.4,music=d.get('music'),regions=[],ponds=[],paths=[],landmarks=[],portals=[],trees=T,props=props,player_spawn=[250,868],companion_spawn=[286,872],border={'enabled':False},
 seats=[s for s in d['seats'] if near(s['at'],0) and s['id'].startswith(('fire_log','landing'))],art={'palette':d['art']['palette'],'light':d['art']['light'],'entities':E,'actor_look':{'pillow':True},'daycycle':{'enabled':False}},atmosphere={'vignette':{'strength':.34,'color':[.05,.05,.16]},'wind':{'strength':1.4,'speed':.6},'pollen':{'amount':26,'color':[1,.94,.8]},'region_tint_alpha':0,'grass':{'max':0},'sparkles':{'count':0}})
ec=None; I_=52; C_=[[LO[0]+I_,LO[1]+I_+14],[HI[0]-I_,LO[1]+I_+14],[HI[0]-I_,HI[1]-I_+20],[LO[0]+I_,HI[1]-I_+20]]; o['fences']=[{'from':C_[i],'to':C_[(i+1)%4],'thickness':16} for i in range(4)]; json.dump(o,open(H+'/hollow_fire.json','w'),indent=1); print(len(T),len(props),o['seats'][0])
