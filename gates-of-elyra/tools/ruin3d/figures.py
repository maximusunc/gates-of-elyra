"""You and your companion for the Ruin, drawn from 3D under its own camera: every pose from every side, once as light and dark and once as
which way each part faces, so the room's lights fall on them (docs/world-mediums-design.md). The person is a stand-in, until the
players' own rig can be drawn this way.

    python figures.py <out dir> <you|fox|wolf|cat|rabbit|bird|ru_charcoal> [draft]

And the pieces of the Ruin that move or change as you play, which can't be baked into its rooms (halls.py): door_threshold, door_cistern,
door_hall, nook, plate, wedge, lantern, lily, portal."""
import sys, os, json; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from lib import *
OUT=sys.argv[1]; FULL='draft' not in sys.argv; TEX=84 if FULL else 42
s=start(1,48 if FULL else 12); rng=random.Random(7); os.makedirs(OUT,exist_ok=True)
def cloth(c,c2,kind='WAVE',sc=26,st_=.6):
    m=stone(c,c2,scale=3,bump=0,rough=.9); t=m.node_tree; n=t.nodes; tc=n.new('ShaderNodeTexCoord'); w=n.new('ShaderNodeTexWave' if kind=='WAVE' else 'ShaderNodeTexNoise'); w.inputs['Scale'].default_value=sc; t.links.new(tc.outputs['Object'],w.inputs['Vector'])
    if kind=='WAVE': w.bands_direction='Z'; w.inputs['Distortion'].default_value=2.5
    b_=n.new('ShaderNodeBump'); b_.inputs['Strength'].default_value=st_; b_.inputs['Distance'].default_value=.02; t.links.new(w.outputs[1 if kind=='WAVE' else 0],b_.inputs['Height']); t.links.new(b_.outputs[0],n['Principled BSDF'].inputs['Normal'])
    p=n['Principled BSDF']; src=p.inputs['Base Color'].links[0].from_socket   # a little dark where parts meet
    ao=n.new('ShaderNodeAmbientOcclusion'); ao.inputs['Distance'].default_value=.12; r=n.new('ShaderNodeMapRange'); t.links.new(ao.outputs['AO'],r.inputs[0]); r.inputs[1].default_value=.3; r.inputs[3].default_value=.45
    v=n.new('ShaderNodeVectorMath'); v.operation='SCALE'; t.links.new(src,v.inputs[0]); t.links.new(r.outputs[0],v.inputs['Scale']); t.links.new(v.outputs[0],p.inputs['Base Color']); return m
# Nothing here has a colour of its own: a figure is baked as how light or dark each part is and WHICH part it is (skin, top, saddle,
# sock...), and the game paints the parts, so every coat and everyone's own clothes come out of one sheet.
PARTS=dict(you=['skin','hair','top','bottom','shoes','accent','eye','white','cheek'])
PAIRS=[]                                              # (material, part number)
def part(who,name,m): PAIRS.append((m,PARTS[who].index(name))); return m
def dye(dark,kind='N',sc=30,st_=.5): g=lambda v:'%02x'%round(255*(v**(1/2.2)))*3; return cloth(g(.8),g(.8*dark),kind,sc,st_)
flat=lambda:stone('e7e7e7','e7e7e7',bump=0,rough=.3)     # (.8 again: as light as its part gets)
ME={'skin':part('you','skin',dye(.86,'N',4,.05)),'hair':part('you','hair',dye(.45,'N',22,.9)),'top':part('you','top',dye(.68,'WAVE',26,.6)),'legs':part('you','bottom',dye(.55,'N',60,.4)),'shoe':part('you','shoes',dye(.5,'N',20,.4))}
eye=part('you','eye',flat()); white=part('you','white',flat()); hl=part('you','hair',dye(.62,'N',30,.8)); cheek=part('you','cheek',flat())
def ring(z,rx,ry,t,m):
    bpy.ops.mesh.primitive_torus_add(major_radius=1,minor_radius=t/rx,major_segments=40); o=bpy.context.object; o.scale=(rx,ry,rx); o.location=(0,0,z); o.data.materials.append(m); o.data.shade_smooth(); return o
def seg(a,b,l1,l2,fwd=1):  # where a knee or elbow goes, between a and b
    a,b=Vector(a),Vector(b); d=b-a; L=min(d.length,l1+l2-1e-4); x=(l1*l1-l2*l2+L*L)/(2*L); h=math.sqrt(max(l1*l1-x*x,0)); u=d.normalized(); q=Vector((0,-fwd,0)); q=(q-u*q.dot(u)).normalized(); return a+u*x+q*h
def me(M,ph):
    """ph: how far through a stride (0..1), or None: standing."""
    o=[]; k=ME; w=0 if ph is None else 1; T=0 if ph is None else ph*2*math.pi; bob=.018*w*abs(math.sin(T))-.012*w
    for s_ in (-1,1):
        t=T+(0 if s_>0 else math.pi); y=-.17*math.cos(t)*w; z=.055+.095*max(0,math.sin(t+math.pi))*w if w else .055     # planted going back, lifted coming forward
        y=.17*math.cos(t)*w; z=.055+.10*max(0,-math.sin(t))*w
        hip=(s_*.082,0,.36+bob); ft=(s_*.088,y,z); kn=seg(hip,ft,.165,.155)
        o+=limb(k['legs'],hip,kn,.076,.064)+limb(k['legs'],kn,ft,.064,.056); o.append(prim('ball',k['shoe'],(ft[0],ft[1]-.035,ft[2]-.005),(.5*max(0,-math.sin(t))*w,0,0),(.066,.105,.056)))
        sw=-.15*math.cos(t)*w; sh=(s_*.140,0,.590+bob); hd=(s_*.195,sw-.035,.345+bob+.05*abs(sw)*2); el=seg(sh,hd,.135,.125,-1)
        o+=limb(k['top'],sh,el,.058,.052)+limb(k['top'],el,hd,.052,.047); o.append(prim('ball',k['skin'],Vector(hd)+Vector((0,0,-.015)),s=(.048,)*3))
    h=[prim('ball',k['top'],(0,0,.49),s=(.165,.125,.185)),prim('ball',k['top'],(0,0,.39),s=(.155,.12,.10)),ring(.655,.115,.10,.036,k['top']),ring(.33,.152,.118,.028,k['top']),ring(.372,.158,.124,.020,k['shoe']),
       prim('ball',k['skin'],(0,0,.80),s=(.215,.20,.20)),prim('ball',k['hair'],(0,.045,.835),s=(.236,.205,.212)),prim('ball',k['hair'],(0,.09,.75),s=(.215,.15,.19)),prim('ball',k['skin'],(0,-.205,.765),s=(.022,.022,.02))]
    for i in range(6): a=-.95+i*.38; h.append(prim('ball',k['hair'],(math.sin(a)*.185,-math.cos(a)*.155,.925-.010*(i%2)),s=(.062,.055,.055)))
    for s_ in (-1,1): h+=[prim('ball',eye,(s_*.078,-.186,.785),s=(.023,.017,.034)),prim('ball',white,(s_*.078+.008,-.203,.798),s=(.007,.005,.008),n=8),prim('ball',cheek,(s_*.125,-.160,.735),s=(.036,.016,.022))]
    q=random.Random(3)
    for i in range(60):
        a=q.uniform(-math.pi,math.pi); e=q.uniform(.1,1.0); c=Vector((0,.03,.83)); d=Vector((math.sin(a)*math.sin(e*1.45),math.cos(a)*math.sin(e*1.45),math.cos(e*1.45)))
        if d.y<-.40 and d.z<.50: continue
        p=c+Vector((d.x*.232,d.y*.208,d.z*.212)); g=(Vector((0,0,-1))+d*d.z).normalized(); h.append(rope(hl,[p-g*.05,p+d*.012,p+g*.07,p+g*.13-d*.004],[.012,.034,.028,.003]))
    up=group(h,Matrix.Translation((0,0,bob))); return group(o+[up],M)
KINDS=dict(fox=('trot','run'),wolf=('trot','run'),cat=('walk','run','trot'),rabbit=('hop','run'),bird=('hop','fly'))   # the pal sheets' own order of gaits
def coat(kind):
    """A fur (or feathers) to each region of the model; its part is the colour ROLE data/rig3d/<kind>.json gives that region."""
    J=json.load(open(SRC+'../../gates-of-elyra/data/rig3d/%s.json'%kind)); roles=[]; [roles.append(q['role']) for q in J['tones'].values() if q['role'] not in roles]; PARTS[kind]=roles
    m={n:part(kind,q['role'],flat() if q['role'] in ('eye','nose','beak') else dye(.60 if kind!='bird' else .72,'N',34 if kind!='bird' else 22,1.0 if kind!='bird' else .7)) for n,q in J['tones'].items()}; m['default']=m['coat']; return m
X=Vector((1,0,0)); DIRS=(0,45,90,135,180)           # facing you, round by the right, to facing away; the left is these mirrored
WRAP=8          # a sheet's columns go on underneath in bands this wide, so none is too big for a phone
def sheet(name,cw,ch,foot,scale,poses,make,lean):
    """lean: degrees tipped back toward the camera, so a face isn't all hair from up here. poses: what make() takes, one a column. A cell is cw x ch units; the figure stands `foot` units up from its bottom."""
    cw,ch=(round(q*42)/42 for q in (cw,ch))          # (whole texels to a cell)
    for o in list(bpy.data.objects): bpy.data.objects.remove(o)
    nx=min(WRAP,len(poses)); ny=len(DIRS)*math.ceil(len(poses)/WRAP); hold={}
    for i,p in enumerate(poses):
        for j,d in enumerate(DIRS):
            col,row=i%WRAP,j+len(DIRS)*(i//WRAP); c=X*((col+.5)*cw-nx*cw/2)+UP*(ny*ch/2-(row+1)*ch+foot); M=Matrix.Translation(c)@Matrix.Rotation(math.radians(-lean),4,'X')@Matrix.Rotation(math.radians(d),4,'Z')@Matrix.Scale(scale,4)
            if name!='you' and i in hold: o=bpy.data.objects.new(name,hold[i]); bpy.context.collection.objects.link(o); o.matrix_world=M     # (the same animal, turned)
            else: hold[i]=getattr(make(M,p),'data',None)
    s.render.resolution_x,s.render.resolution_y=round(nx*cw*TEX),round(ny*ch*TEX); s.cycles.use_denoising=False; s.cycles.max_bounces=0
    vl=bpy.context.view_layer; vl.use_pass_normal=vl.use_pass_diffuse_color=True; cam(BACK*60,(E_,0,0),ortho=max(nx*cw,ny*ch)); T_=os.environ.get('TAG',''); g=exr(OUT+'/f'+T_)
    o=dict(shade=g('Diffuse Color','RGB').mean(-1).astype('f')/.8,normal=to_cam(g('Normal','XYZ')).astype('f'),alpha=g('Combined','A')[...,0].astype('f'))
    for m,k in PAIRS:                       # then once more, each part one flat grey that says its number, and no blending
        n=m.node_tree.nodes['Principled BSDF'].inputs['Base Color']; [m.node_tree.links.remove(q) for q in list(n.links)]; n.default_value=((k+1)/16,)*3+(1,)
    s.cycles.samples=1; s.render.filter_size=.01; s.cycles.pixel_filter_type='BOX'; g=exr(OUT+'/f'+T_); o['part']=(g('Diffuse Color','RGB').mean(-1)*16).round().astype('u1')
    np.savez_compressed(f'{OUT}/{name}.npz',cell=np.array([cw,ch,foot]),cols=len(poses),rows=len(DIRS),parts=np.array(PARTS[name]),**o); print('SHEET',name,s.render.resolution_x,s.render.resolution_y,PARTS[name],flush=True)
def charcoal(M,_):
    """A few burnt sticks lying across each other: something to pick up."""
    k=THING; o=[]
    for a,x,y,z,l in ((.5,-.05,.02,.045,.30),(-.35,.06,-.05,.05,.27),(1.5,0,.03,.115,.24)):
        d=Vector((math.cos(a),math.sin(a),0)); c=Vector((x,y,z)); n=Vector((-d.y,d.x,.4))*.018
        o+=[rope(k['coal'],[c-d*l*.5,c-d*l*.15+n,c+d*l*.2-n*.6,c+d*l*.32],[.030,.036,.033,.031]),rope(k['wood'],[c+d*l*.30,c+d*l*.42,c+d*l*.55],[.030,.029,.022])]
    for i in range(16): a=i*2.4; r=.05+.012*i; o.append(prim('ball',k['ash'],(math.cos(a)*r,math.sin(a)*r*.9,.008),s=(.028+.008*(i%3),)*2+(.010,),n=8))
    return group(o,M)
THINGS=dict(ru_charcoal=(('coal','wood','ash'),charcoal,(.62,.46,.18)))
# ---- the Ruin's own pieces, in the same stone as its halls (stonework.py). Each stands with the near edge of what it covers at its feet.
def st(k,*a,**q): return hewn(*a[:2],THING[k],*a[2:],**q)
def carved(M,o): o.matrix_world=M@Matrix.Diagonal((1,1,.45,1))@o.matrix_world; return o
def slab(look):
    """A ward's door seen from above and before it: a great block filling the way, its top carved."""
    def make(M,_):
        z=1.42; D=5.02; o=[st('stone',(0,D/2,z/2-.02),(1.10,D/2-.02,z/2),chip=.05,seed=3+len(look),n=16)]; top=z+.02; y=D/2
        o+=[st('dark',(0,y,top-.03),(.84,D/2-.34,.05),chip=0)]+[st('pale',(q*.90,y,top),(.075,D/2-.26,.07),chip=.02) for q in (-1,1)]+[st('pale',(0,y+q*(D/2-.30),top),(.95,.075,.07),chip=.02) for q in (-1,1)]
        P_=THING['pale']; dot=lambda x,v,a,b:o.append(prim('ball',P_,(x,y+v,top+.03),s=(a,b,.055))); bar=lambda x0,v0,x1,v1,r=.045:o.extend(limb(P_,(x0,y+v0,top+.02),(x1,y+v1,top+.02),r,r*.8))
        def hand(x,v): dot(x,v,.20,.18); [bar(x+.15*math.sin(a),v+.14*math.cos(a),x+.40*math.sin(a),v+.44*math.cos(a)*1.1,.05) for a in (-1.2,-.42,-.05,.3,.66)]
        def paw(x,v): dot(x,v,.24,.19); [dot(x+.27*math.sin(a),v+.06+.34*math.cos(a),.085,.12) for a in (-.95,-.32,.32,.95)]
        def ringed(x,v,r): bpy.ops.mesh.primitive_torus_add(major_radius=r,minor_radius=.05,location=(x,y+v,top+.01)); q=bpy.context.object; q.data.materials.append(P_); q.data.shade_smooth(); o.append(q)
        if look=='threshold': hand(0,.95); paw(0,-1.0); bar(-.62,0,.62,0)
        elif look=='cistern':
            ringed(0,0,.60); pts=[(.0,-.42),(.24,-.12),(.14,.16),(.0,.50),(-.14,.16),(-.24,-.12),(.0,-.42)]; [bar(*a,*b,.05) for a,b in zip(pts,pts[1:])]; [bar(.72*math.cos(a),.72*math.sin(a)*1.0,.80*math.cos(a),1.05*math.sin(a),.04) for a in np.linspace(.5,2.64,5)]; [bar(-.6,-1.1-.28*k,.6,-1.1-.28*k,.035) for k in range(3)]
        else: bar(0,-2.0,0,2.0,.03); ringed(0,.0,.66); hand(-.40,1.35); hand(.40,1.35); paw(-.40,-1.30); paw(.40,-1.30); dot(-.25,0,.13,.17); dot(.25,0,.13,.17)
        for q in (-1,1): o+=[st('pale',(q*.55,.0,z*.5),(.34,.05,z*.36),chip=.02)]
        return group(o,M)
    return make
def choked(M,_):
    q=random.Random(5); o=[]
    for k in range(54): u,v,z=q.uniform(-.92,.92),q.uniform(.30,3.9),q.random()**1.4; w=q.uniform(.24,.50); o.append(st(q.choice(('stone','stone','pale','dark')),(u,v,.18+z*1.05),(w,w*q.uniform(.6,1.),w*q.uniform(.55,.8)),(q.gauss(0,.3),q.gauss(0,.3),q.random()*3),chip=.1,seed=k))
    for k in range(5): u=-.8+.4*k; o.append(rope(THING['root'],[Vector((u+.16*math.sin(j*.45+k*2),3.8-.17*j,1.50+.13*math.sin(j*.6+k)-.035*j)) for j in range(20)],[.055*(1-j/24) for j in range(20)]))
    return group(o,M)
def plate(M,down):
    z=.03 if down else .13; o=[lathe((0,0,-.05),z+.05,lambda t,a:.92*np.sqrt(np.clip((1-t)*14,0,1))+.012*np.sin(a*3),THING['stone'],nz=40,na=120),lathe((0,0,z-.02),.05,lambda t,a:np.where(t<.6,.70,.60),THING['pale'],nz=8,na=90)]
    o+=[prim('ball',THING['dark'],(0,-.08,z+.03),s=(.21,.16,.022))]+[prim('ball',THING['dark'],(.25*math.sin(a),-.02+.31*math.cos(a),z+.03),s=(.075,.10,.022)) for a in (-.95,-.32,.32,.95)]; return group(o,M)
def wedge_(M,_):
    o=st('stone',(0,0,.30),(.46,.34,.30),chip=.07,seed=4,n=14); [setattr(v,'co',Vector((v.co.x,v.co.y,v.co.z*(1-.72*max(0,min(1,(v.co.x+.46)/.92)))))) for v in o.data.vertices]
    return group([o]+[st('pale',(-.30,.0,.60),(.12,.24,.03),chip=.02,seed=2)],M)
def lantern_(M,_):
    I_=THING['iron']; o=[st('stone',(0,0,.10),(.42,.36,.14),chip=.08,seed=6),rope(I_,[Vector((.16,0,.1)),Vector((.17,0,1.0)),Vector((.15,0,1.85)),Vector((.05,0,2.12)),Vector((-.14,0,2.14)),Vector((-.22,0,2.0))],[.05,.045,.045,.04,.035,.03])]
    c=(-.22,0); o+=[lathe((*c,1.84),.14,lambda t,a:.22*(1-t)**.8+.02,I_,nz=20,na=40),lathe((*c,1.36),.07,lambda t,a:.20+.03*t,I_,nz=8,na=40),lathe((*c,1.43),.41,lambda t,a:.150+.028*np.sin(t*math.pi),THING['glass'],nz=30,na=40)]+[limb(I_,(c[0]+.18*math.cos(a),c[1]+.18*math.sin(a),1.42),(c[0]+.18*math.cos(a),c[1]+.18*math.sin(a),1.85),.016,.016)[0] for a in (.6,1.9,3.2,4.5,5.7)]; return group(o,M)
def lily_(M,k):
    L=THING['leaf']; o=[rope(L,[Vector((0,0,0)),Vector((.03,0,.22)),Vector((0,-.02,.42))],[.022,.018,.016]),leaves([((0,0,.02),(math.cos(a),math.sin(a),.55),(0,0,1),.34) for a in (.3,1.6,2.8,4.1,5.3)],L)]
    if k<3:
        up,r=((1.5,.10),(1.0,.17),(.42,.24))[k]; it=[]
        for ring_n,(n,kk) in enumerate(((6,1.),(5,.72))): it+=[((0,-.02,.42),(math.cos(a),math.sin(a),up+.5*ring_n),(math.cos(a)*-.6,math.sin(a)*-.6,1),r*1.35*kk+.05) for a in [j*6.283/n+.4*ring_n for j in range(n)]]
        o+=[leaves(it,THING['petal'],1.15)]+([prim('ball',THING['gold'],(0,-.04,.47),s=(.05,.05,.045))] if k else [])
    return group(o,M)
def portal(M,_):
    """The way home: a ring of rough stones on a broad foot, bound with ivy. (What swirls in it is drawn live: swirl.gdshader.)"""
    q=random.Random(11); o=[st('dark',(0,.02,.10),(.62,.34,.14),chip=.08,seed=2),st('pale',(-.50,-.12,.13),(.26,.22,.17),(0,0,.2),chip=.08,seed=5),st('pale',(.52,-.10,.12),(.24,.22,.16),(0,0,-.25),chip=.08,seed=9)]
    for i in range(13): a=i/13*2*math.pi+.24; o.append(st(('stone','pale','stone','dark')[i%4],(.62*math.cos(a),0,1.28+.98*math.sin(a)),(.155,.17+.03*q.random(),.225),(q.gauss(0,.06),-math.atan2(.98*math.sin(a),.62*math.cos(a))*1.+0*a,q.gauss(0,.08)),chip=.09,seed=20+i,n=10))
    it=[]
    for i in range(70): a=1.7+1.9*q.random()**1.3; r=1.+q.gauss(0,.09); it.append(((.66*r*math.cos(a),-.17-.05*q.random(),1.28+1.02*r*math.sin(a)),(q.gauss(0,1),-.4,q.gauss(-.4,.6)),(q.gauss(0,.4),-1,.5),.15+.07*q.random()))
    return group(o+[leaves(it,THING['leaf'],.9)],M)
STONE_=('stone','dark','pale'); door_=lambda k:(STONE_,slab(k),(2.42,4.86,.12),[None])
PIECES=dict(portal=(STONE_+('leaf',),portal,(1.90,2.24,.36),[None]),door_threshold=door_('threshold'),door_cistern=door_('cistern'),door_hall=door_('hall'),nook=(STONE_+('root',),choked,(2.96,4.70,.24),[None]),plate=(STONE_,plate,(1.96,1.50,.70),[0,1]),wedge=(STONE_,wedge_,(1.16,.96,.32),[None]),lantern=(('stone','iron','glass'),lantern_,(.98,2.00,.34),[None]),lily=(('leaf','petal','gold'),lily_,(.80,.78,.30),[0,1,2,3]))
CELL=dict(fox=(1.62,1.24,.33),wolf=(1.72,1.42,.37),cat=(1.42,1.28,.32),rabbit=(1.20,.95,.28),bird=(1.08,1.08,.22))
who=[a for a in sys.argv[2:] if a in CELL or a in THINGS or a in PIECES or a=='you'][0]          # one figure a run
if who=='you': sheet('you',.98,1.70,.22,1.3,[None]+[i/8 for i in range(8)],me,20)
elif who in PIECES:
    PAIRS.clear(); from stonework import *; s=bpy.context.scene; s.cycles.samples=48 if FULL else 12; PARTS[who]=list(PIECES[who][0]); DIRS=(0,); grey=lambda a,b,**k:rich(a,b,None,scale=1.1,crack=.4,**k)
    THING={n:part(who,n,dict(stone=lambda:grey('9aa19c','6d746f'),dark=lambda:grey('6a706c','474d49'),pale=lambda:grey('b4bab5','8a918c'),iron=lambda:dye(.6,'N',20,.4),glass=lambda:flat(),root=lambda:dye(.5,'N',14,1.),leaf=lambda:dye(.7,'N',20,.3),petal=lambda:dye(.92,'N',12,.1),gold=lambda:flat())[n]()) for n in PARTS[who]}
    sheet(who,*PIECES[who][2],1.,PIECES[who][3],PIECES[who][1],0)
elif who in THINGS:
    PARTS[who]=list(THINGS[who][0]); THING={n:part(who,n,dye(.45,'N',26,.9)) for n in PARTS[who]}; sheet(who,*THINGS[who][2],1.3,[None],THINGS[who][1],0)
else: MT=coat(who); sheet(who,*CELL[who],1.32,[(KINDS[who][0],1+i) for i in range(8)]+[('idle',1+2*i) for i in range(8)]+[(a,1+i) for a in KINDS[who][1:] for i in range(8)],lambda M,p:critter(who,M,MT,*p),14)
