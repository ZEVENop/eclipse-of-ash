"""Original deterministic weathered linen (no third-party textures)."""
from pathlib import Path
import sys
import numpy as np
from PIL import Image
root=Path(sys.argv[1])
out=root/'assets/world/merchant_linen_ct.png';out.parent.mkdir(parents=True,exist_ok=True)
n=256;rng=np.random.default_rng(240761)
y,x=np.mgrid[0:n,0:n]
thread=(np.sin(x*np.pi/2)*0.036+np.sin(y*np.pi/2)*0.036+
        np.sign(np.sin(x*np.pi/2+.2)*np.sin(y*np.pi/2+.2))*.026)
weather=(np.sin(x*2*np.pi/n*3+y*2*np.pi/n*2)*.04+
         np.sin(x*2*np.pi/n*7-y*2*np.pi/n*5)*.035+
         np.sin(x*2*np.pi/n-y*2*np.pi/n*3)*.05)
v=1.+thread+weather+rng.normal(0,.018,(n,n))
rgb=np.clip(v[:,:,None]*np.array([165.,143.,108.])[None,None,:],0,255).astype(np.uint8)
Image.fromarray(rgb,'RGB').save(out,optimize=True)
print(out)
