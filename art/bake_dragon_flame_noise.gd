extends SceneTree
func _initialize()->void:
 var path:="/tmp/eclipse_flame_v13/noise_rg8.bin"
 var raw:=FileAccess.get_file_as_bytes(path)
 const N:=48
 const SLICE:=N*N*2
 assert(raw.size()==N*SLICE)
 var images:Array[Image]=[]
 for z in range(N):
  images.append(Image.create_from_data(N,N,false,Image.FORMAT_RG8,raw.slice(z*SLICE,(z+1)*SLICE)))
 var tex:=ImageTexture3D.new()
 var status:=tex.create(Image.FORMAT_RG8,N,N,N,false,images)
 assert(status==OK)
 tex.resource_name="Dragon Flame Tileable Turbulence RG8"
 var output:="res://assets/fx/dragon_turbulence.res"
 status=ResourceSaver.save(tex,output,ResourceSaver.FLAG_COMPRESS)
 print("FLAME_NOISE_SAVE ",status)
 assert(status==OK)
 var check:=ResourceLoader.load(output,"Texture3D",ResourceLoader.CACHE_MODE_IGNORE) as Texture3D
 assert(check!=null and check.get_width()==N and check.get_depth()==N and check.get_data().size()==N)
 print("FLAME_NOISE_READY ",check.get_width(),"x",check.get_height(),"x",check.get_depth())
 quit()
