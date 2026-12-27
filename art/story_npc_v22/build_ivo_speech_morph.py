"""Add a small lower-jaw morph to the original guided Ivo asset.
Rest geometry, skin, materials, name and animation clips are preserved.
Use after build_story_npcs.py ivo_story. No external content.
"""
from pathlib import Path
import numpy as np
import sys
from build_story_npcs import glb_read,glb_write,globals_,read_accessor,acc

def build(src:Path,dst:Path):
    j,b=glb_read(src)
    mesh_node=next(n for n in j['nodes'] if n.get('name')=='StoryNPC_AdultPortrait')
    mesh=j['meshes'][mesh_node['mesh']]
    assert not mesh.get('weights'),"Use the unmodified guided Ivo model"
    G,_=globals_(j['nodes']);names={n.get('name'):i for i,n in enumerate(j['nodes'])}
    h=G[names['Head']][:3,3];end=G[names['Head_end']][:3,3]
    scale=(end[1]-h[1])/.246
    skin=j['skins'][mesh_node['skin']]
    joint=skin['joints'].index(names['Head'])
    ibm=read_accessor(j,b,skin['inverseBindMatrices'])[joint].reshape(4,4).T
    T=G[names['Head']]@ibm
    inverse=np.linalg.inv(T[:3,:3])
    verts=[]
    for p in mesh['primitives']:
        v=read_accessor(j,b,p['attributes']['POSITION'])
        w=(T@np.c_[v,np.ones(len(v))].T).T[:,:3]
        verts.append((v,w))
    # The pre-existing two eye meshes identify actual mouth height using the
    # same face proportions used when the adult portrait was authored.
    eyes=np.concatenate((verts[2][1],verts[5][1]))
    mouth_y=float(eyes[:,1].mean())-.061*scale
    for i,(p,(v,w)) in enumerate(zip(mesh['primitives'],verts)):
        delta=np.zeros_like(w)
        if i in {0,11,14}: # face skin, short jaw beard, long chin beard
            # The lip seam is slightly below the nominal lip-colour
            # center; use the actual lower rim and turn about a jaw hinge
            # rather than stretching the entire red lip patch.
            dy=(w[:,1]-mouth_y)/scale
            dx=(w[:,0]-h[0])/scale
            front=np.clip((h[2]-w[:,2]+.006*scale)/(.065*scale),0,1)
            lower=np.clip((-dy-.006)/.012,0,1)
            if i==0:
                # Up-facing normals along the inner lower lip differentiate
                # the lower rim from the upper lip at the same height.
                n=read_accessor(j,b,p['attributes']['NORMAL'])
                nw=(np.linalg.inv(T[:3,:3]).T@n.T).T
                nw/=np.maximum(np.linalg.norm(nw,axis=1)[:,None],1.e-8)
                rim=np.exp(-((dy+.010)/.008)**2)*(nw[:,1]>.3)*np.exp(-(dx/.041)**4)
                lower=np.maximum(lower,rim*.85)
            jaw=front*lower*np.exp(-(dx/.080)**4)
            hinge=np.array([h[0],mouth_y+.025*scale,h[2]+.020*scale])
            q=w-hinge;ang=-.105
            moved=q.copy();moved[:,1]=q[:,1]*np.cos(ang)-q[:,2]*np.sin(ang)
            moved[:,2]=q[:,1]*np.sin(ang)+q[:,2]*np.cos(ang)
            delta=(moved-q)*jaw[:,None]
            if i==14:
                beard=np.clip((-dy-.003)/.023,0,1)
                delta=(moved-q)*beard[:,None]
        local=(inverse@delta.T).T
        p['targets']=[{'POSITION':acc(j,b,local,'VEC3',target=34962)}]
    mesh['weights']=[0.0]
    mesh.setdefault('extras',{})['targetNames']=['SpeechJaw']
    glb_write(dst,j,b)
    print("SpeechJaw created; rest face data unchanged",dst,dst.stat().st_size)

if __name__=='__main__':
    src=Path(sys.argv[1]);dst=Path(sys.argv[2]);build(src,dst)
