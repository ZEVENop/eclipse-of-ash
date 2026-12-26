"""Studio proof from the exact saved, rigged .blend: front, 3/4, flight, jaw.
The flight pose is an evaluated frame of the actual exported fly action."""
import bpy,os,importlib.util,math
from mathutils import Vector
HERE=os.path.dirname(__file__);spec=importlib.util.spec_from_file_location('author',os.path.join(HERE,'create_batch5_dragons.py'));M=importlib.util.module_from_spec(spec);spec.loader.exec_module(M);P=M.P
slug=os.path.basename(bpy.data.filepath).split('.')[0];scene=bpy.context.scene;rig=bpy.data.objects['DragonArmature']
rig.data.pose_position='REST'
floor=P.mat('Dark volcanic inspection stage',(.018,.023,.034),.12,.83)
bpy.ops.mesh.primitive_plane_add(size=200,location=(0,0,-.025));bpy.context.object.data.materials.append(floor)
world=bpy.data.worlds.new('Indigo inspection studio');world.use_nodes=True;world.node_tree.nodes.get('Background').inputs['Color'].default_value=(.020,.035,.055,1);world.node_tree.nodes.get('Background').inputs['Strength'].default_value=.32;scene.world=world
def area(n,loc,power,col,size,target):
    d=bpy.data.lights.new(n,'AREA');d.energy=power;d.color=col;d.shape='DISK';d.size=size
    o=bpy.data.objects.new(n,d);bpy.context.collection.objects.link(o);o.location=loc;o.rotation_euler=(Vector(target)-o.location).to_track_quat('-Z','Y').to_euler();return o
ice='frost' in slug
area('Broad cool key',(5.8,7.9,9.8),1800,(.73,.87,1),6.5,(0,0,2.5))
area('Amber rim',(-6,-4.2,7.5),2600,(1,.53,.28),5.0,(0,0,2.3))
area('Cold silver side',(5,-6,7),1750,(.43,.72,1) if ice else (.92,.26,.14),4.5,(0,0,2.2))
area('Soft front lift',(-5,8.1,5.0),850,(.87,.94,1),6.0,(0,2.0,2.5))
ca=bpy.data.cameras.new('Dragon orthographic review');cam=bpy.data.objects.new('Dragon review camera',ca);bpy.context.collection.objects.link(cam);scene.camera=cam;ca.type='ORTHO'
scene.render.engine='CYCLES';scene.cycles.samples=int(os.environ.get('DRAGON_SAMPLES','20'));scene.cycles.use_denoising=False;scene.cycles.max_bounces=5
scene.render.resolution_x=960;scene.render.resolution_y=720;scene.render.resolution_percentage=100;scene.render.image_settings.file_format='PNG';scene.render.film_transparent=False
scene.view_settings.view_transform='AgX';scene.view_settings.look='AgX - Medium High Contrast'
def render(view,loc,target,size):
    ca.ortho_scale=size;cam.location=loc;cam.rotation_euler=(Vector(target)-cam.location).to_track_quat('-Z','Y').to_euler()
    scene.render.filepath=os.path.join(M.QA,slug+'_'+view+'.png');bpy.ops.render.render(write_still=True)
# Whole creature framing, elevated front with wingspan and clear side profile.
boss='onyx' in slug; factor=1.23 if boss else 1.0; zf=1.12 if boss else .97 if 'ember' in slug else 1.0
render('front',(0,13*factor,6.0*zf),(0,-.8*factor,2.0*zf),11.7*factor)
render('threequarter',(12*factor,8.7*factor,7.4*zf),(0,-.6*factor,2.0*zf),11.7*factor)
# Actual flight clip, frame 9 is the wings' raised/lowered stroke,
# no static fake posing; elevate same rig just for the studio proof.
rig.data.pose_position='POSE'
for tr in rig.animation_data.nla_tracks:tr.mute=True
rig.animation_data.action=rig.animation_data.nla_tracks.get('fly').strips[0].action;scene.frame_set(9);rig.location.z+=2.35;bpy.context.view_layer.update()
render('flight',(12*factor,9.8*factor,9.0*zf),(0,-.6*factor,4.35*zf),12.0*factor)
# Near skull inspection, neutral pose with visible scales and jaw seam.
rig.location.z-=2.35;rig.animation_data.action=None;rig.data.pose_position='REST';scene.frame_set(1);bpy.context.view_layer.update()
render('head_detail',(4.8*factor,7.2*factor,5.2*zf),(0,2.25*(1.12 if boss else 1.0),3.43*zf),2.85*factor)
