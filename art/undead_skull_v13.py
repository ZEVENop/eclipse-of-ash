"""Extract the original CC0 skeleton's actual modeled skull, not generated anatomy.
Source: the game's licensed Quaternius Skeleton-derived undead.glb.
"""
import bpy, bmesh
from pathlib import Path
root=Path(__file__).resolve().parents[1]
bpy.ops.object.select_all(action='SELECT'); bpy.ops.object.delete(use_global=False)
bpy.ops.import_scene.gltf(filepath=str(root/'assets/actors/undead.glb'))
src=next(o for o in bpy.context.scene.objects if o.type=='MESH' and 'Cylinder' in o.name)
group=src.vertex_groups.get("Head")
assert group is not None
bpy.context.view_layer.update()
deps=bpy.context.evaluated_depsgraph_get()
ev=src.evaluated_get(deps)
new=bpy.data.meshes.new_from_object(ev,preserve_all_data_layers=True,depsgraph=deps)
new.transform(ev.matrix_world)
assert len(new.vertices)==len(src.data.vertices)
good=set()
for v in src.data.vertices:
    if any(g.group==group.index and g.weight>=.25 for g in v.groups):
        good.add(v.index)
print("HEAD vertices",len(good),"total",len(new.vertices))
bm=bmesh.new(); bm.from_mesh(new); bm.verts.ensure_lookup_table()
bmesh.ops.delete(bm,geom=[v for v in bm.verts if v.index not in good],context='VERTS')
bm.to_mesh(new);bm.free()
assert len(new.vertices)>15 and len(new.polygons)>15
# Normalize to centered origin: one skull asset used as a bone-attached
# head/mask, scale supplied by each actual actor.
mn=[min(v.co[i] for v in new.vertices) for i in range(3)]
mx=[max(v.co[i] for v in new.vertices) for i in range(3)]
center=[(a+b)/2 for a,b in zip(mn,mx)]
width=mx[0]-mn[0]
assert .05<width<1.0
for v in new.vertices:
    for i in range(3):v.co[i]=(v.co[i]-center[i])/width
for o in list(bpy.context.scene.objects):bpy.data.objects.remove(o,do_unlink=True)
obj=bpy.data.objects.new("LicensedSkeletonSkull",new);bpy.context.scene.collection.objects.link(obj)
bpy.context.view_layer.objects.active=obj;obj.select_set(True)
bpy.ops.export_scene.gltf(filepath=str(root/'assets/actors/monster_skull_v13.glb'),export_format='GLB',use_selection=True,export_animations=False)
print("SKULL",len(new.vertices),len(new.polygons),mn,mx)
