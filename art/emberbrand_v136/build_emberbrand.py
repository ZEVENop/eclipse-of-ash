"""Original handheld Emberbrand, Blender-authored low-cost model.
Axis +Z in Blender (export +Y in Godot); grip at origin, flame socket at
0.48m above grip. Small matte textures, no particles or light in GLB.
Use Blender --background --python build_emberbrand.py -- output.glb.
"""
import bpy,math,random,sys
from mathutils import Vector
from pathlib import Path
rng=random.Random(8401)
bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
def material(name,base,rough,metal=0.0):
 m=bpy.data.materials.new(name);m.diffuse_color=(*base,1);m.use_nodes=True
 bs=m.node_tree.nodes.get('Principled BSDF');bs.inputs['Base Color'].default_value=(*base,1);bs.inputs['Roughness'].default_value=rough;bs.inputs['Metallic'].default_value=metal
 return m
def textured(name,base,rough,metal=0.,grain=False):
 m=material(name,base,rough,metal)
 # Embedded 128px original hand-authored grain, seeded variation.
 import numpy as np
 n=128;y,x=np.mgrid[0:n,0:n];rr=np.random.default_rng(8401+len(name))
 a=rr.normal(0,.028,(n,n))
 if grain:a+=.10*np.sin(x*.24+np.sin(y*.02)*1.9)+.04*np.sin(x*.73+y*.009)
 else:a+=.034*np.sin(x*.25+y*.19)+.018*np.sin(x*1.1-y*.36)
 v=np.clip(1+a,.65,1.28);pixels=np.ones((n,n,4),dtype=np.float32)
 # Blender image pixels are linear; texture export sRGB uses this value.
 pixels[:,:,:3]=np.clip(np.array(base)[None,None,:]*v[:,:,None],0,1)
 img=bpy.data.images.new(name+' original grain',width=n,height=n);img.pixels.foreach_set(pixels.ravel());img.pack()
 node=m.node_tree.nodes.new('ShaderNodeTexImage');node.image=img;m.node_tree.links.new(node.outputs['Color'],m.node_tree.nodes.get('Principled BSDF').inputs['Base Color'])
 return m
wood=textured('Emberbrand weathered oak',(.16,.070,.027),.86,grain=True)
char=textured('Emberbrand charred wick',(.061,.029,.012),.94,grain=True)
leather=textured('Emberbrand dark bound leather',(.085,.038,.021),.91,grain=True)
metal=textured('Emberbrand forged black iron',(.12,.12,.11),.76,.76)
brass=textured('Emberbrand worn brass',(.31,.19,.065),.72,.65)
def loft(name,rings,mat,segments=20,ripple=0.0):
 # rings (height,radius), slightly irregular organic forged caps.
 v=[];f=[];uv=[]
 zmin=rings[0][0];zmax=rings[-1][0]
 for i,(z,r) in enumerate(rings):
  for k in range(segments):
   ang=2*math.pi*k/segments
   rr=r*(1+ripple*(.5*math.sin(3*ang+i*.42)+.28*math.cos(5*ang-i*.5)))
   v.append((rr*math.cos(ang),rr*math.sin(ang),z))
   uv.append((k/segments,(z-zmin)/max(zmax-zmin,1e-5)))
 for i in range(len(rings)-1):
  for k in range(segments):
   k2=(k+1)%segments;f.append((i*segments+k,i*segments+k2,(i+1)*segments+k2,(i+1)*segments+k))
 f.append(tuple(reversed(range(segments))));f.append(tuple(range((len(rings)-1)*segments,len(rings)*segments)))
 mesh=bpy.data.meshes.new(name);mesh.from_pydata(v,[],f);mesh.update()
 layer=mesh.uv_layers.new(name='UVMap')
 for poly in mesh.polygons:
  poly.use_smooth=len(poly.vertices)==4
  for li in poly.loop_indices:
   vi=mesh.loops[li].vertex_index;u,w=uv[vi]
   if len(poly.vertices)==4 and max(uv[idx][0] for idx in poly.vertices)-min(uv[idx][0] for idx in poly.vertices)>.7 and u<.1:u=1.0
   layer.data[li].uv=(u,w)
 obj=bpy.data.objects.new(name,mesh);bpy.context.collection.objects.link(obj);obj.data.materials.append(mat);return obj
loft('Oak shaft',[(-.21,.022),(-.20,.026),(-.14,.028),(-.05,.027),(.07,.024),(.18,.025),(.27,.031),(.32,.035)],wood,20,.075)
loft('Leather grip',[(-.102,.028),(-.09,.032),(.077,.031),(.09,.027)],leather,20,.045)
# Spiral dark-bound leather tie, continuous real mesh.
def tube_path(name,points,r,mat,segments=7):
 v=[];f=[];uv=[]
 for i,p in enumerate(points):
  tangent=(points[min(i+1,len(points)-1)]-points[max(i-1,0)]).normalized()
  u=tangent.cross(Vector((0,0,1)))
  if u.length<.001:u=tangent.cross(Vector((1,0,0)))
  u.normalize();w=tangent.cross(u).normalized()
  for k in range(segments):
   a=k/segments*math.tau;v.append(tuple(p+r*(u*math.cos(a)+w*math.sin(a))));uv.append((k/segments,i/max(1,len(points)-1)))
 for i in range(len(points)-1):
  for k in range(segments):
   j=(k+1)%segments;f.append((i*segments+k,i*segments+j,(i+1)*segments+j,(i+1)*segments+k))
 mesh=bpy.data.meshes.new(name);mesh.from_pydata(v,[],f);mesh.update()
 lay=mesh.uv_layers.new()
 for p in mesh.polygons:
  p.use_smooth=True
  for li in p.loop_indices:lay.data[li].uv=uv[mesh.loops[li].vertex_index]
 obj=bpy.data.objects.new(name,mesh);bpy.context.collection.objects.link(obj);obj.data.materials.append(mat)
points=[Vector((.0325*math.cos(i/96*math.tau*5),.0325*math.sin(i/96*math.tau*5),-.088+i/96*.16)) for i in range(97)]
tube_path('Spiral grip binding',points,.0024,leather,6)
loft('Forged lower endcap',[(-.224,.018),(-.217,.027),(-.204,.028),(-.194,.026)],metal,16)
loft('Iron cup lower collar',[(.247,.033),(.257,.043),(.273,.048),(.29,.046)],metal,20,.025)
loft('Charred wrapped fuel',[(.276,.035),(.289,.042),(.33,.054),(.40,.053),(.437,.042),(.449,.035)],char,24,.12)
loft('Black iron upper band',[(.393,.054),(.402,.059),(.411,.058),(.417,.053)],metal,20,.045)
loft('Tarnished brass ring',[(.275,.044),(.279,.05),(.29,.052),(.294,.045)],brass,20,.025)
# Four bowed iron staves, cast metal with tapered joining sections.
for k in range(4):
 ang=k*math.pi/2+.24
 path=[Vector((r*math.cos(ang),r*math.sin(ang),z)) for z,r in [(.286,.043),(.312,.055),(.351,.062),(.389,.061),(.411,.055),(.43,.047)]]
 tube_path('Forged cage stave '+str(k),path,.0043,metal,7)
# Delicate real thread over fuel weave.
for k in range(2):
 z=.31+k*.06
 pts=[Vector((.055*math.cos(i/44*math.tau),.055*math.sin(i/44*math.tau),z+.007*math.sin(i/44*math.tau*2))) for i in range(45)]
 tube_path('Fuel wrap '+str(k),pts,.0023,leather,5)
# One multi-material mesh, five surfaces rather than separate hardware
# draws. Geometry remains the actual authored hoops and wraps.
for obj in bpy.context.scene.objects:obj.select_set(obj.type=='MESH')
bpy.context.view_layer.objects.active=next(o for o in bpy.context.scene.objects if o.type=='MESH')
bpy.ops.object.join()
bpy.context.object.name='Emberbrand_Original_Torch'

out=Path(sys.argv[sys.argv.index('--')+1]) if '--' in sys.argv else Path('/tmp/emberbrand.glb')
bpy.ops.export_scene.gltf(filepath=str(out),export_format='GLB',export_yup=True,export_apply=True,export_texcoords=True,export_normals=True,export_materials='EXPORT')
print('EMBERBRAND authored GLB',out)
