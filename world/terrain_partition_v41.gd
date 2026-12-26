extends RefCounted
## Visual-only partition of the exact native ground mesh. No decimation,
## no height/grid/normal/UV/color changes and no new collision recalculation.
## RenderingServer frustum/lighting can skip sectors independently.
static func _bounds(values:PackedFloat32Array,targets:Array[float])->Array[int]:
 var result:Array[int]=[0]
 for t in targets:
  var best:=0
  for i in values.size():
   if absf(values[i]-t)<absf(values[best]-t):best=i
  if best>result.back() and best<values.size()-1:result.append(best)
 result.append(values.size()-1)
 return result
static func build(source:MeshInstance3D,rows:PackedFloat32Array,cols:PackedFloat32Array,parent:Node3D,source_arrays:Array)->Node3D:
 var root:=Node3D.new();root.name="ExactGroundRenderSectors41";parent.add_child(root)
 var array:=source_arrays
 var oldv:PackedVector3Array=array[Mesh.ARRAY_VERTEX]
 var oldn:PackedVector3Array=array[Mesh.ARRAY_NORMAL]
 var oldu:PackedVector2Array=array[Mesh.ARRAY_TEX_UV]
 var oldc:PackedColorArray=array[Mesh.ARRAY_COLOR]
 var rr:=_bounds(rows,[180.,0.,-180.]);var cc:=_bounds(cols,[-80.,0.,80.])
 var total:=0
 for j in range(rr.size()-1):
  for i in range(cc.size()-1):
   var vs:=PackedVector3Array();var ns:=PackedVector3Array();var uv:=PackedVector2Array();var cs:=PackedColorArray();var idx:=PackedInt32Array()
   var start_row:int=rr[j];var end_row:int=rr[j+1];var start_col:int=cc[i];var end_col:int=cc[i+1]
   var width:=end_col-start_col+1;var height:=end_row-start_row+1
   vs.resize(width*height);ns.resize(width*height);uv.resize(width*height);cs.resize(width*height)
   for r in height:
    for c in width:
     var src:=(start_row+r)*cols.size()+start_col+c
     var dst:=r*width+c
     vs[dst]=oldv[src];ns[dst]=oldn[src];uv[dst]=oldu[src];cs[dst]=oldc[src]
   for r in range(height-1):
    for c in range(width-1):
     var a:=r*width+c;var b:=a+1;var d:=a+width;var e:=d+1
     idx.append_array(PackedInt32Array([a,e,b,a,d,e]))
   var data:Array=[];data.resize(Mesh.ARRAY_MAX)
   data[Mesh.ARRAY_VERTEX]=vs;data[Mesh.ARRAY_NORMAL]=ns;data[Mesh.ARRAY_TEX_UV]=uv;data[Mesh.ARRAY_COLOR]=cs;data[Mesh.ARRAY_INDEX]=idx
   var mesh:=ArrayMesh.new();mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
   var n:=MeshInstance3D.new();n.name="GroundSector_%d_%d"%[j,i];n.mesh=mesh
   n.material_override=source.material_override;n.cast_shadow=source.cast_shadow
   n.layers=source.layers;n.gi_mode=source.gi_mode;root.add_child(n)
   n.set_meta("source_grid_rect",Vector4i(start_col,start_row,width,height))
   total+=idx.size()/3
 root.set_meta("exact_source_triangles",total)
 return root
