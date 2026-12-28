"""A material that shows which way a thing faces the camera (x right, y up, z toward it), as a colour."""
import bpy
def NRM():
    NRM=bpy.data.materials.new('n'); NRM.use_nodes=True; t_=NRM.node_tree; t_.nodes.clear(); g_=t_.nodes.new('ShaderNodeNewGeometry'); v_=t_.nodes.new('ShaderNodeVectorTransform'); v_.vector_type='NORMAL'; v_.convert_from='WORLD'; v_.convert_to='CAMERA'; q_=t_.nodes.new('ShaderNodeVectorMath'); q_.operation='MULTIPLY_ADD'; q_.inputs[1].default_value=(.5,.5,-.5); q_.inputs[2].default_value=(.5,.5,.5); m_=t_.nodes.new('ShaderNodeEmission'); o_=t_.nodes.new('ShaderNodeOutputMaterial')
    for a,b in ((g_.outputs['Normal'],v_.inputs[0]),(v_.outputs[0],q_.inputs[0]),(q_.outputs[0],m_.inputs[0]),(m_.outputs[0],o_.inputs[0])): t_.links.new(a,b)
    return NRM
