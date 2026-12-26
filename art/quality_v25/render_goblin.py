import bpy,sys,math
from pathlib import Path
from mathutils import Matrix,Vector
p=Path(sys.argv[sys.argv.index('--')+1]);o=Path(sys.argv[sys.argv.index('--')+2]);out=Path(sys.argv[sys.argv.index('--')+3]);tag=sys.argv[sys.argv.index('--')+4]
factor=2.11 if 'chief' in tag else (1.29 if 'hobgoblin' in tag else 1.)
bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
for k,base in enumerate([p,o]):
 old=set(bpy.data.objects);bpy.ops.import_scene.gltf(filepath=str(base/f'{tag}.glb'));objs=set(bpy.data.objects)-old
 for a in objs:
  if a.type=='ARMATURE':
   a.data.pose_position='REST'
   if a.animation_data:
    for t in a.animation_data.nla_tracks:t.mute=True
    a.animation_data.action=None
 bpy.context.view_layer.update()
 dg=bpy.context.evaluated_depsgraph_get()
 copies=[];body=None;body_n=0
 for a in objs:
  if a.type!='MESH':continue
  print('MESH_DEBUG', k, a.name, len(a.data.vertices), a.hide_render, a.hide_get(), a.visible_get(), a.parent.name if a.parent else '-')
  if a.hide_render or not a.visible_get():continue
  ev=a.evaluated_get(dg);mesh=bpy.data.meshes.new_from_object(ev,preserve_all_data_layers=True,depsgraph=dg);mesh.transform(ev.matrix_world)
  ob=bpy.data.objects.new('rest '+a.name,mesh);bpy.context.collection.objects.link(ob);copies.append(ob)
  if len(mesh.vertices)>body_n:body=mesh;body_n=len(mesh.vertices)
 for a in objs:bpy.data.objects.remove(a,do_unlink=True)
 verts=[v.co for v in body.vertices];lo=Vector(tuple(min(v[i] for v in verts) for i in range(3)));hi=Vector(tuple(max(v[i] for v in verts) for i in range(3)))
 print(tag,k,'actual body rest bound',lo,hi)
 # Use evaluated real mesh coordinates, not unusual imported bone/root
 # scaling. Same framing for both source variants, centered high on face.
 center=Vector(((lo.x+hi.x)*.5,(lo.y+hi.y)*.5,hi.z-(hi.z-lo.z)*.19))
 for a in copies:a.location=Vector(((k-.5)*.99*factor,0,0))-center
s=bpy.context.scene;s.world=bpy.data.worlds.new('review');s.world.color=(.11,.11,.11)
s.render.engine='CYCLES';s.cycles.samples=18;s.cycles.use_denoising=False;s.render.resolution_x=1200;s.render.resolution_y=720;s.render.resolution_percentage=100
for name,loc,power,size,color in [('key',(2,3,4),440,3,(1,.86,.73)),('fill',(-3,3,1),185,3,(.7,.78,1)),('rim',(0,-3,3),400,3,(.8,.7,1))]:
 dat=bpy.data.lights.new(name,'AREA');dat.energy=power;dat.shape='DISK';dat.size=size;dat.color=color;obj=bpy.data.objects.new(name,dat);s.collection.objects.link(obj);obj.location=loc;obj.rotation_euler=(-obj.location).to_track_quat('-Z','Y').to_euler()
cd=bpy.data.cameras.new('cam');cd.type='ORTHO';cd.ortho_scale=1.95*factor;cam=bpy.data.objects.new('cam',cd);s.collection.objects.link(cam);cam.location=(0,6,0);cam.rotation_euler=(-cam.location).to_track_quat('-Z','Y').to_euler();s.camera=cam
s.render.filepath=str(out);bpy.ops.render.render(write_still=True)
