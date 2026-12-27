"""Original Eclipse Blade royal seal: physically modeled iron signet, no imported crest."""
import bpy, math, pathlib, random, numpy as np
from mathutils import Vector
ROOT=pathlib.Path(__file__).resolve().parents[1]
bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
def mat(name,color,metal,rough,tex=None):
 m=bpy.data.materials.new(name);m.use_nodes=True
 bs=m.node_tree.nodes.get('Principled BSDF');bs.inputs['Base Color'].default_value=(*color,1);bs.inputs['Metallic'].default_value=metal;bs.inputs['Roughness'].default_value=rough
 if tex:
  img=m.node_tree.nodes.new('ShaderNodeTexImage');img.image=bpy.data.images.load(str(ROOT/tex),check_existing=True)
  m.node_tree.links.new(img.outputs['Color'],bs.inputs['Base Color'])
 return m
iron=mat('Aged blackened iron',(.12,.10,.075),.83,.64,'assets/loot/roster_dark_iron_claw_Blackened dark iron texture.png')
gold=mat('Tarnished brass relief',(.29,.16,.055),.76,.53,'assets/loot/roster_eclipse_crown_Demon royal blackened gold texture.png')
dark=mat('Deep oxblood enamel',(.095,.022,.014),.23,.62)
# Original baked weathering: broad oxidized patches, chipped perimeter,
# fine multidirectional abrasion and small mineral pits, all deterministic.
def make_enamel():
 n=384
 rng=np.random.default_rng(1917)
 y,x=np.mgrid[0:n,0:n].astype(np.float32);u=x/(n-1);v=y/(n-1)
 r=np.sqrt((u-.5)**2+(v-.5)**2)
 a=np.arctan2(v-.5,u-.5)
 broad=(np.sin(u*31+np.cos(v*17)*2.7)+np.cos(v*27+np.sin(u*19)*1.9)+np.sin((u+v)*61)*.4)*.5
 grain=rng.random((n,n),dtype=np.float32)-.5
 mottled=np.clip(.61+broad*.16+grain*.19,.19,1.)
 # Warm maroon enamel in shadow, with subtle irregular lighter worn patches.
 rgb=np.stack([.18+mottled*.18,.040+mottled*.061,.030+mottled*.044],axis=-1)
 chip=(r>.270)&(r<.310)&((np.sin(a*38+np.sin(a*17)*3)+broad*.7+grain*.8)>.62)
 pits=(grain>.477)&(broad<.27)
 rgb[chip]=rgb[chip]*.42+np.array([.13,.105,.067])
 rgb[pits]*=.47
 # Long hairline scratches, no repeated stock texture.
 for _ in range(82):
  sx,sy=rng.uniform(18,n-18,2);length=rng.uniform(4,31);angle=rng.uniform(0,math.tau)
  for j in np.arange(0,length,.55):
   xx=int(sx+math.cos(angle)*j);yy=int(sy+math.sin(angle)*j)
   if 0<=xx<n and 0<=yy<n:rgb[yy,xx]=np.clip(rgb[yy,xx]*1.18+.018,0,1)
 # A fine worn incised ring around the heraldic field.
 ring=(abs(r-.244)<.0025)
 rgb[ring]*=.52
 img=bpy.data.images.new('original_oxblood_enamel_wear',width=n,height=n,alpha=True)
 rgba=np.concatenate([rgb,np.ones((n,n,1),dtype=np.float32)],axis=2).astype(np.float32)
 img.pixels.foreach_set(rgba.ravel());img.pack()
 tex=dark.node_tree.nodes.new('ShaderNodeTexImage');tex.image=img
 bs=dark.node_tree.nodes.get('Principled BSDF')
 dark.node_tree.links.new(tex.outputs['Color'],bs.inputs['Base Color'])
make_enamel()
parts=[]
def mesh_obj(name,v,f,m,bevel=0):
 me=bpy.data.meshes.new(name);me.from_pydata(v,[],f);me.update();o=bpy.data.objects.new(name,me);bpy.context.collection.objects.link(o);o.data.materials.append(m)
 uv=me.uv_layers.new(name='UVMap')
 for l in me.loops:
  p=me.vertices[l.vertex_index].co;uv.data[l.index].uv=(p.x*1.5+.5,p.y*1.5+.5)
 if bevel:
  mod=o.modifiers.new('Worn beveled edge','BEVEL');mod.width=bevel;mod.segments=2
  mod=o.modifiers.new('Weighted bevel normals','WEIGHTED_NORMAL');mod.keep_sharp=True
 parts.append(o);return o
N=20;angles=[2*math.pi*i/N+math.pi/20 for i in range(N)]
radius=[1+.035*math.sin(i*2.3)+.013*math.cos(i*4.4) for i in range(N)]
def ring(name,profiles,m,cap=False):
 v=[(math.cos(a)*r*radius[i],math.sin(a)*r*radius[i],z) for r,z in profiles for i,a in enumerate(angles)]
 f=[]
 for k in range(len(profiles)-1):
  for i in range(N):j=(i+1)%N;f.append((k*N+i,k*N+j,(k+1)*N+j,(k+1)*N+i))
 if cap:f += [tuple(range(N-1,-1,-1)),tuple(range((len(profiles)-1)*N,len(profiles)*N))]
 else:
  for i in range(N):j=(i+1)%N;f.append(((len(profiles)-1)*N+i,(len(profiles)-1)*N+j,j,i))
 return mesh_obj(name,v,f,m,.0015)
ring('Hammered signet body',[(.220,-.021),(.247,-.010),(.251,.017),(.231,.036)],iron,True)
ring('Cast brass engraved border',[(.231,.034),(.237,.040),(.226,.053),(.201,.052),(.196,.041)],gold)
ring('Recessed enamel field',[(.196,.035),(.197,.043)],dark,True)
def relief(name,pts,z0,z1,m=gold):
 n=len(pts);v=[(x,y,z) for z in [z0,z1] for x,y in pts];f=[tuple(range(n-1,-1,-1)),tuple(range(n,2*n))]
 for i in range(n):j=(i+1)%n;f.append((i,j,n+j,n+i))
 return mesh_obj(name,v,f,m,.0015)
# Original heraldry: hollow eclipse arc above divided crown and broken oath blade.
ring('Eclipse crest',[(.103,.045),(.111,.050),(.105,.060),(.088,.060),(.084,.053)],gold)
relief('Three-point oath crown',[(-.078,.015),(-.073,.061),(-.045,.039),(0,.083),(.045,.039),(.073,.061),(.078,.015),(.056,.004),(-.056,.004)],.045,.067)
relief('Broken oath blade',[(-.012,-.018),(.012,-.018),(.012,-.095),(0,-.130),(-.012,-.095)],.045,.065)
relief('Oath blade crossguard',[(-.064,-.024),(-.055,-.044),(.055,-.044),(.064,-.024),(.045,-.030),(-.045,-.030)],.045,.063)
for i,a in enumerate(angles):
 if i in [0,5,10,15]:continue
 r=.213; x,y=math.cos(a)*r,math.sin(a)*r;dx,dy=math.cos(a)*.010,math.sin(a)*.010
 tx,ty=-math.sin(a)*.005,math.cos(a)*.005
 relief('Border chisel mark %02d'%i,[(x-dx-tx,y-dy-ty),(x+dx-tx,y+dy-ty),(x+dx+tx,y+dy+ty),(x-dx+tx,y-dy+ty)],.050,.054,iron)
for o in parts:
 bpy.ops.object.select_all(action='DESELECT');o.select_set(True);bpy.context.view_layer.objects.active=o
 for mod in list(o.modifiers):
  try:bpy.ops.object.modifier_apply(modifier=mod.name)
  except RuntimeError:pass
bpy.ops.object.select_all(action='DESELECT')
for o in parts:o.select_set(True)
bpy.context.view_layer.objects.active=parts[0];bpy.ops.object.join()
o=bpy.context.object;o.name='Iron_Sigil_Original';bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
out=ROOT/'assets/world/royal_iron_sigil_v91.glb'
bpy.ops.export_scene.gltf(filepath=str(out),export_format='GLB',use_selection=True,export_yup=True)
print('SIGIL_ASSET',out,len(o.data.vertices),len(o.data.polygons))
