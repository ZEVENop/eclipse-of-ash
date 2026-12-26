"""Decimate the project's original authored fungal cluster, preserving UV
material faces and irregular cap/gill silhouettes. No new external assets."""
import bpy,sys
from pathlib import Path
from mathutils import Vector
src,out=map(Path,sys.argv[sys.argv.index('--')+1:])
bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
bpy.ops.import_scene.gltf(filepath=str(src))
for o in list(bpy.context.scene.objects):
 if o.type!='MESH':continue
 bpy.ops.object.select_all(action='DESELECT');o.select_set(True);bpy.context.view_layer.objects.active=o
 tri=sum(len(f.vertices)-2 for f in o.data.polygons)
 # Keep cap gill/natural irregular silhouette. Fewer stem triangles.
 target=180 if "Cap" in o.name else 96
 d=o.modifiers.new('Mobile authored silhouette LOD','DECIMATE');d.decimate_type='COLLAPSE';d.ratio=target/tri;d.use_collapse_triangulate=True
 bpy.ops.object.modifier_apply(modifier=d.name)
 tri2=sum(len(f.vertices)-2 for f in o.data.polygons)
 # Original mushroom cluster is 1.09m high. Fit the same original
 # roadside instance envelope (1.63m tall, roughly 1.6m wide).
 for v in o.data.vertices:
  v.co.x*=1.10;v.co.y*=1.10;v.co.z*=1.49
 o.data.update()
 print('FUNGAL_LOD',o.name,tri,tri2,flush=True)
 # Remove packed texture nodes for low footprint: game takes the exact
 # existing central organic v22 cap and stem material textures by name.
 for m in o.data.materials:
  m.use_nodes=False
  m.diffuse_color=(.62,.5,.68,1) if 'Cap' in o.name else (.47,.45,.38,1)
bpy.ops.export_scene.gltf(filepath=str(out),export_format='GLB',export_animations=False,export_apply=True)
