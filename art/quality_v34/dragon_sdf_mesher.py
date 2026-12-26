"""Offline local alternate polygonizer for actual author signed-distance fields.
scikit-image Lewiner marching cubes; output faces outward, in author metres.
Only needed because Blender's openvdb Python binding is absent.
"""
import sys
import numpy as np
from skimage.measure import marching_cubes
d=np.load(sys.argv[1])
voxel=float(d['voxel']);origin=d['i0']
v,f,_,_=marching_cubes(d['D'],level=0.,spacing=(voxel,)*3,gradient_direction='ascent',allow_degenerate=False)
v=v+origin*voxel
volume=np.einsum('ij,ij->i',v[f[:,0]],np.cross(v[f[:,1]],v[f[:,2]])).sum()/6
if volume<0:f=f[:,[0,2,1]]
print('LOCAL_SDF',d['D'].shape,len(v),len(f),'volume',abs(volume),flush=True)
np.savez(sys.argv[2],v=v,f=f)
