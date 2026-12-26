"""Bake one existing CC0 rig into a cheap static drill-attention LOD mesh.
The 12 repeated recruits share this mesh in a Godot MultiMesh; no live rigs.
Run with: blender -b -t 2 --python art/royal_formation_v12.py
"""
import bpy
from pathlib import Path
from mathutils import Matrix
root=Path(__file__).resolve().parents[1]
bpy.ops.object.select_all(action='SELECT')
bpy.ops.object.delete(use_global=False)
bpy.ops.import_scene.gltf(filepath=str(root/'assets/actors/royal_sentinel.glb'))
scene=bpy.context.scene
armatures=[o for o in scene.objects if o.type=='ARMATURE']
for arm in armatures:
    if not arm.animation_data:arm.animation_data_create()
    for track in arm.animation_data.nla_tracks:track.mute=True
    guard=next((a for a in bpy.data.actions if 'idle_sword' in a.name.lower()),None)
    if not guard:guard=next((a for a in bpy.data.actions if 'idle_neutral' in a.name.lower()),None)
    assert guard, "Missing original guard pose"
    arm.animation_data.action=guard
scene.frame_set(12)
bpy.context.view_layer.update()
deps=bpy.context.evaluated_depsgraph_get()
original=list(scene.objects)
baked=[]
for obj in original:
    if obj.type!='MESH' or not obj.name.startswith(('King_','Royal')):continue
    ev=obj.evaluated_get(deps)
    mesh=bpy.data.meshes.new_from_object(ev,preserve_all_data_layers=True,depsgraph=deps)
    if not mesh.polygons:continue
    # Bake exact visible geometry plus world/bone attachment transform.
    mesh.transform(ev.matrix_world)
    print("PART_BOX",obj.name,[(round(min(v.co[i] for v in mesh.vertices),3),round(max(v.co[i] for v in mesh.vertices),3)) for i in range(3)])
    new=bpy.data.objects.new("Recruit_"+obj.name,mesh)
    scene.collection.objects.link(new);baked.append(new)
for obj in original:bpy.data.objects.remove(obj,do_unlink=True)
bpy.ops.object.select_all(action='DESELECT')
for obj in baked:obj.select_set(True)
bpy.context.view_layer.objects.active=baked[0]
bpy.ops.object.join()
actor=bpy.context.object
actor.name="RoyalStandingFormation"
minz=min(v.co.z for v in actor.data.vertices)
for v in actor.data.vertices:v.co.z-=minz
# The baked actual source is the distant LOD; save enough of the original
# silhouette to read helmet, gauntlets, shield and sword from a courtyard.
mod=actor.modifiers.new("Distant formation LOD","DECIMATE");mod.ratio=.68
bpy.ops.object.modifier_apply(modifier=mod.name)
assert 1.5<max(v.co.z for v in actor.data.vertices)<2.45,"Unexpected source scale"
file=root/'assets/actors/royal_formation_lod.glb'
bpy.ops.export_scene.gltf(filepath=str(file),export_format='GLB',use_selection=True,export_animations=False)
print("ROYAL_FORMATION",len(actor.data.vertices),len(actor.data.polygons),len(actor.data.materials),file.stat().st_size)
