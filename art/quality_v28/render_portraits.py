import bpy,sys,math
from pathlib import Path
from mathutils import Matrix,Vector
p=Path(sys.argv[sys.argv.index('--')+1]);o=Path(sys.argv[sys.argv.index('--')+2]);out=Path(sys.argv[sys.argv.index('--')+3]);
bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
for row,tag in enumerate([sys.argv[sys.argv.index('--')+4]]):
 for k,base in enumerate([p,o]):
  old=set(bpy.data.objects);bpy.ops.import_scene.gltf(filepath=str(base/f'{tag}.glb'));objs=set(bpy.data.objects)-old
  for a in objs:
   if a.type=='ARMATURE' and a.animation_data:
    for t in a.animation_data.nla_tracks:t.mute=True
    a.animation_data.action=None
  bpy.context.view_layer.update()
  # Same world rest pose and exact head coordinate as existing rig.
  arm=next(a for a in objs if a.type=='ARMATURE');head=arm.matrix_world@arm.data.bones['Head'].head_local
  shift=Vector(((k-.5)*.98,0,0.0))-Vector((head.x,head.y,head.z+.10))
  for a in objs:
   if a.parent not in objs:a.matrix_world=Matrix.Translation(shift)@a.matrix_world
s=bpy.context.scene;s.world=bpy.data.worlds.new('review');s.world.color=(.11,.11,.11)
s.render.engine='CYCLES';s.cycles.samples=12;s.cycles.use_denoising=False;s.render.resolution_x=1000;s.render.resolution_y=600;s.render.resolution_percentage=100
for name,loc,power,size,color in [('key',(2,3,4),440,3,(1,.86,.73)),('fill',(-3,3,1),185,3,(.7,.78,1)),('rim',(0,-3,3),400,3,(.8,.7,1))]:
 dat=bpy.data.lights.new(name,'AREA');dat.energy=power;dat.shape='DISK';dat.size=size;dat.color=color;obj=bpy.data.objects.new(name,dat);s.collection.objects.link(obj);obj.location=loc;obj.rotation_euler=(-obj.location).to_track_quat('-Z','Y').to_euler()
cd=bpy.data.cameras.new('cam');cd.type='ORTHO';cd.ortho_scale=1.45;cam=bpy.data.objects.new('cam',cd);s.collection.objects.link(cam);cam.location=(0,6,.15);cam.rotation_euler=(-cam.location).to_track_quat('-Z','Y').to_euler();s.camera=cam
s.render.filepath=str(out);bpy.ops.render.render(write_still=True)
