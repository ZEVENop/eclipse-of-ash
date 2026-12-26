"""Actual old/new GLTF preview pose render from front, rear and side."""
import bpy,sys,math
from pathlib import Path
from mathutils import Vector, Matrix
root=Path(sys.argv[sys.argv.index('--')+1]);dest=Path(sys.argv[sys.argv.index('--')+2]);dest.mkdir(parents=True,exist_ok=True)
bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
groups=[]
for i,(tag,new) in enumerate([('hero_rigged',False),('hero_rigged',True),('dwarf',False),('dwarf',True)]):
 before=set(bpy.data.objects);path=root/'assets'/'actors'/('player_v22' if new else '')/'previews'/f'{tag}.glb'
 bpy.ops.import_scene.gltf(filepath=str(path))
 group=set(bpy.data.objects)-before
 roots=[o for o in group if not o.parent]
 for o in group:
  if o.type=='ARMATURE' and o.animation_data:
   for tr in o.animation_data.nla_tracks:
    tr.mute=True
    if 'Idle_Neutral' in tr.name:o.animation_data.action=tr.strips[0].action
  if o.type=='MESH' and (o.name.startswith('Sword') or o.name.startswith('CampfireFoldedCloak')):
   if tag=='hero_rigged':o.hide_render=True
 for o in roots:o.location.x+=(i-1.5)*1.25
 groups.append((group,roots,tag,new))
scene=bpy.context.scene
scene.frame_set(8)
scene.render.engine='CYCLES';scene.cycles.samples=16;scene.cycles.use_denoising=False
scene.render.resolution_x=1500;scene.render.resolution_y=760;scene.render.resolution_percentage=100
scene.world.color=(.15,.15,.15)
def light(name,loc,power,size,color):
 dat=bpy.data.lights.new(name,'AREA');dat.energy=power;dat.shape='DISK';dat.size=size;dat.color=color
 o=bpy.data.objects.new(name,dat);scene.collection.objects.link(o);o.location=loc;o.rotation_euler=(Vector((0,0,1))-o.location).to_track_quat('-Z','Y').to_euler()
light('Warm key',(2,4,5),550,4,(1,.93,.84));light('Blue fill',(-4,3,3.5),380,4,(.69,.82,1));light('Rim',(0,-3,3),600,3,(.82,.86,1))
cam_data=bpy.data.cameras.new('Camera');cam_data.type='ORTHO';cam_data.ortho_scale=5.45
cam=bpy.data.objects.new('Camera',cam_data);scene.collection.objects.link(cam);scene.camera=cam
scene.render.image_settings.file_format='PNG'
for view,angle in [('front',0),('back',math.pi),('side',math.pi/2)]:
 # Each root rotates separately in place; identical columns/camera.
 for group,roots,tag,new in groups:
  for o in roots:
   rot=Matrix.Rotation(0 if view=='front' else (math.pi if view=='back' else -math.pi/2),4,'Z')
   at=o.location.copy()
   o.matrix_world=Matrix.Translation(at)@rot@Matrix.Translation(-at)@o.matrix_world
 cam.location=(0,7,1.30);cam.rotation_euler=(Vector((0,0,.95))-cam.location).to_track_quat('-Z','Y').to_euler()
 scene.render.filepath=str(dest/(view+'.png'));bpy.ops.render.render(write_still=True)
