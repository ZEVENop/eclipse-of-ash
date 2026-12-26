"""Final actual preview rigs, enlarged visor and dwarf facial geometry."""
import bpy,sys
from mathutils import Vector, Matrix
from pathlib import Path
root=Path(sys.argv[sys.argv.index('--')+1]);dest=Path(sys.argv[sys.argv.index('--')+2]);dest.mkdir(parents=True,exist_ok=True)
bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
for i,tag in enumerate(['hero_rigged','dwarf']):
 old=set(bpy.data.objects);bpy.ops.import_scene.gltf(filepath=str(root/'assets/actors/player_v22/previews'/(tag+'.glb')));group=set(bpy.data.objects)-old
 rig=next(o for o in group if o.type=='ARMATURE')
 for tr in rig.animation_data.nla_tracks:
  tr.mute=True
  if 'Idle_Neutral' in tr.name:rig.animation_data.action=tr.strips[0].action
 for o in group:
  if o.type=='MESH' and o.name.startswith(('Sword','SheathedSword','CampfireFoldedCloak','KnightHeaterShield','StoneforgeWarhammer')):o.hide_render=True
 bpy.context.scene.frame_set(9);bpy.context.view_layer.update()
 head=rig.matrix_world@rig.pose.bones['Head'].head;roots=[o for o in group if not o.parent]
 for o in roots:o.location+=Vector(((i-.5)*.72,0,.85))-head
scene=bpy.context.scene;scene.render.engine='CYCLES';scene.cycles.samples=24;scene.cycles.use_denoising=False
scene.render.resolution_x=1500;scene.render.resolution_y=950;scene.render.resolution_percentage=100;scene.world.color=(.19,.19,.19)
for name,loc,power,size,color in [('Key',(1.8,3.2,3.6),350,2.6,(1,.91,.83)),('Fill',(-2.2,3.2,2.2),250,2.4,(.76,.85,1)),('Rim',(0,-2,2.6),300,2.0,(.83,.86,1))]:
 d=bpy.data.lights.new(name,'AREA');d.energy=power;d.shape='DISK';d.size=size;d.color=color
 o=bpy.data.objects.new(name,d);scene.collection.objects.link(o);o.location=loc;o.rotation_euler=(Vector((0,0,.9))-o.location).to_track_quat('-Z','Y').to_euler()
camera_data=bpy.data.cameras.new('Camera');camera_data.type='ORTHO';camera_data.ortho_scale=1.58
cam=bpy.data.objects.new('Camera',camera_data);scene.collection.objects.link(cam);scene.camera=cam;cam.location=(0,4.8,1.12);cam.rotation_euler=(Vector((0,0,.94))-cam.location).to_track_quat('-Z','Y').to_euler()
scene.render.image_settings.file_format='PNG';scene.render.filepath=str(dest/'face_detail_final.png');bpy.ops.render.render(write_still=True)
