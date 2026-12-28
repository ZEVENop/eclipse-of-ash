"""Read actual exported GLB; assert correct nodes, origins, triangle counts."""
import json,struct,hashlib,pathlib,math
p=pathlib.Path(__file__).parent/'moonwake_river_skiff.glb';d=p.read_bytes()
assert d[:4]==b'glTF' and struct.unpack_from('<I',d,4)[0]==2 and struct.unpack_from('<I',d,8)[0]==len(d)
n=struct.unpack_from('<I',d,12)[0];j=json.loads(d[20:20+n]);nodes={x['name']:x for x in j['nodes']}
required=['Moonwake_RiverSkiff','Moonwake_Hull','Oar_Port_Rowlock','Oar_Starboard_Rowlock','SeatAnchor','StandAnchor','BoardPort','BoardStarboard','BowProbe','SternProbe','PortProbe','StarboardProbe','LanternLight','OarGripPort','OarGripStarboard','Waterline']
for name in required:assert name in nodes,name
assert len(j['meshes'])==3
total=0;bounds=[]
for x in j['meshes']:
 count=0
 for prim in x['primitives']:
  assert prim.get('mode',4)==4
  acc=j['accessors'][prim['indices']]
  assert acc['count']%3==0
  count+=acc['count']//3
  pa=j['accessors'][prim['attributes']['POSITION']]
  assert all(math.isfinite(v) for v in pa['min']+pa['max'])
  bounds.append((x['name'],pa['min'],pa['max']))
 total+=count
 print('MESH',x.get('name'),'TRI',count,'SURF',len(x['primitives']))
assert total<6500
for name in required:
 print('NODE',name,'T',nodes[name].get('translation',[0,0,0]),'R',nodes[name].get('rotation',[0,0,0,1]))
assert nodes['BowProbe']['translation'][2]<-2 and nodes['SternProbe']['translation'][2]>2
assert nodes['Oar_Port_Rowlock']['translation'][0]<-.85 and nodes['Oar_Starboard_Rowlock']['translation'][0]>.85
assert nodes['LanternLight']['translation'][1]>.6
print('textures',len(j.get('textures',[])),'embedded images',len(j.get('images',[])))
assert all('bufferView' in im for im in j.get('images',[]))
print('SHA256',hashlib.sha256(d).hexdigest(),'bytes',len(d),'triangles',total,'RESULT PASS')
