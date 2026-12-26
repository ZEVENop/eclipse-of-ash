"""Original seamless blue-violet stellar textile/armor texture, no reference pixels."""
from pathlib import Path
import numpy as np
from PIL import Image,ImageFilter
rng=np.random.default_rng(10922)
n=512
x,y=np.meshgrid(np.arange(n)/n,np.arange(n)/n)
noise=np.zeros((n,n))
for f,a in [(2,.43),(4,.26),(8,.14),(16,.10),(36,.05)]:
    # Smooth wrapped noise using periodic sinusoidal harmonics.
    for k in range(4):
        p=rng.uniform(0,6.283)
        fx=int(rng.integers(1,f+1));fy=int(rng.integers(1,f+1))*(-1 if k%2 else 1)
        noise+=a/4*np.sin(2*np.pi*(x*fx+y*fy)+p)
band=((.5+.5*np.sin(2*np.pi*(y-x+.21*np.sin(x*2*np.pi))))**2)
v=np.clip(.19+noise*1.16+band*.33,0,1)
cloud=np.stack([.025+v*.23,.025+v*.20,.12+v*.67],axis=-1)
cloud+=np.stack([v*.23,.06*v,.22*v],axis=-1)*(0.5+0.5*np.sin((x-y)*np.pi*2))[:,:,None]
# Scattered small and large stars, blue-white, with periodic wrap.
for i in range(850):
    sx,sy=rng.uniform(0,1,2);dx=np.minimum(np.abs(x-sx),1-np.abs(x-sx))*n;dy=np.minimum(np.abs(y-sy),1-np.abs(y-sy))*n
    r=float(rng.uniform(.48,1.5));brightness=float(rng.uniform(.32,.92))
    star=np.exp(-(dx*dx+dy*dy)/(r*r))*brightness
    if i%20==0:
        star+=brightness*.32*(np.exp(-dx*dx/.48-dy*dy/14)+np.exp(-dy*dy/.48-dx*dx/14))
    cloud+=star[:,:,None]*np.array([.68,.83,1.0])
out=Path(__file__).resolve().parent.parent/'assets/actors/hero_star_metal.png'
Image.fromarray(np.uint8(np.clip(cloud,0,1)*255),'RGB').save(out,optimize=True)
