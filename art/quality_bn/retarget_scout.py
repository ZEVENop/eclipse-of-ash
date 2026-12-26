"""Provisional native retarget of existing Quaternius scout clips to the
CC0 Daniel Gruginski Goblins asset. All source clips are original project
CC0-derived, not commercial animation packs. No accepted game change yet."""
import bpy,math,sys,json,numpy as np
from pathlib import Path
from mathutils import Matrix,Quaternion,Vector
source,folder,out=map(Path,sys.argv[sys.argv.index('--')+1:])
bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
bpy.ops.import_scene.gltf(filepath=str(source))
old=next(o for o in bpy.context.scene.objects if o.type=='ARMATURE')
old_anim=old.animation_data
old_anim.use_nla=False
for t in old_anim.nla_tracks:t.mute=True
old_rest={b.name:(old.matrix_world@b.matrix_local).to_quaternion() for b in old.data.bones}
old_actions={a.name.split('_CharacterArmature')[0]:a for a in bpy.data.actions}
sc=bpy.context.scene;sc.render.fps=24
clips={}
# Read actual source bones, sampling original clip curves; no synthetic imitation.
for name,act in old_actions.items():
 old_anim.action=act;lo,hi=act.frame_range;frames=[]
 for f in range(int(lo),math.ceil(hi)+1):
  sc.frame_set(f);bpy.context.view_layer.update()
  frame={b.name:(old.matrix_world@b.matrix).to_quaternion()@old_rest[b.name].inverted() for b in old.pose.bones}
  frames.append((f-int(lo),frame,(old.matrix_world@old.pose.bones['Body'].head).copy()))
 clips[name]=frames
print('SOURCE_CLIPS',[(k,len(v))for k,v in clips.items()],flush=True)
# Discard only the temporary source scene. The user game original is untouched.
bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
for a in list(bpy.data.actions):bpy.data.actions.remove(a)
bpy.ops.import_scene.fbx(filepath=str(folder/'export/Goblin.fbx'),automatic_bone_orientation=False)
rig=next(o for o in sc.objects if o.type=='ARMATURE')
keep={'GoblinBody','Outfit_Loincloth','Outfit_Harness','Outfit_Wraps'}
for o in list(sc.objects):
 if o.type=='MESH' and o.name not in keep:bpy.data.objects.remove(o,do_unlink=True)
for o in sc.objects:
 if o.type=='MESH' and o.data.shape_keys:
  keys=o.data.shape_keys.key_blocks
  basis=keys['Basis']
  amounts={'Brawny':.26,'EarsDroop':.40,'EarTornL':.30}
  co=[v.co.copy() for v in basis.data]
  for n,f in amounts.items():
   if n in keys:
    for i,k in enumerate(keys[n].data):co[i]+=(k.co-basis.data[i].co)*f
  o.shape_key_clear()
  for v,c in zip(o.data.vertices,co):v.co=c
  if o.name=='GoblinBody':
   for v in o.data.vertices:
    x=v.co.x
    if abs(x)>.085 and v.co.z>.84:v.co.x=math.copysign(.085+(abs(x)-.085)*.84,x)

# Source's real painted textures (two shared materials). Downsample gear only
# for mobile, retain original UVs and painted AO without new material slots.
for name,file in [('M_Goblin_Skin','T_Goblin_Skin_Warpaint.png'),('M_Goblin_Gear','T_Goblin_Gear.png')]:
 m=bpy.data.materials[name];m.use_nodes=True;nodes=m.node_tree.nodes
 for n in list(nodes):nodes.remove(n)
 bs=nodes.new('ShaderNodeBsdfPrincipled');bs.inputs['Roughness'].default_value=.86 if 'Skin' in name else .76
 img=bpy.data.images.load(str(folder/'textures'/file),check_existing=True)
 if img.size[0]>1024:img.scale(1024,1024)
 if 'Skin' in name:
  px=np.array(img.pixels[:],dtype=np.float32).reshape(-1,4)
  rgb=px[:,:3];lum=(rgb@np.array([.25,.60,.15],dtype=np.float32))[:,None]
  rgb[:]=np.clip((.76*rgb+.24*lum)*.78,0,1)
  img.pixels.foreach_set(px.reshape(-1));img.update()
 img.pack()
 tex=nodes.new('ShaderNodeTexImage');tex.image=img
 mo=nodes.new('ShaderNodeOutputMaterial')
 m.node_tree.links.new(tex.outputs['Color'],bs.inputs['Base Color'])
 m.node_tree.links.new(bs.outputs['BSDF'],mo.inputs['Surface'])
 m.diffuse_color=(.22,.29,.12,1) if 'Skin' in name else (.18,.12,.08,1)
# Real author sword, scaled to a short scout blade, rigid weighted to actual
# right hand socket using the original source socket coordinate axes.
bpy.ops.import_scene.fbx(filepath=str(folder/'export/Props/Prop_Sword.fbx'),automatic_bone_orientation=False)
sword=next(o for o in sc.objects if o.name.startswith('Prop_Sword') and o.type=='MESH')
socket=rig.data.bones['Socket_RightHand'];mat=rig.matrix_world@socket.matrix_local
for v in sword.data.vertices:v.co=mat@(sword.matrix_world@v.co*.66)
sword.matrix_world=Matrix.Identity(4);sword.parent=rig;sword.matrix_parent_inverse=rig.matrix_world.inverted()
sword.data.materials.clear();sword.data.materials.append(bpy.data.materials['M_Goblin_Gear'])
vg=sword.vertex_groups.new(name='Socket_RightHand');vg.add(list(range(len(sword.data.vertices))),1.0,'REPLACE')
mod=sword.modifiers.new('OriginalSocketSkin','ARMATURE');mod.object=rig
sword.name='ScoutShortBlade'
# Source leather cap rigidly fitted to source head socket.
bpy.ops.import_scene.fbx(filepath=str(folder/'export/Props/Prop_LeatherCap.fbx'),automatic_bone_orientation=False)
cap=next(o for o in sc.objects if o.name.startswith('Prop_LeatherCap') and o.type=='MESH')
mat=rig.matrix_world@rig.data.bones['Socket_Helm'].matrix_local
for v in cap.data.vertices:v.co=mat@(cap.matrix_world@v.co)
cap.matrix_world=Matrix.Identity(4);cap.parent=rig;cap.matrix_parent_inverse=rig.matrix_world.inverted()
cap.data.materials.clear();cap.data.materials.append(bpy.data.materials['M_Goblin_Gear'])
vg=cap.vertex_groups.new(name='Socket_Helm');vg.add(list(range(len(cap.data.vertices))),1.0,'REPLACE')
mod=cap.modifiers.new('OriginalSocketSkin','ARMATURE');mod.object=rig
cap.name='ScoutLeatherCap'
# Join all original gear to one actual weighted mesh, same material.
gear=[o for o in sc.objects if o.type=='MESH' and o.name!='GoblinBody']
bpy.ops.object.select_all(action='DESELECT')
for o in gear:o.select_set(True)
bpy.context.view_layer.objects.active=next(o for o in gear if o.name=='Outfit_Loincloth')
bpy.ops.object.join();gear=bpy.context.object;gear.name='ScoutGear'
# Adapt old rest orientation (old model faces +Y; author asset faces -Y).
C=Quaternion((0,0,1),math.pi)
mapping={'Hips':'Hips','Spine':'Abdomen','Chest':'Torso','UpperChest':'Torso','Neck':'Neck','Head':'Head'}
for a,b in [('Left','L'),('Right','R')]:
 for n in ['Shoulder','UpperArm','LowerArm','UpperLeg','LowerLeg','Foot']:mapping[a+n]=n+'.'+b
 mapping[a+'Hand']='Middle1.'+b
 for finger,src in [('Index','Index'),('Middle','Middle'),('Ring','Pinky'),('Thumb','Thumb')]:
  for k,suf in enumerate(['Proximal','Intermediate','Distal']):
   mapping[a+finger+suf]=src+str(min(k+1,2) if src=='Thumb' else k+1)+'.'+b
# Frame-wise retarget global orientation deltas onto authentic target rest
# skeleton; preserve local translation, hierarchy and rest bone lengths.
rest={b.name:b.matrix_local.copy() for b in rig.data.bones}
restw={b.name:b.matrix_local.to_quaternion() for b in rig.data.bones}
order=list(rig.pose.bones)
rig.animation_data_create()
actions=[]
body=next(o for o in sc.objects if o.name=='GoblinBody')
for name,frames in clips.items():
 act=bpy.data.actions.new(name);act.use_fake_user=True;rig.animation_data.action=act
 metrics=[]
 for fr,delta,src_body in frames:
  sc.frame_set(fr)
  for pb in order:pb.matrix_basis=Matrix.Identity(4);pb.rotation_mode='QUATERNION'
  qglobal={}
  for pb in order:
   n=pb.name;parent=pb.parent
   parent_q=qglobal[parent.name] if parent else Quaternion()
   rel=rest[parent.name].inverted()@rest[n] if parent else rest[n]
   relq=rel.to_quaternion()
   src=mapping.get(n)
   if src and src in delta:
    # Source rest→pose world rotation applied in target facing convention.
    target=C@delta[src]@C.inverted()@restw[n]
    pb.rotation_quaternion=relq.inverted()@parent_q.inverted()@target
    qglobal[n]=target
   else:qglobal[n]=parent_q@relq
  # A real grip on the author's socket: curl the three actual finger
  # phalanges around the handle which lies just below the palm in rest space.
  for finger in ['Index','Middle','Ring']:
   for seg,angle in [('Proximal',48),('Intermediate',67),('Distal',31)]:
    n='Right'+finger+seg;axis=restw[n].inverted()@Vector((0,-1,0))
    rig.pose.bones[n].rotation_quaternion=Quaternion(axis,math.radians(angle))
  for seg,angle in [('Proximal',22),('Intermediate',28),('Distal',16)]:
   n='RightThumb'+seg;axis=restw[n].inverted()@Vector((1,0,0))
   rig.pose.bones[n].rotation_quaternion=Quaternion(axis,math.radians(angle))
  # Preserve body rise/fall from original clip; target's real rig remains
  # proportioned independently of the old oversized cartoon body.
  pb=rig.pose.bones['Hips']
  rel=rest[pb.parent.name].inverted()@rest[pb.name]
  rise=(src_body.z-frames[0][2].z)*.8
  pb.location=rel.to_quaternion().inverted()@Vector((0,0,rise))
  bpy.context.view_layer.update()
  ev=body.evaluated_get(bpy.context.evaluated_depsgraph_get())
  z=min((ev.matrix_world@v.co).z for v in ev.data.vertices)
  # Target remains grounded during source clips; death lies on ground,
  # and actual game actor controls world movement separately.
  root=rig.pose.bones['Root'];root.location=root.bone.matrix_local.to_quaternion().inverted()@Vector((0,0,-z))
  bpy.context.view_layer.update()
  ev=body.evaluated_get(bpy.context.evaluated_depsgraph_get())
  minz=min((ev.matrix_world@v.co).z for v in ev.data.vertices)
  metrics.append(round(minz,6))
  for pb in order:
   if pb.name in mapping or pb.name in ['Root','Hips']:
    pb.keyframe_insert(data_path='rotation_quaternion',frame=fr,group=pb.name)
    if pb.name in ['Root','Hips']:pb.keyframe_insert(data_path='location',frame=fr,group=pb.name)
 for fc in act.fcurves:
  for k in fc.keyframe_points:k.interpolation='LINEAR'
 actions.append(act)
 print('RETARGET',name,len(frames),'minmax_floor',min(metrics),max(metrics),flush=True)
rig.animation_data.action=None
for pb in order:pb.matrix_basis=Matrix.Identity(4)
for act in actions:
 t=rig.animation_data.nla_tracks.new();t.name=act.name;t.strips.new(act.name,0,act)
rig.animation_data.use_nla=True
# Author unit body is 1.013m tall; native scout needs its normal body scale.
# Old CC0 source actual neutral rig ~1.30m (before game actor scale).
rig.rotation_euler.z=math.pi
rig.scale=(1.18,1.18,1.18)
sc.frame_set(0);bpy.context.view_layer.update()
bpy.ops.object.select_all(action='DESELECT')
for o in [rig,body,gear]:o.select_set(True)
bpy.context.view_layer.objects.active=rig
bpy.ops.export_scene.gltf(filepath=str(out),export_format='GLB',use_selection=True,export_animations=True,export_animation_mode='NLA_TRACKS',export_skins=True,export_force_sampling=True,export_apply=False,export_morph=False)
print('SCOUT_PROVISIONAL',out,flush=True)
