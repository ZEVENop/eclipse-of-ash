"""Actual new GLTFs in preview animations, enlarged for armor and face inspection."""
import bpy,sys,math
from pathlib import Path
from mathutils import Vector,Matrix
root=Path(sys.argv[sys.argv.index('--')+1]);dest=Path(sys.argv[sys.argv.index('--')+2]);dest.mkdir(parents=True,exist_ok=True)
bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
groups=[]
for i,tag in enumerate(['hero_rigged','dwarf']):
 before=set(bpy.data.objects);p=root/'assets'/'actors'/'player_v22'/'previews'/f'{tag}.glb'
 bpy.ops.import_scene.gltf(filepath=str(p));group=set(bpy.data.objects)-before
 roots=[o for o in group if not o.parent]
 for o in group:
  if o.type=='ARMATURE' and o.animation_data:
   for tr in o.animation_data.nla_tracks:
    tr.mute=True
    if 'Idle_Neutral' in tr.name:o.animation_data.action=tr.strips[0].action
  if o.type=='MESH' and o.name.startswith(('SheathedSword','CampfireFoldedCloak')):o.hide_render=True
 for o in roots:o.location.x+=(i-.5)*1.8
 groups.append((group,roots))
scene=bpy.context.scene;scene.frame_set(8)
scene.render.engine='CYCLES';scene.cycles.samples=24;scene.cycles.use_denoising=False
scene.render.resolution_x=1600;scene.render.resolution_y=1100;scene.render.resolution_percentage=100
scene.world.color=(.18,.18,.18)
def light(name,loc,power,size,color):
 d=bpy.data.lights.new(name,'AREA');d.energy=power;d.shape='DISK';d.size=size;d.color=color
 o=bpy.data.objects.new(name,d);scene.collection.objects.link(o);o.location=loc;o.rotation_euler=(Vector((0,0,1))-o.location).to_track_quat('-Z','Y').to_euler()
light('Key',(2.6,4,4.2),500,3.6,(1,.93,.84));light('Fill',(-4,3,3.5),300,3.6,(.68,.80,1));light('Rim',(0,-3,3),650,3,(.82,.86,1))
camdata=bpy.data.cameras.new('Camera');camdata.type='ORTHO';camdata.ortho_scale=3.9
cam=bpy.data.objects.new('Camera',camdata);scene.collection.objects.link(cam);scene.camera=cam
cam.location=(0,7,1.35);cam.rotation_euler=(Vector((0,0,.99))-cam.location).to_track_quat('-Z','Y').to_euler()
scene.render.image_settings.file_format='PNG'
for view,angle in [('close_front',0),('close_threequarter',-0.46),('close_back',math.pi+.46)]:
 for group,roots in groups:
  for o in roots:
   at=o.location.copy();o.matrix_world=Matrix.Translation(at)@Matrix.Rotation(angle,4,'Z')@Matrix.Translation(-at)@o.matrix_world
  if view=='close_back':
   for o in group:
    if o.name.startswith('SheathedSword'):o.hide_render=False
    if o.name.startswith('Sword'):o.hide_render=True
 scene.render.filepath=str(dest/(view+'.png'));bpy.ops.render.render(write_still=True)
