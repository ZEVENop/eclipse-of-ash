"""Actual original/candidate GLTF skinned dragons, studio close and wing pose."""
import bpy,sys,math
from mathutils import Vector,Matrix
from pathlib import Path
args=sys.argv[sys.argv.index('--')+1:];old,new,dest=map(Path,args[:3]);dest.mkdir(parents=True,exist_ok=True)
slugs=['b05_29_frost_wyvern_ice_dragon','b05_30_ember_dragon_fire_dragon','b05_31_black_onyx_dragon','b08_48_abyssal_wyrm']
if len(args)>3:slugs=[x for x in slugs if args[3] in x]
def area(scene,name,loc,power,size,col,target):
 d=bpy.data.lights.new(name,'AREA');d.energy=power;d.shape='DISK';d.size=size;d.color=col
 o=bpy.data.objects.new(name,d);scene.collection.objects.link(o);o.location=loc;o.rotation_euler=(Vector(target)-o.location).to_track_quat('-Z','Y').to_euler()
def stage(scene,target,scale):
 scene.world.color=(.16,.16,.16)
 for n,loc,pow_,size,col in [('Warm key',(7,9,10),2800,7,(1,.91,.78)),('Cool fill',(-7,8,5),1750,6,(.68,.82,1)),('Rim',(0,-7,10),2800,6,(.88,.90,1))]:
  area(scene,n,Vector(target)+Vector(loc)*scale,pow_*scale*scale,size*scale,col,target)
def orient(roots,angle):
 for o in roots:o.matrix_world=Matrix.Rotation(angle,4,'Z')@o.matrix_world
def bounds(meshes):
 points=[o.matrix_world@Vector(c) for o in meshes for c in o.bound_box]
 mn=Vector((min(v.x for v in points),min(v.y for v in points),min(v.z for v in points)));mx=Vector((max(v.x for v in points),max(v.y for v in points),max(v.z for v in points)))
 return mn,mx
for slug in slugs:
 bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
 scene=bpy.context.scene;models=[]
 for path,side in [(old,-1),(new,1)]:
  prior=set(bpy.data.objects);bpy.ops.import_scene.gltf(filepath=str(path/(slug+'.glb')));group=set(bpy.data.objects)-prior
  roots=[o for o in group if not o.parent];meshes=[o for o in group if o.type=='MESH'];rig=next(o for o in group if o.type=='ARMATURE')
  rig.data.pose_position='POSE'
  for tr in rig.animation_data.nla_tracks:tr.mute=True
  act=next((tr.strips[0].action for tr in rig.animation_data.nla_tracks if tr.name=='fly'),None)
  if act is None:act=next((tr.strips[0].action for tr in rig.animation_data.nla_tracks if tr.name=='move'),None)
  if act is not None:rig.animation_data.action=act
  orient(roots,-.35)
  models.append((roots,meshes,rig,side))
 scene.frame_set(15);bpy.context.view_layer.update()
 mn,mx=bounds(models[0][1]);width=mx.x-mn.x;height=mx.z-mn.z
 for roots,meshes,rig,side in models:
  for r in roots:r.location.x+=side*(width*.57)
 target=(0,0,max(1.2,height*.52));scale=max(.6,width/9)
 stage(scene,target,scale)
 camera_data=bpy.data.cameras.new('Camera');camera_data.type='ORTHO';camera_data.ortho_scale=width*2.45
 cam=bpy.data.objects.new('Camera',camera_data);scene.collection.objects.link(cam);scene.camera=cam;cam.location=Vector(target)+Vector((0,25,9))*scale;cam.rotation_euler=(Vector(target)-cam.location).to_track_quat('-Z','Y').to_euler()
 scene.render.engine='CYCLES';scene.cycles.samples=16;scene.cycles.use_denoising=False
 scene.render.resolution_x=1400;scene.render.resolution_y=780;scene.render.resolution_percentage=100;scene.render.image_settings.file_format='PNG'
 scene.render.filepath=str(dest/(slug+'_flight_compare.png'));bpy.ops.render.render(write_still=True)
 # Actual head, near camera, original and polished same rest position.
 for roots,meshes,rig,side in models:
  rig.data.pose_position='REST';rig.animation_data.action=None
  for r in roots:r.location.x-=side*width*.57
 bpy.context.view_layer.update()
 for roots,meshes,rig,side in models:
  head=rig.matrix_world@rig.pose.bones['head'].head
  jaw_name='jaw_upper' if 'jaw_upper' in rig.pose.bones else 'jaw'
  jaw=rig.matrix_world@rig.pose.bones[jaw_name].head
  point=head.lerp(jaw,.45);delta=Vector((side*2.10,0,2.0))-point
  for r in roots:r.location+=delta
 bpy.context.view_layer.update();target=Vector((0,0,2.0))
 cam.location=(0,12,5.5);cam.rotation_euler=(target-cam.location).to_track_quat('-Z','Y').to_euler();camera_data.ortho_scale=8.25
 scene.render.filepath=str(dest/(slug+'_head_compare.png'));bpy.ops.render.render(write_still=True)
