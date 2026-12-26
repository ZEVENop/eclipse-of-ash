"""Original dark dire-wolf mount with deform skeleton and synchronized rider clips."""
import bpy, math
from mathutils import Vector, Matrix, Quaternion, Euler
from math import pi,sin,cos
def aim(arm,name,target):
    b=arm.pose.bones[name];h=arm.matrix_world@b.head;t=arm.matrix_world@b.tail
    r=(t-h).normalized().rotation_difference((Vector(target)-h).normalized()).to_matrix().to_4x4()
    b.matrix=arm.matrix_world.inverted()@Matrix.Translation(h)@r@Matrix.Translation(-h)@arm.matrix_world@b.matrix
    bpy.context.view_layer.update()
def set_mount_legs(rider):
    for side,sign in [('L',-1),('R',1)]:
        h=rider.matrix_world@rider.pose.bones['UpperLeg.'+side].head
        aim(rider,'UpperLeg.'+side,h+Vector((sign*.19,.08,-.12)))
        h2=rider.matrix_world@rider.pose.bones['LowerLeg.'+side].head
        aim(rider,'LowerLeg.'+side,h2+Vector((sign*.035,.12,-.12)))
        b=rider.pose.bones['Foot.'+side];m=b.matrix.copy()
        p=rider.matrix_world@b.head;m.translation=rider.matrix_world.inverted()@Vector((sign*.28,.12,.63))
        b.matrix=m;bpy.context.view_layer.update()
def mounted_rider_clips(rider):
    # Pose all saved actions in actual saddle position while retaining
    # the baked upper-body attack, hit and death arcs.
    for track in rider.animation_data.nla_tracks:track.mute=True
    rider.animation_data.use_nla=False
    names=['Idle','Walk','Run','Attack','Heavy','Hit','Death']
    for name in names:
        a=bpy.data.actions[name];rider.animation_data.action=a
        start,end=map(int,a.frame_range);frames=list(range(start,end+1,3))
        if frames[-1]!=end:frames.append(end)
        samples=[]
        for frame in frames:
            bpy.context.scene.frame_set(frame);bpy.context.view_layer.update()
            set_mount_legs(rider)
            vals={b.name:b.matrix_basis.decompose() for b in rider.pose.bones if b.name.startswith(('UpperLeg.','LowerLeg.','Foot.','PoleTarget.'))}
            samples.append((frame,vals))
        for b in samples[0][1]:
            for prop_n,(prop,dim) in enumerate([('location',3),('rotation_quaternion',4),('scale',3)]):
                path='pose.bones["'+b+'"].'+prop
                for i in range(dim):
                    f=a.fcurves.find(path,index=i)
                    if f:a.fcurves.remove(f)
                    f=a.fcurves.new(path,index=i)
                    for frame,vals in samples:f.keyframe_points.insert(frame,vals[b][prop_n][i]).interpolation='LINEAR'
    rider.animation_data.action=bpy.data.actions['Idle'];bpy.context.scene.frame_set(4);bpy.context.view_layer.update()
def create_mount(rider,ma,Gear):
    # Actor faces +Y in Blender, paw soles z=.015. Broad shoulders,
    # deep ribcage, low hip line and long compact wolf limbs, not a horse.
    arm_data=bpy.data.armatures.new('WolfMountSkeleton')
    wolf=bpy.data.objects.new('WolfMountArmature',arm_data);bpy.context.scene.collection.objects.link(wolf)
    bpy.context.view_layer.objects.active=wolf;wolf.select_set(True);bpy.ops.object.mode_set(mode='EDIT')
    def add(n,h,t,parent=None):
        b=arm_data.edit_bones.new(n);b.head=h;b.tail=t
        if parent:b.parent=arm_data.edit_bones[parent]
        return b
    add('Wolf.Root',(0,0,.51),(0,0,.76))
    add('Wolf.Spine',(0,-.42,.62),(0,.14,.70),'Wolf.Root')
    add('Wolf.Chest',(0,.13,.70),(0,.54,.80),'Wolf.Spine')
    add('Wolf.Neck',(0,.51,.76),(0,.76,.96),'Wolf.Chest')
    add('Wolf.Head',(0,.75,.94),(0,1.02,.99),'Wolf.Neck')
    add('Wolf.Jaw',(0,.86,.87),(0,1.12,.88),'Wolf.Head')
    add('Wolf.Tail1',(0,-.67,.69),(0,-.99,.61),'Wolf.Spine')
    add('Wolf.Tail2',(0,-.99,.61),(0,-1.28,.42),'Wolf.Tail1')
    for side,sgn in [('L',-1),('R',1)]:
        for side2,y,parent in [('F',.40,'Wolf.Chest'),('H',-.46,'Wolf.Spine')]:
            n=side2+side;x=sgn*.19
            hip=(x,y,.66);knee=(x,y+(-.08 if side2=='F' else .12),.37);ankle=(x,y+(.02 if side2=='F' else -.10),.105)
            add('Wolf.Upper'+n,hip,knee,parent);add('Wolf.Lower'+n,knee,ankle,'Wolf.Upper'+n)
            add('Wolf.Paw'+n,ankle,(x,ankle[1]+.11,.045),'Wolf.Lower'+n)
    bpy.ops.object.mode_set(mode='OBJECT');wolf.animation_data_create()
    def feature(b,n):return Gear(b,wolf,n,ma)
    g=feature('Wolf.Spine','Wolf ribcage and haunches');g.ellipsoid((0,-.18,.65),(.30,.65,.25),'fur',12,6);g.ellipsoid((0,-.50,.61),(.31,.29,.25),'fur',10,5);g.finish()
    g=feature('Wolf.Chest','Wolf deep shoulder ruff');g.ellipsoid((0,.37,.69),(.33,.37,.31),'fur2',12,6);g.ellipsoid((0,.30,.44),(.23,.28,.15),'fur',10,4);g.finish()
    g=feature('Wolf.Neck','Wolf angular nape');g.ellipsoid((0,.63,.82),(.25,.29,.29),'fur2',10,5)
    for side in [-1,1]:
        for i in range(3):
            p=Vector((side*(.18+i*.016),.49-i*.063,.77-i*.055));g.tube(p,p+Vector((side*.11,-.13,-.04)),.067,.005,'fur',6)
    g.finish()
    g=feature('Wolf.Head','Wolf head, ears and amber eyes');g.ellipsoid((0,.83,.99),(.215,.27,.19),'fur',12,6)
    g.ellipsoid((0,1.09,.94),(.133,.30,.112),'fur2',10,5);g.ellipsoid((0,1.32,.95),(.088,.067,.066),'nose',10,4)
    for side in [-1,1]:
        p=Vector((side*.14,.70,1.12));g.tube(p,p+Vector((side*.055,-.03,.26)),.092,.008,'fur',6)
        g.ellipsoid((side*.15,.952,1.045),(.058,.046,.025),'eye',8,3)
        g.tube(Vector((side*.08,1.11,.89)),Vector((side*.09,1.13,.82)),.019,.003,'ivory',6)
    g.finish()
    g=feature('Wolf.Jaw','Wolf lower jaw');g.ellipsoid((0,1.045,.862),(.116,.25,.058),'fur2',10,4);g.finish()
    for side,sgn in [('L',-1),('R',1)]:
        for side2,y in [('F',.40),('H',-.46)]:
            n=side2+side;x=sgn*.19
            g=feature('Wolf.Upper'+n,'Wolf thigh '+n);h=wolf.data.bones['Wolf.Upper'+n].head_local;k=wolf.data.bones['Wolf.Upper'+n].tail_local
            g.ellipsoid((x,y,.53),(.138 if side2=='H' else .108,.15,.205),'fur',10,5);g.finish()
            g=feature('Wolf.Lower'+n,'Wolf shin '+n);h=wolf.data.bones['Wolf.Lower'+n].head_local;k=wolf.data.bones['Wolf.Lower'+n].tail_local
            g.tube(h,k,.083,.065,'fur',8);g.ellipsoid(h,(.085,.081,.067),'fur',8,3);g.finish()
            g=feature('Wolf.Paw'+n,'Wolf paw '+n);p=wolf.data.bones['Wolf.Paw'+n].head_local;g.ellipsoid((p.x,p.y+.042,.069),(.081,.12,.068),'fur2',9,4)
            for i in [-1,0,1]:
                c=Vector((p.x+i*.035,p.y+.126,.04));g.tube(c,c+Vector((0,.033,-.009)),.012,.003,'nose',5)
            g.finish()
    for n in ['Wolf.Tail1','Wolf.Tail2']:
        g=feature(n,n);b=wolf.data.bones[n]
        g.tube(b.head_local,b.tail_local,.115 if n.endswith('1') else .083,.083 if n.endswith('1') else .012,'fur2',9);g.finish()
    saddle=feature('Wolf.Spine','Wolf leather saddle blanket and harness')
    saddle.ellipsoid((0,-.15,.875),(.32,.37,.09),'leather',12,4)
    saddle.ellipsoid((0,-.05,.955),(.25,.26,.07),'hide',10,4)
    for s in [-1,1]:
        saddle.tube((s*.26,-.23,.88),(s*.30,-.20,.45),.032,.032,'leather',6)
        saddle.tube((s*.22,.05,.89),(s*.30,.15,.54),.025,.025,'leather',6)
    saddle.finish()
    # Raise rider to actual saddle and straddle the mount.
    outer=next(o for o in bpy.context.scene.objects if o.name=='ActorAligned')
    m=outer.matrix_world.copy();m.translation.z+=.63;m.translation.y-=.095;outer.matrix_world=m;bpy.context.view_layer.update()
    mounted_rider_clips(rider)
    # Match each rider clip's explicit duration; track names merge both
    # skeleton animations into the same animation library on export.
    for clip in ['Idle','Walk','Run','Attack','Heavy','Hit','Death']:
        ra=bpy.data.actions[clip];length=max(12,int(ra.frame_range[1]-ra.frame_range[0]))
        action=bpy.data.actions.new('Wolf_'+clip);wolf.animation_data.action=action
        for i in range(9):
            frac=i/8.;frame=round(frac*length);phase=frac*2*pi
            for b in wolf.pose.bones:
                b.rotation_mode='QUATERNION';b.rotation_quaternion=Quaternion((1,0,0,0));b.location=Vector((0,0,0))
            if clip in ['Walk','Run']:
                amp=.40 if clip=='Walk' else .66
                for n in ['FL','FR','HL','HR']:
                    shift=0 if n in ['FL','HR'] else pi
                    a=amp*sin(phase+shift)
                    wolf.pose.bones['Wolf.Upper'+n].rotation_quaternion=Euler((a,0,0),'XYZ').to_quaternion()
                    wolf.pose.bones['Wolf.Lower'+n].rotation_quaternion=Euler((-.45*a,0,0),'XYZ').to_quaternion()
                wolf.pose.bones['Wolf.Neck'].rotation_quaternion=Euler((.045*cos(phase*2),0,0),'XYZ').to_quaternion()
            elif clip in ['Attack','Heavy']:
                l=sin(pi*frac);wolf.pose.bones['Wolf.Neck'].rotation_quaternion=Euler((-.22*l,0,0),'XYZ').to_quaternion();wolf.pose.bones['Wolf.Jaw'].rotation_quaternion=Euler((.30*l,0,0),'XYZ').to_quaternion()
            elif clip=='Hit':
                l=sin(pi*frac);wolf.pose.bones['Wolf.Head'].rotation_quaternion=Euler((.13*l,0,.15*l),'XYZ').to_quaternion()
            elif clip=='Death':
                wolf.pose.bones['Wolf.Root'].rotation_quaternion=Euler((0,frac*1.38,0),'XYZ').to_quaternion()
            else:wolf.pose.bones['Wolf.Neck'].rotation_quaternion=Euler((.035*sin(phase),0,0),'XYZ').to_quaternion()
            wolf.pose.bones['Wolf.Tail1'].rotation_quaternion=Euler((0,0,.15*sin(phase)),'XYZ').to_quaternion()
            for b in wolf.pose.bones:
                b.keyframe_insert(data_path='rotation_quaternion',frame=frame,group=b.name);b.keyframe_insert(data_path='location',frame=frame,group=b.name)
        wolf.animation_data.action=None
        tr=wolf.animation_data.nla_tracks.new();tr.name=clip;tr.strips.new(clip,0,action);tr.mute=True
    wolf.animation_data.use_nla=False;wolf.animation_data.action=bpy.data.actions['Wolf_Idle']
    bpy.context.scene.frame_set(4);bpy.context.view_layer.update()
    return wolf
