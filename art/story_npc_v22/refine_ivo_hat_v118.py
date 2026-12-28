"""Refine only the original CC0-derived Ivo felt hat using bounded welded
subdivision with skin/UV preservation. Original head, body, morphs, animation
and all other binary accessor data are unchanged.
"""
from pathlib import Path
import ast,struct,json,sys,hashlib,io
from PIL import Image,ImageFilter
import numpy as np
source=Path(sys.argv[1]);out=Path(sys.argv[2]);project=Path(__file__).resolve().parents[2]
tree=ast.parse((project/'art/rigged_variants.py').read_text())
defs=[n for n in tree.body if isinstance(n,ast.FunctionDef) or isinstance(n,ast.Assign) and any(isinstance(x,ast.Name) and x.id in {'SIZES','CT'} for x in n.targets)]
exec(compile(ast.Module(defs,type_ignores=[]),'rigged_util','exec'))

def refine_primitive(pr,j,b):
    attrs=pr['attributes'];raw=read_accessor(j,b,attrs['POSITION']).astype(np.float64)
    uv=read_accessor(j,b,attrs['TEXCOORD_0']).astype(np.float64)
    joints=read_accessor(j,b,attrs['JOINTS_0']);weights=read_accessor(j,b,attrs['WEIGHTS_0'])
    assert len(np.unique(joints,axis=0))==1 and len(np.unique(weights,axis=0))==1
    faces=read_accessor(j,b,pr['indices']).reshape(-1,3).astype(int)
    # Weld original position duplicates, keeping UVs and skin as corner data.
    _,first,inv=np.unique(np.round(raw,8),axis=0,return_index=True,return_inverse=True)
    verts=raw[first];wf=inv[faces];neighbors=[set() for _ in verts];edges={}
    for a,b_,c in wf:
        for i,k,o in [(a,b_,c),(b_,c,a),(c,a,b_)]:
            neighbors[i].add(k);neighbors[k].add(i)
            edges.setdefault(tuple(sorted((int(i),int(k)))),[]).append(int(o))
    # Bounded smoothing of original vertices, preserving envelope and existing
    # base profile. All raw dimensions are tiny (the original rig scales them).
    max_delta=.000075
    def bound(origin,target):
        d=(target-origin)*.62;l=np.linalg.norm(d)
        return origin+d*min(1.,max_delta/max(l,1e-12))
    newv=[]
    for i,v in enumerate(verts):
        neigh=list(neighbors[i])
        boundary=[k for k in neigh if len(edges[tuple(sorted((i,k)))])==1]
        if len(boundary)==2:t=.75*v+.125*(verts[boundary[0]]+verts[boundary[1]])
        elif not boundary and len(neigh)>=3:
            beta=3/16 if len(neigh)==3 else 3/(8*len(neigh))
            t=(1-len(neigh)*beta)*v+beta*np.sum(verts[neigh],axis=0)
        else:t=v
        newv.append(bound(v,t))
    edge_ids={}
    for pair,opps in edges.items():
        a,b_=pair;mid=(verts[a]+verts[b_])*.5
        t=.375*(verts[a]+verts[b_])+.125*(verts[opps[0]]+verts[opps[1]]) if len(opps)==2 else mid
        edge_ids[pair]=len(newv);newv.append(bound(mid,t))
    newv=np.array(newv)
    # Subdivided topology with original triangle winding and interpolated UVs.
    outfaces=[];corner_uv=[]
    for orig,w in zip(faces,wf):
        a,b_,c=map(int,w);ab=edge_ids[tuple(sorted((a,b_)))];bc=edge_ids[tuple(sorted((b_,c)))];ca=edge_ids[tuple(sorted((c,a)))]
        u0,u1,u2=uv[orig];u01=(u0+u1)*.5;u12=(u1+u2)*.5;u20=(u2+u0)*.5
        outfaces.extend([(a,ab,ca),(ab,b_,bc),(ca,bc,c),(ab,bc,ca)])
        corner_uv.extend([[u0,u01,u20],[u01,u1,u12],[u20,u12,u2],[u01,u12,u20]])
    outfaces=np.asarray(outfaces,dtype=int);corner_uv=np.asarray(corner_uv)
    n=np.zeros_like(newv);area=np.cross(newv[outfaces[:,1]]-newv[outfaces[:,0]],newv[outfaces[:,2]]-newv[outfaces[:,0]])
    good=np.linalg.norm(area,axis=1)>1e-13;outfaces=outfaces[good];corner_uv=corner_uv[good];area=area[good]
    for k in range(3):np.add.at(n,outfaces[:,k],area)
    n/=np.maximum(np.linalg.norm(n,axis=1)[:,None],1e-12)
    # Corner-expanded mesh preserves original UV seams; normals remain welded.
    flat=outfaces.ravel();points=newv[flat];normals=n[flat];tex=corner_uv.reshape(-1,2)
    assert np.isfinite(points).all() and np.isfinite(normals).all()
    assert np.min(np.linalg.norm(normals,axis=1))>.99
    newattrs={'POSITION':acc(j,b,points,'VEC3',target=34962),'NORMAL':acc(j,b,normals,'VEC3',target=34962),'TEXCOORD_0':acc(j,b,tex,'VEC2',target=34962),'JOINTS_0':acc(j,b,np.tile(joints[0],(len(flat),1)),'VEC4',5123,34962),'WEIGHTS_0':acc(j,b,np.tile(weights[0],(len(flat),1)),'VEC4',5126,34962)}
    pr['attributes']=newattrs
    pr['indices']=acc(j,b,np.arange(len(flat)),'SCALAR',5125,34963)
    print('hat',len(faces),'->',len(outfaces),'original corner displacement max',float(np.max(np.linalg.norm(newv[:len(verts)]-verts,axis=1))))

j,b=glb_read(source)
oldbytes=bytes(b)
node=next(n for n in j['nodes'] if n.get('name')=='BlueGnomeHat')
for pr in j['meshes'][node['mesh']]['primitives']:refine_primitive(pr,j,b)
# Three old authored textile maps only, re-dyed with continuous detail.
# Skin and hair textures are intentionally unchanged after visual A/B.
n=512;x,y=np.meshgrid(np.arange(n),np.arange(n))
targets={
 'felt':('ivo bell tower midnight-blue felt',(.80,.83,.87)),
 'band':('ivo hat faded gold band',(1.0,.84,.68)),
 'wool':('Ivo weathered midnight wool',(.92,.95,.99)),
}
def smooth_noise(rng,side,scale=1.):
    a=rng.integers(0,256,(side,side),dtype=np.uint8)
    a=np.asarray(Image.fromarray(a).resize((n,n),Image.Resampling.BICUBIC),dtype=float)/255.
    return (a-.5)*scale
for kind,(name,tint) in targets.items():
    mat=next(m for m in j['materials'] if m['name']==name)
    texture_id=mat['pbrMetallicRoughness']['baseColorTexture']['index']
    image_id=j['textures'][texture_id]['source']
    image=j['images'][image_id];v=j['bufferViews'][image['bufferView']]
    start=v.get('byteOffset',0)
    original=bytes(b[start:start+v['byteLength']])
    rng=np.random.default_rng(int(hashlib.sha256(kind.encode()).hexdigest()[:8],16))
    im=Image.open(io.BytesIO(original)).convert('RGB').resize((n,n),Image.Resampling.LANCZOS).filter(ImageFilter.GaussianBlur(5.5))
    base=np.asarray(im,dtype=float)/255.;mean=base.mean(axis=(0,1));base=mean+(base-mean)*.32
    low=smooth_noise(rng,7,.095)+smooth_noise(rng,24,.045)+smooth_noise(rng,64,.022)
    if kind=='wool':grain=low+.040*np.sin(x*np.pi*.52)*np.cos(y*np.pi*.52)+.02*np.sin(x*.8+y*.23)
    else:grain=low+rng.normal(0,.016,(n,n))+.018*np.sin(x*1.08+y*.76)
    rgb=np.clip(base*np.array(tint)[None,None,:]*(1+grain[:,:,None]),0,1)
    png=io.BytesIO();Image.fromarray(np.rint(rgb*255).astype(np.uint8)).save(png,format='PNG',optimize=True)
    image['bufferView']=view(j,b,png.getvalue())
    print('textile',name,'old PNG SHA',hashlib.sha256(original).hexdigest(),'new PNG SHA',hashlib.sha256(png.getvalue()).hexdigest())
assert bytes(b[:len(oldbytes)])==oldbytes
glb_write(out,j,b)
