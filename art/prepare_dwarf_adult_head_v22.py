"""Retopo Blender Studio CC0 adult base head for the mobile dwarf.
Original source & license are documented in art/story_npc_v22/LICENSE.md.
No reference-game character mesh, texture or likeness is used.
"""
import bpy,sys,gzip,json
import numpy as np
from pathlib import Path
root=Path(sys.argv[sys.argv.index('--')+1])
source=json.loads(gzip.decompress((root/'art/story_npc_v22/male_head.json.gz').read_bytes()))
out={}
for index,(name,data) in enumerate(source.items()):
 v=np.array(data['v'],float);f=np.array(data['f'],int)
 if index==0:
  f=f[np.all(v[f,2]>.632,axis=1)];ids=np.unique(f);r=np.full(len(v),-1,dtype=int);r[ids]=np.arange(len(ids));v=v[ids];f=r[f]
 mesh=bpy.data.meshes.new(name);mesh.from_pydata(v.tolist(),[],f.tolist());mesh.update()
 o=bpy.data.objects.new(name,mesh);bpy.context.collection.objects.link(o);bpy.context.view_layer.objects.active=o;o.select_set(True)
 mod=o.modifiers.new('Mobile anatomical detail retopology','DECIMATE');mod.ratio=.58 if index==0 else .30;mod.use_collapse_triangulate=True
 bpy.ops.object.modifier_apply(modifier=mod.name)
 # Native triangulation after decimate, with source sculpt winding retained.
 mesh=o.data;mesh.calc_loop_triangles()
 out[name]={'v':[list(x.co) for x in mesh.vertices],'f':[list(x.vertices) for x in mesh.loop_triangles]}
 print('DWARF_CC0_MESH',name,len(v),'->',len(mesh.vertices),len(f),'->',len(mesh.loop_triangles))
 bpy.data.objects.remove(o,do_unlink=True)
(root/'art/dwarf_adult_head_v22.json.gz').write_bytes(gzip.compress(json.dumps(out,separators=(',',':')).encode(),mtime=0))
