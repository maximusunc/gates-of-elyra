"""Writes the Bazaar as a world (docs/bazaar-revamp-design.md): three terraces, sixteen shops, a keeper in each who now and then steps
out. What people say, call out and bring comes from tools/bazaar_living.py. Where things stand comes from gates-of-elyra/tools/bazaar_lane/layout.py, which its pictures are
baked from too. Writes the server's seed and the tests' copy. Usage: python tools/gen_bazaar_world.py"""
import json, os, sys, math
HERE=os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0,os.path.join(HERE,'../gates-of-elyra/tools/bazaar_lane'))
from layout import *
sys.path.insert(0,HERE); import bazaar_living
r=lambda p:[round(p[0],1),round(p[1],1)]
PX=lambda t,x,y,z=0.:r(px(t,x,y,z))
shop=lambda i:json.load(open(os.path.join(HERE,'../server/priv/shops/%s.json'%i)))
FRONT=FY-GOODS; way=Walk(); who=Walk(10.5)
props=[]
def prop(id_,type_,t,x,y,label,lore=None,**k):
    d=dict(id=id_,type=type_,position=PX(t,x,y),color=[.93,.78,.52],label=label,tags=k.pop('tags',['made','market']),solid=False)
    if lore: d.update(interactive=True,lore=lore)
    d.update(k); props.append(d)
LORE=dict(fountain=('the tiled fountain','Blue and white tiles, and water so clear you can count them on the bottom. The rim is worn smooth where everyone sits.','lane_fountain'),
 barrow=('a barrow of oranges','Somebody has stacked them with real care. You would have to be brave to take one from the bottom.','lane_barrow'),
 tea=('a low table for tea','A pot, three little cups, four cushions. The tea is always just made.','lane_tea'),
 nim=("a pedlar's barrow",'Striped like a sweet. Everything on it has come a long way.','lane_barrow'),
 pitch=("a traveller's pitch",'An empty rug and a slate. Anyone who has been somewhere can set out what they brought.','lane_wares'),
 timber=("the carpenter's wood yard",'Logs, all sorted by a rule only Bryony knows. It smells of rain and sawdust.','lane_wood'),
 bench=('a bench','Cushions, a wall to lean on, and the whole square to look down at.','lane_bench'),
 well=('the old well','The deepest thing in the Bazaar. Say something into it and it says it back, lower.','lane_well'),
 vats=('the dye vats','Red, blue and gold, with the cloth hung over them to dry. Ilse and Kasimir share them, and argue about the blue.','lane_vats'),
 lookout=('cushions by the wall','From here you can see every roof in the Bazaar, and who is late for what.','lane_cushion'),
 stage=('a rug with drums on it','Anyone may. That is what the rug is for.','lane_drums'))
things=[]; n={}
PIC={}                                                     # the first of each kind is the one its picture was baked from
def stand(art,t,x,y,south=0.):
    a=PIC.setdefault(art,px(t,x,y)); b=px(t,x,y); things.append(dict(art=art,at=r((b[0],b[1]+south)),off=r((b[0]-a[0],b[1]-a[1]))))
for t,name,x,y,hw,hd in THINGS:
    k=n[name]=n.get(name,0)+1; p=px(t,x,y); a,b=hw*S,hd*SY; id_='lane_%s_%d'%(name,k)
    if name=='tree': prop(id_,'lane_orange_tree',t,x,y,'an orange tree in a pot',solid=True,collision_radius=9,tags=['tree','growing'])
    else:
        l,text,type_=LORE[name]; prop(id_,type_,t,x,y,l,text,solid=bool(hw),**(dict(collision_rect=[round(p[0]-a),round(p[1]-b),round(2*a),round(2*b)]) if hw else {}))
    stand(name,t,x,y)
for k,(t,x,y) in enumerate(POSTS): prop('lane_post_%d'%k,'lane_lamp_post',t,x,y,'a lamp',solid=True,collision_radius=4); stand('post',t,x,y)
for t,c in STAIRS: stand('rails',t+1,col(c),TERRACES[t+1]['south'])
for t,xs in enumerate([(-14.6,-6.9,-2.6,8.4),(-20.9,-13.2,-7.4,-1.6,8.2,14.9),(-6.0,-3.2,3.2,6.0)]):
    for k,X in enumerate(xs): prop('lane_flowers_%d_%d'%(t,k),'lane_flower_pot',t,X,TERRACES[t]['south']-.1,'flowers on the wall',tags=['flower','growing'])
for a,t,y in(('wall_0',0,-10.35),('wall_1',1,-7.25),('wall_2',2,-7.25),('wall_alley',1,6.85)): things.append(dict(art=a,at=PX(t,0,y),off=[0,0]))
things.append(dict(art='portal',at=[PX(*PORTAL)[0],PX(*PORTAL)[1]+.5],off=[0,0])); things.append(dict(art='drop',at=PX(*DROP),off=[0,0]))
prop('lane_great_arch','lane_arch',2,0,FRONT+.4,'the great arch','Night-blue tiles and gold stars, and one lamp that nobody remembers lighting. The whole Bazaar was built facing it.',tags=['made','old'])
prop('lane_closed_stall','lane_stall',1,-28.7,9.6,'an empty stall, long closed','Whoever kept it swept up before they left.',tags=['made','old'])
# ---- the shops, and where each keeper goes
at_=lambda t,x,y:px(t,x,y)
#                 where they stop, facing (east, north)
GO=[dict(fountain=(-3.6,-5.0,-1,0),rim=(-6.4,-7.5,0,1),tea=(-14.4,-4.2,-1,0),oranges=(9.2,-6.5,0,-1),pitch=(.8,-7.4,0,-1),arch=(4.0,-4.6,1,0)),
    dict(well=(-3.6,-3.2,0,-1),vats=(11.2,-4.3,1,0),yard=(-21.0,-.9,0,1),bench=(-13.4,-4.6,-1,0),bench_e=(5.4,-5.0,-1,0),stairs=(-6.6,-3.6,0,-1)),
    dict(drums=(-7.4,-3.4,0,1),lookout=(-6.5,-5.0,0,-1),lookout_e=(6.4,-5.0,0,-1),arch=(1.4,.6,0,1),pitch=(2.6,-4.4,1,0))]
TRIPS=dict(tea=['well_','fountain'],baker=['tea','oranges'],fishmonger=['arch','fountain'],rods=['fountain','rim'],tinker=['oranges','pitch'],
 carpenter=['yard','bench'],potter=['yard','well'],glass=['well','stairs'],lamps=['stairs','well'],weaver=['vats','bench_e'],tailor=['vats','well'],hatter=['bench_e','stairs'],
 music=['drums','lookout'],toys=['pitch','drums'],odd=['arch','lookout_e'],gardener=['lookout_e','pitch'])
shops=[]; keep=[]; round_=[dict(salt=11+6*t,keepers=[]) for t in range(3)]; longest=0
for i,t,c,s in SHOPS:
    S_=shop(i); X=col(c); front=PX(t,X,FRONT-.75)
    shops.append(dict(id=i,at=front,name=S_['name'],keeper=S_['keeper'],gone=S_['gone']))
    home=px(t,X,KEEPER,.2); keep.append(dict(shop=i,at=r(home),terrace=t,out_y=round(px(t,0,2.0)[1],1),board=PX(t,X+BOARD[0]*s,BOARD[1],BOARD[2]),side=s))
    trips=[]
    for g in TRIPS[i]:
        x,y,fx,fy=GO[t]['fountain' if g=='well_' else g]
        P=[home,px(t,X+GAP*s,KEEPER,.2),px(t,X+GAP*s,1.35)]; Q=who.way(px(t,X+GAP*s*.9,FRONT-.7),px(t,x,y)); path=[r(q) for q in P+Q]; trips.append(dict(path=path,stay=[45,110],face=[fx,-fy]))
        l=sum(math.dist(a,b) for a,b in zip(path,path[1:])); longest=max(longest,l)
    round_[t]['keepers'].append(dict(shop=i,trips=trips))
# ---- people about, each on a round of their own
def walk(w,stops,speed=24,offset=0):        # stops: terrace, x, y [, pause, face east, north]; the way between them is found, stairs and all
    out=[]
    for k,q in enumerate(stops):
        e=stops[(k+1)%len(stops)]; out.append(PX(*q[:3])+([q[3]] if len(q)>3 else [])+([q[4],-q[5]] if len(q)>5 else []))
        if len(stops)>1: out+=[r(m) for m in who.way(px(*q[:3]),px(*e[:3]))[1:-1]]
    return dict(who=w,speed=speed,offset=offset,stops=out)
N,E_,W_,S__=(0,1),(1,0),(-1,0),(0,-1); D=.9                    # (shoppers stand here, in front of the goods)
C=lambda c,d=0.:col(c)+d
walkers=[walk('a',[(0,C(0,.6),D,11,*N),(0,C(1,-.5),D,9,*N),(0,-11.,-1.4)],24),
 walk('b',[(0,C(4,-.8),D,12,*N),(0,3.2,-6.6,14,*S__),(0,-3.2,-3.9,16,*W_)],25,20),
 walk('c',[(0,-8.3,-4.0,3,*E_),(0,-5.6,-3.2,2,*S__),(0,-3.0,-6.4,2,*W_),(0,-6.2,-7.7,3,*N)],36,3),
 walk('d',[(0,C(5,.7),D,10,*N),(1,C(5,.6),D,11,*N),(1,C(6,-.4),D,9,*N)],26,31),
 walk('e',[(0,C(3,.5),D,12,*N),(0,8.4,-6.4,8,*S__),(0,1.0,-1.4)],25,50),
 walk('f',[(1,C(2,-.6),D,12,*N),(1,C(1,.6),D,10,*N),(1,-6.4,-2.6)],23,10),
 walk('g',[(1,C(3,-.5),D,13,*N),(2,C(3,.6),D,10,*N),(2,-3.2,-3.8)],26,40),
 walk('h',[(2,C(5,-.6),D,12,*N),(2,C(6,.5),D,10,*N),(2,7.6,-4.0,15,*S__)],23,8),
 walk('i',[(1,C(0,-.6),D,12,*N),(0,C(1,.7),D,10,*N),(0,-13.2,-5.0,8,*S__)],26,66),
 walk('j',[(1,C(7,.5),D,14,*N),(1,10.6,-3.4),(1,C(6,.7),D,11,*N)],20,15),
 walk('k',[(2,C(2,.7),D,6,*N),(2,-5.2,-2.4,3,*W_),(2,.8,.2,3,*N),(2,2.0,-4.2)],37,12),
 walk('l',[(1,-9.4,-1.2),(1,C(0,.9),D,9,*N),(1,-17.2,-3.2,10,*S__),(1,-5.6,-3.4,9,*E_)],25,29),
 walk('d',[(2,C(6,-.7),D,10,*N),(2,C(3,-.6),D,12,*N)],22,70), walk('a',[(1,1.2,-2.2),(1,C(3,.7),D,10,*N),(1,C(5,-.7),D,12,*N),(1,6.8,-3.6)],24,44),
 walk('f',[(0,-4.4,-1.3),(0,C(3,-.7),D,12,*N),(0,C(5,-.5),D,12,*N),(0,6.6,-2.2)],24,80), walk('b',[(1,-19.4,-3.0),(1,C(2,.8),D,9,*N),(1,C(1,-.7),D,12,*N)],25,5),
 dict(walk('benedek',[(0,8.7,-6.85,1,*S__)]),person='benedek'), dict(walk('nim',[(0,-10.0,-3.3,1,*S__)]),person='nim')]
sat=[dict(at=PX(0,-17.75,-3.6),cell=0,off=0),dict(at=PX(1,-15.7,-5.3,.34),cell=1,off=.5),dict(at=PX(2,-9.3,-5.3,.05),cell=2,off=0,person='ottoline'),dict(at=PX(0,-11.25,-6.7),cell=3,off=0)]
# ---- somewhere to sit
seats=[]
def seat(id_,t,x,y,face,ox,oy,**k): seats.append(dict(id='lane_'+id_,at=PX(t,x,y),face=list(face),off=PX(t,ox,oy),**k))
m={}
for t,name,x,y,hw,hd in THINGS:
    k=m[name]=m.get(name,0)+1
    if name=='fountain':
        for q in range(8):
            a=q*math.pi/4; X,Y=x+1.5*math.cos(a),y+1.36*math.sin(a); seat('rim_%d'%q,t,X,Y,(round(math.cos(a),2),-round(math.sin(a),2)),x+2.4*math.cos(a),y+2.6*math.sin(a))
    if name=='tea':
        for q,(dx,dy,f) in enumerate(((-1.15,0,(1,0)),(1.15,0,(-1,0)),(-.55,.72,(0,1)),(.6,.72,(0,1)))):
            if (k,q) not in((1,0),(2,1)): seat('tea_%d_%d'%(k,q),t,x+dx,y+dy-.02,f,x+(dx*1.65 if q<2 else dx),y+(0 if q<2 else 1.5))
    if name=='bench':
        for q in(0,1):
            if (k,q)!=(1,0): seat('bench_%d_%d'%(k,q),t,x-.5+q,y-.05,(0,1),x-.5+q,y+1.0)
    if name=='lookout':
        for q in range(3):
            if (k,q)!=(1,0): seat('lookout_%d_%d'%(k,q),t,x-.9+.9*q,y-.02,(0,1),x-.9+.9*q,y+1.0)
    if name=='stage': seat('drums',t,x,y+.08,(0,1),x,y+1.4)
# ---- what stops you: everywhere that isn't floor
def edges():              # the outline of all the floors together, as runs along x and along y
    F=floors(); xs=sorted({v for f in F for v in(f[0],f[2])}); ys=sorted({v for f in F for v in(f[1],f[3])}); on=lambda x,y:any(a<=x<=c and b<=y<=d for a,b,c,d in F); R=[]
    for y in ys:
        run=None
        for a,b in zip(xs,xs[1:]):
            m=(a+b)/2; q=on(m,y-.5)-on(m,y+.5)
            if q and run and run[2]==q: run[1]=b
            else:
                if run: R.append((run[0],y,run[1],y,0,-run[2]))
                run=[a,b,q] if q else None
        if run: R.append((run[0],y,run[1],y,0,-run[2]))
    for x in xs:
        run=None
        for a,b in zip(ys,ys[1:]):
            m=(a+b)/2; q=on(x-.5,m)-on(x+.5,m)
            if q and run and run[2]==q: run[1]=b
            else:
                if run: R.append((x,run[0],x,run[1],-run[2],0))
                run=[a,b,q] if q else None
        if run: R.append((x,run[0],x,run[1],-run[2],0))
    return R
TH=8
fences=[{'from':r((a-nx*TH/2,b-ny*TH/2)),'to':r((c-nx*TH/2,d-ny*TH/2)),'thickness':TH} for a,b,c,d,nx,ny in edges()]      # (each stands outside the floor's edge)
for q in solids()[sum(1 for t in THINGS if t[4])+len(POSTS):-2]: fences.append({'from':r(((q[0]+q[2])/2,q[1]+3)),'to':r(((q[0]+q[2])/2,q[3]-3)),'thickness':6})
REG=[dict(name=T['name'],min=r((px(t,col(T['cols'][0])-W/2,0)[0]-(100 if t==1 else 0),px(t,0,3)[1])),max=r((px(t,col(T['cols'][1])+W/2,0)[0],px(t,0,T['south'])[1])),tint=[.95,.8,.55]) for t,T in enumerate(TERRACES)]
living,items=bazaar_living.build(shops,[dict(id=p['id'],at=p['position']) for p in props if p['id'].startswith('lane_pitch_')],PX(0,-10.0,-3.3),next(p['position'] for p in props if p['id']=='lane_nim_1'))
SECRET=dict(id='river_drop',position=PX(DROP[0],DROP[1],DROP[2]-.5),radius=120.,prop=dict(type='lane_drop',color=[.55,.85,1.],label='a drop of river-glass',tags=['shiny','odd','glow']),
 lore='At the very end of the alley, where nobody comes: a single drop of glass, no bigger than a thumbnail. A ripple of light still moves inside it, as if it remembers being water.',
 reveal=dict(type='always'),found_line='A drop of river-water, kept in glass. Somewhere in the Bazaar, someone once made it hold light instead.',home_line='Something has changed at home.',qualities=['crafted','glowing'],
 keepsake=dict(id='river_drop',type='river_drop',color=[.55,.85,1.],label='a drop of river-glass',line='The drop of river-glass from the Bazaar. Your companion likes to sit where the light from it falls.',temperament=dict(curiosity=.75,energy=.45,clinginess=.4)))
V=VIEW
spec=dict(_comment="THE BAZAAR (docs/bazaar-revamp-design.md, docs/worlds/bazaar.md): three terraces of shops up a hillside, drawn as a clear-line comic from pictures baked in 3D (tools/bazaar_lane/), with day turning to evening on the shared clock. The keepers now and then put up their board and step out (`rounds`). What people say and bring is `bazaar`. Generated by tools/gen_bazaar_world.py: edit that and re-run.",
 world_id='bazaar',intro="The Bazaar. Three terraces, sixteen shops, and somebody has always just made tea.",regions=REG,
 bounds=dict(min=[V[0],V[1]],max=[V[0]+V[2],V[1]+V[3]]),camera_zoom=1.35,music=dict(track='res://assets/music/bazaar.ogg',volume_db=-22),border=dict(ring=False),
 collision=dict(tree_radius=7,great_tree_radius=16,pond_blocks=True,body_radius=6,margin=2),chopping=False,shaking=False,tapping=False,fishing=False,ground_color=[.93,.82,.65],
 art=dict(daycycle=dict(enabled=False),light=dict(shadow_alpha=0,rim_strength=0),actor_look=dict(line={}),
  entities=dict(props=dict(unseen=sorted({p['type'] for p in props}|{'lane_drop'})),understory=dict(density=0),ambient_life={k:dict(count=0) for k in('butterflies','fireflies','clouds')}|{'leaves':dict(rate=0)},
   portal=dict(render='sprite',frame='res://assets/sprites/line/portal_frame@3x.png',swirl='res://assets/sprites/line/portal_swirl@3x.png',runes='',anchor_y=66,fps=5.,frames=8,opening=[0,-20,15,22],halo=False,motes=0))),
 atmosphere=dict(day_tint=[1,1,1],vignette=dict(strength=0,color=[0,0,0]),wind=dict(strength=.4,speed=.5),pollen=dict(amount=0,color=[1,1,1]),region_tint_alpha=0,grass=dict(max=0)),
 player_spawn=PX(*SPAWN),companion_spawn=PX(0,SPAWN[1]-1.2,SPAWN[2]-.6),paths=[],trees=[],props=props,seats=seats,sit_lines=["You sit down. The Bazaar goes by.","You sit a while. Somebody is playing something, a terrace up.","Somebody puts down their shopping, sighs, and picks it up again."],
 fences=fences,secret=SECRET,items=items,bazaar=living,shops=shops,rounds=dict(slot_s=270,min_slots=6,speed=46,sign_s=3.6,unsign_s=2.4,still=dict(weekday=2),terraces=round_),
 lane=dict(view=list(V),people=1.3,crowd=.94,hours=dict(day_s=240,turn_s=120,evening_s=240),things=things,keepers=keep,walkers=walkers,sat=sat),
 portals=[dict(id='bazaar_way_home',type='portal',position=PX(*PORTAL),color=[.45,.86,.86],label='the way back to the Vale',target_world='11111111-1111-1111-1111-111111111111',target_portal='vale_gateway')])
out=json.dumps(spec,indent=1,ensure_ascii=False)+'\n'
for p in('../server/priv/world_seeds/bazaar.json','../gates-of-elyra/tests/world_fixtures/bazaar.json'): open(os.path.join(HERE,p),'w').write(out)
print(len(props),'props,',len(walkers),'walkers,',len(seats),'seats,',len(fences),'fences, longest trip %d px (%d s each way)'%(longest,longest/46))
