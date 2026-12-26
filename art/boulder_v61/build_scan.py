import bpy, bmesh, os, json, math
from mathutils import Vector
root=os.path.dirname(os.path.realpath(__file__))
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=root+'/boulder_01_1k.gltf')
o=next(o for o in bpy.context.scene.objects if o.type=='MESH');bpy.context.view_layer.objects.active=o;o.select_set(True)
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
mesh=o.data;mesh.calc_loop_triangles(); high=len(mesh.loop_triangles)
# glTF separates vertices at normal/UV seams. Weld coincident geometry
# while retaining vertex-corner UVs before decimation.
bm=bmesh.new();bm.from_mesh(o.data);bmesh.ops.remove_doubles(bm,verts=list(bm.verts),dist=.000015);bmesh.ops.dissolve_degenerate(bm,edges=list(bm.edges),dist=.000001);print('weld verts',len(bm.verts),'faces',len(bm.faces),'boundary',sum(e.is_boundary for e in bm.edges));bm.to_mesh(o.data);bm.free();o.data.validate(verbose=False,clean_customdata=False)
# Preserve actual scanned UVs in collapse. Normalize dimensions to legacy rock footprint.
mod=o.modifiers.new('Mobile scan simplification','DECIMATE');mod.ratio=320/high;mod.use_collapse_triangulate=True;bpy.ops.object.modifier_apply(modifier=mod.name)
bm=bmesh.new();bm.from_mesh(o.data);boundary=[e for e in bm.edges if e.is_boundary];print('boundary before',len(boundary))
# Close the base if the scan was open, preserving the visible scan surface.
if boundary:bmesh.ops.holes_fill(bm,edges=boundary,sides=0)
bmesh.ops.triangulate(bm,faces=list(bm.faces));bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces));print('remaining nonmanifold',sum(1 for e in bm.edges if not e.is_manifold));bm.to_mesh(o.data);bm.free();o.data.validate(verbose=False,clean_customdata=False)
bounds=[(min(v.co[i] for v in o.data.vertices),max(v.co[i] for v in o.data.vertices)) for i in range(3)]
for v in o.data.vertices:
 for i,(lo,hi) in enumerate(bounds):
  v.co[i]=((v.co[i]-lo)/(hi-lo)-.5)*([2.,2.,1.49][i]) + ([0.,0.,-.035][i])
for p in o.data.polygons:p.use_smooth=True
o.name='Weathered_Lichen_Boulder_CC0';o.data.name='Boulder01_Photoscan_Mobile';o.data.calc_loop_triangles();print('triangles',high,'to',len(o.data.loop_triangles),'bounds',bounds)
# The original material is baked albedo / tangent normal / roughness (no metal).
for mat in o.data.materials:
 mat.use_backface_culling=True
for im in bpy.data.images:
 if im.source=='FILE':im.pack()
bpy.ops.wm.save_as_mainfile(filepath=root+'/Boulder01_Mobile_Source.blend')
bpy.ops.export_scene.gltf(filepath=root+'/boulder_01_mobile.glb',export_format='GLB',export_texcoords=True,export_normals=True,export_tangents=True,export_materials='EXPORT',export_apply=True)
print('AT_SCAN_RESULT',len(o.data.loop_triangles),os.path.getsize(root+'/boulder_01_mobile.glb'))
