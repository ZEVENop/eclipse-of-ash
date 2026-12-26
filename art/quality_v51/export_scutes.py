import bpy,json,sys
from pathlib import Path
from mathutils.bvhtree import BVHTree
body=bpy.data.objects['DragonBody'];bv=[body.matrix_world@v.co for v in body.data.vertices];bf=[tuple(p.vertices)for p in body.data.polygons]
bvh=BVHTree.FromPolygons(bv,bf)
parts=[]
for o in bpy.context.scene.objects:
 if not o.get('prototype_only'):continue
 o.data.calc_loop_triangles()
 verts=[o.matrix_world@v.co for v in o.data.vertices]
 part={'name':o.name,'vertices':[list(v)for v in verts],'faces':[list(f.vertices) for f in o.data.loop_triangles], 'weights':[{o.vertex_groups[g.group].name:float(g.weight) for g in v.groups if g.weight>0}for v in o.data.vertices],'surface':[]}
 for v in verts:
  p,n,i,dist=bvh.find_nearest(v)
  assert i is not None and len(bf[i])==3
  part['surface'].append({'point':list(p),'triangle':[list(bv[k])for k in bf[i]],'distance':dist})
 parts.append(part)
Path(sys.argv[-1]).write_text(json.dumps({'body_vertex_count':len(bv),'body_vertices':[list(v)for v in bv],'body_matrix':[list(row)for row in body.matrix_world],'parts':parts},separators=(',',':')))
print('parts',len(parts),'verts',sum(len(p['vertices'])for p in parts),'triangles',sum(len(p['faces'])for p in parts),'max surface gap',max(v['distance']for p in parts for v in p['surface']))
