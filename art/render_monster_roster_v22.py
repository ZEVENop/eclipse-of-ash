"""Actual 50 authored monster GLB contact sheets. No proxy art.
Render with own idle rig if available. Normalize only display scale, preserve
model geometry and orientation, label each slot in Pillow after Blender.
"""
import bpy,sys,math,re,json
from pathlib import Path
from mathutils import Matrix,Vector
root=Path(sys.argv[sys.argv.index('--')+1]);dest=Path(sys.argv[sys.argv.index('--')+2]);mode=sys.argv[sys.argv.index('--')+3]
first=int(sys.argv[sys.argv.index('--')+4]) if len(sys.argv)>sys.argv.index('--')+4 else 1
last=int(sys.argv[sys.argv.index('--')+5]) if len(sys.argv)>sys.argv.index('--')+5 else 50
src=(root/'world/monster_roster_v13.gd').read_text().split('const AUTHORED_MODELS:Dictionary={',1)[1].split('}',1)[0]
rows=re.findall(r'"([^"]+)":"res://([^"]+)"',src)
out=[]
for i in range(first,last+1,6):
    group=rows[i-1:min(i+5,last)];base_i=i
    bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
    bpy.context.scene.world=None
    for k,(id,path) in enumerate(group):
        old=set(bpy.data.objects);bpy.ops.import_scene.gltf(filepath=str(root/path))
        objects=set(bpy.data.objects)-old
        for o in objects:
            if o.type!='ARMATURE' or o.animation_data is None:continue
            tracks=o.animation_data.nla_tracks
            matched=None
            for tr in tracks:
                tr.mute=True
                if 'idle' in tr.name.lower() and tr.strips and matched is None:matched=tr.strips[0].action
            if matched is not None:
                o.animation_data.action=matched
                lo,hi=matched.frame_range
                f=lo+(hi-lo)*.23
                bpy.context.scene.frame_set(int(f),subframe=f-int(f));bpy.context.view_layer.update()
                pose={b.name:b.matrix_basis.copy() for b in o.pose.bones}
                o.animation_data.action=None
                for b in o.pose.bones:b.matrix_basis=pose[b.name]
        bpy.context.view_layer.update()
        objs=[o for o in objects if o.type=='MESH' and not o.hide_render]
        d=bpy.context.evaluated_depsgraph_get();pts=[]
        for o in objs:
            q=o.evaluated_get(d);pts += [q.matrix_world@Vector(v) for v in q.bound_box]
        if not pts:print('MISSING',id);continue
        # Front viewed at slight yaw; normalize height and width to 1.95m
        # framing, without changing actual geometry or rig.
        trans=Matrix.Rotation(-.23,4,'Z')
        pts=[trans@p for p in pts]
        lo=Vector((min(x.x for x in pts),min(x.y for x in pts),min(x.z for x in pts)))
        hi=Vector((max(x.x for x in pts),max(x.y for x in pts),max(x.z for x in pts)))
        factor=min(2.03/max(.01,hi.z-lo.z),1.76/max(.01,hi.x-lo.x),2.5/max(.01,hi.y-lo.y))
        center=(lo+hi)*.5
        x=(k%3-1)*2.23
        z=(.5-k//3)*2.47
        final=Matrix.Translation(Vector((x,0,z)))@Matrix.Scale(factor,4)@Matrix.Translation(-center)@trans
        for o in objects:
            if not o.parent:o.matrix_world=final@o.matrix_world
        out.append({'number':base_i+k,'id':id,'batch':base_i,'slot':k,'bounds':[list(lo),list(hi)],'display_scale':factor})
    s=bpy.context.scene
    s.world=bpy.data.worlds.new('ReviewWorld');s.world.color=(.11,.11,.11)
    s.render.engine='CYCLES';s.cycles.samples=24;s.cycles.use_denoising=False
    s.render.resolution_x=1440;s.render.resolution_y=1040;s.render.resolution_percentage=100
    def light(name,loc,power,size,color):
        dat=bpy.data.lights.new(name,'AREA');dat.energy=power;dat.shape='DISK';dat.size=size;dat.color=color
        o=bpy.data.objects.new(name,dat);s.collection.objects.link(o);o.location=loc;o.rotation_euler=(-o.location).to_track_quat('-Z','Y').to_euler()
    light('side-key',(3,4,5),650,5,(1,.84,.71));light('cold-fill',(-4,3,2),470,5,(.61,.76,1));light('rim',(0,-4,4),650,5,(.72,.67,1))
    cam_data=bpy.data.cameras.new('Contact camera');cam_data.type='ORTHO';cam_data.ortho_scale=7.05
    cam=bpy.data.objects.new('Contact camera',cam_data);s.collection.objects.link(cam);cam.location=(0,9,.25);cam.rotation_euler=(-cam.location).to_track_quat('-Z','Y').to_euler();s.camera=cam
    s.render.image_settings.file_format='PNG';s.render.filepath=str(dest/f'{mode}_{base_i:02}.png')
    bpy.ops.render.render(write_still=True)
    # Keep memory bounded while reviewing all 50.
    for mesh in list(bpy.data.meshes):
        if mesh.users==0:bpy.data.meshes.remove(mesh)
    for mat in list(bpy.data.materials):
        if mat.users==0:bpy.data.materials.remove(mat)
    for im in list(bpy.data.images):
        if im.users==0:bpy.data.images.remove(im)
(dest/f'{mode}_manifest_{first:02}.json').write_text(json.dumps(out,indent=2))
