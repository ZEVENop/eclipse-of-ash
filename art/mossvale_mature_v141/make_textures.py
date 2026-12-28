import numpy as np
from PIL import Image,ImageFilter
from pathlib import Path
out=Path(__file__).parent
rng=np.random.default_rng(141)
N=1024;y,x=np.mgrid[0:N,0:N]/(N-1)
def noise(s):
 a=rng.random((s,s));im=Image.fromarray(np.uint8(a*255));return np.asarray(im.resize((N,N),Image.Resampling.BICUBIC)).astype(float)/255
smooth=noise(16);speck=noise(84);micro=noise(512);fine=noise(230)
# Circumferential UV, vertical progression along cap profile.
veins=.5+.5*np.sin(x*2*np.pi*49+smooth*2+np.sin(y*7)*.8)
mottle=.45*smooth+.25*speck+.18*fine+.12*micro
purple=np.array([93.,66.,123.]);violet=np.array([152.,116.,174.])
brown=np.array([129.,107.,124.])
color=purple+(violet-purple)*mottle[...,None]
# lighter worn cap lip and irregular ivory mineral/scaly flecks
lip=np.exp(-((y-.71)/.055)**2)
color=color*(1-lip[...,None]*.27)+brown*lip[...,None]*.27
flecks=np.clip((fine*.65+speck*.35-.69)*5,0,.6)
color=color*(1-flecks[...,None]*.34)+np.array([180,155,184])*flecks[...,None]*.34
rad=np.clip((1-y)/.72,0,1)
# More readable natural radial fibers and darker cap crown.
color*= (.73+.33*rad[...,None])
color+=((veins-.5)*8+(micro-.5)*5)[...,None]
color+=np.array([12,10,7])*np.exp(-((rad-.91)/.09)**2)[...,None]
Image.fromarray(np.uint8(np.clip(color,0,255))).save(out/'mature_cap_color.jpg',quality=93)
# Creamy mycelium fibers with fine circumferential strands; bottom damp.
fibre=.5+.5*np.sin(x*2*np.pi*93+smooth*3+np.sin(y*15)*.7)
shade=.48*smooth+.22*speck+.18*fibre+.12*micro
base=np.array([93.,81.,67.]);ivory=np.array([187.,171.,138.])
color=base+(ivory-base)*(shade*.9+.1)[...,None]
color*= (.84+.16*y[...,None]);color+=((micro-.5)*7)[...,None]
Image.fromarray(np.uint8(np.clip(color,0,255))).save(out/'mature_stem_color.jpg',quality=93)

# Original tangent-space relief from multi-frequency fiber height.
def normal_map(height,amp,name):
 gy,gx=np.gradient(height);normal=np.stack([-gx*amp,gy*amp,np.ones_like(gx)],axis=-1)
 normal/=np.linalg.norm(normal,axis=-1,keepdims=True)
 Image.fromarray(np.uint8(np.clip((normal*.5+.5)*255,0,255))).save(out/name,quality=95)
normal_map(.24*smooth+.14*speck+.12*fine+.035*micro+.06*veins,5.5,'mature_cap_normal.jpg')
normal_map(.18*smooth+.22*fibre+.06*micro+.09*fine,4.5,'mature_stem_normal.jpg')
