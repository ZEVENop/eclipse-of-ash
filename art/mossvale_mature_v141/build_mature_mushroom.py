import bpy, math, os
from mathutils import Vector
from math import sin,cos,pi
from pathlib import Path
P=Path(__file__).resolve().parent
bpy.ops.wm.read_factory_settings(use_empty=True)
def mat(name,texture,rough):
 m=bpy.data.materials.new(name);m.use_nodes=True
 nt=m.node_tree;bs=nt.nodes.get('Principled BSDF');bs.inputs['Roughness'].default_value=rough;bs.inputs['Specular IOR Level'].default_value=.24
 im=nt.nodes.new('ShaderNodeTexImage');im.image=bpy.data.images.load(str(P/texture));im.image.pack();nt.links.new(im.outputs['Color'],bs.inputs['Base Color'])
 normal_image=nt.nodes.new('ShaderNodeTexImage');normal_image.image=bpy.data.images.load(str(P/texture.replace('_color','_normal')));normal_image.image.colorspace_settings.name='Non-Color';normal_image.image.pack()
 nm=nt.nodes.new('ShaderNodeNormalMap');nm.inputs['Strength'].default_value=.45;nt.links.new(normal_image.outputs['Color'],nm.inputs['Color']);nt.links.new(nm.outputs['Normal'],bs.inputs['Normal'])
 return m
capmat=mat('MushroomMatureCap','mature_cap_color.jpg',.78);stemmat=mat('MushroomMatureStem','mature_stem_color.jpg',.85)
class Mesh:
 def __init__(self):self.v=[];self.f=[];self.uv=[]
 def vertex(self,p):self.v.append(tuple(p));return len(self.v)-1
 def quad(self,ids,uv):
  self.f.append(ids);self.uv.append(uv)
 def ring(self,cx,cy,z,r,seg,phase,aspect=1.,wavy=.035):
  return [self.vertex((cx+cos(2*pi*i/seg)*r*(1+wavy*sin(5*2*pi*i/seg+phase)),cy+sin(2*pi*i/seg)*r*aspect*(1+wavy*cos(3*2*pi*i/seg-phase)),z+r*.041*sin(3*2*pi*i/seg+phase)+r*.018*cos(7*2*pi*i/seg-phase))) for i in range(seg)]
 def connect(self,a,b,v1,v2,flip=False):
  n=len(a)
  for i in range(n):
   j=(i+1)%n;ids=[a[i],a[j],b[j],b[i]]
   uv=[(i/n,v1),((i+1)/n,v1),((i+1)/n,v2),(i/n,v2)]
   if flip:ids.reverse();uv.reverse()
   self.quad(ids,uv)
 def obj(self,name,material):
  mesh=bpy.data.meshes.new(name+'Mesh');mesh.from_pydata(self.v,[],self.f);mesh.update()
  ob=bpy.data.objects.new(name,mesh);bpy.context.collection.objects.link(ob);mesh.materials.append(material)
  uv=mesh.uv_layers.new(name='UVMap')
  for p,coords in zip(mesh.polygons,self.uv):
   p.use_smooth=True
   for k,c in zip(p.loop_indices,coords):uv.data[k].uv=c
  return ob
top=Mesh();stem=Mesh()
# Same three authored cluster attachment positions and vertical extents:
# largest center, right young fruiting body, left intermediate.
for j,(cx,cy,ztop,zlip,r,rad,phase) in enumerate([(0,0,1.09,.703,.510,.155,.4),(.389,-.18,.752,.484,.356,.108,2.),(-.363,.195,.654,.419,.310,.095,4.4)]):
 aspect=[1,1.02,1.01][j];seg=40
 # Real dome geometry; smooth rolled lip and underside attachment.
 profile=[(.018,ztop),(.13,ztop-.003),(.25,ztop-.013),(.37,ztop-.027),(.49,ztop-.045),(.61,ztop-.072),(.73,ztop-.108),(.84,ztop-.158),(.93,zlip+.093),(.98,zlip+.042),(1.0,zlip+.012),(.985,zlip-.006)]
 rings=[top.ring(cx,cy,z,r*f,seg,phase,aspect) for f,z in profile]
 for k in range(len(rings)-1):top.connect(rings[k],rings[k+1],k*0.70/(len(rings)-1),(k+1)*0.70/(len(rings)-1),True)
 top_center=top.vertex((cx,cy,ztop+.001))
 for i in range(seg):top.quad([top_center,rings[0][i],rings[0][(i+1)%seg]],[(.5,0),(i/seg,0),((i+1)/seg,0)])
 under=[stem.ring(cx,cy,zlip-.006,r*.985,seg,phase,aspect),stem.ring(cx,cy,zlip+.023,r*.76,seg,phase,aspect),stem.ring(cx,cy,zlip+.036,r*.40,seg,phase,aspect),stem.ring(cx,cy,zlip+.02,rad*.79,seg,phase,aspect)]
 for k in range(len(under)-1):stem.connect(under[k],under[k+1],.55+k*.12,.67+k*.12,True)
 # Radial gills as tapering real folded lamellae attached underside.
 for k in range(38):
  a=2*pi*k/38+phase*.14
  xyz=[]
  for f,z in [(rad/r*.86,zlip+.016),(.48,zlip+.018),(.76,zlip+.008),(.90,zlip+.008)]:
   px=cx+r*f*cos(a);py=cy+r*f*aspect*sin(a)
   depth=.007+r*.039*sin(pi*f)*(1.-.8*max(0.,(f-.72)/.18))
   xyz.append([stem.vertex((px,py,z)),stem.vertex((px+.002*sin(a),py-.002*cos(a),z-depth))])
  for t in range(3):
   a0,b0=xyz[t];a1,b1=xyz[t+1]
   stem.quad([a0,b0,b1,a1],[(k/38,.75+t*.05),(k/38,.60+t*.05),((k+.4)/38,.60+(t+1)*.05),((k+.4)/38,.75+(t+1)*.05)])
 # Sinuous tapered stem, base rooted, subtle collar under cap.
 rs=[(0.,rad*1.03),(.10*zlip,rad*1.05),(.34*zlip,rad*.77),(.61*zlip,rad*.66),(.85*zlip,rad*.73),(zlip+.02,rad*.91)]
 rings=[]
 for k,(z,rr) in enumerate(rs):
  bend=.022*sin(k*.72+phase)*sin(pi*k/(len(rs)-1))
  rings.append(stem.ring(cx+bend,cy+bend*.5,z,rr,20,phase,1.,.045))
 for k in range(len(rings)-1):stem.connect(rings[k],rings[k+1],k/(len(rings)-1),(k+1)/(len(rings)-1))
a=stem.obj('mushroom__MushroomStem',stemmat);b=top.obj('mushroom__MushroomCap',capmat)
for ob in [a,b]:
 ob.select_set(True);ob.data.calc_loop_triangles();print(ob.name,len(ob.data.loop_triangles),tuple(ob.dimensions))
bpy.context.view_layer.objects.active=b
bpy.ops.wm.save_as_mainfile(filepath=str(P/'mature_mushroom.blend'))
bpy.ops.export_scene.gltf(filepath=str(P/'mature_mushroom.glb'),export_format='GLB',use_selection=True,export_apply=True)
