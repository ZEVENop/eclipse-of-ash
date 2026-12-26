"""Actual playable GLB multi-view and action proof. No composited concept sprites."""
import bpy, math, sys
from pathlib import Path
from mathutils import Vector, Matrix
root=Path(sys.argv[sys.argv.index('--')+1]);dest=Path(sys.argv[sys.argv.index('--')+2]);mode=sys.argv[sys.argv.index('--')+3]
bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
if mode=='turntable':
    entries=[(tag,'Idle_Neutral',.22,yaw) for tag in ['mage','elf'] for yaw in [0,math.pi/2,math.pi]]
    cols=6;rows=1
else:
    entries=[(tag,action,t,-.52) for tag in ['mage','elf'] for action,t in [('Run',.32),('Gun_Shoot',.35),('Roll',.45),('Mounted_Idle',.5)]]
    cols=4;rows=2
for i,(tag,action,t,yaw) in enumerate(entries):
    old=set(bpy.data.objects)
    path=root/'assets'/'actors'/'player_v22'/ (('previews/'+tag+'.glb') if mode=='turntable' else tag+'.glb')
    bpy.ops.import_scene.gltf(filepath=str(path))
    group=set(bpy.data.objects)-old
    roots=[o for o in group if not o.parent]
    for o in group:
        if o.type=='ARMATURE':
            tracks=o.animation_data.nla_tracks
            match=None
            for tr in tracks:
                tr.mute=True
                if tr.name.lower().split('|')[-1].startswith(action.lower()) and tr.strips:
                    match=tr.strips[0].action
            if match is None:
                matches=[a for a in bpy.data.actions if action.lower() in a.name.lower()]
                if matches:match=matches[-1]
            if match:
                o.animation_data.action=match
                lo,hi=match.frame_range
                frame=lo+(hi-lo)*t
                # Freeze this exact pose; apply armature matrices through the action.
                bpy.context.scene.frame_set(int(frame),subframe=frame-int(frame));bpy.context.view_layer.update()
                # Freeze every pose bone with evaluated matrix_basis then remove action.
                pose={b.name:b.matrix_basis.copy() for b in o.pose.bones}
                o.animation_data.action=None
                for bone in o.pose.bones:
                    bone.matrix_basis=pose[bone.name]
                print('POSE',tag,action,frame)
    x=(i%cols-(cols-1)/2)*1.32
    z=-(i//cols-(rows-1)/2)*2.25
    for o in roots:o.matrix_world=Matrix.Translation(Vector((x,0,z)))@Matrix.Rotation(yaw,4,'Z')@o.matrix_world
scene=bpy.context.scene
scene.render.engine='CYCLES';scene.cycles.samples=28;scene.cycles.use_denoising=False
scene.render.resolution_x=2000 if mode=='turntable' else 1440;scene.render.resolution_y=720 if mode=='turntable' else 1250;scene.render.resolution_percentage=100
scene.world.color=(.10,.10,.10)
def light(name,loc,power,size,color):
    dat=bpy.data.lights.new(name,'AREA');dat.energy=power;dat.shape='DISK';dat.size=size;dat.color=color
    o=bpy.data.objects.new(name,dat);scene.collection.objects.link(o);o.location=loc;o.rotation_euler=(Vector((0,0,1))-o.location).to_track_quat('-Z','Y').to_euler()
light('Warm key',(2,4,5),460,4,(1,.87,.74));light('Blue fill',(-4,3,3.5),270,3,(.56,.72,1));light('Rim',(0,-3,3),500,3,(.72,.54,1))
cam_data=bpy.data.cameras.new('Camera');cam_data.type='ORTHO';cam_data.ortho_scale=8.2 if mode=='turntable' else 5.75
cam=bpy.data.objects.new('Camera',cam_data);scene.collection.objects.link(cam);cam.location=(0,8,1.48);cam.rotation_euler=(Vector((0,0,1.03))-cam.location).to_track_quat('-Z','Y').to_euler();scene.camera=cam
scene.render.image_settings.file_format='PNG';scene.render.filepath=str(dest)
bpy.ops.render.render(write_still=True)
