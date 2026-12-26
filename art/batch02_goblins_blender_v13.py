"""Batch 2: four independent skinned goblin variants, using approved CC0 base.
Blender 4.3.2. Original manufactured props, role-specific action clips, PBR.
"""
import bpy, math, json, struct, hashlib, sys, os
from math import sin,cos,pi
from mathutils import Vector,Matrix,Quaternion,Euler
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1];OUT=ROOT/'assets/actors';QA=ROOT/'QA/v13/batch02';QA.mkdir(parents=True,exist_ok=True)
src=(ROOT/'art/goblin_pilots_blender_v13.py').read_text().split('\nfor chief in [False,True]:',1)[0]
ns={'__file__':str(ROOT/'art/goblin_pilots_blender_v13.py')};exec(src,ns)
Gear=ns['Gear'];mat=ns['mat'];bp=ns['bp'];get_pose=ns['get_pose']
sys.path.insert(0,str(ROOT/'art'));import goblin_fit_polish_v13 as fit
MODELS=[('b02_10_goblin_archer','archer'),('b02_11_goblin_shaman','shaman'),('b02_12_goblin_wolf_rider','rider'),('b02_13_armored_hobgoblin','hobgoblin')]
def material_palette(role):
    return {'skin':mat(role+' muted olive',(.25,.31,.15),.9,0,31),'leather':mat(role+' worn leather',(.22,.12,.056),.90,0,32),'hide':mat(role+' charcoal hide',(.105,.09,.065),.96,0,33),'cloth':mat(role+' faded cloth',(.18,.20,.13),.93,0,34),'iron':mat(role+' forged steel',(.27,.29,.30),.72,.66,35),'edge':mat(role+' polished edge',(.58,.57,.51),.61,.80,36),'brass':mat(role+' old brass',(.50,.32,.10),.77,.65,37),'wood':mat(role+' aged yew',(.29,.17,.073),.91,0,38),'ivory':mat(role+' ivory',(.58,.51,.38),.89,0,39),'rope':mat(role+' flax cord',(.64,.52,.32),.96,0,40),'emerald':mat(role+' emerald focus',(.10,.45,.20),.43,.12,41,(.06,.56,.18)),'feather':mat(role+' raven feather',(.10,.12,.12),.88,0,42),'fur':mat(role+' dark wolf coat',(.105,.125,.12),.97,0,43),'fur2':mat(role+' gray fur ruff',(.19,.21,.19),.95,0,44),'nose':mat(role+' black muzzle',(.042,.038,.034),.8,0,45),'eye':mat(role+' amber predatory eye',(.7,.37,.04),.55,0,46,(.5,.14,.015))}
def clear_role_props(role):
    keep={'Orc','ScoutSculptedFace','ScoutUtilityBelt'}
    for obj in list(bpy.context.scene.objects):
        if obj.type=='MESH' and obj.name not in keep:bpy.data.objects.remove(obj,do_unlink=True)
def shape_body(arm,body,role):
    # Role-specific actual sculpted shape, preserving skin and skeleton joints.
    factors={'archer':(.83,.89),'shaman':(.94,.94),'rider':(.91,.93),'hobgoblin':(1.16,1.13)}
    torsofac,armfac=factors[role]
    pts=fit.posed_points(body);names={g.index:g.name for g in body.vertex_groups}
    for v,p in zip(body.data.vertices,pts):
        w={names[g.group]:g.weight for g in v.groups}
        t=sum(w.get(x,0.) for x in ['Torso','Abdomen','Hips'])
        if t>.1 and w.get('Head',0)+w.get('Neck',0)<.10:
            cy=sum(w.get(x,0)*(arm.matrix_world@arm.pose.bones[x].head).y for x in ['Torso','Abdomen','Hips'])/t
            p.x*=1+(torsofac-1)*min(1,t);p.y=cy+(p.y-cy)*(1+(torsofac-1)*min(1,t))
        bone=max(['UpperArm.L','UpperArm.R','LowerArm.L','LowerArm.R'],key=lambda n:w.get(n,0))
        if w.get(bone,0)>.16:
            b=arm.pose.bones[bone];h=arm.matrix_world@b.head;tail=arm.matrix_world@b.tail;axis=(tail-h).normalized();d=p-h;a=axis*d.dot(axis);p=h+a+(d-a)*(1+(armfac-1)*w[bone])
        if t>.1 or w.get(bone,0)>.16:
            try:v.co=fit.skin_matrix(arm,body,v).inverted()@p
            except ValueError:pass
    body.data.update();bpy.context.view_layer.update()
def add_role_gear(arm,role,ma):
    H,T,Hip=bp(arm,'Head'),bp(arm,'Torso'),bp(arm,'Hips')
    h=Gear('Head',arm,role.title()+' Headgear',ma)
    if role=='archer':
        # Asymmetric taper hood, leather cap turned around ears.
        h.loft(H+Vector((0,-.04,.13)),[(0,.23,.20),(.09,.25,.22),(.19,.18,.16),(.26,.05,.06)],'hide',10)
        h.loft(H+Vector((0,-.02,.14)),[(0,.245,.212),(.032,.247,.215)],'leather',10)
    elif role=='shaman':
        h.loft(H+Vector((0,-.045,.12)),[(0,.225,.205),(.10,.24,.20),(.23,.14,.15),(.30,.025,.03)],'cloth',10)
        h.loft(H+Vector((0,-.03,.16)),[(0,.245,.22),(.037,.245,.22)],'leather',10)
        for side in [-1,1]:
            for i in range(2):
                p=H+Vector((side*(.13+i*.045),-.09,.24+i*.026))
                h.prism(p,[(0,0),(side*.12,.06),(side*.18,.20),(side*.04,.15)],.016,'feather')
    elif role=='hobgoblin':
        h.loft(H+Vector((0,-.015,.13)),[(0,.245,.235),(.085,.261,.25),(.17,.22,.20),(.23,.11,.12)],'iron',10)
        h.loft(H+Vector((0,-.005,.14)),[(0,.258,.24),(.031,.26,.245)],'brass',10)
        for side in [-1,1]:
            h.prism(H+Vector((side*.22,.10,.04)),[(-.065,.09),(.065,.09),(.07,-.11),(0,-.15),(-.05,-.06)],.046,'iron')
    else:
        h.loft(H+Vector((0,-.015,.16)),[(0,.25,.23),(.07,.25,.23),(.14,.22,.21),(.17,.08,.10)],'iron',10)
        h.loft(H+Vector((0,-.02,.17)),[(0,.255,.235),(.028,.258,.237)],'leather',10)
    h.finish()
    torso=Gear('Torso',arm,role.title()+' Fitted Chest',ma)
    # Fit to posed skin through same tested surface projection as Batch 1.
    front=T+Vector((0,.20,.015))
    if role=='archer':
        for side in [-1,1]:
            torso.tube(front+Vector((side*.19,0,.18)),front+Vector((-side*.19,.01,-.16)),.029,.029,'leather',6)
        torso.prism(front+Vector((0,.035,-.025)),[(-.20,.08),(.20,.08),(.15,-.10),(-.15,-.10)],.04,'hide')
    elif role=='shaman':
        torso.loft(T+Vector((0,0,.11)),[(0,.24,.19),(.06,.27,.21),(.12,.21,.16)],'hide',10)
        for side in [-1,1]:torso.tube(front+Vector((side*.13,0,.14)),front+Vector((side*.10,0,-.12)),.025,.028,'rope',6)
        torso.ellipsoid(front+Vector((0,.045,-.01)),(.045,.022,.055),'emerald',8,4)
    else:
        for i in range(2):
            c=front+Vector((0,0,-i*.10))
            torso.prism(c,[(-.22,.07),(0,.10),(.22,.07),(.19,-.07),(0,-.10),(-.19,-.07)],.043,'iron')
            torso.prism(c+Vector((0,.027,.025)),[(-.16,0),(0,.03),(.16,0),(.14,-.02),(0,-.02),(-.14,-.02)],.012,'brass')
    chest=torso.finish()
    if role!='shaman':
        body=next(o for o in bpy.context.scene.objects if o.name=='Orc')
        fit.fit_chest(arm,chest,fit.body_bvh(body),False)
    if role in ['rider','hobgoblin']:
        for side in ['L','R']:
            sh=Gear('UpperArm.'+side,arm,role+' shoulder '+side,ma);p=bp(arm,'UpperArm.'+side)
            sh.ellipsoid(p+Vector((-.025 if side=='L' else .025,.03,.02)),(.14,.13,.075),'iron',6,3);sh.finish()
    if role=='archer':
        # Recurve bow and real string, hand attached; separate quiver on torso.
        p=bp(arm,'Middle1.L');bow=Gear('Middle1.L',arm,'Yew Recurve Bow',ma)
        center=p+Vector((0,.015,.02))
        shape=[center+Vector((0,.07,-.34)),center+Vector((0,-.005,-.26)),center+Vector((0,-.064,-.12)),center,center+Vector((0,-.064,.12)),center+Vector((0,-.005,.26)),center+Vector((0,.07,.34))]
        for i in range(len(shape)-1):
            bow.tube(shape[i],shape[i+1],.016 if i in [0,5] else .025,.016 if i in [0,5] else .025,'wood',6)
        bow.tube(shape[0],shape[-1],.004,.004,'rope',5);bow.tube(center-Vector((0,0,.045)),center+Vector((0,0,.045)),.036,.036,'leather',8);bow.finish()
        q=Gear('Torso',arm,'Archer Back Quiver',ma);p=T+Vector((.13,-.26,-.13));p2=T+Vector((.25,-.26,.25))
        q.tube(p,p2,.073,.096,'leather',10);q.tube(p2-Vector((0,0,.022)),p2+Vector((0,0,.03)),.101,.101,'brass',10)
        for i in range(4):
            c=p2+Vector(((i-1.5)*.036,(-1)**i*.025,.02))
            q.tube(c-Vector((0,0,.08)),c+Vector((0,0,.18+i*.012)),.006,.006,'wood',5);q.prism(c+Vector((0,0,.14)),[(-.025,0),(.025,0),(.023,.06),(-.016,.03)],.010,'feather')
        q.finish()
    elif role=='shaman':
        p=bp(arm,'Middle1.R');st=Gear('Middle1.R',arm,'Gnarled Emerald Staff',ma)
        pts=[p+Vector((0,.02,-.38)),p+Vector((-.02,0,-.18)),p,p+Vector((.052,.012,.24)),p+Vector((.00,.015,.46)),p+Vector((-.03,.02,.56))]
        for i in range(len(pts)-1):st.tube(pts[i],pts[i+1],.025+.004*(i%2),.027,'wood',7)
        c=pts[-1]+Vector((0,0,.11));st.ellipsoid(c,(.078,.075,.08),'emerald',8,4)
        for side in [-1,1]:
            st.tube(pts[-2],c+Vector((side*.095,0,-.04)),.024,.015,'wood',6)
            st.tube(c+Vector((side*.095,0,-.04)),c+Vector((side*.07,0,.05)),.015,.009,'wood',6)
        st.finish()
        robe=Gear('Hips',arm,'Split Ragged Shaman Skirt',ma)
        robe.prism(Hip+Vector((0,.28,-.11)),[(-.12,.31),(.12,.31),(.10,-.16),(.02,-.20),(-.10,-.14)],.026,'cloth')
        robe.prism(Hip+Vector((0,-.21,-.10)),[(-.13,.29),(.13,.29),(.10,-.17),(-.10,-.17)],.024,'cloth');robe.finish()
    else:
        p=bp(arm,'Middle1.R');sw=Gear('Middle1.R',arm,role+' Iron Short Sword',ma)
        sw.tube(p+Vector((0,0,-.10)),p+Vector((0,0,.05)),.026,.026,'leather',7)
        sw.tube(p+Vector((-.09,0,.06)),p+Vector((.09,0,.06)),.022,.021,'brass',8)
        sw.prism(p+Vector((0,0,.07)),[(-.05,0),(.05,0),(.049,.35),(0,.44),(-.049,.35)],.038,'iron')
        sw.prism(p+Vector((0,.023,.07)),[(0,0),(.05,0),(.049,.35),(0,.44),(.017,.30)],.012,'edge');sw.finish()
        if role=='hobgoblin':
            p=bp(arm,'LowerArm.L')+Vector((-.015,.08,-.11));sh=Gear('LowerArm.L',arm,'Round Ironwood Shield',ma)
            for radius,y,depth,k in [(.265,.04,.07,'iron'),(.224,.095,.035,'wood')]:
                sh.tube(p+Vector((0,y-depth/2,0)),p+Vector((0,y+depth/2,0)),radius,radius,k,12)
            sh.ellipsoid(p+Vector((0,.125,0)),(.07,.035,.07),'brass',8,4)
            for i in range(6):
                a=i*pi/3;sh.ellipsoid(p+Vector((.23*cos(a),.099,.23*sin(a))),(.018,.013,.018),'brass',4,3)
            sh.finish()
def arm_direction(arm,bname,target):
    b=arm.pose.bones[bname]
    world=arm.matrix_world@b.matrix
    head=arm.matrix_world@b.head;tail=arm.matrix_world@b.tail
    a=(tail-head).normalized();d=(Vector(target)-head).normalized()
    rot=a.rotation_difference(d).to_matrix().to_4x4()
    world=Matrix.Translation(head)@rot@Matrix.Translation(-head)@world
    b.matrix=arm.matrix_world.inverted()@world;bpy.context.view_layer.update()
def custom_attack(arm,role):
    if role not in ('archer','shaman'):return
    idle=bpy.data.actions['Idle'];attack=bpy.data.actions['Attack']
    get_pose(arm,idle)
    base={b.name:b.matrix_basis.copy() for b in arm.pose.bones}
    samples=[]
    for frame,phase in [(0,0),(7,1),(13,2),(17,1),(25,0)]:
        for b in arm.pose.bones:b.matrix_basis=base[b.name]
        bpy.context.view_layer.update()
        if phase:
            shoulder=bp(arm,'UpperArm.L')
            if role=='archer':
                arm_direction(arm,'UpperArm.L',shoulder+Vector((-.04,.31,.00)))
                arm_direction(arm,'LowerArm.L',bp(arm,'LowerArm.L')+Vector((.04,.23,.00)))
                arm_direction(arm,'UpperArm.R',bp(arm,'UpperArm.R')+Vector((.10,.28,.04)))
                target=bp(arm,'Middle1.L')+Vector((.13,-(.20 if phase==2 else .08),.08))
                arm_direction(arm,'LowerArm.R',target)
            else:
                arm_direction(arm,'UpperArm.R',bp(arm,'UpperArm.R')+Vector((.10,.13,.29)))
                arm_direction(arm,'LowerArm.R',bp(arm,'LowerArm.R')+Vector((-.03,.10,.22)))
                arm_direction(arm,'UpperArm.L',shoulder+Vector((-.18,.20,.01)))
                arm_direction(arm,'LowerArm.L',bp(arm,'LowerArm.L')+Vector((-.05,.20,.08)))
        samples.append((frame,{b.name:b.matrix_basis.decompose() for b in arm.pose.bones}))
    for f in list(attack.fcurves):attack.fcurves.remove(f)
    for b in arm.pose.bones:
        for n,(prop,dim) in enumerate([('location',3),('rotation_quaternion',4),('scale',3)]):
            for i in range(dim):
                f=attack.fcurves.new('pose.bones["'+b.name+'"].'+prop,index=i)
                for frame,vals in samples:f.keyframe_points.insert(frame,vals[b.name][n][i]).interpolation='BEZIER'
    get_pose(arm,idle)
def render_studio(arm,name):
    # Reuse exact studio light/camera treatment from accepted pilots.
    text=src[src.index('def studio('):src.index('\ndef build(')]
    text=text.replace("label='chief' if chief else 'scout'","label=review_id").replace("f'pilot-{label}-{suffix}.png'","f'{label}-{suffix}.png'").replace("scene.cycles.samples=20","scene.cycles.samples=12").replace("resolution_x=900;scene.render.resolution_y=900","resolution_x=720;scene.render.resolution_y=720")
    scope=dict(ns);scope['QA']=QA;scope['review_id']=name;exec(text,scope)
    return scope['studio'](arm,bpy.data.actions['Idle'],[o for o in bpy.context.scene.objects if o.type=='MESH'],False)
def stats(path):
    raw=path.read_bytes();l,_=struct.unpack_from('<II',raw,12);d=json.loads(raw[20:20+l])
    tri=sum(d['accessors'][p.get('indices',p['attributes']['POSITION'])]['count']//3 for m in d['meshes'] for p in m['primitives'])
    return {'triangles':tri,'animations':{a['name']:len(a['channels']) for a in d['animations']},'skins':len(d.get('skins',[])),'bytes':len(raw),'sha256':hashlib.sha256(raw).hexdigest()}
def export_model(arm,name):
    for rig in [o for o in bpy.context.scene.objects if o.type=='ARMATURE']:
        rig.animation_data.action=None
        rig.animation_data.use_nla=True
        for t in rig.animation_data.nla_tracks:t.mute=False
    bpy.context.scene.frame_set(0)
    path=OUT/(name+'.glb')
    bpy.ops.export_scene.gltf(filepath=str(path),export_format='GLB',export_animations=True,export_animation_mode='NLA_TRACKS',export_skins=True,export_force_sampling=True,export_apply=False)
    d=stats(path);print('B02_GLB',name,d,flush=True);return d
def build_variant(name,role):
    bpy.ops.wm.open_mainfile(filepath=str(ROOT/'QA/v13/pilot_goblin_scout.blend'))
    arm=next(o for o in bpy.context.scene.objects if o.type=='ARMATURE')
    get_pose(arm,bpy.data.actions['Idle'])
    clear_role_props(role)
    shape_body(arm,next(o for o in bpy.context.scene.objects if o.name=='Orc'),role)
    add_role_gear(arm,role,material_palette(role))
    custom_attack(arm,role)
    # The taller hobgoblin scales only the outer scene node, maintaining
    # exact original skeleton dimensions, animation and ground contact.
    if role=='hobgoblin':
        outer=next(o for o in bpy.context.scene.objects if o.name=='ActorAligned')
        outer.scale*=1.29
    if role=='rider':
        import batch02_wolf_mount_v13 as wm
        wm.create_mount(arm,material_palette(role),Gear)
    get_pose(arm,bpy.data.actions['Idle'])
    bpy.context.view_layer.update()
    bpy.ops.wm.save_as_mainfile(filepath=str(QA/(name+'.blend')))
    d=export_model(arm,name)
    return d
if __name__=='__main__':
    result={}
    sel=[x for x in MODELS if (not os.getenv('B02_ROLE') or x[1]==os.getenv('B02_ROLE'))]
    for name,role in sel:
        result[name]=build_variant(name,role)
        (QA/('stats-'+role+'.json')).write_text(json.dumps(result[name],indent=2))
    for name,role in sel:
        bpy.ops.wm.open_mainfile(filepath=str(QA/(name+'.blend')))
        arm=next(o for o in bpy.context.scene.objects if o.type=='ARMATURE' and o.name=='CharacterArmature')
        result[name]['idle_world_bounds']=render_studio(arm,name)
        (QA/('stats-'+role+'.json')).write_text(json.dumps(result[name],indent=2))
