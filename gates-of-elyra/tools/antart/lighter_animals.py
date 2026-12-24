"""The five animals' models with far fewer triangles, for a world that draws them live on a phone. Run with Blender's Python module:
    python lighter_animals.py            (reads assets/rig3d/*.glb, writes assets/ant3d)"""
import bpy
from pathlib import Path
HERE=Path(__file__).resolve().parent; FROM=HERE.parents[1]/'assets/rig3d'
for k in ('rabbit','fox','cat','wolf','bird'):
    bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.gltf(filepath=str(FROM/f'{k}.glb'))
    for o in [o for o in bpy.data.objects if o.type=='MESH' and any(m.type=='ARMATURE' for m in o.modifiers)]:
        n=sum(len(p.vertices)-2 for p in o.data.polygons); bpy.context.view_layer.objects.active=o; m=o.modifiers.new('fewer','DECIMATE'); m.ratio=min(1,7000/n)
        while o.modifiers[0].name!='fewer': bpy.ops.object.modifier_move_up(modifier='fewer')
        bpy.ops.object.modifier_apply(modifier='fewer'); print(k,n,'->',sum(len(p.vertices)-2 for p in o.data.polygons))
    bpy.ops.export_scene.gltf(filepath=str(HERE.parents[1]/f'assets/ant3d/{k}.glb'),export_format='GLB',export_animation_mode='ACTIONS',export_image_format='NONE')
