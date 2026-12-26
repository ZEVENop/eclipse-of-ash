"""Blender proof of original + tailored playable assets with actual idle rig."""
import bpy, math, sys
from pathlib import Path
from mathutils import Vector
root=Path(sys.argv[sys.argv.index('--')+1])
dest=Path(sys.argv[sys.argv.index('--')+2])
bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
for i,(tag,custom) in enumerate([('mage',False),('mage',True),('elf',False),('elf',True)]):
    old=set(bpy.data.objects)
    path=root/'assets'/'actors'/('player_v22' if custom else '')/'previews'/f'{tag}.glb'
    bpy.ops.import_scene.gltf(filepath=str(path))
    group=set(bpy.data.objects)-old
    roots=[o for o in group if not o.parent]
    for o in group:
        if o.type=='ARMATURE':
            for tr in o.animation_data.nla_tracks:tr.mute=True
            actions=[a for a in bpy.data.actions if 'Idle_Neutral' in a.name]
            if o.animation_data.action is None:
                # For each armature select its own imported idle track.
                for tr in o.animation_data.nla_tracks:
                    if 'Idle_Neutral' in tr.name:
                        o.animation_data.action=tr.strips[0].action
                        break
            if o.animation_data.action:print(tag,custom,'action',o.animation_data.action.name)
    for o in roots:o.location.x+=(i-1.5)*1.55
scene=bpy.context.scene
scene.frame_set(8)
scene.render.engine='CYCLES';scene.cycles.samples=24;scene.cycles.use_denoising=False
scene.render.resolution_x=1440;scene.render.resolution_y=740;scene.render.resolution_percentage=100
scene.world.color=(.11,.11,.11)
def light(name,loc,power,size,color):
    dat=bpy.data.lights.new(name,'AREA');dat.energy=power;dat.shape='DISK';dat.size=size;dat.color=color
    o=bpy.data.objects.new(name,dat);scene.collection.objects.link(o);o.location=loc;o.rotation_euler=(Vector((0,0,1))-o.location).to_track_quat('-Z','Y').to_euler()
light('Warm key',(2,4,5),400,3,(1,.87,.74))
light('Blue fill',(-4,3,3.5),250,3,(.56,.72,1))
light('Rim',(0,-3,3),500,3,(.72,.54,1))
cam_data=bpy.data.cameras.new('Camera');cam_data.type='ORTHO';cam_data.ortho_scale=6.3
cam=bpy.data.objects.new('Camera',cam_data);scene.collection.objects.link(cam);cam.location=(0,7,1.4);cam.rotation_euler=(Vector((0,0,1.05))-cam.location).to_track_quat('-Z','Y').to_euler();scene.camera=cam
scene.render.image_settings.file_format='PNG';scene.render.filepath=str(dest)
bpy.ops.render.render(write_still=True)
