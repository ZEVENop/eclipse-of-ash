"""Generate an original seamless nebula atlas for inexpensive moving galaxy skin."""
from pathlib import Path
import numpy as np
from PIL import Image
n=512
rng=np.random.default_rng(18682);yy,xx=np.mgrid[0:n,0:n];u=xx/n;v=yy/n
def field(freq):
 g=rng.random((freq,freq))
 x=np.floor(u*freq).astype(int);y=np.floor(v*freq).astype(int)
 tx=u*freq-x;ty=v*freq-y;tx=tx*tx*(3-2*tx);ty=ty*ty*(3-2*ty)
 return g[y%freq,x%freq]*(1-tx)*(1-ty)+g[y%freq,(x+1)%freq]*tx*(1-ty)+g[(y+1)%freq,x%freq]*(1-tx)*ty+g[(y+1)%freq,(x+1)%freq]*tx*ty
cloud=field(4)*.50+field(9)*.27+field(17)*.15+field(31)*.08
flow=np.power(.5+.5*np.sin(2*np.pi*(u*3+v*2+cloud*.82)),3.4)
base=np.clip((cloud-.24)*1.9,0,1)*(.63+.37*flow)
stars=np.zeros((n,n))
for i in range(290):
 x,y=rng.integers(0,n,2);amp=rng.uniform(.36,1.0);r=rng.uniform(.43,1.6)
 dx=np.minimum(np.abs(xx-x),n-np.abs(xx-x));dy=np.minimum(np.abs(yy-y),n-np.abs(yy-y))
 core=np.exp(-(dx*dx+dy*dy)/(r*r))
 if i%13==0:
  arms=np.exp(-dx*dx/(.6+.3*r)**2-dy*dy/(7*r)**2)+np.exp(-dy*dy/(.6+.3*r)**2-dx*dx/(7*r)**2)
  core+=arms*.42
 stars=np.maximum(stars,np.clip(core*amp,0,1))
texture=np.stack([base,stars,flow],axis=-1)
out=Path(__file__).resolve().parent.parent/'assets/actors/astral_galaxy_atlas.png'
Image.fromarray((texture*255).astype('uint8'),'RGB').save(out,optimize=True)
