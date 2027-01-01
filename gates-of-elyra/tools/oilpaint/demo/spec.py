"""The west end of Kite Green, in oils, as a world of its own for trying it out (demo.gd): python spec.py"""
import json,os
H=os.path.dirname(os.path.abspath(__file__)); G=H+'/../../../'; d=json.load(open(G+'../server/priv/world_seeds/loftreach.json')); sky=d['sky']
TREES=[(312,731,'round_0'),(293,910,'round_1'),(189,624,'round_2'),(425,926,'round_0'),(299,598,'round_1'),(389,838,'birch_0'),(154,860,'birch_1'),(251,562,'birch_0')]
THINGS=[(150,750,'stake'),(270,670,'stake'),(340,800,'stake'),(220,870,'stake'),(386,892,'stake'),(155,806,'stake'),(100,890,'hammock'),(380,700,'pennant'),(250,810,'sign'),(177,944,'barrel'),(352,936,'barrel'),(316,847,'table')]
R=dict(stake=3,pennant=4,sign=6,barrel=9)
props=[dict(id=f'{n}_{i}',type='oil',position=[x,y],color=[1,1,1],solid=True,collision_radius=R.get(n,7)) for i,(x,y,n) in enumerate(TREES+THINGS) if n not in('hammock','table')]
props+=[dict(id='hammock',type='oil',position=[100,890],color=[1,1,1]),dict(id='table',type='oil',position=[316,847],color=[1,1,1],solid=True,collision_rect=[291,836,50,13])]
for i in range(len(props)): props[i]['interactive']=False
B=[dict(b) for b in sky['bridges'] if b['id']=='millstone_kite']; edge=dict(islands=[i for i in sky['islands'] if i['id'] in('kite','millstone')],bridges=B,edge_radius=5.0,rail_radius=3.0)
E={'ground':{'render':'oil','tiles':'res://assets/sprites/oil/','edge':'res://data/lr_oil.json'},'understory':{'render':'none','density':0},'ambient_life':{'butterflies':{'count':0},'fireflies':{'count':0},'clouds':{'count':0},'leaves':{'rate':0}},'props':{'unseen':['oil']}}
o=dict(world_id='oil_green',bounds={'min':[-330,430],'max':[620,1090]},collision=d['collision'],ground_color=d['ground_color'],music=d['music'],regions=[],ponds=[],paths=[],landmarks=[],portals=[],trees=[],props=props,sky=edge,player_spawn=[150,915],companion_spawn=[118,924],border={'enabled':False},
 fences=[{'from':[-262,590],'to':[-262,740],'thickness':12}],seats=[{'id':'hammock','at':[100,888],'face':[-1,0],'off':[100,904],'pose':'lie','pose_lift':-4}],sit_lines=d.get('sit_lines',[]),fishing=False,chopping=False,shaking=False,tapping=False,items_off=['net','spade','shears','tap_pail','picking_pole','pan'],
 art={'palette':d['art'].get('palette',{}),'light':d['art'].get('light',{}),'entities':E,'actor_look':{'oil':True},'daycycle':{'enabled':False}},
 atmosphere={'day_tint':[1,1,1],'vignette':{'strength':0.0,'color':[0,0,0]},'wind':{'strength':3.4,'speed':1.3},'pollen':{'amount':0},'region_tint_alpha':0,'grass':{'max':0},'sparkles':{'count':0}},
 oil=dict(things=[[n,x,y] for x,y,n in TREES+THINGS],bridges=[['bridge',-95,690,25,200,770,402]],kites=[[155,806,0,-62,128,.78],[220,870,1,96,196,.95],[386,892,2,70,150,.85],[270,670,0,84,120,.7]]))
json.dump(o,open(H+'/green.json','w'),indent=1); print(len(props),'solid things')
