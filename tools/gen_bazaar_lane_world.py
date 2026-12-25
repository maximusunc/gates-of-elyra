"""Writes the Bazaar's new lane as a world (docs/bazaar-revamp-design.md; a trial): one stretch, eight shops on its north side. Where
things stand comes from gates-of-elyra/tools/bazaar_lane/layout.py, which its pictures are baked from too. Writes the server's seed and the tests' copy.
Usage: python tools/gen_bazaar_lane_world.py"""
import json, os, sys
HERE=os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0,os.path.join(HERE,'../gates-of-elyra/tools/bazaar_lane'))
from layout import *
r=lambda p:[round(p[0],1),round(p[1],1)]
P=lambda x,y,z=0.:r(px(x,y,z))
X0,X1=-16.7,16.7; FRONT=FY-GOODS
shops=dict(
 pottery=("the potter's","One pot is still turning on the wheel. The rest lean on each other in the sun. When the Bazaar opens properly: jars, plates, vases for your home."),
 spices=("spices and tea","Red, gold, green and rust, heaped as high as they'll go. It smells of oranges and warm dust. One day: teas and spices that do things to you."),
 lamps=("lamps and brass","Everything here throws a little light, even by day. One day: lamps for your home, and something better than a lantern."),
 rugs=("the rug seller's","Back soon, says the board. Gone for tea. Nobody seems worried about the rugs."),
 tools=("rods and tools","Rods along the wall, thin to thick. A net, a spade, something with a magnet on a string. One day, all of them."),
 tailor=("the tailor's","Robes on the rail, hats on the shelf, and one coat half made. One day: new clothes, for you."),
 baker=("the baker's","Still warm. There are little pink ones and little green ones and a tower of honeyed ones. One day, you'll be able to eat them."),
 music=("the maker of music","Drums, ouds, a row of flutes. Somebody has been playing the smallest drum with a spoon."))
props=[]
def prop(id_,type_,x,y,label,lore=None,**k):
    d=dict(id=id_,type=type_,position=P(x,y),color=[.93,.78,.52],label=label,tags=k.pop('tags',['made','market']),solid=False)
    if lore: d.update(interactive=True,lore=lore)
    d.update(k); props.append(d)
for i,s in enumerate(SHOPS): prop('lane_'+s,'lane_sign' if i==AWAY else 'lane_shop',CX[i],FRONT-.15,*shops[s])
lore=dict(fountain=('the tiled fountain','A small fountain in blue and white tiles, the water so clear you can count them on the bottom.','lane_fountain'),
 barrow=('a barrow of oranges','Somebody has stacked them with real care. You would have to be brave to take one from the bottom.','lane_barrow'),
 tea=('a low table for tea','A pot, three little cups, two cushions. The tea is always just made.','lane_tea'),
 carpet_pots=('plates and pots on a rug','The seller has sat down among their wares, where they can see everyone go by.','lane_wares'),
 carpet_cushions=('a rug and some cushions','Six cushions, no one to say whose they are.','lane_cushion'))
things=[]
for name,x,y,hw,hd in THINGS:
    label,text,type_=lore.get(name,('an orange tree in a pot',None,'lane_orange_tree')); at=px(x,y); a,b=px(hw,hd)
    prop('lane_'+name,type_,x,y,label,text,solid=True,**({'collision_radius':9} if name.startswith('tree') else {'collision_rect':[round(at[0]-a),round(at[1]+b),round(2*a),round(-2*b)]}))
    if name.startswith('tree'): props[-1]['tags']=['tree','growing']
    things.append(dict(art=name,at=P(x,y)))
for k,(x,y) in enumerate(POSTS):
    prop('lane_post_%d'%k,'lane_lamp_post',x,y,'a lamp',solid=True,collision_radius=4); things.append(dict(art='post',at=P(x,y),off=r((px(x,y)[0]-px(*POSTS[0])[0],px(x,y)[1]-px(*POSTS[0])[1]))))
for k,X in enumerate((-16.3,-7.4,-4.6,1.5,10.6,15.6)): prop('lane_flowers_%d'%k,'lane_flower_pot',X,SOUTH-.1,'flowers on the wall',tags=['flower','growing'])
things+=[dict(art='portal',at=[P(*PORTAL)[0],P(*PORTAL)[1]+.5]),dict(art='wall',at=P(0,SOUTH-.35))]
for t in things: t.setdefault('off',[0,0])
def walk(who,stops,speed=24,offset=0): return dict(who=who,speed=speed,offset=offset,stops=[P(q[0],q[1])+list(q[2:3])+([q[3],-q[4]] if len(q)>4 else []) for q in stops])
N_=(0,1); E_=(1,0); W_=(-1,0); S_=(0,-1)
walkers=[walk('a',[(-14.9,.6,9,*N_),(-6.4,.6,11,*N_),(-2.4,.5),(-2.4,-.7),(-14.9,-.7)]),
 walk('b',[(13.2,-.9,4,*S_),(1.0,-1.0),(-12.6,-1.4,6,*S_),(-12.6,-.1),(13.2,-.1)],26,20),
 walk('c',[(-8.4,-1.1,2,*S_),(-4.1,-1.1,1.5,*S_),(-3.7,-4.6),(-8.6,-4.6,3,*N_)],36,3),
 walk('d',[(2.1,.6,10,*N_),(6.4,.6,9,*N_),(10.6,.6,12,*N_),(10.6,-.5),(2.1,-.5)],22,31),
 walk('e',[(14.9,.6,9,*N_),(11.9,-1.0),(11.6,-3.9),(1.0,-3.9,8,*S_),(-1.2,-3.6),(.8,-1.0),(9.0,-1.0)],25,50),
 walk('f',[(-11.0,-3.2,45,*W_),(-10.0,-2.0),(-2.0,.55,8,*N_),(-10.0,-1.9)],25,10),
 walk('g',[(-12.5,-3.2,1,*E_)]), walk('h',[(13.4,-4.75,1,*S_)])]
wall=lambda a,b,t:{'from':P(*a),'to':P(*b),'thickness':t}
y0=FRONT-.3; y1=SOUTH+.05
seats=[dict(id='lane_tea_w',at=P(-13.02,-5.15),face=[1,0],off=P(-13.9,-4.2)),dict(id='lane_tea_e',at=P(-10.78,-5.15),face=[-1,0],off=P(-9.9,-4.2)),dict(id='lane_cushions',at=P(-.6,-5.75),face=[0,1],off=P(-.6,-4.3))]
spec=dict(_comment="THE BAZAAR'S NEW LANE, a trial (docs/bazaar-revamp-design.md): one stretch of the new Bazaar, drawn as a clear-line comic from pictures baked in 3D (tools/bazaar_lane/), with day turning to evening on the shared clock. Nothing is for sale here yet. In no list: reached from Developer mode's menu. Generated by tools/gen_bazaar_lane_world.py: edit that and re-run.",
 world_id='bazaar_lane',intro="The new Bazaar, or one lane of it. Wander. Nothing's for sale yet.",regions=[dict(name='The Lane',min=[VIEW[0],VIEW[1]],max=[VIEW[0]+VIEW[2],VIEW[1]+VIEW[3]],tint=[.95,.8,.55])],
 bounds=dict(min=[VIEW[0],VIEW[1]],max=[VIEW[0]+VIEW[2],VIEW[1]+VIEW[3]]),camera_zoom=1.35,music=dict(track='res://assets/music/bazaar.ogg',volume_db=-22),border=dict(ring=False),
 collision=dict(tree_radius=7,great_tree_radius=16,pond_blocks=True,body_radius=6,margin=2),chopping=False,fishing=False,ground_color=[.93,.82,.65],
 art=dict(daycycle=dict(enabled=False),light=dict(shadow_alpha=0,rim_strength=0),actor_look=dict(line={}),
  entities=dict(props=dict(unseen=sorted({p['type'] for p in props})),understory=dict(density=0),ambient_life={k:dict(count=0) for k in('butterflies','fireflies','clouds')}|{'leaves':dict(rate=0)},
   portal=dict(render='sprite',frame='res://assets/sprites/line/portal_frame@3x.png',swirl='res://assets/sprites/line/portal_swirl@3x.png',runes='',anchor_y=66,fps=5.,frames=8,opening=[0,-20,15,22],halo=False,motes=0))),
 atmosphere=dict(day_tint=[1,1,1],vignette=dict(strength=0,color=[0,0,0]),wind=dict(strength=.4,speed=.5),pollen=dict(amount=0,color=[1,1,1]),region_tint_alpha=0,grass=dict(max=0)),
 player_spawn=P(*SPAWN),companion_spawn=P(SPAWN[0]-1.2,SPAWN[1]-.6),paths=[],trees=[],props=props,seats=seats,sit_lines=["You sit down on a cushion. The lane goes by.","You sit a while. Somebody is playing something, a few shops along."],
 fences=[wall((X0-1,y0),(X1+1,y0),10),wall((X0-1,y1),(X1+1,y1),10),wall((X0,y0+1),(X0,y1-1),10),wall((X1,y0+1),(X1,y1-1),10)],
 lane=dict(view=list(VIEW),people=1.3,crowd=.94,hours=dict(day_s=240,turn_s=120,evening_s=240),things=things,keepers=[P(CX[i],3.25) for i in range(N) if i!=AWAY],walkers=walkers),
 portals=[dict(id='bazaar_lane_way_home',type='portal',position=P(*PORTAL),color=[.45,.86,.86],label='the way back to the Vale',target_world='11111111-1111-1111-1111-111111111111',target_portal='vale_gateway')])
out=json.dumps(spec,indent=1,ensure_ascii=False)+'\n'
for p in('../server/priv/world_seeds/bazaar_lane.json','../gates-of-elyra/tests/world_fixtures/bazaar_lane.json'): open(os.path.join(HERE,p),'w').write(out)
print(len(props),'props,',len(walkers),'walkers')
