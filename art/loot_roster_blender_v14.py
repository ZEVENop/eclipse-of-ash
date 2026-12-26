"""Approved remaining monster loot roadmap: eleven materials plus Demon King crown.
Blender 4.3: blender -b -t 5 -P art/loot_roster_blender_v14.py
One editable asset source, twelve static ground-pivoted GLBs, no pilot edits.
"""
import bpy, math, os, random, numpy as np
from mathutils import Vector
from math import sin,cos,pi,sqrt
ROOT=os.getcwd();OUT=os.path.join(ROOT,"assets","loot");QA=os.path.join(ROOT,"QA","v13","roster_loot")
os.makedirs(OUT,exist_ok=True);os.makedirs(QA,exist_ok=True)
bpyOPS=bpy.ops
bpyOPS.object.select_all(action='SELECT');bpyOPS.object.delete(use_global=False)
for m in list(bpy.data.materials):bpy.data.materials.remove(m)
rng=random.Random(113)
def mat(name,c,metal=0,rough=.5,em=None,power=0,alpha=1):
 m=bpy.data.materials.new(name);m.use_nodes=True;m.diffuse_color=(*c,alpha)
 p=m.node_tree.nodes.get("Principled BSDF");p.inputs["Base Color"].default_value=(*c,1);p.inputs["Metallic"].default_value=metal;p.inputs["Roughness"].default_value=rough
 if em:p.inputs["Emission Color"].default_value=(*em,1);p.inputs["Emission Strength"].default_value=power
 if alpha<1:p.inputs["Alpha"].default_value=alpha;m.surface_render_method='DITHERED'
 return m
def weather(name,c,other,metal,rough,seed=0,stripe=False):
 m=mat(name,c,metal,rough)
 N=128;r=np.random.default_rng(seed);y,x=np.mgrid[0:N,0:N];n=np.zeros((N,N))
 for f,a in [(2,.25),(4,.2),(7,.12),(13,.08),(23,.05),(37,.03)]:
  n+=a*np.sin((x+3*np.sin(y/N*2*pi))*f*2*pi/N+r.uniform(0,6))*np.cos(y*(f+1)*2*pi/N+r.uniform(0,6))
 n+=r.normal(0,.035,(N,N))
 if stripe:n=.49*n+.13*np.sin((x+.18*y)*2*pi*17/N+.8*np.sin(y*2*pi/N))+.1*np.sin(x*2*pi*43/N)
 t=np.clip((n+.25)*1.6,0,1);a=np.array(c);b=np.array(other)
 rgb=a[None,None,:]*(1-t[:,:,None])+b[None,None,:]*t[:,:,None]
 rgba=np.concatenate([rgb,np.ones((N,N,1))],axis=2).astype(np.float32)
 im=bpy.data.images.new(name+" texture",width=N,height=N);im.pixels.foreach_set(rgba.reshape(-1));im.pack()
 tex=m.node_tree.nodes.new("ShaderNodeTexImage");tex.image=im;m.node_tree.links.new(tex.outputs["Color"],m.node_tree.nodes.get("Principled BSDF").inputs["Base Color"])
 return m
# Distinct physically themed material palettes.
ruby=mat("Ruby garnet transparent facets",(.28,.007,.016),.43,.21,(.38,.004,.009),.38)
ruby_dark=mat("Ruby fracture shadow",(.065,.002,.012),.59,.21)
ruby_tip=mat("Ruby scarlet light",(.55,.018,.032),.27,.16,(.69,.008,.02),.58)
sapphire=mat("Sapphire royal blue facets",(.023,.064,.31),.50,.19,(.015,.12,.63),.32)
sapphire_dark=mat("Sapphire indigo fractures",(.008,.014,.082),.65,.24)
sapphire_tip=mat("Sapphire icy glints",(.075,.24,.60),.3,.17,(.035,.32,.92),.63)
emerald=mat("Emerald mana green glasslike facets",(.018,.24,.075),.42,.18,(.02,.58,.14),.55)
emerald_dark=mat("Emerald forest shadow",(.009,.06,.022),.5,.25)
emerald_tip=mat("Emerald glint",(.08,.48,.20),.29,.17,(.12,.77,.29),.55)
ivory=weather("Ancient ivory grain",(.47,.38,.25),(.67,.57,.37),.05,.48,22,True)
ivory_tip=mat("Polished ivory cutting tip",(.57,.46,.31),.15,.37)
gold=weather("Antique engraved dragon gold",(.39,.22,.047),(.56,.34,.10),.77,.34,8)
gold_edge=mat("Polished gold filigree",(.67,.43,.10),.82,.28)
gold_dark=mat("Gold engraving recess",(.15,.072,.027),.6,.48)
bone=weather("Porous ancient bone",(.36,.29,.20),(.56,.47,.34),.025,.65,21)
bone_tooth=mat("Yellowed enamel",(.59,.48,.33),.04,.48)
socket=mat("Deep bone cavity",(.004,.003,.002),0,.99)
glass=mat("Bottle transparent glass shell",(.16,.25,.27),.03,.10,None,0,.10)
glass_edge=mat("Refracted thick glass lip",(.30,.47,.49),.12,.13,None,0,.38)
fluid=mat("Crimson restorative liquid",(.28,.002,.006),.03,.16,(.12,.001,.003),.09)
fluid_surface=mat("Potion meniscus warm highlight",(.35,.005,.009),.08,.15,(.20,.002,.003),.13)
cork=weather("Natural aged cork",(.28,.14,.065),(.46,.28,.13),.02,.83,13)
cord=mat("Leather neck binding",(.14,.064,.025),.03,.74)
shadow_shell=mat("Violet orb translucent membrane",(.29,.066,.50),.06,.18,(.15,.014,.37),.21,.24)
shadow_inner=mat("Violet essence abyss",(.04,.006,.078),.28,.26,(.10,.005,.29),.25)
shadow_ribbon=mat("Violet essence luminous swirls",(.35,.025,.64),.1,.24,(.45,.01,1.0),1.36)
shadow_ribbon_dim=mat("Purple smoke swirl",(.12,.016,.24),.18,.3,(.27,.005,.7),.58)
iron=weather("Blackened dark iron",(.032,.029,.032),(.13,.062,.040),.74,.48,7)
iron_edge=mat("Blunted polished iron edge",(.10,.10,.125),.82,.33)
iron_dark=mat("Burnished obsidian talon",(.021,.018,.027),.72,.34)
rune_rock=weather("Worn slate chipped rune tablet",(.047,.058,.066),(.11,.12,.14),.12,.71,16)
rune_edge=mat("Chipped grey stone edge",(.09,.105,.12),.14,.73)
rune_glow=mat("Cyan rune inlay",(.08,.39,.54),.20,.29,(.05,.66,1.0),1.65)
rune_recess=mat("Rune carved recess",(.011,.028,.036),.08,.72)
obsidian=mat("Demon black obsidian",(.015,.014,.019),.71,.37)
obsidian2=mat("Demon scorched purple rock",(.035,.018,.042),.62,.47)
magma=mat("Demon molten crimson seam",(.53,.005,.018),.19,.2,(1,.006,.021),2.35)
magma_dim=mat("Crimson cooling seam",(.30,.01,.016),.34,.29,(.71,.008,.018),.8)
abyss=mat("Abyss shard dark violet",(.052,.010,.105),.6,.21,(.10,.004,.26),.3)
abyss_dark=mat("Abyssal black fracture",(.008,.004,.024),.67,.27)
abyss_red=mat("Abyss crimson fissure",(.33,.004,.03),.32,.19,(.81,.008,.041),.78)
crown_base=weather("Demon royal blackened gold",(.075,.045,.019),(.23,.105,.033),.78,.40,12)
crown_gold=mat("Demon crown raised gilt",(.38,.20,.054),.78,.3)
crown_dark=mat("Demon crown black obsidian spikes",(.018,.018,.025),.68,.32)
crown_gem=mat("Royal eclipse burning ruby",(.28,.006,.022),.37,.20,(.95,.007,.028),1.28)

def objmesh(name,verts,faces,materials,indices=None,smooth=False):
 me=bpy.data.meshes.new(name);me.from_pydata(verts,[],faces);me.update();o=bpy.data.objects.new(name,me);bpy.context.collection.objects.link(o)
 for m in materials:me.materials.append(m)
 for i,p in enumerate(me.polygons):
  p.use_smooth=smooth
  if indices:p.material_index=indices[i]
 return o
def smart_uv(o):
 bpyOPS.object.select_all(action='DESELECT');o.select_set(True);bpy.context.view_layer.objects.active=o
 bpyOPS.object.mode_set(mode='EDIT');bpyOPS.mesh.select_all(action='SELECT');bpyOPS.uv.smart_project(angle_limit=math.radians(66),island_margin=.02);bpyOPS.object.mode_set(mode='OBJECT')
 o.select_set(False)
def uv_sphere(name,loc,scale,m,seg=20,rings=12,rot=None):
 bpyOPS.mesh.primitive_uv_sphere_add(segments=seg,ring_count=rings,radius=1,location=loc)
 o=bpy.context.object;o.name=name;o.scale=scale;o.data.materials.append(m)
 if rot:o.rotation_euler=rot
 for p in o.data.polygons:p.use_smooth=True
 return o
def bevel_cuboid(name,loc,scale,m,bevel=.01,segments=2,rot=None):
 bpyOPS.mesh.primitive_cube_add(size=1,location=loc);o=bpy.context.object;o.name=name;o.scale=scale
 if rot:o.rotation_euler=rot
 o.data.materials.append(m);bpyOPS.object.transform_apply(location=False,rotation=False,scale=True)
 mod=o.modifiers.new("Soft edges","BEVEL");mod.width=bevel;mod.segments=segments
 bpyOPS.object.modifier_apply(modifier=mod.name)
 return o
def cylinder(name,loc,r,depth,m,vertices=16,rot=None):
 bpyOPS.mesh.primitive_cylinder_add(vertices=vertices,radius=r,depth=depth,location=loc,rotation=rot or (0,0,0));o=bpy.context.object;o.name=name;o.data.materials.append(m)
 for p in o.data.polygons:p.use_smooth=len(p.vertices)==4
 return o
def tube(name,points,radii,mats,side=8,flat=False):
 vs=[];fs=[];ids=[];N=len(points)
 for i,p in enumerate(points):
  p=Vector(p);t=(Vector(points[min(i+1,N-1)])-Vector(points[max(i-1,0)])).normalized()
  ex=t.cross(Vector((0,0,1))).normalized()
  if ex.length<.01:ex=t.cross(Vector((0,1,0))).normalized()
  ey=t.cross(ex).normalized()
  rr=radii[i] if isinstance(radii,(tuple,list)) else radii
  if isinstance(rr,(tuple,list)):rx,ry=rr
  else:rx=ry=rr
  vs.extend([tuple(p+rx*cos(j*2*pi/side)*ex+ry*sin(j*2*pi/side)*ey) for j in range(side)])
 for i in range(N-1):
  for j in range(side):
   fs.append((side*i+j,side*i+(j+1)%side,side*(i+1)+(j+1)%side,side*(i+1)+j))
   ids.append(1 if len(mats)>1 and i>N*.8 else 0)
 fs.extend([tuple(reversed(range(side))),tuple(side*(N-1)+j for j in range(side))]);ids.extend([0,0])
 o=objmesh(name,vs,fs,mats,ids,not flat)
 uv=o.data.uv_layers.new(name="Curved object grain UV")
 for f in o.data.polygons:
  corners=[o.data.loops[i].vertex_index for i in f.loop_indices]
  seam=any(v%side==0 for v in corners) and any(v%side==side-1 for v in corners)
  for l in f.loop_indices:
   v=o.data.loops[l].vertex_index;uv.data[l].uv=(1.0 if seam and v%side==0 else (v%side)/side,(v//side)/max(N-1,1))
 return o
def lathe(name,profile,mats,sides=24,smooth=True,material_rows=None):
 verts=[];faces=[];ids=[]
 for z,r in profile:
  for i in range(sides):
   a=2*pi*i/sides;verts.append((r*cos(a),r*sin(a),z))
 for j in range(len(profile)-1):
  for i in range(sides):
   faces.append((j*sides+i,j*sides+(i+1)%sides,(j+1)*sides+(i+1)%sides,(j+1)*sides+i))
   ids.append(material_rows[j] if material_rows else 0)
 # close end profiles; near-zero rings avoid zero-area caps.
 faces.extend([tuple(reversed(range(sides))),tuple((len(profile)-1)*sides+i for i in range(sides))]);ids.extend([0,0])
 return objmesh(name,verts,faces,mats,ids,smooth)
def ring(name,loc,radius,tube_r,material,axis='Z',N=30):
 p=[]
 for i in range(N+1):
  a=2*pi*i/N
  if axis=='Y':p.append((loc[0]+radius*cos(a),loc[1],loc[2]+radius*sin(a)))
  else:p.append((loc[0]+radius*cos(a),loc[1]+radius*sin(a),loc[2]))
 return tube(name,p,tube_r,[material],6)
def crystal(name,loc,height,radius,tilt,materials,n=6,seed=1,profile=None):
 rr=random.Random(seed);vs=[];fs=[];ids=[]
 profile=profile or [(0,.26),(.14,.77),(.47,1.0),(.78,.84),(.93,.48)]
 for z,r in profile:
  for i in range(n):
   a=i*2*pi/n+.06*(z-.4);r2=radius*r*(.93+.14*rr.random())
   vs.append((r2*cos(a),r2*sin(a),height*z))
 vs.append((radius*.15,-radius*.10,height));K=len(profile)
 for k in range(K-1):
  for i in range(n):
   j=(i+1)%n
   fs.append((k*n+i,k*n+j,(k+1)*n+j,(k+1)*n+i));ids.append(1 if (i+2*k+seed)%7==0 else 0)
 for i in range(n):
  fs.append(((K-1)*n+i,(K-1)*n+(i+1)%n,K*n));ids.append(2 if i%2==0 else 0)
 fs.append(tuple(reversed(range(n))));ids.append(1)
 o=objmesh(name,vs,fs,materials,ids);o.location=loc;o.rotation_euler=tilt;return o
def make_ruby():
 # Brilliant-cut ruby: broad octagonal girdle, table and angled crown
 # faces, sharply tapered pavilion. Unlike the spired Dragon Heart core.
 def cut(name,loc,r,h,tilt,seed):
  n=10;verts=[];faces=[];materials=[ruby,ruby_dark,ruby_tip]
  for z,rad,phase in [(0,.04,0),(.38,1,0),(.48,.98,0),(.74,.71,pi/n),(1,.55,0)]:
   for i in range(n):
    t=2*pi*i/n+phase;verts.append((r*rad*cos(t),r*rad*sin(t),z*h))
  inds=[]
  for k in range(4):
   for i in range(n):
    j=(i+1)%n
    faces.extend([(k*n+i,k*n+j,(k+1)*n+j),(k*n+i,(k+1)*n+j,(k+1)*n+i)])
    inds.extend([2 if (i+k+seed)%5==0 else 0,1 if (i+2*k)%8==0 else 0])
  faces.extend([tuple(reversed(range(n))),tuple(4*n+i for i in range(n))]);inds.extend([1,2])
  o=objmesh(name,verts,faces,materials,inds);o.location=loc;o.rotation_euler=tilt;return o
 return [cut("Crown-cut Ruby Soul Gem",(0,0,.035),.205,.36,(.12,-.24,.2),18),
         cut("Small companion cut ruby",(.19,-.095,.035),.092,.18,(-.23,.39,.1),9)]
def make_sapphire():
 a=[crystal("Sapphire tall cold soul crystal",(0,0,.02),.59,.118,(-.11,.13,.3),[sapphire,sapphire_dark,sapphire_tip],6,18,[(0,.20),(.17,.85),(.64,.99),(.87,.68)])]
 for i,(x,y,h,r,rot) in enumerate([(-.13,-.03,.45,.09,(.12,-.50,.2)),(.11,.04,.43,.093,(-.23,.38,-.4)),(.02,-.12,.28,.078,(.50,.02,.3)),(-.01,.10,.24,.05,(-.33,.13,.5))]):
  a.append(crystal("Sapphire angular satellite",(x,y,.015),h,r,rot,[sapphire,sapphire_dark,sapphire_tip],5,i+80))
 return a
def make_mana():
 a=[crystal("Emerald mana crown shard",(0,0,.015),.49,.11,(.05,-.07,.15),[emerald,emerald_dark,emerald_tip],6,97)]
 for i in range(6):
  t=i*2*pi/6;r=.13+.014*(i%2)
  a.append(crystal("Emerald outward crystalline blade",(r*cos(t),r*sin(t),.012),.28+.075*(i%3),.062+.006*(i%2),(.36*sin(t),.36*cos(t),t),[emerald,emerald_dark,emerald_tip],5,41+i))
 return a
def make_fang():
 a=[]
 pts=[];rads=[]
 for i in range(23):
  t=i/22;x=.49*t;y=.29*(1-cos(t*1.65));z=.085+.07*sin(pi*t)-.03*t
  pts.append((x,y,z));r=.100*(1-t)**.78+.003
  rads.append((r,r*.82))
 a.append(tube("Ancient curved ivory dragon fang",pts,rads,[ivory,ivory_tip],14))
 # Engraved gold sleeve follows the broader base independently of the taper.
 sleeve_pts=pts[:7];sleeve_r=[(rads[i][0]+.011,rads[i][1]+.011) for i in range(7)]
 a.append(tube("Fang ornate gold ferrule",sleeve_pts,sleeve_r,[gold,gold_dark],16))
 for i in [0,2,5]:
  center=Vector(pts[i]);t=(Vector(pts[i+1])-Vector(pts[max(0,i-1)])).normalized()
  ex=t.cross(Vector((0,0,1))).normalized();ey=t.cross(ex).normalized();rr=sleeve_r[i]
  points=[tuple(center+(rr[0]+.002)*cos(j*2*pi/28)*ex+(rr[1]+.002)*sin(j*2*pi/28)*ey) for j in range(29)]
  a.append(tube("Fang golden ornamental band",points,.0055,[gold_edge],6))
 # Raised ornamental chevrons along sleeve, not flat decal.
 for a0 in [0,2.1,4.2]:
  line=[]
  for i in range(7):
   t=i/6;center=Vector(pts[i]);ang=a0+.42*sin(t*pi*2)
   line.append(tuple(center+Vector((0,sleeve_r[i][0]*cos(ang),sleeve_r[i][1]*sin(ang)))))
  a.append(tube("Gold ferrule chased engraving",line,.0045,[gold_edge],5))
 return a
def make_bone_bundle():
 a=[]
 for angle in [-.82,.72]:
  u=Vector((cos(angle),sin(angle),0));p=Vector((0,0,.038));start=p-u*.27;end=p+u*.27
  points=[tuple(start+(end-start)*t) for t in [0,.13,.35,.65,.87,1]]
  a.append(tube("Crossed aged long bone",points,[.024,.035,.025,.026,.033,.025],[bone],10))
  for side in [-1,1]:
   c=p+u*.27*side;v=Vector((-u.y,u.x,0))*.025
   a.append(uv_sphere("Rounded articulating bone end",tuple(c+v),(.037,.036,.035),bone,10,7))
   a.append(uv_sphere("Rounded articulating bone end",tuple(c-v),(.034,.038,.035),bone,10,7))
 # An anatomically tapered skull surface, wider at the temporal dome and
 # narrow around the retained upper jaw. Eye sockets and nasal hole are
 # genuinely carved, with deeply recessed flat dark backings (no eyeballs).
 N=28;verts=[];faces=[]
 rings=[(.115,.060,.020,.013),(.137,.094,.060,-.060),(.167,.116,.097,-.032),(.202,.133,.128,-.008),(.249,.155,.144,.008),(.288,.165,.153,.022),(.33,.165,.148,.025),(.365,.149,.13,.028),(.397,.114,.093,.030),(.422,.060,.048,.03),(.433,.008,.008,.03)]
 for z,w,d,y0 in rings:
  for i in range(N):
   t=i*2*pi/N;xx=w*cos(t);v=sin(t)
   yy=y0+d*((-abs(v)**.78) if v<0 else v)
   # Slight natural temporal irregularity, not a perfect sphere.
   zz=z+.003*sin(3*t)*sin((z-.11)/.32*pi)
   verts.append((xx,yy,zz))
 for j in range(len(rings)-1):
  for i in range(N):faces.append((j*N+i,j*N+(i+1)%N,(j+1)*N+(i+1)%N,(j+1)*N+i))
 faces.extend([tuple(reversed(range(N))),tuple((len(rings)-1)*N+i for i in range(N))])
 skull=objmesh("Anatomically tapered ancient skull",verts,faces,[bone],smooth=True);smart_uv(skull)
 for x in [-.064,.064]:
  cutter=uv_sphere("Angular orbital cutter",(x,-.139,.260),(.064,.103,.052),socket,18,13,rot=(0,.14*(1 if x>0 else -1),0))
  bpy.context.view_layer.objects.active=cutter;bpyOPS.object.transform_apply(location=False,rotation=False,scale=True)
  bpy.context.view_layer.objects.active=skull
  mod=skull.modifiers.new("True deep orbital bone aperture","BOOLEAN");mod.operation='DIFFERENCE';mod.object=cutter;mod.solver='EXACT'
  bpyOPS.object.modifier_apply(modifier=mod.name);bpy.data.objects.remove(cutter,do_unlink=True)
  a.append(uv_sphere("Deep shadow lining inside eye aperture",(x,-.058,.262),(.049,.009,.037),socket,12,7))
 # Nasal aperture is tall, irregular inverted triangle; cut below the brow.
 cutter=objmesh("Nasal hollow cutter",[(-.034,-.23,.184),(.034,-.23,.184),(0,-.23,.239),(-.026,-.035,.187),(.026,-.035,.187),(0,-.035,.235)],[(0,1,2),(3,5,4),(0,3,4,1),(1,4,5,2),(2,5,3,0)],[socket])
 bpy.context.view_layer.objects.active=skull
 mod=skull.modifiers.new("True nasal aperture","BOOLEAN");mod.operation='DIFFERENCE';mod.object=cutter;mod.solver='EXACT'
 bpyOPS.object.modifier_apply(modifier=mod.name);bpy.data.objects.remove(cutter,do_unlink=True)
 a.append(objmesh("Deep black nasal aperture lining",[(-.025,-.061,.187),(.025,-.061,.187),(0,-.061,.233)],[(0,1,2)],[socket]))
 a.append(skull)
 # Retained upper tooth row with tapering arch, slight irregularities and
 # missing lower jaw, rather than a cartoon smile.
 for i in range(10):
  t=(i-4.5)/4.5;x=(i-4.5)*.0195;y=-.123+.026*t*t
  z=.122+.007*abs(t);height=.029+.006*sin(i*1.8)
  a.append(bevel_cuboid("Individual aged upper tooth",(x,y,z),(.016+.002*cos(i),.025,height),bone_tooth,.0032,1,rot=(.03,.035*sin(i),.08*t)))
 return a
def make_potion():
 a=[]
 # Real, rounded vessel glass silhouette; fluid has independent meniscus and
 # shell visibility. External highlights and cork are separate material surfaces.
 outer=[(.018,.085),(.026,.13),(.07,.168),(.14,.186),(.225,.184),(.29,.15),(.34,.09),(.375,.054),(.42,.054),(.433,.073),(.454,.073),(.465,.056)]
 ob=lathe("Transparent blown potion glass",outer,[glass,glass_edge],32,True,[0]*8+[1,1,1]);a.append(ob)
 inside=[(.025,.072),(.045,.122),(.085,.155),(.145,.168),(.205,.169),(.24,.161),(.264,.147)]
 a.append(lathe("Separate crimson potion liquid",inside,[fluid],28))
 a.append(cylinder("Crimson liquid meniscus",(0,0,.263),.146,.004,fluid_surface,28))
 a.append(cylinder("Natural potion cork",(0,0,.462),.048,.067,cork,18))
 a.append(ring("Thick glass mouth rim",(0,0,.454),.064,.009,glass_edge,'Z',24))
 for z in [.390,.402]:a.append(ring("Bottle leather neck winding",(0,0,z),.058,.007,cord,'Z',24))
 a.append(tube("Loose tied neck string",[(.055,-.018,.401),(.10,-.053,.39),(.075,-.084,.352),(.054,-.098,.338)],.006,[cord],6))
 return a
def make_shadow_orb():
 a=[]
 a.append(uv_sphere("Deep violet essence interior",(0,0,.264),(.158,.158,.158),shadow_inner,22,14))
 a.append(uv_sphere("Translucent violet ether membrane",(0,0,.264),(.223,.223,.223),shadow_shell,26,16))
 for i in range(4):
  points=[]
  rr=.173+i*.009
  for j in range(35):
   t=j/34;az=2*pi*t*1.14+i*pi*.55;pol=.64*sin(t*pi*1.6+i*.65)
   points.append((rr*cos(az)*cos(pol),rr*sin(az)*cos(pol),.264+rr*sin(pol)))
  radii=[.003+.012*sin(pi*j/34)**.76 for j in range(35)]
  a.append(tube("Swirling violet essence ribbon",points,radii,[shadow_ribbon if i%2 else shadow_ribbon_dim],6))
 # Final satchel loot rests on a small dark split ring pedestal/talisman mount.
 a.append(lathe("Obsidian orb ornate base",[(.005,.125),(.035,.156),(.067,.154),(.094,.124),(.113,.13)],[iron,iron_edge],22,True,[0,1,0,1]))
 for i in range(5):
  t=2*pi*i/5
  a.append(tube("Orb iron cradling prong",[(.135*cos(t),.135*sin(t),.055),(.163*cos(t),.163*sin(t),.10),(.19*cos(t),.19*sin(t),.165)],[(.019,.015),(.016,.013),(.004,.004)],[iron,iron_edge],7))
 return a
def make_rune():
 # Real bevelled slab, a slightly chipped silhouette, separate glowing glyph inlay.
 a=[]
 xy=[(-.20,-.245),(-.175,-.282),(.145,-.271),(.20,-.22),(.195,.217),(.156,.253),(-.157,.265),(-.205,.198)]
 verts=[]
 for z,scale in [(0,.88),(.035,1),(.10,.96),(.128,.86)]:
  for x,y in xy:verts.append((x*scale,y*scale,z+.16*(y+.28)))
 fs=[];ids=[];N=len(xy)
 for k in range(3):
  for i in range(N):
   fs.append((k*N+i,k*N+(i+1)%N,(k+1)*N+(i+1)%N,(k+1)*N+i));ids.append(1 if k==2 else 0)
 fs.extend([tuple(reversed(range(N))),tuple(3*N+i for i in range(N))]);ids.extend([0,0])
 tablet=objmesh("Uneven bevelled stone tablet",verts,fs,[rune_rock,rune_edge],ids);smart_uv(tablet);a.append(tablet)
 glyphs=[
 [[(-.038,-.045),(0,.042),(.038,-.045)],[(0,.042),(0,-.025)]],
 [[(-.045,.025),(0,.051),(.047,.025),(0,-.045),(-.045,.025)],[(0,.051),(0,-.045)]],
 [[(-.037,.048),(-.037,-.046),(.038,.006),(-.037,.048)]],
 [[(-.041,.04),(.041,.04),(0,-.048)],[(0,-.048),(0,.04)]],
 [[(-.041,-.044),(0,.04),(.041,-.044)],[(0,-.017),(.035,.02)]],
 [[(-.038,.044),(.03,.035),(-.03,-.015),(.035,-.05)]],
 [[(-.038,-.032),(0,.044),(.038,-.032),(0,-.046),(-.038,-.032)]],
 [[(-.03,.044),(.04,.044),(.02,-.01),(-.038,-.04)]],
 [[(0,.047),(.04,0),(0,-.045),(-.038,0),(0,.047)],[(0,.047),(0,-.045)]]
 ]
 for k,g in enumerate(glyphs):
  row=k//3;col=k%3;cx=(col-1)*.103;cy=(row-1)*.147
  for stroke in g:
   pts=[]
   for x,y in stroke:
    px=cx+x*.87;py=cy+y*.87;pz=.131+.16*(py+.28);pts.append((px,py,pz))
   a.append(tube("Carved rune recess",pts,.009,[rune_recess],5))
   a.append(tube("Cyan luminous inset stroke",[(x,y,z+.005) for x,y,z in pts],.0045,[rune_glow],5))
 for side in [-1,1]:
  pts=[(side*.145,y,.132+.16*(y+.28)) for y in [-.208,-.098,.018,.13,.205]]
  a.append(tube("Rune tablet silver line inlay",pts,.004,[rune_glow],5))
 return a
def make_claw():
 a=[]
 # Splayed, asymmetric fossilized hand shape rather than a four-prong comb.
 # Each hooked talon has a separate articulated root and tapered black point.
 origins=[(-.135,-.09,.23,-.18),(-.081,.008,.375,-.055),(.012,.025,.43,.026),(.108,-.002,.35,.10)]
 for i,(x0,y0,length,spread) in enumerate(origins):
  pts=[];radius=[]
  for j in range(19):
   t=j/18
   x=x0+spread*t**1.25;y=y0+length*t;z=.09+.103*sin(t*pi*.82)-.095*t*t
   pts.append((x,y,z))
   r=(.047+.008*(i%2))*(1-t)**.79+.002
   radius.append((r,r*.68))
  a.append(tube("Splayed curved dark iron talon",pts,radius,[iron_dark,iron_edge],12))
  p=pts[3]
  a.append(uv_sphere("Raised black iron finger knuckle",p,(.045,.046,.036),iron,12,8))
 a.append(uv_sphere("Irregular dark scaled claw wrist",(0,-.075,.071),(.165,.15,.075),iron,20,12,rot=(.14,.07,-.16)))
 # Rounded, overlapping elongated scutes across the wrist, in staggered
 # rows. A shallow convex ridge catches PBR edge light like forged scales.
 for row in range(3):
  cols=[-.087,.015,.100] if row!=1 else [-.126,-.025,.072]
  for col,x in enumerate(cols):
   y=-.145+row*.075;z=.120+.018*sin((x+.14)*7)+row*.007
   verts=[]
   for u,w in [(-.052,.006),(-.029,.031),(0,.041),(.029,.037),(.049,.014)]:
    verts.extend([(x-w,y+u,z+.005),(x,y+u,z+.024+.006*cos(u*20)),(x+w,y+u,z+.005)])
   fs=[]
   for k in range(4):
    fs.extend([(3*k,3*k+1,3*(k+1)+1,3*(k+1)),(3*k+1,3*k+2,3*(k+1)+2,3*(k+1)+1)])
   ob=objmesh("Rounded overlapping claw wrist scute",verts,fs,[iron_edge],smooth=True)
   # lightly offset each scute so silhouettes are irregular and interleaved.
   a.append(ob)
 return a
def make_demon():
 a=[]
 a.append(uv_sphere("Molten crimson interior",(0,0,.22),(.177,.177,.177),magma_dim,20,12))
 # Irregular dark obsidian sphere shell split at equator so a real hot core
 # shows through a jagged magma ring. Upper and lower dark hemi-shells.
 N=22;rad=.215
 for upper in [False,True]:
  verts=[];faces=[];inds=[]
  thetas=[.06,.34,.68,1.,1.29,1.45] if upper else [1.70,1.88,2.18,2.52,2.82,3.08]
  for k,t0 in enumerate(thetas):
   for i in range(N):
    az=i*2*pi/N
    t=t0+.034*sin(3*az+.2)+.025*sin(7*az+k*.91)
    r=rad*(1+.028*sin(4*az+k)+.019*cos(7*az))
    verts.append((r*sin(t)*cos(az),r*sin(t)*sin(az),.22+r*cos(t)))
  for k in range(len(thetas)-1):
   for i in range(N):
    a0=k*N+i;b0=k*N+(i+1)%N;c0=(k+1)*N+(i+1)%N;d0=(k+1)*N+i
    faces.extend([(a0,d0,c0),(a0,c0,b0)]);inds.extend([0,1 if (i+k)%6==0 else 0])
  a.append(objmesh("Demon Core cracked obsidian hemishell",verts,faces,[obsidian,obsidian2],inds))
 hot=[];cool=[]
 for i in range(45):
  t=i*2*pi/44;z=.22+.015*sin(3*t)+.007*sin(7*t)
  hot.append((.209*cos(t),.209*sin(t),z));cool.append((.202*cos(t),.202*sin(t),z+.016))
 a.append(tube("Jagged molten crimson equatorial seam",hot,[.012+.004*sin(i*.65)**2 for i in range(45)],[magma],8))
 a.append(tube("Secondary cooling magma ring",cool,.007,[magma_dim],6))
 for i in range(5):
  t=i*2*pi/5+.17;z=.22+.01*sin(3*t);pts=[(.211*cos(t),.211*sin(t),z),(.201*cos(t+.07),.201*sin(t+.07),z+.055),(.174*cos(t+.03),.174*sin(t+.03),z+.103)]
  a.append(tube("Short magma fissure up obsidian",pts,[.006,.004,.0015],[magma],5))
 return a
def make_abyss():
 a=[crystal("Jagged tall abyssal shard",(0,0,.022),.62,.135,(.16,-.38,.43),[abyss,abyss_dark,abyss_red],5,143,[(0,.45),(.13,.98),(.33,.72),(.60,1),(.82,.38),(.95,.24)])]
 a.append(crystal("Abyssal broken violet splinter",(.13,.025,.012),.38,.087,(.09,.42,-.1),[abyss_dark,abyss,abyss_red],5,22))
 a.append(crystal("Abyssal torn red fragment",(-.09,-.10,.014),.27,.075,(.28,-.17,.17),[abyss_red,abyss_dark,abyss],4,73))
 a.append(tube("Glowing abyss red fissure",[(-.05,-.10,.10),(-.085,-.115,.21),(-.10,-.09,.31),(-.15,-.07,.40)],.005,[abyss_red],5))
 return a
def make_crown():
 a=[]
 # True circular royal band: hollow inner rim and broad, raised gold lines.
 prof=[(.025,.183),(.035,.211),(.075,.222),(.102,.217),(.122,.194),(.097,.179),(.042,.174),(.025,.183)]
 a.append(lathe("Hollow blackened royal crown band",prof,[crown_base,crown_gold],30,True,[1,0,1,0,0,1,0]))
 for z,r in [(.046,.217),(.093,.216)]:
  a.append(ring("Antique gilt crown edge", (0,0,z),r,.007,crown_gold,'Z',30))
 for i in range(7):
  t=2*pi*i/7;front=(i==5);h=.31 if front else .23+.04*(i%2)
  pts=[];radii=[]
  for j in range(11):
   f=j/10;rr=.185+.085*sin(f*pi*.8)
   ang=t+.16*f*sin(i*1.7)
   pts.append((rr*cos(ang),rr*sin(ang),.10+h*f))
   r=.047*(1-f)**.85+.002
   radii.append((r,r*.74))
  a.append(tube("Demonic curved royal crown spike",pts,radii,[crown_dark,crown_gold],9))
  # Individually sculpted tapering gold border on each black spike.
  a.append(tube("Royal spike gilt edge",[(x*1.018,y*1.018,z+.003) for x,y,z in pts],[.005*(1-j/11)+.001 for j in range(11)],[crown_gold],5))
 # Dominant front Eclipse Jewel and halo (front -Y).
 crown=crystal("Demon King's unique Eclipse Jewel",(0,-.210,.109),.245,.072,(.11,0,.25),[crown_gem,ruby_dark,ruby_tip],6,51,[(0,.38),(.22,1),(.72,.93),(.90,.52)])
 a.append(crown)
 a.append(ring("Dark Eclipse halo framing jewel",(0,-.218,.206),.112,.008,crown_gold,'Y',24))
 a.append(ring("Crimson inset halo",(0,-.220,.206),.095,.0045,crown_gem,'Y',24))
 for i in range(7):
  t=2*pi*i/7
  a.append(uv_sphere("Gilt crown rivet",(.221*cos(t),.221*sin(t),.065),(.014,.014,.014),crown_gold,9,6))
 return a

def unify(objects,name):
 bpyOPS.object.select_all(action='DESELECT')
 for o in objects:o.select_set(True)
 bpy.context.view_layer.objects.active=objects[0]
 bpyOPS.object.convert(target='MESH');bpyOPS.object.join();o=bpy.context.object
 bpyOPS.object.transform_apply(location=False,rotation=True,scale=True)
 points=[o.matrix_world@v.co for v in o.data.vertices]
 p=Vector(((min(v.x for v in points)+max(v.x for v in points))/2,(min(v.y for v in points)+max(v.y for v in points))/2,min(v.z for v in points)))
 bpy.context.scene.cursor.location=p;bpyOPS.object.origin_set(type='ORIGIN_CURSOR');o.location=(0,0,0);o.name=name
 bpyOPS.object.transform_apply(location=True,rotation=True,scale=True)
 return o

GROUPS=[
 [("roster_ruby_soul_gem",make_ruby),("roster_sapphire_soul_gem",make_sapphire),("roster_mana_crystal",make_mana),("roster_dragon_fang",make_fang)],
 [("roster_skull_bones",make_bone_bundle),("roster_crimson_health_potion",make_potion),("roster_shadow_essence_orb",make_shadow_orb),("roster_rune_stone_tablet",make_rune)],
 [("roster_dark_iron_claw",make_claw),("roster_demon_core",make_demon),("roster_abyssal_shard",make_abyss),("roster_eclipse_crown",make_crown)]
]
EXPORT_ONLY=set(filter(None,os.environ.get("LOOT_EXPORT_ONLY","").split(",")))
RENDER_ONLY=set(filter(None,os.environ.get("LOOT_RENDER_ONLY","").split(",")))
ASSETS=[]
for idx,group in enumerate(GROUPS):
 stage=[]
 for key,fn in group:
  o=unify(fn(),key)
  bpyOPS.object.select_all(action='DESELECT');o.select_set(True);bpy.context.view_layer.objects.active=o
  if not EXPORT_ONLY or key in EXPORT_ONLY:
   bpyOPS.export_scene.gltf(filepath=os.path.join(OUT,key+".glb"),export_format='GLB',use_selection=True,export_apply=True,export_yup=True,export_materials='EXPORT')
  o.data.calc_loop_triangles();print("ROSTER_LOOT_TRIANGLES",key,len(o.data.loop_triangles),"MATERIALS",len(o.data.materials),flush=True)
  stage.append(o)
 ASSETS.append(stage)
 for i,o in enumerate(stage):o.location=((i-1.5)*1.00,idx*1.1,0)
bpy.context.preferences.filepaths.save_version=0
bpyOPS.wm.save_as_mainfile(filepath=os.path.join(QA,"roster_loot_assets.blend"))
# Separate review renders without changing exported assets.
floor=mat("Studio charcoal slate",(.024,.032,.044),.13,.73)
scene=bpy.context.scene;scene.world.color=(.12,.12,.12)
def light(name,loc,energy,col,size):
 d=bpy.data.lights.new(name,'AREA');o=bpy.data.objects.new(name,d);scene.collection.objects.link(o);o.location=loc;d.energy=energy;d.color=col;d.shape="DISK";d.size=size;o.rotation_euler=(Vector((0,0,.2))-o.location).to_track_quat('-Z','Y').to_euler()
light("Warm diffused key",(-1.3,-2.7,3.2),340,(1,.89,.75),2.7)
light("Cool back rim",(2.2,2.2,2.8),435,(.56,.73,1),2.3)
light("Soft front fill",(1,-2.5,1),75,(.84,.93,1),2.6)
cam=bpy.data.cameras.new("Loot review camera");co=bpy.data.objects.new("Loot review camera",cam);scene.collection.objects.link(co);scene.camera=co;cam.type='ORTHO';cam.ortho_scale=4.05
co.location=(1.6,-5.0,3.55);co.rotation_euler=(Vector((0,0,.15))-co.location).to_track_quat('-Z','Y').to_euler()
for i in range(4):
 p=bevel_cuboid("Reviewed dark slate loot plinth",((i-1.5)*1.0,0,-.058),(.89,.91,.115),floor,.021,3)
bpyOPS.mesh.primitive_plane_add(size=30,location=(0,0,-.118));bpy.context.object.data.materials.append(floor)
scene.render.engine='CYCLES';scene.cycles.samples=32;scene.cycles.use_denoising=False
scene.render.resolution_x=1500;scene.render.resolution_y=690;scene.render.resolution_percentage=100
scene.view_settings.view_transform="AgX";scene.render.image_settings.file_format="PNG"
for idx,stage in enumerate(ASSETS):
 if RENDER_ONLY and str(idx+1) not in RENDER_ONLY:continue
 for other in ASSETS:
  for o in other:o.hide_render=other is not stage
 for i,o in enumerate(stage):o.location=((i-1.5)*1.0,0,0)
 scene.render.filepath=os.path.join(QA,"roster_loot_group_%d.png"%(idx+1));bpyOPS.render.render(write_still=True)
