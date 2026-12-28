from base import *
D_=__import__('os').path.dirname(__import__('os').path.abspath(__file__)); SEWN={}; [SEWN.update(np.load(os.environ.get('SEWN',D_+'/sewn')+'/'+n+'.npz')) for n in ('square','round','leaf','drop','tri','petal','bolster')]; LIB={}
fuzzy=dict(dens=3600,length=.030,rad=.0014,lift=.8,curl=.8,jit=.04)
def cloth(c,**k): return M(c,sheen=.8,bump=(60,.12),vary=.05,**k)
def raw(n):
    if n not in LIB:
        f=[tuple(int(i) for i in q if i>=0) for q in SEWN[n+'_f']]; me=bpy.data.meshes.new(n); me.from_pydata([tuple(p) for p in SEWN[n+'_v']],[],f); me.attributes.new('rest','FLOAT_VECTOR','POINT').data.foreach_set('vector',np.pad(SEWN[n+'_r'],((0,0),(0,1))).astype('f').ravel()); me.shade_smooth(); me.update()
        LIB[n]=me
    return LIB[n]
CO={}
def lib(n,fine):
    if (n,fine) not in CO:
        me=raw(n)
        if fine:
            o=link(bpy.data.objects.new(n,me)); q=o.modifiers.new('s','SUBSURF'); q.levels=q.render_levels=1; bpy.context.view_layer.update(); me=bpy.data.meshes.new_from_object(o.evaluated_get(bpy.context.evaluated_depsgraph_get())); bpy.data.objects.remove(o); me.shade_smooth()
        me.materials.clear(); me.materials.append(None); CO[(n,fine)]=me
    return CO[(n,fine)]
RIM={}
def cushion(n,col,M_,s_=(1,1,1),pipe=None,fuzz=fuzzy,button=None,mat=None,pr=.022,**k):
    """One of the sewn shapes, dyed, sized and set down (the mesh is shared). pipe: the colour of the cord round its seam."""
    o=link(bpy.data.objects.new(n,lib(n,max(s_)*max(abs(x) for x in M_.to_scale())>.5))); o.material_slots[0].link='OBJECT'; o.material_slots[0].material=mat or cloth(col,**k); W_=M_@Matrix.Diagonal((*s_,1)); o.matrix_world=W_
    if pipe is not None:
        P=SEWN[n+'_v'][SEWN[n+'_rim']]; w=np.array(W_); P=P@w[:3,:3].T+w[:3,3]; m=pipe if not isinstance(pipe,str) else M(pipe,sheen=.6)
        for L in ([P] if n!='bolster' else [P[:48],P[48:]]): L=L[::(1 if pr>.015 else 2)]; tube(m,np.concatenate([L,L[:2]]),pr)
    if fuzz: wool(o,**fuzz)
    if button: b=ball(M(button,rough=.5),W_@Vector((0,0,TOP.setdefault(n,float(SEWN[n+'_v'][0][2])))),.055,(1,1,.5),0,sub=2); b.rotation_euler=M_.to_euler()
    return o
TOP={}
