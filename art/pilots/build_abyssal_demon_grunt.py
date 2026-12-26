"""Abyssal Demon Grunt — original low-poly Blender pilot for Eclipse Blade.
Hand-authored anatomy, angular skull, ridged horns, obsidian armor/fissures,
baked PBR noise, 15-bone skin and five original keyframed actions.
Run: blender -b -t 4 -P art/pilots/build_abyssal_demon_grunt.py
No external models, textures or paid assets."""
import bpy, math, json, os, struct, random
from pathlib import Path
from mathutils import Vector
from math import sin,cos,pi
ROOT=Path(__file__).resolve().parents[2]
OUT=Path(os.environ.get('ABYSSAL_GLTF',str(ROOT/'assets/actors/pilot_abyssal_demon_grunt.glb')))
QA=Path(os.environ.get('ABYSSAL_QA',str(ROOT/'QA/v13/pilots')))
BLEND=Path(os.environ.get('ABYSSAL_BLEND',str(ROOT/'art/pilots/abyssal_demon_grunt.blend')))
QA.mkdir(parents=True,exist_ok=True)
bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
for d in (bpy.data.meshes,bpy.data.materials,bpy.data.armatures,bpy.data.actions,bpy.data.images):
    for item in list(d):
        if item.users==0:d.remove(item)
V=[];F=[];UV=[];W=[];M=[];SM=[]
MAT=[]
def material(name,color,rough=.65,metal=0,em=None):
    m=bpy.data.materials.new(name);m.use_nodes=True;m.diffuse_color=(*color,1)
    p=m.node_tree.nodes.get('Principled BSDF');p.inputs['Base Color'].default_value=(*color,1);p.inputs['Roughness'].default_value=rough;p.inputs['Metallic'].default_value=metal
    if em:
        p.inputs['Emission Color'].default_value=(*em[0],1);p.inputs['Emission Strength'].default_value=em[1]
    MAT.append(m);return len(MAT)-1
skin=material("Obsidian hide • baked PBR",(.055,.044,.059),.62,.12)
armor=material("Forged volcanic plates",(.045,.039,.052),.40,.38)
horn=material("Basalt horn and talons",(.086,.067,.079),.51,.19)
rib=material("Chitin scar ridges",(.118,.080,.083),.56,.13)
cloth=material("Torn crimson leather",(.116,.013,.017),.88,.0)
mouth=material("Deep shadow",(.008,.004,.013),.78,0)
tooth=material("Ash ivory fangs",(.39,.31,.22),.54,.08)
ember=material("Crimson fissure • emission",(.42,.006,.013),.56,.08,((.98,.009,.018),2.1))
hot=material("Hot eye slit • emission",(.72,.065,.019),.5,.0,((1,.045,.014),3.0))
trim=material("Oxidized iron rivets",(.105,.092,.113),.36,.65)
# Tileable baked albedo + tangent-space normal: restrained volcanic grain, no
# high-frequency speckle. glTF uses ordinary PBR image textures.
def bake_maps():
    import numpy as np
    n=128;x,y=np.meshgrid(np.arange(n)/n,np.arange(n)/n)
    rng=random.Random(432)
    height=np.zeros((n,n))
    for f,w in [(2,.46),(5,.25),(9,.16),(17,.08),(29,.04)]:
        for _ in range(3):
            a=rng.uniform(0,2*pi);b=rng.uniform(0,2*pi)
            height+=w/3*np.sin(2*pi*f*x+a)*np.cos(2*pi*f*y+b)
    height=(height-height.min())/(height.max()-height.min())
    streak=.5+.5*np.sin(2*pi*(6*x+2*y)+height*3.6)
    grey=np.clip(.115+height*.09+streak*.023,0,1)
    rgb=np.stack([grey*.99,grey*.90,grey*1.06,np.ones_like(grey)],axis=-1)
    gx=(np.roll(height,-1,axis=1)-np.roll(height,1,axis=1))*.60
    gy=(np.roll(height,-1,axis=0)-np.roll(height,1,axis=0))*.60
    norm=np.stack([-gx,-gy,np.ones_like(gx)],axis=-1)
    norm/=np.maximum(1e-6,np.linalg.norm(norm,axis=-1,keepdims=True));norm=norm*.5+.5
    normal=np.concatenate([norm,np.ones((n,n,1))],axis=-1)
    imgs=[]
    for name,array,space in [("Abyssal obsidian albedo",rgb,"sRGB"),("Abyssal subtle tangent normal",normal,"Non-Color")]:
        img=bpy.data.images.new(name,width=n,height=n,alpha=True);img.pixels.foreach_set(array.astype("float32").reshape(-1));img.colorspace_settings.name=space;img.pack();imgs.append(img)
    for mi in [skin,armor,horn]:
        m=MAT[mi];nodes=m.node_tree.nodes;links=m.node_tree.links;p=nodes.get("Principled BSDF")
        tex=nodes.new("ShaderNodeTexImage");tex.image=imgs[0];tex.interpolation='Linear';tex.location=(-520,120)
        links.new(tex.outputs["Color"],p.inputs["Base Color"])
        tx=nodes.new("ShaderNodeTexImage");tx.image=imgs[1];tx.location=(-540,-150)
        normal=nodes.new("ShaderNodeNormalMap");normal.inputs["Strength"].default_value=.30 if mi==skin else .19
        normal.location=(-260,-130);links.new(tx.outputs['Color'],normal.inputs['Color']);links.new(normal.outputs['Normal'],p.inputs['Normal'])
bake_maps()
def vert(p,w,uv=(0,0)):
    i=len(V);V.append(tuple(p));W.append(w if isinstance(w,dict) else {w:1.0});UV.append(tuple(uv));return i
def face(ids,m,smooth):
    F.append(tuple(ids));M.append(m);SM.append(smooth)
def loft(rings,n,m,smooth=True,cap=True,angular=.0):
    """Horizontal ring loft: ((x,y,z), width, depth, skin weights)."""
    ix=[]
    for k,(center,rx,ry,weights) in enumerate(rings):
        x,y,z=center;row=[]
        for j in range(n):
            th=2*pi*j/n
            scale=1+angular*sin(j*2.33+k*.8)
            row.append(vert((x+cos(th)*rx*scale,y+sin(th)*ry*scale,z),weights,(j/n,k/max(1,len(rings)-1))))
        ix.append(row)
    for k in range(len(ix)-1):
        for j in range(n):
            j1=(j+1)%n;face([ix[k][j],ix[k][j1],ix[k+1][j1],ix[k+1][j]],m,smooth)
    if cap:
        face(list(reversed(ix[0])),m,False);face(ix[-1],m,False)
    return ix
def tube(points,radii,n,m,weights,smooth=True,ell=1.0,radial_mod=0.0):
    """Curved anatomical tube, radial cross-sections tangent to joint path."""
    p=[Vector(a) for a in points];ix=[]
    for k,center in enumerate(p):
        tangent=(p[min(k+1,len(p)-1)]-p[max(0,k-1)]).normalized()
        ref=Vector((0,1,0)) if abs(tangent.dot(Vector((0,1,0))))<.85 else Vector((1,0,0))
        u=tangent.cross(ref).normalized();v=tangent.cross(u).normalized()
        row=[]
        for j in range(n):
            th=2*pi*j/n;rr=radii[k]*(1+radial_mod*cos(th*3+k*.9))
            pos=center+(u*cos(th)+v*sin(th)*ell)*rr
            row.append(vert(pos,weights[k] if isinstance(weights,list) else weights,(j/n,k/max(1,len(p)-1))))
        ix.append(row)
    for k in range(len(ix)-1):
        for j in range(n):
            j1=(j+1)%n;face([ix[k][j],ix[k][j1],ix[k+1][j1],ix[k+1][j]],m,smooth)
    face(list(reversed(ix[0])),m,False);face(ix[-1],m,False)
    return ix
def polyhedron(points,faces,m,bone,smooth=False):
    ids=[vert(p,bone,((p[0]+2)*.45,(p[2]+1)*.42)) for p in points]
    for f in faces:face([ids[i] for i in f],m,smooth)
def plate(center,rx,ry,rz,m,bone,rotation=0.0,soft_hip=False):
    # Default approved armor stays faceted. On the three plates directly
    # adjacent to the loincloth only, add a narrow bevel shoulder and
    # smooth anatomical side normals; keep flat edges on the end caps.
    x,y,z=center;pts=[]
    profile=[(-.69,.64),(-.15,.955),(-.07,1.0),(.67,.54)] if soft_hip else [(-.69,.64),(-.07,1.0),(.67,.54)]
    for h,scale in profile:
        for j in range(4):
            a=2*pi*j/4+rotation+pi*.25
            pts.append((x+rx*cos(a)*scale,y+ry*sin(a)*scale,z+rz*h))
    fs=[]
    for q in range(len(profile)-1):
        for j in range(4):fs.append((q*4+j,q*4+(j+1)%4,(q+1)*4+(j+1)%4,(q+1)*4+j))
    if not soft_hip:
        fs.extend([tuple(reversed(range(4))),tuple(range(8,12))]);polyhedron(pts,fs,m,bone)
    else:
        ids=[vert(p,bone,((p[0]+2)*.45,(p[2]+1)*.42)) for p in pts]
        for f in fs:face([ids[i] for i in f],m,True)
        face(list(reversed(ids[:4])),m,False);face(ids[-4:],m,False)
def sheet(points,m,bone):
    # Solid double-sided material via glTF material setting, or paired winding.
    ids=[vert(p,bone,(p[0]*.6+.5,p[2]*.6)) for p in points]
    face(ids,m,False)
# Armature aligned to a grounded muscular demon, forward +Y (Godot -Z).
B={
"root":((0,0,0),(0,0,.23),None),
"pelvis":((0,0,1.00),(0,0,1.19),"root"),
"spine":((0,0,1.19),(0,.015,1.46),"pelvis"),
"chest":((0,.015,1.46),(0,.015,1.73),"spine"),
"neck":((0,.015,1.73),(0,.035,1.88),"chest"),
"head":((0,.035,1.88),(0,.035,2.22),"neck"),
}
for si,side in [("L",1),("R",-1)]:
    B["upper_arm."+si]=((side*.38,0,1.72),(side*.52,.07,1.31),"chest")
    B["forearm."+si]=((side*.52,.07,1.31),(side*.60,.13,.91),"upper_arm."+si)
    B["hand."+si]=((side*.60,.13,.91),(side*.62,.16,.72),"forearm."+si)
    B["thigh."+si]=((side*.21,0,1.04),(side*.245,.14,.64),"pelvis")
    B["shin."+si]=((side*.245,.14,.64),(side*.25,-.075,.27),"thigh."+si)
    B["foot."+si]=((side*.25,-.075,.27),(side*.25,.23,.13),"shin."+si)
# Anatomical continuous torso with weighted chest ribs and elongated waist.
torso=[
((0,-.01,.91),.245,.166,"pelvis"),
((0,-.01,1.06),.282,.181,"pelvis"),
((0,.005,1.20),.228,.165,{"pelvis":.38,"spine":.62}),
((0,.012,1.42),.305,.208,{"spine":.65,"chest":.35}),
((0,.014,1.61),.405,.255,"chest"),
((0,-.002,1.73),.375,.218,"chest"),
((0,.00,1.83),.165,.143,{"chest":.46,"neck":.54}),
((0,.032,1.94),.134,.130,"neck"),
]
loft(torso,10,skin,True,True,.05)
for si,side in [("L",1),("R",-1)]:
    # Sculpted trapezius and shoulder carapace, darker plates than skin.
    plate((side*.35,-.038,1.69),.22,.22,.31,armor,"chest",.3)
    tube([(side*.345,0,1.72),(side*.405,.01,1.60),(side*.465,.03,1.49),(side*.52,.07,1.34),(side*.52,.07,1.30)],[.125,.185,.165,.102,.10],7,skin,["upper_arm."+si]*5,True,.94,.035)
    tube([(side*.52,.07,1.31),(side*.55,.09,1.23),(side*.575,.10,1.13),(side*.595,.13,.98),(side*.60,.13,.91)],[.102,.145,.137,.080,.082],7,skin,["forearm."+si]*5,True,.90,.05)
    plate((side*.57,-.005,1.12),.13,.094,.34,armor,"forearm."+si,.1)
    tube([(side*.60,.13,.91),(side*.625,.15,.84),(side*.62,.17,.77)],[.081,.116,.099],7,skin,"hand."+si,True,.70)
    # Three long black talons and thumb; pointed rather than cute fists.
    for j in range(3):
        dx=(j-1)*.060
        tube([(side*.62+dx,.17,.79),(side*.63+dx*1.10,.18,.68),(side*.635+dx*1.18,.23,.60)], [.034,.031,.008],4,horn,"hand."+si,True,.92,.02)
    tube([(side*.62-side*.085,.16,.85),(side*.62-side*.13,.22,.79),(side*.62-side*.145,.24,.70)],[.036,.028,.006],4,horn,"hand."+si,True)
    # Long digitigrade legs, narrow ankles, actual knee/foot articulation.
    tube([(side*.20,0,1.05),(side*.24,.018,.90),(side*.255,.08,.77),(side*.245,.14,.64)],[.162,.191,.153,.112],8,skin,"thigh."+si,True,.93,.035)
    plate((side*.245,.13,.72),.14,.13,.26,armor,"thigh."+si,.25)
    tube([(side*.245,.14,.64),(side*.25,.065,.53),(side*.255,-.037,.40),(side*.25,-.075,.27)],[.109,.144,.089,.068],7,skin,"shin."+si,True,.87,.05)
    plate((side*.245,.10,.51),.14,.10,.30,armor,"shin."+si,.18)
    tube([(side*.25,-.075,.27),(side*.25,-.015,.16),(side*.25,.12,.098),(side*.25,.25,.078)],[.073,.107,.126,.105],7,horn,"foot."+si,True,.70)
    for j in range(3):
        dx=(j-1)*.075
        tube([(side*.25+dx,.225,.07),(side*.25+dx,.32,.053),(side*.25+dx,.40,.025)],[.034,.027,.006],4,tooth,"foot."+si,True,.76)
    # Small shoulder/forearm spine horns, distinct jagged silhouette.
    tube([(side*.37,-.09,1.80),(side*.54,-.12,1.91),(side*.59,-.13,2.00)],[.092,.064,.005],6,horn,"chest",True)
    tube([(side*.58,-.065,1.16),(side*.66,-.08,1.31),(side*.69,-.10,1.39)],[.056,.038,.005],6,horn,"forearm."+si,True)
# Angular mature skull: strong jaw, sloping brow and cheekbones.
head_rings=[
((0,.067,1.88),.088,.101,"head"),
((0,.101,1.96),.141,.141,"head"),
((0,.054,2.055),.209,.176,"head"),
((0,.034,2.147),.202,.170,"head"),
((0,.014,2.239),.159,.145,"head"),
((0,-.012,2.282),.095,.101,"head")
]
loft(head_rings,12,skin,True,True,.045)
# Organic cheek ridge, sleek curved nasal bridge and almond-shaped eyes:
# armor retains facets, anatomy remains smoothly shaded.
loft([((0,.195,2.018),.047,.040,"head"),
      ((0,.213,2.060),.056,.055,"head"),
      ((0,.193,2.104),.043,.043,"head"),
      ((0,.171,2.163),.027,.021,"head")],8,skin,True,True,.015)
for side in [-1,1]:
    loft([((side*.135,.139,1.99),.045,.038,"head"),
          ((side*.157,.137,2.035),.063,.047,"head"),
          ((side*.174,.12,2.081),.048,.043,"head"),
          ((side*.155,.113,2.123),.032,.024,"head")],7,skin,True,True,.02)
    # A dark almond-shaped socket under a smooth arched organic brow.
    sheet([(side*.038,.210,2.107),(side*.079,.218,2.133),(side*.143,.179,2.148),(side*.185,.144,2.139),(side*.158,.172,2.110),(side*.078,.224,2.081)],mouth,"head")
    sheet([(side*.051,.224,2.108),(side*.090,.220,2.124),(side*.155,.172,2.136),(side*.142,.186,2.121),(side*.091,.232,2.104)],hot,"head")
    tube([(side*.041,.205,2.159),(side*.096,.193,2.173),(side*.156,.155,2.185),(side*.191,.128,2.171)],[.024,.038,.035,.012],7,skin,"head",True,.72)
    tube([(side*.100,.226,1.982),(side*.108,.249,1.957),(side*.112,.247,1.927)],[.022,.018,.003],6,tooth,"head",True)
    # Curved backwards swept basalt horns with alternating ring ridges.
    tube([(side*.145,-.032,2.22),(side*.206,-.065,2.31),(side*.280,-.10,2.40),(side*.325,-.135,2.49),(side*.320,-.175,2.57),(side*.285,-.205,2.66)],[.118,.110,.096,.071,.035,.004],7,horn,"head",True,.87,.11)
    # Narrow reddish horn bases, subtle scar ridge.
    plate((side*.146,-.025,2.235),.114,.105,.105,rib,"head",.2)
# Dark narrow mouth cut, not huge glowing teeth.
sheet([(-.107,.233,1.986),(.107,.233,1.986),(.080,.228,1.958),(-.08,.228,1.958)],mouth,"head")
# Layered hip plates, worn loincloth and simple wrist armor; no generic sword.
plate((0,.005,1.075),.286,.199,.11,armor,"pelvis",soft_hip=True)
polyhedron([(-.19,.183,1.06),(.19,.183,1.06),(.13,.206,.78),(.045,.24,.66),(-.07,.235,.71),(-.14,.216,.85),
(-.18,.169,1.06),(.18,.169,1.06),(.12,.195,.78),(.044,.229,.66),(-.069,.224,.71),(-.13,.205,.85)],
[(0,1,2,3,4,5),(11,10,9,8,7,6),(0,6,7,1),(1,7,8,2),(2,8,9,3),(3,9,10,4),(4,10,11,5),(5,11,6,0)],cloth,"pelvis")
for side in [-1,1]:
    plate((side*.25,.0,1.01),.14,.18,.21,armor,"pelvis",.14,soft_hip=True)
    for j in range(1):plate((side*.57,.0,.96+j*.075),.115,.10,.058,trim,"forearm."+("L" if side>0 else "R"))
# Abdomen/pectoral plates arranged angularly but preserve muscular silhouette.
for side in [-1,1]:
    loft([((side*.13,.147,1.49),.073,.036,"chest"),
          ((side*.172,.158,1.62),.155,.075,"chest"),
          ((side*.16,.138,1.72),.102,.034,"chest")],8,skin,True,True,.025)
    loft([((side*.087,.151,1.26),.043,.023,"spine"),
          ((side*.106,.154,1.32),.095,.043,"spine"),
          ((side*.11,.151,1.40),.083,.040,"spine"),
          ((side*.10,.144,1.455),.050,.020,"spine")],5,skin,True,True,.02)
    loft([((side*.073,.148,1.13),.045,.022,"pelvis"),
          ((side*.08,.157,1.19),.078,.039,{"pelvis":.65,"spine":.35}),
          ((side*.08,.146,1.25),.051,.024,"spine")],5,skin,True,True,.02)
# Surface-following branching red cracks, thin glowing fissures rather than
# full emissive skin. Jagged centerline with bevel-like asymmetry.
def torso_front(x,z):
    for i in range(len(torso)-1):
        c0,rx0,ry0,_=torso[i];c1,rx1,ry1,_=torso[i+1]
        if c0[2]<=z<=c1[2]:
            t=(z-c0[2])/(c1[2]-c0[2]);rx=rx0+(rx1-rx0)*t;ry=ry0+(ry1-ry0)*t;cy=c0[1]+(c1[1]-c0[1])*t
            return cy+ry*math.sqrt(max(.02,1-(x/rx)**2))
    return .12
def crack(points,width,bone,front_fn=None):
    ids=[]
    for k,p in enumerate(points):
        if len(p)==2:
            x,z=p;y=front_fn(x,z)+.018
        else:x,y,z=p
        prev=points[max(0,k-1)];nxt=points[min(len(points)-1,k+1)]
        dx=nxt[0]-prev[0];dz=nxt[-1]-prev[-1];mag=max(.001,math.hypot(dx,dz))
        w=width*(.52 if k==len(points)-1 else .78 if k==0 else 1.0)
        ids.append([vert((x-dz/mag*w,y,z+dx/mag*w),bone,(.1,k/.5)),vert((x+dz/mag*w,y,z-dx/mag*w),bone,(.9,k/.5))])
    for k in range(len(ids)-1):
        a,b=ids[k];c,d=ids[k+1];face([a,c,d,b],ember,False)
# Sternum is exposed between shoulder plates. Long thin molten crack branches.
crack([(-.010,1.75),(.018,1.68),(-.024,1.62),(.012,1.54),(-.032,1.49)],.009,"chest",torso_front)
crack([(.018,1.68),(.075,1.66),(.105,1.61)],.006,"chest",torso_front)
crack([(-.024,1.62),(-.085,1.59),(-.116,1.54)],.007,"chest",torso_front)
crack([(-.03,1.43),(.022,1.39),(-.005,1.33),(.041,1.27)],.009,"spine",torso_front)
crack([(.022,1.39),(.091,1.38),(.116,1.34)],.005,"spine",torso_front)
for side,si in [(1,"L"),(-1,"R")]:
    crack([(side*.39,.17,1.62),(side*.44,.178,1.56),(side*.421,.186,1.50),(side*.49,.162,1.45)],.008,"upper_arm."+si)
    crack([(side*.55,.230,1.22),(side*.58,.246,1.17),(side*.56,.222,1.11),(side*.60,.214,1.06)],.007,"forearm."+si)
    crack([(side*.19,.205,2.09),(side*.17,.204,2.065),(side*.185,.180,2.032)],.004,"head")
# Exact grounded geometry. The lowest authored toe vertex is aligned to
# Blender Z=0 (Godot Y=0); translate bone rests with vertices while leaving
# the master root at ground origin for transforms and animation.
floor_shift=-min(v[2] for v in V)
V=[(x,y,0.0 if z+floor_shift<.018 else z+floor_shift) for x,y,z in V]
for name,(head,tail,parent) in list(B.items()):
    if name!="root":B[name]=((head[0],head[1],head[2]+floor_shift),(tail[0],tail[1],tail[2]+floor_shift),parent)
# Actual Blender mesh and indexed skin weights.
mesh=bpy.data.meshes.new("AbyssalGrunt_LowPolyMesh")
mesh.from_pydata(V,[],F);mesh.update()
assert not mesh.validate(verbose=True,clean_customdata=False), 'Mesh validation changed topology; fix authoring source'
for mat in MAT:mesh.materials.append(mat)
for i,poly in enumerate(mesh.polygons):
    poly.material_index=M[i];poly.use_smooth=SM[i]
uv_layer=mesh.uv_layers.new(name="UVMap")
for poly in mesh.polygons:
    vals=[UV[mesh.loops[i].vertex_index] for i in poly.loop_indices]
    seam=max(q[0] for q in vals)-min(q[0] for q in vals)>.8
    for li,q in zip(poly.loop_indices,vals):uv_layer.data[li].uv=(q[0]+1 if seam and q[0]<.2 else q[0],q[1])
obj=bpy.data.objects.new("Abyssal Demon Grunt | original lowpoly",mesh);bpy.context.collection.objects.link(obj)
arm_data=bpy.data.armatures.new("AbyssalGrunt_Rig")
arm=bpy.data.objects.new("AbyssalGrunt_Armature",arm_data);bpy.context.collection.objects.link(arm)
bpy.context.view_layer.objects.active=arm;arm.select_set(True);bpy.ops.object.mode_set(mode="EDIT")
for name,(head,tail,parent) in B.items():
    e=arm_data.edit_bones.new(name);e.head=head;e.tail=tail
    if parent:e.parent=arm_data.edit_bones[parent]
bpy.ops.object.mode_set(mode="OBJECT")
for name in B:obj.vertex_groups.new(name=name)
for i,w in enumerate(W):
    total=sum(w.values())
    for bone,weight in w.items():obj.vertex_groups[bone].add([i],weight/total,'REPLACE')
mod=obj.modifiers.new("Deform • armature skin","ARMATURE");mod.object=arm
obj.parent=arm
arm.show_in_front=True
for pb in arm.pose.bones:pb.rotation_mode='XYZ'
# Action clips, authored in-place and with grounded feet.
scene=bpy.context.scene;scene.render.fps=30
def zero():
    for pb in arm.pose.bones:pb.rotation_euler=(0,0,0);pb.location=(0,0,0);pb.scale=(1,1,1)
def apply_pose(rot={},loc={},scale={}):
    zero()
    for name,v in rot.items():arm.pose.bones[name].rotation_euler=v
    for name,v in loc.items():arm.pose.bones[name].location=v
    for name,v in scale.items():arm.pose.bones[name].scale=v
def kf(f,rot={},loc={},scale={}):
    scene.frame_set(f);apply_pose(rot,loc,scale)
    for pb in arm.pose.bones:
        pb.keyframe_insert(data_path="rotation_euler",frame=f,group=pb.name)
        pb.keyframe_insert(data_path="location",frame=f,group=pb.name)
        pb.keyframe_insert(data_path="scale",frame=f,group=pb.name)
def add_action(name,frames):
    arm.animation_data_create()
    action=bpy.data.actions.new(name);arm.animation_data.action=action
    for f,r,l,sc in frames:kf(f,r,l,sc)
    arm.animation_data.action=None
    track=arm.animation_data.nla_tracks.new();track.name=name;strip=track.strips.new(name,frames[0][0],action);strip.name=name
    strip.action_frame_start=frames[0][0];strip.action_frame_end=frames[-1][0];track.mute=True
    return action
def idle(t):
    return {"chest":(.026*sin(t),.015*cos(t),.015*sin(t)),"head":(.018*sin(t),.02*cos(t),.015*sin(t)),"upper_arm.L":(.045+.020*sin(t),0,.04),"upper_arm.R":(.045-.018*sin(t),0,-.04)}
idle_frames=[(f,idle(2*pi*(f-1)/48),{"pelvis":(0,.013*sin(2*pi*(f-1)/48),0)}, {}) for f in [1,13,25,37,49]]
add_action("idle",idle_frames)
move_frames=[]
for f in [1,6,11,16,21,26,31]:
    ph=2*pi*(f-1)/30
    a=sin(ph)
    rot={"thigh.L":(.48*a,0,.025),"thigh.R":(-.48*a,0,-.025),"shin.L":(-.55*max(0,-a),0,0),"shin.R":(-.55*max(0,a),0,0),"foot.L":(.20*max(0,a),0,0),"foot.R":(.20*max(0,-a),0,0),"upper_arm.L":(-.30*a,0,.04),"upper_arm.R":(.30*a,0,-.04),"forearm.L":(-.12,0,0),"forearm.R":(-.12,0,0),"spine":(.035,0,.035*a),"head":(-.02,0,-.02*a)}
    move_frames.append((f,rot,{"pelvis":(0,.025*abs(a),0)},{}))
add_action("move",move_frames)
add_action("attack",[
(1,idle(0),{},{}),
(6,{"chest":(-.13,-.17,.17),"upper_arm.R":(-.72,-.2,-.52),"forearm.R":(-.67,.08,.0),"head":(.05,-.08,.02),"upper_arm.L":(.15,0,.32)},{"pelvis":(0,-.05,0)},{}),
(12,{"chest":(.26,.22,-.22),"spine":(.15,0,-.08),"upper_arm.R":(1.05,.13,.38),"forearm.R":(-.35,.15,.0),"hand.R":(.21,0,.12),"upper_arm.L":(-.30,0,.18),"head":(-.09,.12,0)},{"pelvis":(0,.025,.05)},{}),
(18,{"chest":(.06,.08,-.06),"upper_arm.R":(.32,0,-.04),"forearm.R":(-.12,0,0)}, {},{}),
(27,idle(0),{},{}),
])
add_action("hit",[
(1,idle(0),{},{}),(5,{"chest":(-.23,.07,.12),"head":(-.24,.08,-.12),"upper_arm.L":(.38,0,.22),"upper_arm.R":(.32,0,-.24),"thigh.L":(.12,0,0)},{"pelvis":(0,-.055,0)},{}),(11,{"chest":(-.05,.03,.02),"head":(-.06,0,0)}, {},{}),(18,idle(0),{},{}),
])
add_action("death",[
(1,idle(0),{},{}),(10,{"chest":(-.22,0,.2),"head":(-.36,0,.18),"upper_arm.L":(.42,.2,.28),"upper_arm.R":(.38,-.1,-.35),"thigh.L":(.26,0,.1)},{"pelvis":(0,-.09,0)},{}),
(24,{"root":(-1.28,0,.11),"chest":(.21,0,.15),"head":(.24,.15,.12),"upper_arm.L":(.32,0,.6),"upper_arm.R":(.56,0,-.45),"thigh.L":(-.15,0,.13),"shin.R":(-.20,0,0)},{"root":(0,.20,0)},{}),
(45,{"root":(-1.51,0,.12),"head":(.18,.17,.16),"upper_arm.L":(.23,.12,.56),"upper_arm.R":(.36,0,-.48),"thigh.L":(-.13,0,.13),"shin.R":(-.18,0,0)},{"root":(0,.26,0)},{}),
])
zero()
scene.frame_start=1;scene.frame_end=49;scene.frame_set(1)
# glTF exporter NLA track mode yields exactly the five named animation clips.
bpy.ops.object.select_all(action='DESELECT');arm.select_set(True);obj.select_set(True);bpy.context.view_layer.objects.active=arm
for track in arm.animation_data.nla_tracks:track.mute=False
bpy.ops.export_scene.gltf(filepath=str(OUT),export_format='GLB',use_selection=True,export_yup=True,export_texcoords=True,export_normals=True,export_materials='EXPORT',export_animations=True,export_animation_mode='NLA_TRACKS',export_force_sampling=True,export_cameras=False,export_lights=False)
for track in arm.animation_data.nla_tracks:track.mute=True
zero()
# Exact exported topology/skin/clips validation from actual GLB.
mesh.calc_loop_triangles();tris=len(mesh.loop_triangles)
with OUT.open('rb') as f:
    f.read(12);n=struct.unpack('<I',f.read(4))[0];f.read(4);j=json.loads(f.read(n))
exp_tris=sum(j['accessors'][p['indices']]['count']//3 for m in j.get('meshes',[]) for p in m['primitives'] if p.get('mode',4)==4)
raw_min=min(j["accessors"][p["attributes"]["POSITION"]]["min"][1] for m in j["meshes"] for p in m["primitives"])
raw_max=max(j["accessors"][p["attributes"]["POSITION"]]["max"][1] for m in j["meshes"] for p in m["primitives"])
stats={"ground_y":raw_min,"height_m":raw_max-raw_min,"authored_triangles":tris,"exported_triangles":exp_tris,"vertices":len(mesh.vertices),"skins":len(j.get('skins',[])),"bones":len(j.get('skins',[{}])[0].get('joints',[])),"animations":[{"name":a.get("name"),"channels":len(a["channels"])} for a in j.get("animations",[])],"materials":len(j.get("materials",[])),"glb_bytes":OUT.stat().st_size,"axis":"Blender +Z up, forward +Y; GLB Godot +Y up, -Z forward"}
(QA/'abyssal_demon_grunt_stats.json').write_text(json.dumps(stats,indent=2))
print("PILOT_STATS",json.dumps(stats),flush=True)
assert abs(raw_min)<1e-5,raw_min
assert 800<=exp_tris<=2500,exp_tris
assert {a['name'] for a in stats['animations']}=={'idle','move','attack','hit','death'}

# Studio stage and true Blender render. Dark PBR key + rim separate silhouette.
def mat_simple(name,color,rough=.8):
    m=bpy.data.materials.new(name);m.use_nodes=True;m.node_tree.nodes.get("Principled BSDF").inputs["Base Color"].default_value=(*color,1);m.node_tree.nodes.get("Principled BSDF").inputs["Roughness"].default_value=rough;return m
bpy.ops.mesh.primitive_plane_add(size=200,location=(0,0,-.0005));floor=bpy.context.object;floor.name="Studio ground (not exported)";floor.data.materials.append(mat_simple("Studio slate",(.035,.042,.058)))
def light(name,loc,power,color,size):
    d=bpy.data.lights.new(name,'AREA');d.energy=power;d.color=color;d.shape='DISK';d.size=size;o=bpy.data.objects.new(name,d);bpy.context.collection.objects.link(o);o.location=loc;o.rotation_euler=(Vector((0,0,1.35))-o.location).to_track_quat('-Z','Y').to_euler()
light("Warm soft key",(-4,4,6),650,(1.0,.84,.74),4.0)
light("Cool fill",(4,3,3),370,(.66,.77,1.0),3.0)
light("Blood rim",(2,-4,5),750,(1.0,.29,.24),2.4)
light("Upper silhouette",(-2,-3,4),380,(.53,.64,1.0),2.4)
world=bpy.data.worlds.new("Slate atmosphere");world.use_nodes=True;world.node_tree.nodes.get("Background").inputs[0].default_value=(.057,.073,.105,1);world.node_tree.nodes.get("Background").inputs[1].default_value=.24;scene.world=world
camdata=bpy.data.cameras.new("Pilot ortho camera");cam=bpy.data.objects.new("Pilot ortho camera",camdata);bpy.context.collection.objects.link(cam);scene.camera=cam;camdata.type='ORTHO';camdata.ortho_scale=3.18
scene.render.engine='CYCLES'
scene.cycles.device='CPU';scene.cycles.samples=32;scene.cycles.use_denoising=False
scene.cycles.max_bounces=4;scene.cycles.diffuse_bounces=2;scene.cycles.glossy_bounces=2;scene.cycles.transparent_max_bounces=2
scene.render.threads_mode='FIXED';scene.render.threads=4
scene.render.resolution_x=640;scene.render.resolution_y=640
scene.render.image_settings.color_mode='RGB';scene.render.resolution_percentage=100
scene.render.image_settings.file_format='PNG'
scene.view_settings.view_transform='AgX'
# A poised standing guard—not a T-pose. Subtle actual rig pose for renders.
apply_pose({"upper_arm.L":(.11,.04,.05),"upper_arm.R":(.09,-.03,-.05),"forearm.L":(-.10,0,0),"forearm.R":(-.14,0,0),"head":(-.03,.0,0)})
# Save editable Blender source before the potentially slower CPU studio render.
cam.location=(4.2,6,2.3);cam.rotation_euler=(Vector((0,0,1.33))-cam.location).to_track_quat('-Z','Y').to_euler()
bpy.ops.wm.save_as_mainfile(filepath=str(BLEND))
for label,loc in [('front',(0,6,1.75)),('three_quarter',(4.2,6,2.3))]:
    cam.location=loc;cam.rotation_euler=(Vector((0,0,1.32))-cam.location).to_track_quat('-Z','Y').to_euler()
    scene.render.filepath=str(QA/f'abyssal_demon_grunt_{label}.png')
    bpy.ops.render.render(write_still=True)

