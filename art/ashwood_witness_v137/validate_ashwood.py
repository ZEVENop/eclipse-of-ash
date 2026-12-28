"""Read the actual exported GLB in Blender, sample imported animations and
foot vertices under skeletal deformation, report no gameplay/phone claims."""
import bpy,sys,pathlib,json,math
from mathutils import Vector
a=sys.argv[sys.argv.index('--')+1:];f=pathlib.Path(a[0]);o=pathlib.Path(a[1])
bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
for x in list(bpy.data.actions):bpy.data.actions.remove(x,do_unlink=True)
bpy.context.scene.render.fps=30
bpy.ops.import_scene.gltf(filepath=str(f.resolve()))
s=bpy.context.scene;s.render.fps=30
arm=next(o for o in s.objects if o.type=='ARMATURE')
obj=next(o for o in s.objects if o.type=='MESH')
group_names={i:g.name for i,g in enumerate(obj.vertex_groups)}
feet={side:[v.index for v in obj.data.vertices if any(group_names.get(g.group)=='Foot.'+side and g.weight>.94 for g in v.groups)] for side in ['L','R']}
report={'file':str(f),'bones':len(arm.data.bones),'actions':[],'foot_points':{s:len(v) for s,v in feet.items()}}
# Imported NLA tracks may be unmuted; isolate each action by muting.
arm.animation_data_create()
for tr in arm.animation_data.nla_tracks:tr.mute=True
for act in bpy.data.actions:
 arm.animation_data.action=act
 if hasattr(act,'slots') and len(act.slots):arm.animation_data.action_slot=act.slots[0]
 first,last=list(act.frame_range)
 samples=[]
 for k in range(41):
  t=k/40.;fr=first+(last-first)*t
  s.frame_set(math.floor(fr),subframe=fr-math.floor(fr));bpy.context.view_layer.update()
  dg=bpy.context.evaluated_depsgraph_get();ev=obj.evaluated_get(dg);m=ev.to_mesh()
  sample={'phase':round(t,4),'min_z':{},'foot_y':{}}
  for side,vix in feet.items():
   pts=[ev.matrix_world@m.vertices[i].co for i in vix]
   sample['min_z'][side]=min(p.z for p in pts) if pts else None
   sample['foot_y'][side]=sum(p.y for p in pts)/len(pts) if pts else None
  root=arm.pose.bones.get('Root')
  sample['root']=tuple(arm.matrix_world@root.head) if root else None
  sample['head']=tuple(arm.matrix_world@arm.pose.bones.get('Head').head)
  ev.to_mesh_clear();samples.append(sample)
 report['actions'].append({'name':act.name,'frames':[first,last],'seconds':(last-first)/s.render.fps,'samples':samples})
o.write_text(json.dumps(report,indent=2))
for a in report['actions']:
 print('ACTION',a['name'],a['frames'],a['seconds'],'z mins', {side:round(min(s['min_z'][side] for s in a['samples']),4) for side in ['L','R']},'z maxs',{side:round(max(s['min_z'][side] for s in a['samples']),4) for side in ['L','R']})
print('VALIDATE',len(arm.data.bones),report['foot_points'])
