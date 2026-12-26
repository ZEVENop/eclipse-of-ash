import bpy,sys,math
from mathutils import Vector
from pathlib import Path
r=Path(__file__).resolve().parent
args=sys.argv[sys.argv.index('--')+1:];source=Path(args[0]);tag=args[1]
bpy.ops.wm.read_factory_settings(use_empty=True);s=bpy.context.scene
bpy.ops.import_scene.gltf(filepath=str(source))
arm=next(o for o in s.objects if o.type=='ARMATURE')
if arm.animation_data:
 for tr in arm.animation_data.nla_tracks:tr.mute=True
 arm.animation_data.action=bpy.data.actions.get('Idle_CharacterArmature')
s.frame_set(12)
for o in s.objects:
 if o.name=='Icosphere':o.hide_render=True
s.world=bpy.data.worlds.new('Studio');s.world.use_nodes=True;bg=s.world.node_tree.nodes.get('Background');bg.inputs['Color'].default_value=(.11,.15,.22,1);bg.inputs['Strength'].default_value=.45
def light(n,pos,target,power,col,size):
 d=bpy.data.lights.new(n,'AREA');d.energy=power;d.color=col;d.shape='DISK';d.size=size;o=bpy.data.objects.new(n,d);s.collection.objects.link(o);o.location=pos;o.rotation_euler=(Vector(target)-o.location).to_track_quat('-Z','Y').to_euler()
light('Broad warm moon key',(2.8,5.5,5.8),(0,0,1.45),600,(1,.79,.57),4.4)
light('Cool rim',(-2.5,-4,4.7),(0,0,1.5),850,(.35,.58,1),3)
light('Steel fill',(-3,3.5,2.7),(0,0,1.6),250,(.69,.83,1),3)
camd=bpy.data.cameras.new('A/B camera');camd.type='ORTHO';cam=bpy.data.objects.new('A/B camera',camd);s.collection.objects.link(cam);s.camera=cam
s.render.engine='CYCLES';s.cycles.samples=16;s.cycles.use_denoising=False;s.cycles.max_bounces=4
s.render.resolution_x=1152;s.render.resolution_y=768;s.render.resolution_percentage=100;s.render.image_settings.file_format='PNG'
s.view_settings.view_transform='AgX';s.view_settings.look='AgX - Medium High Contrast'
def frame(name,loc,target,scale):
 cam.location=loc;cam.rotation_euler=(Vector(target)-cam.location).to_track_quat('-Z','Y').to_euler();camd.ortho_scale=scale;s.render.filepath=str(r/f'{tag}_{name}.png');bpy.ops.render.render(write_still=True)
frame('body',(2.1,7.2,3.65),(0,0,1.42),4.9)
frame('detail',(2.2,5,2.75),(0,0,1.72),2.6)
