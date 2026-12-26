"""Expose the original cathedral's buried stained glass and carved trim.
Measured front stone plane z=6.975, original pane max z=6.89.
Keep every original vertex/triangle count/material/UV; only complete named
front glazing and narrow traced-stone components are depth corrected.
Rear and side apertures, roof, portal and all walking collision untouched.
"""
from pathlib import Path
import sys,json
import numpy as np
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
p=Path(sys.argv[1]);sys.path.insert(0,str(p/'art'))
import hero_wanderer_polish_v22 as u
src=p/'assets/world/cathedral.glb';j,b=u.glb_read(src)
changes={};glass_count=0
def overwrite(idx,data,position=False):
 a=j['accessors'][idx];view=j['bufferViews'][a['bufferView']]
 assert a['componentType']==5126 and 'byteStride' not in view
 r=np.asarray(data,dtype='<f4');start=view.get('byteOffset',0)+a.get('byteOffset',0)
 assert r.nbytes==view['byteLength']
 b[start:start+r.nbytes]=r.tobytes()
 if position:a['min']=r.min(0).tolist();a['max']=r.max(0).tolist()
for m in j['meshes']:
 pr=m['primitives'][0];name=j['materials'][pr['material']]['name']
 if name not in ['CutLimestone','Void','VioletGlass','SapphireGlass','AmberGlass','RubyGlass']:continue
 a=pr['attributes'];v=u.read_accessor(j,b,a['POSITION']);n=u.read_accessor(j,b,a['NORMAL'])
 f=u.read_accessor(j,b,pr['indices']).reshape(-1,3).astype(int)
 q,rev=np.unique(v.round(5),axis=0,return_inverse=True);ff=rev[f];_,lab=connected_components(coo_matrix((np.ones(ff.size),(ff.ravel(),ff[:,[1,2,0]].ravel())),shape=(len(q),len(q))),directed=False)
 count=0;vertices=0;before=v.copy();before_norm=n.copy();selected=np.zeros(len(v),bool)
 for i in np.unique(lab):
  pts=q[lab==i];lo=pts.min(0);hi=pts.max(0)
  # Exact front gable/quad rangework; exclude actual tower and portal.
  if not (lo[2]>6.65 and hi[2]<7.24 and lo[0]>-6.4 and hi[0]<6.4 and lo[1]>4.6 and hi[1]<12.8):continue
  if name=='CutLimestone' and hi[2]-lo[2]>.18:continue
  mask=lab[rev]==i;selected|=mask;count+=1;vertices+=mask.sum()
  if 'Glass' in name:
   v[mask,2]+=.28
   assert v[mask,2].min()>6.975+.03
   glass_count+=1
  else:
   # Extend the existing dark backing and carved stone depth to contact
   # actual masonry. No floating trim or new geometry at ground level.
   lower=6.965;upper=float(hi[2])+.28
   scale=(upper-lower)/float(hi[2]-lo[2])
   v[mask,2]=lower+(v[mask,2]-lo[2])*scale
   n[mask,2]/=scale
   n[mask]/=np.maximum(np.linalg.norm(n[mask],axis=1,keepdims=True),1.e-9)
 assert np.array_equal(v[~selected],before[~selected]) and np.array_equal(n[~selected],before_norm[~selected])
 assert np.array_equal(v[:,:2],before[:,:2])
 # No primitive or whole vertex count changes. Check actual triangles no
 # degenerate faces introduced by the affine whole-component depth shift.
 old_tri=before[f];new_tri=v[f]
 old_area=np.linalg.norm(np.cross(old_tri[:,1]-old_tri[:,0],old_tri[:,2]-old_tri[:,0]),axis=1)
 new_area=np.linalg.norm(np.cross(new_tri[:,1]-new_tri[:,0],new_tri[:,2]-new_tri[:,0]),axis=1)
 assert not np.any((old_area>1.e-8)&(new_area<1.e-8))
 overwrite(a['POSITION'],v,True);overwrite(a['NORMAL'],n)
 changes[name]={'components':count,'vertices':int(vertices),'triangles_unchanged':len(f),'front_max_before':float(before[selected,2].max()),'front_max_after':float(v[selected,2].max())}
 assert count>0
assert glass_count==8 and changes['CutLimestone']['components']==156 and changes['Void']['components']==4,changes
u.glb_write(src,j,b)
(p/'QA/v40/Y/facade_metrics.json').write_text(json.dumps(changes,indent=2)+'\n')
print(json.dumps(changes,indent=2))
