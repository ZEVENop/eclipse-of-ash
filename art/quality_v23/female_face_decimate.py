"""Produce mobile-budget subset from license-verified Blender Studio CC0 adult
male realism head. Decimation only; original source remains unchanged."""
import bpy,sys,json,gzip
from pathlib import Path
src=Path(sys.argv[sys.argv.index('--')+1]);out=Path(sys.argv[sys.argv.index('--')+2])
d=json.loads(gzip.decompress(src.read_bytes()))
for i,(name,data) in enumerate(d.items()):
    if i>2:continue
    v=data['v'];f=data['f']
    if False:
        f=[face for face in f if all(v[k][2]>.632 for k in face)]
        ids=sorted({k for face in f for k in face})
        mapping={k:j for j,k in enumerate(ids)}
        v=[v[k] for k in ids];f=[[mapping[k] for k in face] for face in f]
    mesh=bpy.data.meshes.new(name);mesh.from_pydata(v,[],f);mesh.update()
    obj=bpy.data.objects.new(name,mesh);bpy.context.collection.objects.link(obj)
    bpy.context.view_layer.objects.active=obj
    mod=obj.modifiers.new('Hero mobile anatomical detail budget','DECIMATE');mod.ratio=.63 if i==0 else .36
    bpy.ops.object.modifier_apply(modifier=mod.name)
    mesh=obj.data;mesh.calc_loop_triangles()
    d[name]={'v':[list(v.co) for v in mesh.vertices],'f':[list(t.vertices) for t in mesh.loop_triangles]}
    print('CC0_REDUCED',name,len(v),len(f),'=>',len(d[name]['v']),len(d[name]['f']))
    bpy.data.objects.remove(obj,do_unlink=True)
out.write_bytes(gzip.compress(json.dumps(d,separators=(',',':')).encode(),mtime=0))
