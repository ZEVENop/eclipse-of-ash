"""Bake seamless 48^3 two-channel turbulence for runtime breath (offline).
Raw RG8 is imported into a Godot ImageTexture3D by bake_dragon_flame_noise.gd.
The source is deterministic, compact and no external imagery is required."""
from pathlib import Path
import numpy as np
from scipy.ndimage import zoom, gaussian_filter
rng=np.random.default_rng(13412)
N=48
def layer(k):
    v=rng.random((k,k,k),dtype=np.float32)
    # Smooth interpolation with periodic boundaries, tileable for advected fire.
    pad=np.pad(v,((1,1),(1,1),(1,1)),mode='wrap')
    up=zoom(pad, N/k, order=3, mode='wrap',prefilter=True)
    q=N//k
    x=up[q:q+N,q:q+N,q:q+N]
    return gaussian_filter(x,.42,mode='wrap')
def normal(v):
    v=(v-v.mean())/(v.std()+1e-6)
    return np.clip(.5+v*.175,.02,.98)
coarse=normal(layer(4)*.58+layer(8)*.28+layer(16)*.14)
detail=normal(layer(8)*.35+layer(16)*.4+layer(24)*.25)
raw=np.stack([coarse,detail],axis=-1)
dest=Path('/tmp/eclipse_flame_v13/noise_rg8.bin');dest.parent.mkdir(exist_ok=True,parents=True)
dest.write_bytes((raw*255+.5).astype('uint8').tobytes());print(dest,len(dest.read_bytes()))
