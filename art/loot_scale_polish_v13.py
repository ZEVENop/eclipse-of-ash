"""Targeted Batch 1 polish. Rebuild only pilot_obsidian_scale.glb and its source.
Blender -b -t 5 -P art/loot_scale_polish_v13.py
"""
import bpy, os, sys, math
from mathutils import Vector
ROOT=os.getcwd()
OUT=os.path.join(ROOT,"assets","loot")
QA=os.path.join(ROOT,"QA","v13","pilot_loot")
sys.path.insert(0,os.path.join(ROOT,"art"))
from loot_scale_shape_v13 import make_scale

# Existing editable scene contains exactly the five approved meshes.
source=os.path.join(QA,"pilot_loot_assets.blend")
bpy.ops.wm.open_mainfile(filepath=source)
old=bpy.data.objects.get("pilot_obsidian_scale")
pos=old.location.copy()
bpy.data.objects.remove(old,do_unlink=True)
# Keep the original other four untouched. Stage only the new mesh.
objects=make_scale()
bpy.ops.object.select_all(action='DESELECT')
for o in objects:o.select_set(True)
bpy.context.view_layer.objects.active=objects[0];bpy.ops.object.join();o=bpy.context.object
bpy.ops.object.transform_apply(location=False,rotation=True,scale=True)
world=[o.matrix_world@v.co for v in o.data.vertices]
pivot=Vector(((min(v.x for v in world)+max(v.x for v in world))/2,(min(v.y for v in world)+max(v.y for v in world))/2,min(v.z for v in world)))
bpy.context.scene.cursor.location=pivot;bpy.ops.object.origin_set(type='ORIGIN_CURSOR');o.location=(0,0,0);o.name="pilot_obsidian_scale"
bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT,"pilot_obsidian_scale.glb"),export_format='GLB',use_selection=True,export_apply=True,export_yup=True,export_materials='EXPORT')
o.data.calc_loop_triangles();print("TEARDROP_TRIANGLES",len(o.data.loop_triangles),"MATERIALS",len(o.data.materials))
o.location=pos
bpy.context.preferences.filepaths.save_version=0
bpy.ops.wm.save_as_mainfile(filepath=source)

# Close-up preview, actual revised asset. Other approved objects stay out of
# sight and are not changed/saved in this temporary studio stage.
for ob in bpy.data.objects:
 if ob.type=="MESH" and ob!=o:ob.hide_render=True
o.location=(0,0,0)
scene=bpy.context.scene
mat=bpy.data.materials.new("Charcoal preview slate");mat.diffuse_color=(.031,.037,.049,1);mat.use_nodes=True
shader=mat.node_tree.nodes.get("Principled BSDF");shader.inputs["Base Color"].default_value=(.031,.037,.049,1);shader.inputs["Roughness"].default_value=.72
bpy.ops.mesh.primitive_cube_add(size=1,location=(0,0,-.056));p=bpy.context.object;p.scale=(.84,.87,.11);p.data.materials.append(mat)
bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
bevel=p.modifiers.new("Soft slate edge","BEVEL");bevel.width=.025;bevel.segments=3
bpy.ops.object.modifier_add(type="WEIGHTED_NORMAL")
bpy.ops.mesh.primitive_plane_add(size=30,location=(0,0,-.12));bpy.context.object.data.materials.append(mat)
scene.world.color=(.12,.12,.12)
def light(name,loc,energy,col,size):
 d=bpy.data.lights.new(name,'AREA');ob=bpy.data.objects.new(name,d);scene.collection.objects.link(ob);ob.location=loc;d.energy=energy;d.color=col;d.shape="DISK";d.size=size;ob.rotation_euler=(Vector((0,0,.10))-ob.location).to_track_quat('-Z','Y').to_euler()
light("Soft key",(-.65,-.8,1.7),80,(1,.91,.80),1.25)
light("Cool oblique rim",(.6,.8,1.1),115,(.60,.77,1),.85)
light("Faint fill",(.6,-.5,.5),20,(.85,.91,1),1.15)
cam=bpy.data.cameras.new("Scale detail camera");c=bpy.data.objects.new("Scale detail camera",cam);scene.collection.objects.link(c);scene.camera=c;cam.type='ORTHO';cam.ortho_scale=1.18
c.location=(.84,-1.3,1.56);c.rotation_euler=(Vector((0,0,.10))-c.location).to_track_quat('-Z','Y').to_euler()
scene.render.engine='CYCLES';scene.cycles.samples=48;scene.cycles.use_denoising=False
scene.render.resolution_x=1024;scene.render.resolution_y=1024;scene.render.resolution_percentage=100
scene.view_settings.view_transform="AgX"
scene.render.image_settings.file_format="PNG"
scene.render.filepath=os.path.join(QA,"pilot_obsidian_scale_teardrop.png")
bpy.ops.render.render(write_still=True)
