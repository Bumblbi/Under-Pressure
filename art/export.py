"""Re-export the edited library without regenerating or saving it."""
import bpy
from pathlib import Path
from mathutils import Vector

root = Path(bpy.data.filepath).resolve().parents[1]
output = root / 'models'
output.mkdir(exist_ok=True)
bpy.ops.object.select_all(action='DESELECT')
objects = [obj for obj in bpy.context.scene.objects if obj.type == 'MESH']
for obj in objects:
    assert not obj.parent and obj.scale == Vector((1,1,1)), obj.name
    assert len(obj.data.polygons) and len(obj.material_slots), obj.name
    location = obj.location.copy()
    try:
        obj.location = (0,0,0)
        obj.select_set(True)
        bpy.context.view_layer.objects.active = obj
        bpy.context.view_layer.update()
        status = bpy.ops.export_scene.gltf(filepath=str(output/(obj.name+'.glb')),
            use_selection=True, export_format='GLB', export_apply=True,
            export_animations=False, export_yup=True)
        assert 'FINISHED' in status, obj.name
    finally:
        obj.location = location
        obj.select_set(False)
print('EXPORT OK', len(objects), 'modules')
