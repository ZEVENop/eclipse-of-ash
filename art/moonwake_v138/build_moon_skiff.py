"""Moonwake skiff — original Eclipse Blade river craft, Blender 4.3.
Metric. Blender Z=up and +Y=bow, glTF Y=up -Z=bow.
Root origin is designed static waterline. Oar origins are actual rowlocks.
Use: blender -b -t 1 --python build_moon_skiff.py -- /path/to/output
"""
import bpy, math, random, sys
from mathutils import Vector
from pathlib import Path
from math import sin,cos,pi
import numpy as np
out=Path(sys.argv[sys.argv.index('--')+1]) if '--' in sys.argv else Path.cwd()
out.mkdir(parents=True,exist_ok=True)
rng=random.Random(85291)
bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
for mesh in list(bpy.data.meshes):
 if mesh.users==0:bpy.data.meshes.remove(mesh)
# custom linear-color grain; material textures are embedded, no external source.
def mat(name,col,rough=.73,metal=0.,grain=False,glow=0.):
 m=bpy.data.materials.new(name);m.diffuse_color=(*col,1);m.use_nodes=True
 bs=m.node_tree.nodes.get('Principled BSDF')
 bs.inputs['Base Color'].default_value=(*col,1)
 bs.inputs['Roughness'].default_value=rough;bs.inputs['Metallic'].default_value=metal
 if glow:
  bs.inputs['Emission Color'].default_value=(*col,1);bs.inputs['Emission Strength'].default_value=glow
 else:
  n=256 if grain else 128; y,x=np.mgrid[0:n,0:n]
  r=np.random.default_rng(927+len(name));s=1.+r.normal(0,.035,(n,n))
  if grain:
   warp=x+3.*np.sin(y*.027)+1.1*np.sin(y*.104)
   s+=.11*np.sin(warp*.28)+.075*np.sin(warp*.83)+.029*np.sin(warp*2.18)
   for k in range(5):
    xc=r.uniform(0,n);yc=r.uniform(0,n);rx=r.uniform(8,18);ry=r.uniform(15,30)
    d=np.sqrt(((x-xc)/rx)**2+((y-yc)/ry)**2)
    s-=.12*np.exp(-d*d*2.)*(.6+.4*np.cos(d*10.))
   s+=.043*np.cos(y*.04)
  else:s+=.026*np.sin(x*.83+y*.43)+.018*np.cos(y*.49)
  v=np.ones((n,n,4),np.float32);v[:,:,:3]=np.clip(np.array(col)[None,None,:]*s[:,:,None],0,1)
  img=bpy.data.images.new(name+'_Original',width=n,height=n);img.pixels.foreach_set(v.ravel());img.pack()
  t=m.node_tree.nodes.new('ShaderNodeTexImage');t.image=img
  m.node_tree.links.new(t.outputs['Color'],bs.inputs['Base Color'])
 return m
oak=mat('01_Wet_Aged_Oak',(.105,.058,.027),.76,grain=True)
larch=mat('02_Smoke_Warm_Larch',(.226,.112,.046),.83,grain=True)
trim=mat('03_Tarred_Dark_Timber',(.073,.038,.019),.88,grain=True)
iron=mat('04_Blackened_Riveted_Iron',(.103,.105,.096),.63,.78)
rope=mat('05_Hemp_Cord',(.22,.14,.067),.94,grain=True)
amber=mat('06_Enclosed_Amber_Lantern',(.99,.45,.078),.58,0.,1.6)
parts=[]
def mesh(name,vs,faces,material,uvs=None,smooth=False,batch=True):
 me=bpy.data.meshes.new(name);me.from_pydata(vs,[],faces);me.update()
 uv=me.uv_layers.new(name='UVMap')
 for p in me.polygons:
  p.use_smooth=smooth
  for li in p.loop_indices:
   i=me.loops[li].vertex_index
   uv.data[li].uv=uvs[i] if uvs is not None else (vs[i][0]*.8+vs[i][2]*.81,vs[i][1]*.42+vs[i][2]*.13)
 obj=bpy.data.objects.new(name,me);bpy.context.collection.objects.link(obj);obj.data.materials.append(material)
 if batch:parts.append(obj)
 return obj
# hand-fitted longitudinal hull stations intentionally not a faceted box.
# hull shape: high bow; broad flat-run low stern, soft chine.
stations=[(-2.21,.075,.39,-.05),(-2.03,.34,.32,-.22),(-1.73,.56,.29,-.34),(-1.28,.74,.27,-.42),(-.66,.82,.28,-.44),(0,.87,.31,-.45),(.65,.82,.37,-.42),(1.24,.66,.45,-.34),(1.74,.40,.55,-.19),(2.12,.11,.62,-.015),(2.23,.032,.66,.12)]
# section fractions of half beam and vertical rise from keel to gunwale.
profile=[(0.,0.),(.25,.035),(.55,.10),(.78,.22),(.94,.42),(1.,.67),(1.,1.)]
def coord(st,k,side,inset=0.):
 y,r,top,bottom=st;w,h=profile[k]
 # interior inner shell is recessed 3.3cm; keel inner 6.5cm higher.
 return (side*max(0.,r*w-inset*w),y,bottom+h*(top-bottom)+inset*(1.5-.75*h))
# Separate continuous full closed shell beneath the plank overlaps.
# Outer quads grouped by strake with continuous seam silhouette.
for side in (-1,1):
 for k in range(6):
  verts=[];uv=[];faces=[]
  for si,st in enumerate(stations):
   for kk in [k,k+1]:
    x,y,z=coord(st,kk,side);verts.append((x,y,z));uv.append((kk*.22,y*.46))
  for si in range(len(stations)-1):faces.append((2*si,2*si+2,2*si+3,2*si+1) if side==1 else (2*si,2*si+1,2*si+3,2*si+2))
  mesh('Hull strake %s %d'%(side,k),verts,faces,oak if k in (0,2,4,5) else larch,uv,True)
  # narrow lapped seam band follows visible original hull contour.
  if k>=2:
   vv=[];uu=[];ff=[]
   for si,st in enumerate(stations):
    x,y,z=coord(st,k,side)
    vv.extend([(x+side*.005,y,z-.006),(x+side*.019,y,z+.007)]);uu.extend([(0.,y*.7),(.15,y*.7)])
   for si in range(len(stations)-1):ff.append((2*si,2*si+2,2*si+3,2*si+1) if side==1 else (2*si,2*si+1,2*si+3,2*si+2))
   mesh('Lap edge %s %d'%(side,k),vv,ff,trim,uu,True)
 # interior hull plank faces, warm washed wood.
 v=[];u=[];f=[]
 for si,st in enumerate(stations):
  for k in range(7):
   v.append(coord(st,k,side,.037));u.append((k*.18,st[0]*.5))
 for si in range(len(stations)-1):
  for k in range(6):
   a=si*7+k;b=a+7
   f.append((a,a+1,b+1,b) if side==1 else (a,b,b+1,a+1))
 mesh('Inner lining '+str(side),v,f,larch,u,True)
# end sections sealed, integrate stem and sternpost.
for si in [0,len(stations)-1]:
 st=stations[si];v=[]
 for side in (-1,1):
  for k in range(7):v.append(coord(st,k,side))
 faces=[]
 for k in range(6):faces.append((k,k+1,8+k,7+k))
 if si==0:faces=[tuple(reversed(f)) for f in faces]
 mesh('End section '+str(si),v,faces,trim,smooth=True)
# Beveled beam following path; rectangular/elliptic section via tube sweep.
def sweep(name,points,r1,r2,material,sides=6,batch=True):
 points=[Vector(p) for p in points];v=[];f=[];u=[];length=0.
 for i,p in enumerate(points):
  if i:length+=(p-points[i-1]).length
  d=(points[min(i+1,len(points)-1)]-points[max(0,i-1)]).normalized()
  a=d.cross(Vector((0,0,1)))
  if a.length<.001:a=d.cross(Vector((1,0,0)))
  a.normalize();b=d.cross(a).normalized()
  for k in range(sides):
   an=2*pi*k/sides;v.append(tuple(p+r1*cos(an)*a+r2*sin(an)*b));u.append((k/sides,length))
 for i in range(len(points)-1):
  for k in range(sides):
   j=(k+1)%sides;f.append((i*sides+k,i*sides+j,(i+1)*sides+j,(i+1)*sides+k))
 f.append(tuple(reversed(range(sides))));f.append(tuple((len(points)-1)*sides+k for k in range(sides)))
 return mesh(name,v,f,material,u,True,batch)
for side in (-1,1):
 sweep('Gunwale cap '+str(side),[(side*st[1],st[0],st[2]-.003) for st in stations],.052,.054,trim,8)
 sweep('Inner rail '+str(side),[(side*(st[1]-.07),st[0],st[2]-.075) for st in stations],.028,.038,oak,6)
 # rib hoops meet the keel and reinforce the shell, actual curved sections.
 for si in range(1,10):
  st=stations[si]
  sweep('Frame %s %s'%(side,si),[coord(st,k,side,.075) for k in range(7)],.026,.034,oak,6)
sweep('Outer keel spine',[(0,st[0],st[3]-.012) for st in stations],.055,.047,trim,8)
# Beveled cuboid planks with physically shaped ends.
def board(name,center,size,material,bevel=.014,batch=True):
 # beveled corners via modifier to add small highlights; apply only tiny lowpoly
 bpy.ops.mesh.primitive_cube_add(size=1,location=center)
 o=bpy.context.object;o.name=name;o.dimensions=size
 bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
 mod=o.modifiers.new('Carved edges','BEVEL');mod.width=bevel;mod.segments=1
 bpy.ops.object.modifier_apply(modifier=mod.name)
 o.data.materials.append(material)
 if batch:parts.append(o)
 return o
# bottom removable narrow floor boards, seams physically separated.
for i in range(5):
 x=(i-2)*.185
 board('Bilge floor board %d'%i,(x,-.1,-.245),(.173,2.62-abs(i-2)*.24,.05),larch,.007)
# wide thwarts and supports, enough footwell for hero stance.
for k,(y,width,z) in enumerate([(-1.43,1.02,.13),(.02,1.48,.235),(1.36,1.07,.35)]):
 for q in (-1,1):
  board('Thwart mortise rail',(q*(width*.44),y,z-.12),(.095,.40,.15),oak,.016)
 for j in range(3):
  board('Thwart seat %d-%d'%(k,j),(0,y+(j-1)*.102,z),(width,.098,.062),larch,.012)
# bow & stern breasthooks drawn as wood wedges.
for sign in (-1,1):
 y=sign*1.86;z=.52 if sign==1 else .27
 mesh('Breast hook '+str(sign),[(-.26,y-sign*.25,z),(.26,y-sign*.25,z),(0,sign*2.17,z+.04),(-.26,y-sign*.25,z-.06),(.26,y-sign*.25,z-.06),(0,sign*2.17,z-.018)],[(0,1,2),(5,4,3),(0,3,4,1),(1,4,5,2),(2,5,3,0)],trim)
# rowlocks and authentic nail heads, modest geometry.
for side in (-1,1):
 x=side*.87;y=.16;z=.34
 board('Upper iron rowlock shoe',(x,y,z),(.16,.21,.065),iron,.014)
 # visible forged U arms, exact hinge axis against anchor.
 sweep('Bent rowlock '+str(side),[(x,y-.065,z+.03),(x,y-.075,z+.11),(x,y-.046,z+.15),(x,y+.046,z+.15),(x,y+.075,z+.11),(x,y+.065,z+.03)],.018,.018,iron,8)
 for si in [1,3,5,7,9]:
  st=stations[si];x0=side*st[1]*.95
  board('Iron gunwale pin',(x0,st[0],st[2]+.041),(.043,.043,.018),iron,.006)
 # tied mooring loop at each tip
 pts=[]
 for k in range(29):
  an=k/28*2*pi;pts.append((side*.18+.13*cos(an),-.0-1.75+.095*sin(an),.34+.015*sin(2*an)))
 sweep('Mooring rope '+str(side),pts,.013,.013,rope,6)
# Lantern independent of light node; carefully cage six glass-ish luminous panes.
# Lantern base is attached to starboard near bow, glow shader only.
cx,cy,cz=.27,1.61,.42
def lantern_ring(name,z,r,m,sides=6):
 points=[(cx+r*cos(k*2*pi/sides),cy+r*sin(k*2*pi/sides),z) for k in range(sides+1)]
 return sweep(name,points,.018,.018,m,6)
board('Lantern foot',(cx,cy,cz-.035),(.20,.20,.06),iron,.016)
for k in range(6):
 an=k*2*pi/6
 p=(cx+.086*cos(an),cy+.086*sin(an),cz+.01)
 q=(cx+.071*cos(an),cy+.071*sin(an),cz+.22)
 sweep('Lantern cage bar',[p,q],.012,.012,iron,6)
lantern_ring('Lantern lower collar',cz+.025,.092,iron)
lantern_ring('Lantern upper collar',cz+.215,.071,iron)
# slightly recessed actual hexagonal glowing core; no translucent blending.
v=[]
for z,r in [(cz+.026,.071),(cz+.203,.064)]:
 for k in range(6):v.append((cx+r*cos(k*pi/3),cy+r*sin(k*pi/3),z))
f=[(k,(k+1)%6,6+(k+1)%6,6+k) for k in range(6)]+[(0,1,2,3,4,5),(11,10,9,8,7,6)]
mesh('Amber mica lantern panes',v,f,amber)
v=[(cx+.10*cos(k*pi/3),cy+.10*sin(k*pi/3),cz+.221) for k in range(6)]
v+=[(cx+.026*cos(k*pi/3),cy+.026*sin(k*pi/3),cz+.292) for k in range(6)]
mesh('Lantern peaked hood',v,[(k,(k+1)%6,6+(k+1)%6,6+k) for k in range(6)]+[(6,7,8,9,10,11)],iron)
# Consolidate fixed boat into one seven-material maximum mesh, no loose boards.
bpy.ops.object.select_all(action='DESELECT')
for o in parts:o.select_set(True)
bpy.context.view_layer.objects.active=parts[0]
bpy.ops.object.join()
hull=bpy.context.object;hull.name='Moonwake_Hull'
bpy.context.scene.cursor.location=(0,0,0)
bpy.ops.object.origin_set(type='ORIGIN_CURSOR')
root=bpy.data.objects.new('Moonwake_RiverSkiff',None);bpy.context.collection.objects.link(root);hull.parent=root
# distinct oars with local x away from hinge (left is negative local x).
def make_oar(side,name):
 x0=side*.87;y0=.16;z0=.466
 # local x from grip (-.46) to blade tip (1.38), paddle lies in water plane.
 shaft=sweep(name+'_shaft',[(-.42,0,.02),(-.36,0,.01),(.26,0,-.008),(.84,0,-.035),(1.02,0,-.06)],.029,.028,larch,10,False)
 # true blade silhouette shaped by stations; broad flat blade with thin edge bevel.
 v=[]
 for x,w,z in [(.79,.045,-.035),(.93,.088,-.049),(1.15,.135,-.069),(1.35,.121,-.076),(1.49,.065,-.071),(1.52,.016,-.066)]:
  v.extend([(x,-w,z-.013),(x,w,z-.013),(x,w,z+.013),(x,-w,z+.013)])
 f=[]
 for i in range(5):
  for k in range(4):j=(k+1)%4;f.append((i*4+k,i*4+j,(i+1)*4+j,(i+1)*4+k))
 f.extend([(0,3,2,1),(20,21,22,23)])
 blade=mesh(name+'_blade',v,f,oak,None,True,False)
 grip=sweep(name+'_Grip',[(-.48,0,.02),(-.39,0,.02),(-.29,0,.016)],.035,.032,trim,10,False)
 bpy.ops.object.select_all(action='DESELECT')
 for o in (shaft,blade,grip):o.select_set(True)
 bpy.context.view_layer.objects.active=shaft;bpy.ops.object.join();o=bpy.context.object;o.name=name
 bpy.context.scene.cursor.location=(0,0,0);bpy.ops.object.origin_set(type='ORIGIN_CURSOR')
 o.location=(x0,y0,z0);o.rotation_euler.z=pi if side<0 else 0.
 # rotation_y allows blade to enter water; mirrored yaw applied by gameplay.
 o.parent=root
 return o
make_oar(-1,'Oar_Port_Rowlock');make_oar(1,'Oar_Starboard_Rowlock')
# Named exact root-relative transforms, not visual collider meshes.
def anchor(name,p):
 o=bpy.data.objects.new(name,None);bpy.context.collection.objects.link(o);o.empty_display_type='ARROWS';o.empty_display_size=.12;o.location=p;o.parent=root;return o
anchor('SeatAnchor',(0,.02,.30))
anchor('StandAnchor',(0,-.5,-.19))
anchor('BoardPort',(-1.03,-.5,.26));anchor('BoardStarboard',(1.03,-.5,.26))
anchor('BowProbe',(0,2.17,0));anchor('SternProbe',(0,-2.17,0))
anchor('PortProbe',(-.89,0,0));anchor('StarboardProbe',(.89,0,0))
anchor('LanternLight',(.27,1.61,.63))
anchor('OarGripPort',(-.87+.37,.16,.482));anchor('OarGripStarboard',(.87-.37,.16,.482))
anchor('Waterline',(0,0,0))
# Set sensible names & viewport studio view; only original assets exported.
bpy.ops.object.select_all(action='SELECT')
bpy.ops.wm.save_as_mainfile(filepath=str(out/'Moonwake_RiverSkiff.blend'))
bpy.ops.export_scene.gltf(filepath=str(out/'moonwake_river_skiff.glb'),export_format='GLB',export_yup=True,export_apply=True,export_texcoords=True,export_normals=True,export_materials='EXPORT')
# Triangle metrics from actual evaluated mesh.
for o in bpy.context.scene.objects:
 if o.type=='MESH':
  o.data.calc_loop_triangles();print('MESH',o.name,'triangles',len(o.data.loop_triangles),'materials',len(o.data.materials))
print('COMPLETE',out)
