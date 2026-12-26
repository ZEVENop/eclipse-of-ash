"""Owner-approved Blender pilot batch. Five low-poly, ground-pivoted 3D loot GLBs.
Run from project root with Blender 4.3: blender -b -t 4 -P art/loot_blender_pilot_v13.py
"""
import bpy, math, os, random
import numpy as np
from mathutils import Vector
from math import sin,cos,pi
ROOT=os.getcwd()
OUT=os.path.join(ROOT,"assets","loot"); QA=os.path.join(ROOT,"QA","v13","pilot_loot")
os.makedirs(OUT,exist_ok=True);os.makedirs(QA,exist_ok=True)
bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
for m in list(bpy.data.materials):bpy.data.materials.remove(m)
M={}
def material(name,col,metal=.0,rough=.5,emission=None,energy=0,alpha=1):
 m=bpy.data.materials.new(name);m.use_nodes=True
 p=m.node_tree.nodes.get("Principled BSDF");p.inputs["Base Color"].default_value=(*col,1)
 p.inputs["Metallic"].default_value=metal;p.inputs["Roughness"].default_value=rough
 if emission:p.inputs["Emission Color"].default_value=(*emission,1);p.inputs["Emission Strength"].default_value=energy
 p.inputs["Alpha"].default_value=alpha;m.diffuse_color=(*col,alpha)
 if alpha<1:
  m.surface_render_method='DITHERED'
 M[name]=m
 return m
def textured(name,col,metal,rough,alt,seed):
 m=material(name,col,metal,rough)
 rng=np.random.default_rng(seed);N=128
 j,i=np.mgrid[0:N,0:N]
 n=np.zeros((N,N))
 for f,a in [(2,.37),(4,.24),(9,.15),(17,.1),(27,.06)]:
  n+=a*np.sin(i*2*pi*f/N+rng.random()*6.2)*np.cos(j*2*pi*(f+1)/N+rng.random()*6.2)
 n+=rng.normal(0,.045,(N,N))
 t=np.clip((n+.2)*1.9,0,1)
 base=np.array(col);other=np.array(alt);pix=(base[None,None,:]*(1-t[:,:,None])+other[None,None,:]*t[:,:,None])
 pix=np.concatenate([pix,np.ones((N,N,1))],axis=2).astype(np.float32)
 image=bpy.data.images.new(name+" color",width=N,height=N);image.pixels.foreach_set(pix.reshape(-1));image.pack()
 img=m.node_tree.nodes.new("ShaderNodeTexImage");img.image=image
 m.node_tree.links.new(img.outputs['Color'],m.node_tree.nodes.get("Principled BSDF").inputs["Base Color"])
 return m
red=material("Blood-red fractured crystal",(0.24,.006,.015),.36,.21,(.70,.008,.025),.35)
red2=material("Dark garnet facets",(.045,.004,.012),.62,.23)
hot=material("Heart fissure glow",(.88,.031,.055),.16,.24,(1,.008,.02),2.7)
tip=material("Ruby translucent highlights",(.63,.035,.07),.25,.17,(.8,.012,.03),.52)
onyx=material("Obsidian scales",(.012,.016,.024),.67,.42)
onyx2=material("Iridescent scale ridges",(.027,.038,.065),.62,.38)
obs_edge=material("Blue-black polished edges",(.052,.058,.091),.62,.38)
slime_outer=material("Slime translucent aqueous membrane",(.08,.52,.3),.05,.11,(.04,.29,.12),.16,.24)
slime_inner=material("Slime luminous nucleus",(.06,.63,.28),.1,.22,(.06,.95,.24),1.35)
slime_soft=material("Slime glassy filaments",(.28,.85,.48),.08,.16,(.15,.6,.27),.58,.7)
rust=textured("Weathered iron rust pits",(.20,.16,.13),.62,.53,(.39,.12,.045),17)
blade_edge=material("Tarnished honed steel",(.25,.21,.17),.71,.44)
leather=textured("Wrapped dark leather",(.095,.039,.018),.02,.81,(.20,.095,.045),52)
brass=material("Worn antique brass",(.43,.23,.055),.75,.32)
pouch_mat=textured("Pouch folded leather",(.14,.069,.029),.03,.83,(.20,.093,.043),32)
pouch_fold=material("Dark pouch folds",(.027,.012,.005),.0,.95)
cord=material("Braided rough cord",(.33,.19,.084),.0,.84)
gold=material("Stamped worn gold",(.57,.33,.045),.88,.27)
gold_shadow=material("Inset coin engraving",(.26,.125,.022),.68,.39)
def mesh(name,verts,faces,mats=None,indices=None,smooth=False):
 me=bpy.data.meshes.new(name);me.from_pydata(verts,[],faces);me.update();ob=bpy.data.objects.new(name,me);bpy.context.collection.objects.link(ob)
 for m in mats or []:me.materials.append(m)
 for i,p in enumerate(me.polygons):
  if indices:p.material_index=indices[i]
  p.use_smooth=smooth
 return ob
def uv(ob):
 bpy.ops.object.select_all(action='DESELECT');bpy.context.view_layer.objects.active=ob;ob.select_set(True);bpy.ops.object.mode_set(mode='EDIT');bpy.ops.mesh.select_all(action='SELECT');bpy.ops.uv.smart_project(angle_limit=math.radians(66),island_margin=.025);bpy.ops.object.mode_set(mode='OBJECT');ob.select_set(False)
def uv_sphere(name,loc,scale,mat,seg=20,rings=12):
 bpy.ops.mesh.primitive_uv_sphere_add(segments=seg,ring_count=rings,radius=1,location=loc)
 ob=bpy.context.object;ob.name=name;ob.scale=scale;ob.data.materials.append(mat)
 for p in ob.data.polygons:p.use_smooth=True
 return ob
def cylinder(name,loc,radius,depth,mat,verts=18,rot=None):
 bpy.ops.mesh.primitive_cylinder_add(vertices=verts,radius=radius,depth=depth,location=loc,rotation=rot or (0,0,0))
 o=bpy.context.object;o.name=name;o.data.materials.append(mat);return o
def tube(name,points,radius,mat,side=6):
 # Lightweight polygon tube transported along its path
 vs=[];fs=[]
 for i,p in enumerate(points):
  p=Vector(p);t=(Vector(points[min(i+1,len(points)-1)])-Vector(points[max(i-1,0)])).normalized()
  ex=t.cross(Vector((0,0,1))).normalized()
  if ex.length<.01:ex=t.cross(Vector((0,1,0))).normalized()
  ey=t.cross(ex).normalized()
  vs.extend([tuple(p+radius*(cos(j*2*pi/side)*ex+sin(j*2*pi/side)*ey)) for j in range(side)])
 for i in range(len(points)-1):
  for j in range(side):fs.append((side*i+j,side*i+(j+1)%side,side*(i+1)+(j+1)%side,side*(i+1)+j))
 fs.extend([tuple(reversed(range(side))),tuple(side*(len(points)-1)+j for j in range(side))])
 return mesh(name,vs,fs,[mat],smooth=True)
def shard(name,loc,height,radius,tilt,mat1,mat2,n=6,seed=1):
 rng=random.Random(seed);vs=[]
 # Irregular tall crystal, three faceted rings plus sharp terminated tips.
 for z,r in [(0,.13),(.20,.89),(.56,1),(.86,.74)]:
  for i in range(n):
   a=i*2*pi/n;rr=radius*r*(.85+.3*rng.random())
   vs.append((rr*cos(a),rr*sin(a),height*z))
 vs.append((radius*.15,-radius*.12,height))
 fs=[];ids=[]
 for k in range(3):
  for i in range(n):
   j=(i+1)%n
   fs.extend([(k*n+i,k*n+j,(k+1)*n+j),(k*n+i,(k+1)*n+j,(k+1)*n+i)])
   ids.extend([1 if (i+k)%4==0 else 0,0 if (i+k)%3 else 1])
 for i in range(n):fs.append((3*n+i,3*n+(i+1)%n,4*n));ids.append(i%2)
 fs.append(tuple(reversed(range(n))));ids.append(0)
 o=mesh(name,vs,fs,[mat1,mat2],ids);o.location=loc;o.rotation_euler=tilt;return o
def make_heart():
 # Large central bloodcrystal surrounded by dark broken ruby shards and hot fissures.
 a=[shard("Bloodcrystal core",(0,0,0),.62,.17,(.08,-.10,.24),red,red2,7,19)]
 for i,(x,y,h,r,rot) in enumerate([(-.14,-.035,.43,.095,(0,-.37,-.3)),(.13,-.025,.47,.10,(.05,.32,.22)),(-.045,-.12,.31,.104,(.32,.05,.45)),(.07,.11,.40,.10,(-.31,.04,.7))]):
  a.append(shard("Bloodcrystal satellite", (x,y,.025),h,r,rot,red,tip,6,i+30))
 a.append(shard("Crimson molten heart seam",(-.045,-.075,.105),.41,.028,(.11,-.1,.2),hot,tip,5,53))
 a.append(shard("Crimson molten heart seam",(.09,.045,.06),.33,.026,(.03,.27,.14),hot,tip,5,54))
 a.append(tube("Fine molten fissure",[(-.03,-.136,.16),(.035,-.163,.23),(.018,-.166,.30),(.083,-.135,.39)],.0045,hot,5))
 return a
# Shared organic teardrop recipe; keeps the other four approved models intact.
import sys
sys.path.insert(0,os.path.join(ROOT,"art"))
from loot_scale_shape_v13 import make_scale
def make_slime():
 a=[]
 a.append(uv_sphere("Luminous slime core", (0,0,.245),(.14,.14,.15),slime_inner,18,11))
 ob=uv_sphere("Translucent gel membrane",(0,0,.24),(.24,.235,.24),slime_outer,24,14);a.append(ob)
 for i in range(3):
  pts=[]
  for j in range(18):
   t=j*2*pi/17;pts.append((.17*cos(t),.17*sin(t)*cos(i*1.047),.24+.17*sin(t)*sin(i*1.047)))
  a.append(tube("Suspended luminous gel ripple",pts,.0065,slime_soft,5))
 for i,(x,y,z,r) in enumerate([(.11,.055,.28,.028),(-.08,-.06,.16,.023),(.05,-.11,.35,.018)]):
  a.append(uv_sphere("Trapped gel bubble",(x,y,z),(r,r,r),slime_soft,10,7))
 return a
def make_dagger():
 a=[]
 # Asymmetric curved pointed dagger rests nearly horizontal, sharpened bevel.
 rings=[(-.37,.13,.0),(-.25,.085,.045),(-.12,-.01,.072),(.035,-.024,.064),(.12,0,.067)]
 vs=[]
 for y,c,w in rings:
  vs.extend([(c-w,y,.027),(c,y,.069),(c+w,y,.027),(c,y,.012)])
 fs=[];ids=[]
 for k in range(len(rings)-1):
  for j in range(4):
   fs.append((k*4+j,k*4+(j+1)%4,(k+1)*4+(j+1)%4,(k+1)*4+j));ids.append(0)
 fs.extend([(0,1,2,3),(16,19,18,17)]);ids.extend([1,0])
 ob=mesh("Curved goblin blade",vs,fs,[rust,blade_edge],ids);uv(ob);a.append(ob)
 a.append(tube("Narrow polished cutting edge",[(c+w,y,.027) for y,c,w in rings],.007,blade_edge,5))
 # Intricate cross guard; hammered guard curls and decorative studs.
 a.append(tube("Swept bronze quillon",[(-.17,.14,.055),(-.11,.12,.065),(-.035,.125,.062),(.04,.125,.062),(.12,.11,.062),(.16,.085,.055)],.022,brass,8))
 a.append(cylinder("Dagger leather grip",(0,.25,.055),.048,.235,leather,14,(pi/2,0,0)))
 pts=[]
 for i in range(91):
  t=i/90;theta=t*2*pi*8;pts.append((.050*cos(theta),.145+.218*t,.056+.050*sin(theta)))
 a.append(tube("Wound grip leather wrap",pts,.0095,leather,5))
 for y in [.14,.36]:a.append(cylinder("Worn metal grip collar",(0,y,.056),.058,.027,brass,14,(pi/2,0,0)))
 a.append(uv_sphere("Dagger pommel",(0,.385,.059),(.062,.044,.062),rust,12,7))
 return a
def make_coin_pouch():
 a=[];n=24;vs=[]
 # Two dozen longitudinal pleats vary at the drawstring neck, and wider body rests on flattened base.
 profile=[(.00,.12),(.025,.16),(.062,.194),(.12,.218),(.18,.218),(.235,.203),(.285,.177),(.33,.127),(.365,.091),(.40,.095),(.425,.115),(.455,.135)]
 for j,(z,r) in enumerate(profile):
  for i in range(n):
   t=i*2*pi/n;fold=(.055+.10*(j/(len(profile)-1))**2)*cos(6*t+.4*sin(3*t))+.035*sin(3*t+j*.5)
   vs.append((r*(1+fold)*cos(t),r*(1+fold)*sin(t)*.84,z+.007*sin(6*t) if j>8 else z))
 fs=[];inds=[]
 for j in range(len(profile)-1):
  for i in range(n):
   fs.append((j*n+i,j*n+(i+1)%n,(j+1)*n+(i+1)%n,(j+1)*n+i));inds.append(1 if i%4==3 and j>=9 else 0)
 fs.append(tuple(reversed(range(n))));inds.append(0)
 ob=mesh("Pleated drawstring leather pouch",vs,fs,[pouch_mat,pouch_fold],inds,True)
 uv_layer=ob.data.uv_layers.new(name="Continuous fold UV")
 for face in ob.data.polygons:
  ids=[ob.data.loops[k].vertex_index for k in face.loop_indices]
  seam=any(v%n==0 for v in ids) and any(v%n==n-1 for v in ids)
  for index in face.loop_indices:
   v=ob.data.loops[index].vertex_index
   uv_layer.data[index].uv=(1 if seam and v%n==0 else (v%n)/n,(v//n)/(len(profile)-1))
 a.append(ob)
 a.append(uv_sphere("Recessed dark pouch interior",(0,0,.410),(.104,.083,.012),pouch_fold,16,8))
 a.append(tube("Rolled leather opening",[(.135*cos(i*2*pi/36),.113*sin(i*2*pi/36),.455+.007*sin(i*12*pi/36)) for i in range(37)],.008,pouch_mat,6))
 points=[(.098*cos(i*2*pi/36),.087*sin(i*2*pi/36),.376+.006*sin(i*4*pi/36)) for i in range(37)]
 a.append(tube("Drawstring knot winding",points,.012,cord,6))
 a.append(tube("Drawstring loose end",[(.06,-.083,.375),(.104,-.15,.34),(.145,-.167,.295),(.105,-.179,.267)],.009,cord,6))
 a.append(tube("Drawstring loop",[(.06,-.083,.375),(.005,-.171,.40),(-.077,-.171,.38),(-.062,-.11,.365),(.06,-.083,.375)],.009,cord,6))
 # Layered coins with recessed stamped central medallion.
 for i,(x,y,count) in enumerate([(.22,-.16,2),(.335,-.06,3),(.28,.065,1),(.17,-.24,1)]):
  for k in range(count):
   a.append(cylinder("Gold coin",(x,y,.013+.019*k),.057,.016,gold,18))
  z=.023+.019*(count-1)
  a.append(cylinder("Inset stamped medallion",(x,y,z),.042,.003,gold_shadow,18))
  a.append(cylinder("Coin centre relief",(x,y,z+.003),.023,.004,gold,14))
  for angle in range(0,3):
   t=angle*2*pi/3
   a.append(cylinder("Gold embossed stamp",(x+.032*cos(t),y+.032*sin(t),z+.003),.005,.003,gold,8))
 return a
def unify(objects,name):
 bpy.ops.object.select_all(action='DESELECT')
 for o in objects:
  o.select_set(True)
 bpy.context.view_layer.objects.active=objects[0];bpy.ops.object.convert(target='MESH');bpy.ops.object.join();o=bpy.context.object
 bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
 # Origin/pivot at horizontal bounding box centre, lowest vertex touches ground.
 world=[o.matrix_world@v.co for v in o.data.vertices]
 p=Vector(((min(v.x for v in world)+max(v.x for v in world))/2,(min(v.y for v in world)+max(v.y for v in world))/2,min(v.z for v in world)))
 bpy.context.scene.cursor.location=p;bpy.ops.object.origin_set(type='ORIGIN_CURSOR');o.location=(0,0,0);o.name=name
 bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
 return o
MODELS=[("pilot_dragon_heart",make_heart),("pilot_obsidian_scale",make_scale),("pilot_slime_core",make_slime),("pilot_goblin_dagger",make_dagger),("pilot_coin_pouch",make_coin_pouch)]
assets=[]
for key,make in MODELS:
 o=unify(make(),key)
 # export one joined mesh with atlas/material surfaces and no cameras, lights or collision.
 bpy.ops.object.select_all(action='DESELECT');o.select_set(True);bpy.context.view_layer.objects.active=o
 bpy.ops.export_scene.gltf(filepath=os.path.join(OUT,key+".glb"),export_format='GLB',use_selection=True,export_apply=True,export_yup=True,export_materials='EXPORT')
 o.data.calc_loop_triangles();print("PILOT_TRIANGLES",key,len(o.data.loop_triangles),"MATERIALS",len(o.data.materials))
 assets.append(o)
# Native editable Blender pilot source, isolated authored models arranged at origin separately by collection.
for i,o in enumerate(assets):
 o.location=((i-2)*.92,0,0)
bpy.context.preferences.filepaths.save_version=0;bpy.ops.wm.save_as_mainfile(filepath=os.path.join(QA,"pilot_loot_assets.blend"))
# Studio preview: not in GLB. Dark slate display plinths with soft light, no references copied.
floor_mat=material("Studio charcoal slate",(.023,.032,.041),.12,.72)
for i,o in enumerate(assets):
 x=(i-2)*.92
 bpy.ops.mesh.primitive_cube_add(size=1,location=(x,0,-.055));ped=bpy.context.object;ped.scale=(.78,.89,.11);ped.data.materials.append(floor_mat)
 bpy.ops.object.transform_apply(location=False,rotation=False,scale=True);bev=ped.modifiers.new("Soft cut stone bevel","BEVEL");bev.width=.025;bev.segments=3
 bpy.ops.object.modifier_add(type="WEIGHTED_NORMAL")
bpy.ops.mesh.primitive_plane_add(size=30,location=(0,0,-.12));bpy.context.object.data.materials.append(floor_mat)
scene=bpy.context.scene
scene.world.color=(.12,.12,.12)
def light(name,loc,energy,col,size):
 d=bpy.data.lights.new(name,'AREA');o=bpy.data.objects.new(name,d);scene.collection.objects.link(o);o.location=loc;d.energy=energy;d.color=col;d.shape="DISK";d.size=size;o.rotation_euler=(Vector((0,0,.2))-o.location).to_track_quat('-Z','Y').to_euler()
light("Wide overhead key",(-1,-3,4),450,(1,.90,.77),3.2)
light("Cool edge light",(2,2,3),520,(.55,.72,1),2.6)
light("Soft front fill",(1,-3,1),120,(.8,.88,1),2.8)
cam=bpy.data.cameras.new("Studio 3-quarter");co=bpy.data.objects.new("Studio 3-quarter",cam);scene.collection.objects.link(co);scene.camera=co;cam.type='ORTHO';cam.ortho_scale=4.9
scene.render.engine='CYCLES';scene.cycles.samples=32;scene.cycles.use_denoising=False
scene.render.resolution_x=1600;scene.render.resolution_y=650;scene.render.resolution_percentage=100
scene.view_settings.view_transform="AgX"
scene.render.image_settings.file_format="PNG"
for name,location,target in [("pilot_loot_threequarter",(2.4,-6,4.7),(0,0,.13))]:
 co.location=location;co.rotation_euler=(Vector(target)-co.location).to_track_quat('-Z','Y').to_euler()
 scene.render.filepath=os.path.join(QA,name+".png");bpy.ops.render.render(write_still=True)
