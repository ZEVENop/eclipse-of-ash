"""Derive original living-tree materials from the existing authored grooves
and the project's licensed bark scan. No external artwork is fetched."""
from pathlib import Path
from PIL import Image
import numpy as np
p=Path(__file__).resolve().parents[2]
out=p/'assets/cosmic/mature_face_bark'
out.mkdir(exist_ok=True)
n=1024
def load(path):
    return np.asarray(Image.open(p/path).convert('RGB').resize((n,n),Image.Resampling.LANCZOS),dtype=np.float32)/255
a=load('assets/cosmic/face_tree_Ancient_Furrowed_Bark_albedo.png')
m=load('assets/cosmic/face_tree_Twilit_Moss_albedo.png')
s=load('assets/world/forest_bark_v31.jpg')
nor=load('assets/world/forest_bark_normal_v31.jpg')
witness=load('assets/actors/ashwood_witness/ashwood_witness_lod0_witness_bark_color.jpg')
witness_nor=load('assets/actors/ashwood_witness/ashwood_witness_lod0_witness_bark_normal.jpg')
y,x=np.indices((n,n),dtype=np.float32)
# Wrap the source scan and add gentle, vertically flowing variation.
u=np.mod(x+23*np.sin(y*2*np.pi/n*3+np.sin(x*2*np.pi/n*2)),n).astype(int)%n
v=np.mod(y+8*np.sin(x*2*np.pi/n*5),n).astype(int)%n
s=s[v,u]
nor=nor[v,u]
witness=witness[v,u]
witness_nor=witness_nor[v,u]
scan=np.mean(s,axis=2)
groove=np.mean(a,axis=2)
groove=(groove-np.percentile(groove,4))/(np.percentile(groove,96)-np.percentile(groove,4))
groove=np.clip(groove,0,1)
scan=(scan-np.mean(scan))*1.05
# Keep the original wounded grooves as recessed lines, replacing the teal,
# smooth coloration with weathered grey-brown and forest-green patina.
base=np.array([.325,.285,.225],dtype=np.float32)+scan[:,:,None]*.95
base*=((.54+.49*groove)[:,:,None])
# Existing authored witness bark is a finer second wood structure, blended
# with the old living-tree grooves rather than flattened into stripes.
w_luma=np.mean(witness,axis=2)
w_detail=np.clip((w_luma-np.mean(w_luma))*1.55,-.22,.23)
base=np.clip(base+w_detail[:,:,None]*np.array([.86,.73,.61]),.025,.75)
lichen=.16*(.5+.5*np.sin(x*2*np.pi/n*4+np.sin(y*2*np.pi/n*3)))*(.35+.65*groove)
color=base*(1-lichen[:,:,None])+np.array([.22,.28,.18])*lichen[:,:,None]
moss=base*.58+np.array([.087,.135,.077])+scan[:,:,None]*.17
moss*=((.81+.19*groove)[:,:,None])
# Combine the original bark fine normal with a restrained furrow slope,
# keeping tangent-space controls normalized and green orientation GL.
delta_x=(np.roll(groove,-1,axis=1)-np.roll(groove,1,axis=1))*.26
delta_y=(np.roll(groove,-1,axis=0)-np.roll(groove,1,axis=0))*.16
normal=(nor*2.-1.)*.47+(witness_nor*2.-1.)*.53
normal[:,:,0]=normal[:,:,0]*.65-delta_x
normal[:,:,1]=normal[:,:,1]*.65+delta_y
normal[:,:,2]=np.maximum(.2,normal[:,:,2])
normal/=np.linalg.norm(normal,axis=2,keepdims=True)
for name,b in [('mature_bark_color.jpg',color),('mature_moss_color.jpg',moss),('mature_bark_normal.jpg',normal*.5+.5)]:
    Image.fromarray(np.uint8(np.clip(b,0,1)*255)).save(out/name,quality=94,subsampling=0)
