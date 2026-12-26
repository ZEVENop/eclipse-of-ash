"""Bake full actual studio pose animation into the existing two pilot GLBs.
No mesh/material/rig geometry changes. Run with Blender 4.3.
"""
import bpy, json, struct, hashlib
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
qa=ROOT/'QA/v13';out=ROOT/'assets/actors'
def bake_full_idle(arm,idle):
    # The source rig has valid but unkeyframed local transforms (notably
    # shoulders). A viewer that resets absent tracks to bind pose sees T-pose.
    # Bake explicit transforms for every joint every frame.
    arm.animation_data.action=idle
    arm.animation_data.use_nla=False
    for t in arm.animation_data.nla_tracks:t.mute=True
    begin,end=map(int,idle.frame_range)
    samples=[]
    for frame in range(begin,end+1):
        bpy.context.scene.frame_set(frame);bpy.context.view_layer.update()
        values={}
        for b in arm.pose.bones:
            loc,rot,scale=b.matrix_basis.decompose()
            values[b.name]=(tuple(loc),tuple(rot),tuple(scale))
        samples.append((frame,values))
    for f in list(idle.fcurves):idle.fcurves.remove(f)
    for bone in arm.pose.bones:
        bone.rotation_mode='QUATERNION'
        for prop_idx,(prop,dim) in enumerate([('location',3),('rotation_quaternion',4),('scale',3)]):
            path='pose.bones["'+bone.name+'"].'+prop
            for i in range(dim):
                fc=idle.fcurves.new(path,index=i,action_group=bone.name)
                fc.keyframe_points.add(len(samples))
                for j,(frame,values) in enumerate(samples):
                    key=fc.keyframe_points[j]
                    key.co=(frame,values[bone.name][prop_idx][i]);key.interpolation='LINEAR'
                fc.update()
    bpy.context.scene.frame_set(begin+4);bpy.context.view_layer.update()
    print('IDLE_BAKE_BONES',len(arm.pose.bones),'channels',len(idle.fcurves),'frames',len(samples),flush=True)
    for side in ['L','R']:
        h=arm.matrix_world@arm.pose.bones['UpperArm.'+side].head
        l=arm.matrix_world@arm.pose.bones['LowerArm.'+side].head
        print('IDLE_baked_arm',side,tuple(h),tuple(l),'drop',h.z-l.z,flush=True)
def validate(path):
    raw=path.read_bytes();length,_=struct.unpack_from('<II',raw,12);doc=json.loads(raw[20:20+length]);tri=0
    for m in doc['meshes']:
        for p in m['primitives']:tri+=doc['accessors'][p.get('indices',p['attributes']['POSITION'])]['count']//3
    anims={a['name']:len(a['channels']) for a in doc['animations']}
    return {'triangles':tri,'animations':anims,'sha256':hashlib.sha256(raw).hexdigest(),'bytes':len(raw)}
if __name__=='__main__':
    result={}
    for name in ['pilot_goblin_scout','pilot_giant_goblin_chief']:
        bp=qa/(name+'.blend')
        bpy.ops.wm.open_mainfile(filepath=str(bp))
        arm=next(o for o in bpy.context.scene.objects if o.type=='ARMATURE')
        idle=bpy.data.actions['Idle']
        bake_full_idle(arm,idle)
        bpy.ops.wm.save_as_mainfile(filepath=str(bp))
        arm.animation_data.action=None
        arm.animation_data.use_nla=True
        for t in arm.animation_data.nla_tracks:t.mute=False
        bpy.context.scene.frame_set(0)
        path=out/(name+'.glb')
        bpy.ops.export_scene.gltf(filepath=str(path),export_format='GLB',export_animations=True,export_animation_mode='NLA_TRACKS',export_skins=True,export_force_sampling=True,export_apply=False)
        result[name]=validate(path); print('IDLE_BAKED_GLB',name,result[name],flush=True)
    (qa/'goblin-pilot-idle-bake.json').write_text(json.dumps(result,indent=2))
