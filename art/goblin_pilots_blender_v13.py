"""Batch 1 actual Blender pilot pair from the game's CC0 Quaternius Orc rig.
Two authored variants only. Adapt existing organic topology, retain reusable
skeletal motions, and build new low-poly skinned manufactured equipment.
Run: blender -b -t 4 --python art/goblin_pilots_blender_v13.py
"""
import bpy, bmesh, math, json, struct, os, random
from mathutils import Vector, Matrix, Quaternion
from pathlib import Path
from math import pi,sin,cos,sqrt
import numpy as np
ROOT=Path(__file__).resolve().parents[1]
OUT=ROOT/'assets/actors'
QA=ROOT/'QA/v13';QA.mkdir(parents=True,exist_ok=True)
DETAILS=[]
def mat(name,c,rough=.8,metal=0,seed=0,emission=None):
    m=bpy.data.materials.new(name);m.use_nodes=True
    bs=m.node_tree.nodes.get('Principled BSDF')
    bs.inputs['Roughness'].default_value=rough;bs.inputs['Metallic'].default_value=metal
    # Original subtle PBR color texture (seamless tiled noise), no external scrape.
    N=128;rng=np.random.default_rng(seed+51);Y,X=np.mgrid[0:N,0:N]
    noise=.88+.07*np.sin(X*.3+Y*.24)+.055*np.cos(X*.11-Y*.13)+rng.normal(0,.045,(N,N))
    texture=np.empty((N,N,4),dtype=np.float32)
    for i in range(3):texture[:,:,i]=np.clip(c[i]*noise,0,1)
    texture[:,:,3]=1
    img=bpy.data.images.new(name.replace(' ','_'),width=N,height=N,alpha=True);img.pixels.foreach_set(texture.ravel());img.pack()
    tex=m.node_tree.nodes.new('ShaderNodeTexImage');tex.image=img;m.node_tree.links.new(tex.outputs['Color'],bs.inputs['Base Color'])
    m.diffuse_color=(*c,1)
    if emission:
        bs.inputs['Emission Color'].default_value=(*emission,1);bs.inputs['Emission Strength'].default_value=.27
    return m

class Gear:
    def __init__(self,bone,arm,name,mats):
        self.bone=bone;self.arm=arm;self.name=name;self.mats=mats;self.v=[];self.f=[];self.mi=[]
    def mesh(self,v,f,key):
        o=len(self.v);self.v.extend([Vector(x) for x in v]);self.f.extend([tuple(o+i for i in p) for p in f]);self.mi.extend([key]*len(f))
    def tube(self,a,b,r0,r1,key,segments=8):
        a=Vector(a);b=Vector(b);d=(b-a).normalized()
        x=d.cross(Vector((0,1,0)))
        if x.length<.05:x=d.cross(Vector((1,0,0)))
        x.normalize();y=d.cross(x).normalized()
        v=[p+r*(x*cos(i*2*pi/segments)+y*sin(i*2*pi/segments)) for p,r in [(a,r0),(b,r1)] for i in range(segments)]
        f=[(i,(i+1)%segments,(i+1)%segments+segments,i+segments) for i in range(segments)]
        f.extend([tuple(reversed(range(segments))),tuple(range(segments,2*segments))])
        self.mesh(v,f,key)
    def ellipsoid(self,center,scale,key,segments=10,rings=5):
        center=Vector(center);v=[center+Vector((0,0,-scale[2]))]
        for j in range(1,rings):
            a=-pi/2+j*pi/rings
            for i in range(segments):
                t=i*2*pi/segments;v.append(center+Vector((scale[0]*cos(a)*cos(t),scale[1]*cos(a)*sin(t),scale[2]*sin(a))))
        v.append(center+Vector((0,0,scale[2])))
        f=[(0,1+(i+1)%segments,1+i) for i in range(segments)]
        for j in range(rings-2):
            for i in range(segments):
                p=1+j*segments+i;q=1+j*segments+(i+1)%segments;f.append((p,q,q+segments,p+segments))
        for i in range(segments):f.append((len(v)-1,1+(rings-2)*segments*1+i,1+(rings-2)*segments*1+(i+1)%segments))
        self.mesh(v,f,key)
    def prism(self,center,points,depth,key):
        # x/z polygon, thickness along y. Real bevel ridge added externally.
        center=Vector(center);n=len(points)
        v=[center+Vector((p[0],d,p[1])) for d in [-depth/2,depth/2] for p in points]
        f=[tuple(range(n-1,-1,-1)),tuple(range(n,2*n))]
        for i in range(n):
            j=(i+1)%n;f.append((i,j,j+n,i+n))
        self.mesh(v,f,key)
    def loft(self,center,rings,key,segments=10):
        center=Vector(center);v=[center+Vector((rx*cos(i*2*pi/segments),ry*sin(i*2*pi/segments),z)) for z,rx,ry in rings for i in range(segments)]
        f=[]
        for j in range(len(rings)-1):
            for i in range(segments):
                p=j*segments+i;q=j*segments+(i+1)%segments;f.append((p,q,q+segments,p+segments))
        f.extend([tuple(reversed(range(segments))),tuple(range((len(rings)-1)*segments,len(rings)*segments))]);self.mesh(v,f,key)
    def finish(self):
        # Gear authored in visible idle world coordinates. Transform into the
        # actual source rig bind pose so the same joints deform it correctly.
        a=self.arm;pb=a.pose.bones[self.bone]
        inv=a.matrix_world@pb.bone.matrix_local@pb.matrix.inverted()@a.matrix_world.inverted()
        vs=[inv@v for v in self.v]
        mesh=bpy.data.meshes.new(self.name);mesh.from_pydata(vs,[],self.f);mesh.update()
        obj=bpy.data.objects.new(self.name,mesh);bpy.context.scene.collection.objects.link(obj)
        keys=list(dict.fromkeys(self.mi))
        for key in keys:mesh.materials.append(self.mats[key])
        # Procedurally author UVs for actual PBR textured accessory surfaces.
        uv=mesh.uv_layers.new(name="UVMap")
        for poly,key in zip(mesh.polygons,self.mi):
            poly.material_index=keys.index(key);poly.use_smooth=(len(poly.vertices)==4)
            for li in poly.loop_indices:
                v=mesh.vertices[mesh.loops[li].vertex_index].co;uv.data[li].uv=(v.x*2+v.y*.4,v.z*2+v.y*.7)
        vg=obj.vertex_groups.new(name=self.bone);vg.add(list(range(len(mesh.vertices))),1.0,'REPLACE')
        obj.parent=a;obj.matrix_parent_inverse=a.matrix_world.inverted();obj.matrix_world=Matrix.Identity(4)
        mod=obj.modifiers.new("ActualGoblinJointSkin","ARMATURE");mod.object=a
        return obj

def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
def get_pose(arm,action):
    for tr in arm.animation_data.nla_tracks:tr.mute=True
    arm.animation_data.action=action
    if hasattr(action,'slots') and len(action.slots):
        arm.animation_data.action_slot=action.slots[0]
    if hasattr(arm.animation_data,'use_nla'):arm.animation_data.use_nla=False
    bpy.context.scene.frame_set(int(action.frame_range[0])+4);bpy.context.view_layer.update()
def bp(arm,name):return arm.matrix_world@arm.pose.bones[name].head
def edit_body(obj,arm,chief):
    # Modify the actual licensed T-pose skin, preserving its groups and bone
    # animation. Narrow face, reduce the exaggerated source hair/eyes, draw
    # scout shoulders inward; chief gets bulkier chest and upper arms.
    m=obj.matrix_world;inv=m.inverted()
    head=arm.matrix_world@arm.data.bones['Head'].head_local
    torso=arm.matrix_world@arm.data.bones['Torso'].head_local
    hips=arm.matrix_world@arm.data.bones['Hips'].head_local
    h=float((head-hips).length)
    sc=h/.59
    group_by_index={g.index:g.name for g in obj.vertex_groups}
    matnames=[q.name.lower() for q in obj.data.materials]
    v_material=[set() for _ in obj.data.vertices]
    for poly in obj.data.polygons:
        for v in poly.vertices:v_material[v].add(matnames[poly.material_index])
    for v in obj.data.vertices:
        pos=m@v.co
        weights={group_by_index.get(g.group,''):g.weight for g in v.groups}
        headw=weights.get('Head',0.0)+weights.get('Neck',0.0)*.20
        if headw>.20:
            d=pos-head;f=min(1,headw)
            # Narrow bulky cheeks, retain/raw sharpen original pointed ears.
            width=.89 if chief else .76
            sharp=abs(d.x)>.24*sc
            d.x*= (1.07 if sharp else width)
            if sharp:d.z+=.026*sc
            d.y*=.86 if not chief else .94
            d.z*=.92
            pos=pos.lerp(head+d,f*.82)
        tw=weights.get('Torso',0)+weights.get('Abdomen',0)+weights.get('Hips',0)
        if tw>.25 and not headw>.2:
            fac=1.13 if chief else .83
            pos.x=torso.x+(pos.x-torso.x)*(1+(fac-1)*min(1,tw))
            pos.y=torso.y+(pos.y-torso.y)*(1+(.10 if chief else -.12)*min(1,tw))
        armw=sum(v0 for name,v0 in weights.items() if 'Arm.' in name)
        if armw>.30 and chief:
            # Broader upper-arm cross sections without moving their joints.
            pos.y=torso.y+(pos.y-torso.y)*1.07
            pos.z=pos.z+(pos.z-torso.z)*.055*min(1,armw)
        handw=sum(q for k,q in weights.items() if any(t in k for t in ['Hand.','Middle','Index','Pinky','Thumb']))
        if handw>.25:
            side='R' if pos.x>head.x else 'L'
            b=arm.data.bones.get('Hand.'+side) or arm.data.bones.get('Middle1.'+side)
            if b:
                center=arm.matrix_world@b.head_local
                pos=pos.lerp(center+(pos-center)*(.76 if chief else .68),min(1,handw))
        v.co=inv@pos
    # Remove the exaggerated tuft/hair and let the authored headgear read.
    bm=bmesh.new();bm.from_mesh(obj.data)
    hairs=[f for f in bm.faces if any(k in matnames[f.material_index] for k in ['orc_hair','orc_mouth','tongue','eye_white','eye_black'])]
    bmesh.ops.delete(bm,geom=hairs,context='FACES_ONLY')
    loose=[v for v in bm.verts if not v.link_faces]
    if loose:bmesh.ops.delete(bm,geom=loose,context='VERTS')
    bm.to_mesh(obj.data);bm.free()
    for p in obj.data.polygons:p.use_smooth=True

def materials(body,chief):
    skin=(.28,.33,.15) if chief else (.23,.29,.16)
    gear={
      'skin':mat('Weathered olive skin',skin,.92,0,1),
      'skin2':mat('Olive leathery hide',(.36,.37,.18),.92,0,2),
      'dark':mat('Dark dried mouth leather',(.075,.038,.035),.98,0,3),
      'iris':mat('Amber ochre eye',(.67,.41,.13),.63,0,4,(.20,.09,.014)),
      'pupil':mat('Black iris',(.033,.029,.022),.68,0,5),
      'bone':mat('Old ivory tines',(.66,.58,.43),.9,0,6),
      'leather':mat('Scuffed dark brown leather',(.22,.14,.075),.96,0,7),
      'leather2':mat('Stitched russet leather',(.38,.23,.10),.93,0,8),
      'cloth':mat('Tattered olive charcoal cloth',(.14,.17,.12),.98,0,9),
      'iron':mat('Pitted forged dark iron',(.31,.30,.29),.79,.67,10),
      'rust':mat('Oxidized iron brown',(.34,.24,.16),.88,.48,11),
      'edge':mat('Worn polished iron edge',(.59,.57,.51),.65,.74,12),
      'brass':mat('Aged dark brass',(.58,.37,.12),.78,.62,13),
      'rope':mat('Rough linen thread',(.54,.43,.29),.97,0,14),
      'wood':mat('Weathered dark ash wood',(.27,.18,.09),.91,0,15)
    }
    for i,m in enumerate(list(body.data.materials)):
        n=m.name.lower()
        key='skin'
        if 'mouth' in n or 'tongue' in n:key='dark'
        elif 'eye_white' in n:key='iris'
        elif 'eye_black' in n:key='pupil'
        elif 'gold' in n:key='bone'
        elif 'belt' in n:key='leather'
        elif 'secondary' in n:key='skin'
        body.data.materials[i]=gear[key]
    return gear

def sculpt_gear(arm,chief,mats,h):
    s=h/1.389
    H=bp(arm,'Head');T=bp(arm,'Torso');Hip=bp(arm,'Hips')
    objs=[]
    # Rebuild the face around exposed anatomical sockets instead of the
    # source's exaggerated smile: shallow recessed amber eyes, heavy brows,
    # muscular cheek ridges, a hooked nose, and a narrow closed snarl.
    face=Gear('Head',arm,'ChiefSculptedFace' if chief else 'ScoutSculptedFace',mats)
    for side in [-1,1]:
        c=H+Vector((side*.12*s,.245*s,.145*s))
        face.ellipsoid(c,(.085*s,.060*s,.054*s),'dark',8,4)
        face.ellipsoid(c+Vector((side*.006*s,.044*s,.001*s)),(.040*s,.015*s,.016*s),'iris',8,3)
        face.ellipsoid(c+Vector((side*.006*s,.058*s,.001*s)),(.011*s,.004*s,.013*s),'pupil',6,3)
        brow=c+Vector((0,.030*s,.044*s))
        face.tube(brow+Vector((-side*.07*s,0,-.018*s)),brow+Vector((side*.08*s,-.015*s,.026*s)),.045*s,.032*s,'skin',7)
        face.ellipsoid(c+Vector((side*.045*s,-.040*s,-.067*s)),(.103*s,.038*s,.096*s),'skin',8,4)
    face.prism(H+Vector((0,.29*s,.061*s)),[(-.037*s,.06*s),(.035*s,.06*s),(.052*s,-.050*s),(0,-.074*s),(-.052*s,-.05*s)],.075*s,'skin')
    face.ellipsoid(H+Vector((0,.24*s,-.052*s)),(.205*s,.114*s,.107*s),'skin',12,5)
    face.tube(H+Vector((-.12*s,.341*s,-.070*s)),H+Vector((.12*s,.342*s,-.097*s)),.013*s,.012*s,'dark',7)
    if chief:
        for side in [-1,1]:
            p=H+Vector((side*.095*s,.322*s,-.08*s));face.tube(p,p+Vector((side*.014*s,.024*s,.06*s)),.022*s,.004*s,'bone',7)
    objs.append(face.finish())
    # Scout has a hood/cap folded from dark leather; chief bears a thick
    # irregular war crown. Pointed original ears remain exposed.
    hat=Gear('Head',arm,'ChiefForgedCrown' if chief else 'ScoutLeatherHood',mats)
    if chief:
        c=H+Vector((0,.02*s,.235*s))
        hat.loft(c,[(0,.27*s,.23*s),(.075*s,.30*s,.25*s),(.15*s,.285*s,.24*s)],'iron',12)
        hat.loft(c,[(.07*s,.304*s,.255*s),(.105*s,.304*s,.255*s)],'brass',12)
        for i in range(8):
            a=i*2*pi/8
            p=c+Vector((cos(a)*.285*s,sin(a)*.24*s,.14*s))
            hat.tube(p,p+Vector((cos(a)*.02*s,sin(a)*.02*s,(.21 if i%2==0 else .14)*s)),.058*s,.008*s,'iron',5)
    else:
        c=H+Vector((0,.01*s,.220*s))
        hat.loft(c,[(0,.27*s,.24*s),(.095*s,.24*s,.205*s),(.19*s,.15*s,.13*s),(.24*s,.025*s,.025*s)],'leather',10)
        hat.loft(c,[(.015*s,.275*s,.245*s),(.055*s,.27*s,.24*s)],'leather2',10)
    objs.append(hat.finish())
    # Authored fitted leather breast harness, chest plate, straps and pouch.
    torso=Gear('Torso',arm,'ChiefLayeredChestArmor' if chief else 'ScoutLeatherHarness',mats)
    front=T+Vector((0,.20*s,.035*s))
    for i in range(3 if chief else 2):
        p=front+Vector((0,0,-i*.10*s))
        torso.prism(p,[(-.26*s,.06*s),(0,.10*s),(.26*s,.06*s),(.20*s,-.07*s),(0,-.095*s),(-.20*s,-.07*s)],.045*s,'iron' if chief else 'leather2')
        torso.prism(p+Vector((0,.029*s,.025*s)),[(-.21*s,0),(0,.035*s),(.21*s,0),(.18*s,-.026*s),(0,-.005*s),(-.18*s,-.026*s)],.016*s,'brass' if chief else 'rope')
    if not chief:
        for side in [-1,1]:
            torso.tube(front+Vector((side*.24*s,-.015*s,.20*s)),front+Vector((-side*.20*s,.01*s,-.24*s)),.031*s,.033*s,'leather',6)
        torso.prism(front+Vector((-.18*s,.044*s,-.27*s)),[(-.09*s,.10*s),(.09*s,.10*s),(.08*s,-.10*s),(-.08*s,-.10*s)],.12*s,'leather2')
    objs.append(torso.finish())
    belt=Gear('Hips',arm,'ChiefWarBelt' if chief else 'ScoutUtilityBelt',mats)
    belt.loft(Hip+Vector((0,0,.05*s)),[(-.015*s,.28*s,.215*s),(.075*s,.30*s,.23*s)],'leather',12)
    belt.prism(Hip+Vector((0,.24*s,.07*s)),[(-.073*s,-.035*s),(.073*s,-.035*s),(.073*s,.055*s),(-.073*s,.055*s)],.05*s,'brass')
    objs.append(belt.finish())
    if chief:
        for side in [-1,1]:
            bone='UpperArm.L' if side<0 else 'UpperArm.R'
            shoulder=Gear(bone,arm,'ChiefHornedPauldron_'+bone,mats)
            c=bp(arm,bone)+Vector((side*.15*s,.045*s,.12*s))
            shoulder.ellipsoid(c,(.21*s,.19*s,.17*s),'iron',10,4)
            shoulder.ellipsoid(c+Vector((0,.045*s,-.095*s)),(.20*s,.185*s,.07*s),'rust',10,3)
            for j in range(3):
                shoulder.ellipsoid(c+Vector(((j-1)*.12*s,.15*s,0)),(.026*s,.022*s,.026*s),'brass',6,3)
            p0=c+Vector((side*.10*s,.01*s,.11*s));p1=p0+Vector((side*.15*s,.025*s,.21*s));p2=p1+Vector((side*.07*s,-.02*s,.23*s))
            shoulder.tube(p0,p1,.103*s,.066*s,'bone',7);shoulder.tube(p1,p2,.066*s,.008*s,'bone',7)
            objs.append(shoulder.finish())
    else:
        # One asymmetric scout leather pauldron/bracer at actual arm bones.
        shoulder=Gear('UpperArm.L',arm,'ScoutSingleShoulderGuard',mats)
        c=bp(arm,'UpperArm.L')+Vector((-.085*s,.03*s,.09*s))
        shoulder.ellipsoid(c,(.17*s,.15*s,.11*s),'leather2',8,3)
        objs.append(shoulder.finish())
    # Held weapons sculpted in true visible position and rigid-weighted to hand.
    hand='Middle1.L' if chief else 'Middle1.R';p=bp(arm,hand)
    weapon=Gear(hand,arm,'HeavyIronBattleAxe' if chief else 'CurvedScoutDagger',mats)
    if chief:
        p0=p+Vector((0,0,-.20*s));p1=p+Vector((-.04*s,0,.80*s))
        weapon.tube(p0,p1,.055*s,.043*s,'wood',8)
        for dz in [-.17,-.10,-.03,.04,.11]:
            weapon.tube(p+Vector((0,0,dz*s)),p+Vector((0,0,(dz+.055)*s)),.063*s,.061*s,'leather',7)
        c=p+Vector((-.05*s,0,.66*s))
        poly=[(.08*s,.16*s),(-.10*s,.21*s),(-.30*s,.31*s),(-.55*s,.29*s),(-.65*s,.16*s),(-.69*s,-.04*s),(-.58*s,-.22*s),(-.36*s,-.21*s),(-.20*s,-.12*s),(.06*s,-.11*s)]
        weapon.prism(c,poly,.090*s,'iron')
        weapon.prism(c+Vector((0,.052*s,0)),[(-.55*s,.29*s),(-.65*s,.16*s),(-.69*s,-.04*s),(-.58*s,-.22*s),(-.49*s,-.18*s),(-.59*s,-.03*s),(-.58*s,.13*s),(-.48*s,.23*s)],.016*s,'edge')
        weapon.tube(c-Vector((0,0,.12*s)),c+Vector((0,0,.16*s)),.085*s,.09*s,'brass',8)
        for q in [-.16,.0,.10]:weapon.ellipsoid(c+Vector((-.20*s,.052*s,q*s)),(.025*s,.022*s,.025*s),'brass',6,3)
    else:
        weapon.tube(p+Vector((0,0,-.12*s)),p+Vector((0,0,.055*s)),.032*s,.028*s,'leather',7)
        weapon.tube(p+Vector((-.078*s,0,.055*s)),p+Vector((.078*s,0,.055*s)),.022*s,.021*s,'brass',7)
        c=p+Vector((0,0,.055*s))
        blade=[(-.045*s,0),(.035*s,0),(.07*s,.11*s),(.14*s,.24*s),(.16*s,.36*s),(.09*s,.31*s),(-.008*s,.20*s),(-.045*s,.10*s)]
        weapon.prism(c,blade,.031*s,'iron')
        weapon.prism(c+Vector((0,.018*s,0)),[(.025*s,.035*s),(.07*s,.11*s),(.14*s,.24*s),(.16*s,.36*s),(.11*s,.29*s),(.038*s,.17*s),(0,.07*s)],.012*s,'edge')
    objs.append(weapon.finish())
    return objs

def action_map(arm):
    wanted={'Idle':'Idle','Walk':'Walk','Run':'Run','Weapon':'Attack','Punch':'Heavy','HitReact':'Hit','Death':'Death'}
    actions={}
    for old in list(bpy.data.actions):
        for key,value in wanted.items():
            if ('|'+key+'_') in old.name:
                old.name=value;old.use_fake_user=True;actions[value]=old;break
    assert all(x in actions for x in ['Idle','Walk','Run','Attack','Hit','Death']),list(actions)
    # Only the real reusable combat/locomotion set is exported.
    root=arm.pose.bones['Root'];rootloc=tuple(root.location);rootrot=tuple(root.rotation_quaternion);rootscale=tuple(root.scale)
    for a in actions.values():
        for prop,vals in [('location',rootloc),('rotation_quaternion',rootrot),('scale',rootscale)]:
            path='pose.bones["Root"].'+prop
            for i,v in enumerate(vals):
                f=a.fcurves.find(path,index=i) or a.fcurves.new(path,index=i)
                if not f.keyframe_points:
                    for frame in [a.frame_range[0],a.frame_range[1]]:f.keyframe_points.insert(frame,v)
    for tr in list(arm.animation_data.nla_tracks):arm.animation_data.nla_tracks.remove(tr)
    for a in list(bpy.data.actions):
        if a.name not in actions:bpy.data.actions.remove(a)
    return actions

def refine_proportions(arm,actions,chief):
    # Scale real deformation bones, so equipment and hand joints share
    # the shorter arm proportions; lengthen thighs/shins and raise hips.
    # Bone local Y points along the leg. Keep independent foot joints grounded.
    root=arm.pose.bones['Root'];body=arm.pose.bones['Body']
    s=2.0 if chief else 1.0
    basis=arm.matrix_world@root.matrix@root.bone.matrix_local.inverted()@body.bone.matrix_local
    lift=basis.to_3x3().inverted()@Vector((0,0,.075*s))
    factors={'Head':(.84,.84,.84) if chief else (.87,.87,.87)}
    for side in ['L','R']:
        factors['UpperArm.'+side]=(.90,.84,.90) if chief else (.84,.77,.84)
        factors['UpperLeg.'+side]=(1.02,1.22,1.02) if chief else (.96,1.26,.96)
        factors['LowerLeg.'+side]=(1.0,1.06,1.0)
    for a in actions.values():
        start,end=tuple(a.frame_range)
        for bone,vals in factors.items():
            path='pose.bones["'+bone+'"].scale'
            for i,value in enumerate(vals):
                f=a.fcurves.find(path,index=i) or a.fcurves.new(path,index=i)
                if not f.keyframe_points:
                    for frame in [start,end]:f.keyframe_points.insert(frame,value)
                else:
                    for k in f.keyframe_points:k.co.y*=value;k.handle_left.y*=value;k.handle_right.y*=value
        path='pose.bones["Body"].location'
        for i,value in enumerate(lift):
            f=a.fcurves.find(path,index=i) or a.fcurves.new(path,index=i)
            if not f.keyframe_points:
                for frame in [start,end]:f.keyframe_points.insert(frame,value)
            else:
                for k in f.keyframe_points:k.co.y+=value;k.handle_left.y+=value;k.handle_right.y+=value
def neutral_feet(arm,idle,chief):
    get_pose(arm,idle)
    zscale=2.0 if chief else 1.0
    st,en=tuple(idle.frame_range)
    for side in ['L','R']:
        pb=arm.pose.bones['Foot.'+side]
        p=arm.matrix_world@pb.head
        pb.rotation_quaternion=Quaternion((1,0,0,0))
        bpy.context.view_layer.update()
        m=pb.matrix.copy()
        m.translation=arm.matrix_world.inverted()@Vector((p.x,-.060*zscale,.03*zscale))
        pb.matrix=m;bpy.context.view_layer.update()
        for prop,vals in [('location',tuple(pb.location)),('rotation_quaternion',tuple(pb.rotation_quaternion))]:
            path='pose.bones["'+pb.name+'"].'+prop
            for i,value in enumerate(vals):
                f=idle.fcurves.find(path,index=i)
                if f:idle.fcurves.remove(f)
                f=idle.fcurves.new(path,index=i)
                for fr in [st,en]:f.keyframe_points.insert(fr,value)
    get_pose(arm,idle)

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

def triangles_glb(path):
    raw=path.read_bytes();n,_=struct.unpack_from('<II',raw,12);d=json.loads(raw[20:20+n])
    count=0
    for mesh in d['meshes']:
        for p in mesh['primitives']:
            count+=d['accessors'][p.get('indices',p['attributes']['POSITION'])]['count']//3
    return count,[a['name'] for a in d.get('animations',[])]

def studio(arm,idle,objects,chief):
    get_pose(arm,idle)
    dg=bpy.context.evaluated_depsgraph_get()
    coords=[]
    for obj in objects:
        ev=obj.evaluated_get(dg)
        coords.extend([ev.matrix_world@v.co for v in ev.data.vertices])
    minimum=[min(v[i] for v in coords) for i in range(3)];maximum=[max(v[i] for v in coords) for i in range(3)]
    print("PILOT_IDLE_BOUNDS",minimum,maximum)
    floor=minimum[2]
    # Neutral studio with broad softboxes, actual PBR output.
    bpy.ops.mesh.primitive_plane_add(size=30,location=(0,0,floor-.012));plane=bpy.context.object
    fm=bpy.data.materials.new('Studio floor');fm.diffuse_color=(.055,.059,.064,1);plane.data.materials.append(fm)
    world=bpy.context.scene.world or bpy.data.worlds.new('Studio');bpy.context.scene.world=world;world.use_nodes=True
    world.node_tree.nodes['Background'].inputs[0].default_value=(.045,.052,.066,1);world.node_tree.nodes['Background'].inputs[1].default_value=.38
    high=maximum[2]-floor;cx=(minimum[0]+maximum[0])/2;target=Vector((cx,0,floor+high*.49))
    for name,loc,power,size,col in [
      ('Key',(-4*high,5*high,7*high),1250*high*high,5*high,(1.0,.85,.66)),
      ('Fill',(4*high,3*high,3*high),700*high*high,4*high,(.60,.77,1.0)),
      ('Rim',(0,-4*high,4*high),1050*high*high,3*high,(.84,.90,1.0))]:
        ld=bpy.data.lights.new(name,'AREA');ld.energy=power;ld.shape='DISK';ld.size=size;ld.color=col
        light=bpy.data.objects.new(name,ld);bpy.context.scene.collection.objects.link(light);light.location=Vector(loc);light.rotation_euler=(target-light.location).to_track_quat('-Z','Y').to_euler()
    data=bpy.data.cameras.new('PilotStudio');camera=bpy.data.objects.new('PilotStudio',data);bpy.context.scene.collection.objects.link(camera);bpy.context.scene.camera=camera;data.type='ORTHO'
    width=maximum[0]-minimum[0];data.ortho_scale=max(high*1.14,width*1.16)
    scene=bpy.context.scene;scene.render.engine='CYCLES';scene.cycles.samples=20;scene.cycles.use_denoising=False
    scene.render.resolution_x=900;scene.render.resolution_y=900;scene.render.resolution_percentage=100;scene.render.image_settings.file_format='PNG'
    scene.view_settings.view_transform='AgX'
    label='chief' if chief else 'scout'
    for suffix,pos in [('front',Vector((cx,5*high,floor+high*.54))),('three_quarter',Vector((cx+3.3*high,4.6*high,floor+high*.65)))]:
        camera.location=pos;camera.rotation_euler=(target-pos).to_track_quat('-Z','Y').to_euler()
        scene.render.filepath=str(QA/f'pilot-{label}-{suffix}.png');bpy.ops.render.render(write_still=True)
    return minimum,maximum

def build(chief):
    reset()
    source='goblin_king' if chief else 'goblin_scout'
    bpy.ops.import_scene.gltf(filepath=str(OUT/(source+'.glb')))
    arm=next(o for o in bpy.context.scene.objects if o.type=='ARMATURE')
    body=next(o for o in bpy.context.scene.objects if o.type=='MESH' and o.name=='Orc')
    for o in list(bpy.context.scene.objects):
        if o.type=='MESH' and o!=body:bpy.data.objects.remove(o,do_unlink=True)
    edit_body(body,arm,chief)
    mats=materials(body,chief)
    actions=action_map(arm);get_pose(arm,actions['Idle'])
    # Decimate the actual imported skin before rig export; transferred skin
    # groups and UVs are retained. More triangles reserved for heavy chief.
    bpy.ops.object.select_all(action='DESELECT');body.select_set(True);bpy.context.view_layer.objects.active=body
    dec=body.modifiers.new('PilotRetopoBudget','DECIMATE');dec.ratio=.58 if chief else .31;dec.use_collapse_triangulate=True
    # Decimate before armature to preserve rest skin.
    while body.modifiers.find(dec.name)>0:bpy.ops.object.modifier_move_up(modifier=dec.name)
    bpy.ops.object.modifier_apply(modifier=dec.name)
    bpy.context.view_layer.update()
    dg=bpy.context.evaluated_depsgraph_get();ev=body.evaluated_get(dg);coords=[ev.matrix_world@v.co for v in ev.data.vertices]
    height=max(v.z for v in coords)-min(v.z for v in coords)
    gear=sculpt_gear(arm,chief,mats,height)
    refine_proportions(arm,actions,chief)
    neutral_feet(arm,actions['Idle'],chief)
    get_pose(arm,actions['Idle'])
    bake_full_idle(arm,actions['Idle'])
    # Owner-approved Batch 1 final seam/belt and Chief cross-section polish.
    import importlib.util
    spec=importlib.util.spec_from_file_location('goblin_fit_polish_v13',ROOT/'art/goblin_fit_polish_v13.py')
    fit=importlib.util.module_from_spec(spec);spec.loader.exec_module(fit)
    fit.polish(arm,chief)
    # Put each reusable action in a separate NLA track for deterministic GLB
    # exporter names. The original animated transform topology is unchanged.
    for track in list(arm.animation_data.nla_tracks):arm.animation_data.nla_tracks.remove(track)
    arm.animation_data.action=None
    for name,action in actions.items():
        tr=arm.animation_data.nla_tracks.new();tr.name=name
        strip=tr.strips.new(name,int(action.frame_range[0]),action);tr.mute=True
        if hasattr(action,'slots') and len(action.slots) and hasattr(strip,'action_slot'):strip.action_slot=action.slots[0]
    # Export action tracks enabled individually; NLA export samples each track.
    for tr in arm.animation_data.nla_tracks:tr.mute=False
    if hasattr(arm.animation_data,'use_nla'):arm.animation_data.use_nla=True
    scene=bpy.context.scene;scene.frame_set(0)
    name='pilot_giant_goblin_chief' if chief else 'pilot_goblin_scout'
    path=OUT/(name+'.glb')
    bpy.ops.export_scene.gltf(filepath=str(path),export_format='GLB',export_animations=True,export_animation_mode='NLA_TRACKS',export_skins=True,export_force_sampling=True,export_apply=False)
    count,clips=triangles_glb(path)
    print('PILOT_GLB',name,count,clips,path.stat().st_size,flush=True)
    assert (3000<=count<=5000 if chief else 800<=count<=2500),(name,count)
    assert len(clips)>=5,clips
    # Store editable, packed Blender pilot source before the review renders.
    for tr in arm.animation_data.nla_tracks:tr.mute=True
    get_pose(arm,actions['Idle'])
    bpy.ops.wm.save_as_mainfile(filepath=str(QA/(name+'.blend')))
    DETAILS.append({'id':name,'triangles':count,'animations':clips,'bytes':path.stat().st_size})

for chief in [False,True]:
    build(chief)
    (QA/'goblin-pilot-build.json').write_text(json.dumps(DETAILS,indent=2))
for chief in [False,True]:
    name='pilot_giant_goblin_chief' if chief else 'pilot_goblin_scout'
    bpy.ops.wm.open_mainfile(filepath=str(QA/(name+'.blend')))
    arm=next(o for o in bpy.context.scene.objects if o.type=='ARMATURE')
    idle=bpy.data.actions['Idle']
    meshes=[o for o in bpy.context.scene.objects if o.type=='MESH']
    bounds=studio(arm,idle,meshes,chief)
    for row in DETAILS:
        if row['id']==name:row['idle_world_bounds']=bounds
    (QA/'goblin-pilot-build.json').write_text(json.dumps(DETAILS,indent=2))
