"""Render actual Godot loot models as compact static inventory textures."""
import bpy,sys,json,math
from mathutils import Vector
from pathlib import Path
p=Path(sys.argv[sys.argv.index('--')+1])
manifest=json.loads(p.with_suffix('.json').read_text())
sides=manifest['sides']
bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
bpy.ops.import_scene.gltf(filepath=str(p))
bpy.ops.object.camera_add(location=(0,-24,0))
camera=bpy.context.object
camera.rotation_euler=(Vector((0,0,0))-camera.location).to_track_quat('-Z','Y').to_euler()
camera.data.type='ORTHO';camera.data.ortho_scale=sides;camera.data.clip_end=100
scene=bpy.context.scene;scene.camera=camera
# Huge, soft studio lights paint the same highlights onto every cell.
for pos,energy,size in [((sides*.4,-10,sides*.5),2500,9),((-sides*.5,-6,sides*.25),1600,7),((0,4,sides*.3),2400,8)]:
 bpy.ops.object.light_add(type='AREA',location=pos);l=bpy.context.object
 l.data.energy=energy;l.data.shape='DISK';l.data.size=size
 l.rotation_euler=(Vector((0,0,0))-l.location).to_track_quat('-Z','Y').to_euler()
scene.render.engine='CYCLES';scene.cycles.samples=16;scene.cycles.use_denoising=False
scene.world.color=(.24,.24,.24);scene.render.film_transparent=True
scene.render.resolution_x=160*sides;scene.render.resolution_y=160*sides;scene.render.resolution_percentage=100
scene.render.image_settings.file_format='PNG';scene.render.image_settings.color_mode='RGBA'
scene.render.filepath=str(p.with_suffix('.png'));bpy.ops.render.render(write_still=True)
