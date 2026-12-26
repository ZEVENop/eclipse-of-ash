"""Final owner-approved mesh fit only; retains all animation and approved face.
Apply to two final packed .blend sources with Blender 4.3.
"""
import bpy,bmesh,struct,json,hashlib,math
from mathutils import Vector,Matrix
from mathutils.bvhtree import BVHTree
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1];QA=ROOT/'QA/v13';OUT=ROOT/'assets/actors'
def skin_matrix(arm,obj,v):
    by_index={g.index:g.name for g in obj.vertex_groups}
    total=0.;M=Matrix(((0,0,0,0),(0,0,0,0),(0,0,0,0),(0,0,0,0)))
    for group in v.groups:
        b=arm.pose.bones.get(by_index[group.group])
        if not b or group.weight<.0001:continue
        transform=arm.matrix_world@b.matrix@b.bone.matrix_local.inverted()@arm.matrix_world.inverted()@obj.matrix_world
        M+=transform*group.weight;total+=group.weight
    return M*(1.0/total) if total>.0001 else obj.matrix_world
def posed_points(obj):
    ev=obj.evaluated_get(bpy.context.evaluated_depsgraph_get())
    return [ev.matrix_world@v.co for v in ev.data.vertices]
def remove_old_belt(body):
    indices={i for i,m in enumerate(body.data.materials) if m and 'Scuffed dark brown leather' in m.name}
    leather_v={i for f in body.data.polygons if f.material_index in indices for i in f.vertices}
    assert not any(f.material_index not in indices and any(i in leather_v for i in f.vertices) for f in body.data.polygons),'Belt not disconnected'
    z=[p.z for i,p in enumerate(posed_points(body)) if i in leather_v]
    zmid=(min(z)+max(z))/2
    # The source leather doubles as a seam between skin islands; retain it
    # intact and remove only the redundant authored ring below it.
    print('FIT_RETAINED_SOURCE_BELT',len(leather_v),'waist_z',zmid,flush=True)
    return zmid
def bulk_chief(arm,body):
    # Expand cross-sections only, not joint lengths or grip/face geometry.
    pts=posed_points(body);by_index={g.index:g.name for g in body.vertex_groups}
    for v,p in zip(body.data.vertices,pts):
        weights={by_index[g.group]:g.weight for g in v.groups}
        torso=sum(weights.get(k,0.) for k in ['Torso','Abdomen','Hips'])
        neck=weights.get('Head',0.)+weights.get('Neck',0.)
        if torso>.12 and neck<.10:
            t=min(1.,torso)
            p.x*=1+.115*t
            center_y=sum(weights.get(k,0.)*(arm.matrix_world@arm.pose.bones[k].head).y for k in ['Torso','Abdomen','Hips'])/max(torso,1e-6)
            p.y=center_y+(p.y-center_y)*(1+.105*t)
        bname=max(['UpperArm.L','UpperArm.R','LowerArm.L','LowerArm.R'],key=lambda n:weights.get(n,0.))
        w=weights.get(bname,0.)
        if w>.18:
            b=arm.pose.bones[bname];head=arm.matrix_world@b.head;tail=arm.matrix_world@b.tail
            axis=(tail-head).normalized()
            d=p-head;along=axis*d.dot(axis);radial=d-along
            p=head+along+radial*(1+.15*w)
        if torso>.12 or w>.18:
            try:v.co=skin_matrix(arm,body,v).inverted()@p
            except ValueError:pass
    body.data.update()
def body_bvh(body):
    ev=body.evaluated_get(bpy.context.evaluated_depsgraph_get())
    coords=[ev.matrix_world@v.co for v in ev.data.vertices]
    return BVHTree.FromPolygons(coords,[tuple(p.vertices) for p in ev.data.polygons],all_triangles=True)
def fit_chest(arm,obj,bvh,chief):
    scale=2.0 if chief else 1.
    pts=posed_points(obj);fitted=0;largest=0
    # Per-component thickness preserved by retaining local outward offset
    # (min old Y in connected component) before conforming to skin.
    adjacency=[set() for _ in obj.data.vertices]
    for e in obj.data.edges:a,b=e.vertices;adjacency[a].add(b);adjacency[b].add(a)
    done=set()
    for index in range(len(pts)):
        if index in done:continue
        comp=[];todo=[index];done.add(index)
        while todo:
            i=todo.pop();comp.append(i)
            for q in adjacency[i]:
                if q not in done:done.add(q);todo.append(q)
        low=min(pts[i].y for i in comp)
        for i in comp:
            old=pts[i].copy();p=old.copy()
            loc,n,_,_=bvh.ray_cast(Vector((p.x,3.0*scale,p.z)),Vector((0,-1,0)),6*scale)
            if loc is None:continue
            # A laminated band follows the body with a small positive skin
            # clearance, plus its original thickness, not a hovering plate.
            thickness=min(.028*scale,max(0.,p.y-low))
            p.y=max(p.y,loc.y+.009*scale+thickness)
            largest=max(largest,(p-old).length);fitted+=1
            obj.data.vertices[i].co=skin_matrix(arm,obj,obj.data.vertices[i]).inverted()@p
    obj.data.update()
    print('FIT_CHEST',obj.name,fitted,'/',len(pts),'max_displacement',round(largest,3),flush=True)
def fit_belt(arm,obj,bvh,zmid,chief):
    scale=2.0 if chief else 1.
    pts=posed_points(obj)
    # Existing 2×12 loop and 8-vertex buckle. Place the one remaining ring
    # at the source's natural waist, and fit its radial outline to skin.
    center=arm.matrix_world@arm.pose.bones['Hips'].head
    oldz=(min(p.z for p in pts[:24])+max(p.z for p in pts[:24]))/2
    dz=zmid-oldz;fitted=0
    # The source belt is a seam, so the newly authored ring would overlap
    # and obscure it. Keep the original strap, remove the redundant loop.
    # Reattach buckle near front band, not hidden on a separate lower waist.
    buckle=pts[24:]
    low=min(p.y for p in buckle)
    for i,p0 in enumerate(buckle,24):
        p=p0.copy();p.z+=dz
        loc,n,_,_=bvh.ray_cast(Vector((p.x,3.0*scale,p.z)),Vector((0,-1,0)),6*scale)
        if loc:p.y=loc.y+.032*scale+min(.045*scale,p.y-low)
        obj.data.vertices[i].co=skin_matrix(arm,obj,obj.data.vertices[i]).inverted()@p
    bm=bmesh.new();bm.from_mesh(obj.data)
    bmesh.ops.delete(bm,geom=[v for v in bm.verts if v.index<24],context='VERTS')
    bm.to_mesh(obj.data);bm.free();obj.data.update()
    print('FIT_BELT_BUCKLE',obj.name,'waist_z',zmid,flush=True)

def polish(arm,chief):
    body=next(o for o in bpy.context.scene.objects if o.name=='Orc')
    # Reset to already baked exact neutral standing pose.
    idle=bpy.data.actions['Idle'];arm.animation_data.action=idle;arm.animation_data.use_nla=False
    for t in arm.animation_data.nla_tracks:t.mute=True
    bpy.context.scene.frame_set(int(idle.frame_range[0])+4);bpy.context.view_layer.update()
    waist=remove_old_belt(body)
    if chief:bulk_chief(arm,body)
    bpy.context.view_layer.update();bvh=body_bvh(body)
    chest=next(o for o in bpy.context.scene.objects if o.name in ['ScoutLeatherHarness','ChiefLayeredChestArmor'])
    belt=next(o for o in bpy.context.scene.objects if o.name in ['ScoutUtilityBelt','ChiefWarBelt'])
    fit_chest(arm,chest,bvh,chief);fit_belt(arm,belt,bvh,waist,chief)
    bpy.context.view_layer.update()
def export(name):
    path=OUT/(name+'.glb')
    bpy.ops.export_scene.gltf(filepath=str(path),export_format='GLB',export_animations=True,export_animation_mode='NLA_TRACKS',export_skins=True,export_force_sampling=True,export_apply=False)
    raw=path.read_bytes();l,_=struct.unpack_from('<II',raw,12);doc=json.loads(raw[20:20+l]);tri=sum(doc['accessors'][p.get('indices',p['attributes']['POSITION'])]['count']//3 for m in doc['meshes'] for p in m['primitives'])
    return {'triangles':tri,'animations':{a['name']:len(a['channels']) for a in doc['animations']},'sha256':hashlib.sha256(raw).hexdigest(),'bytes':len(raw)}
if __name__=='__main__':
    # Import only reusable studio() from original builder, not its build loops.
    source=(ROOT/'art/goblin_pilots_blender_v13.py').read_text().split('\nfor chief in [False,True]:',1)[0]
    source=source.replace('scene.cycles.samples=20','scene.cycles.samples=12').replace('resolution_x=900;scene.render.resolution_y=900','resolution_x=720;scene.render.resolution_y=720')
    ns={'__file__':str(ROOT/'art/goblin_pilots_blender_v13.py')};exec(source,ns)
    result={}
    for chief in [False,True]:
        name='pilot_giant_goblin_chief' if chief else 'pilot_goblin_scout'
        bpy.ops.wm.open_mainfile(filepath=str(QA/(name+'.blend')))
        arm=next(o for o in bpy.context.scene.objects if o.type=='ARMATURE')
        polish(arm,chief)
        bpy.ops.wm.save_as_mainfile(filepath=str(QA/(name+'.blend')))
        arm.animation_data.action=None;arm.animation_data.use_nla=True
        for t in arm.animation_data.nla_tracks:t.mute=False
        bpy.context.scene.frame_set(0)
        result[name]=export(name);print('FIT_GLB',name,result[name],flush=True)
    for chief in [False,True]:
        name='pilot_giant_goblin_chief' if chief else 'pilot_goblin_scout'
        bpy.ops.wm.open_mainfile(filepath=str(QA/(name+'.blend')))
        arm=next(o for o in bpy.context.scene.objects if o.type=='ARMATURE')
        result[name]['idle_world_bounds']=ns['studio'](arm,bpy.data.actions['Idle'],[o for o in bpy.context.scene.objects if o.type=='MESH'],chief)
    (QA/'goblin-pilot-final-fit.json').write_text(json.dumps(result,indent=2))
