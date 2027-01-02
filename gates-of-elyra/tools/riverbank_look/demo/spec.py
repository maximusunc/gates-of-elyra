"""The Brook Bridge's corner of the Riverbank in clay, as a world of its own for trying it out (demo.gd):  python spec.py <bake.py's things.json>"""
import json,os,sys
H=os.path.dirname(os.path.abspath(__file__)); G=H+'/../../../'; d=json.load(open(G+'../server/priv/world_seeds/riverbank.json')); m=json.load(open(sys.argv[1]))
T=[[n,round(x,1),round(y,1)] for n,x,y in m['places']]; props=[]
for i,(n,x,y) in enumerate(T):
    k=dict(id=f'{n}_{i}',type='clay',position=[x,y],color=[1,1,1],interactive=False,solid=True)
    if n.startswith('tree'): props.append(k|dict(collision_radius=8))
    if n.startswith('rock'): r=m['rocks'][int(n[5:])][2]; props.append(k|dict(position=[x,y+2],collision_radius=r*.85))
    if n=='sun_stone': props.append(k|dict(collision_rect=[x-29,y-9,58,15]))
E={'ground':{'render':'clay','tiles':'res://assets/sprites/clay/','floor':[440,-240,700,420],'rocks':m['rocks'],'brook':m['brook']},'understory':{'render':'none','density':0},'ambient_life':{'butterflies':{'count':0},'fireflies':{'count':0},'clouds':{'count':0},'leaves':{'rate':0}},'props':{'unseen':['clay']}}
o=dict(world_id='clay_bridge',bounds={'min':[450,-230],'max':[1130,170]},camera_zoom=1.4,collision=d['collision'],ground_color=d['ground_color'],music=d['music'],regions=[],ponds=[],paths=[],landmarks=[],portals=[],trees=[],props=props,player_spawn=[870,-12],companion_spawn=[900,-2],border={'enabled':False},
 fences=[{'from':[758,y],'to':[822,y],'thickness':4} for y in(-69,-32)]+[{'from':[x,-230],'to':[x,170],'thickness':4} for x in(492,1078)],      # (the ends: so nobody walks in under the buttons)
seats=[s for s in d['seats'] if s['id']=='rb_sun_seat_3'],sit_lines=d['sit_lines'],fishing=False,chopping=False,shaking=False,tapping=False,items_off=['net','spade','shears','tap_pail','picking_pole','pan'],
 art={'entities':E,'actor_look':{'clay':True},'daycycle':{'enabled':False}},
 atmosphere={'day_tint':[1,1,1],'vignette':{'strength':0.0,'color':[0,0,0]},'wind':{'strength':1.2,'speed':.7},'pollen':{'amount':0},'region_tint_alpha':0,'grass':{'max':0},'sparkles':{'count':0}},clay=dict(things=T,ducks=62))
json.dump(o,open(H+'/bridge.json','w'),indent=1); print(len(T),'things',len(props),'solid')
