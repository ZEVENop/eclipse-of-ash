"""Author original deep longitudinal bark relief with seeded ridges and moss,
multiply existing credited CC0 pine bark scan; no external media/model.
1024 atlas with periodic wrapping UV, generated tangent-space OpenGL normal.
"""
from PIL import Image
from scipy.ndimage import gaussian_filter
import numpy as np,sys,pathlib
src=pathlib.Path(sys.argv[1]);out=pathlib.Path(sys.argv[2]);out.mkdir(exist_ok=True, parents=True)
n=1024;r=np.random.default_rng(841726)
x,y=np.meshgrid(np.arange(n)/n,np.arange(n)/n)
def noise(sy,sx):
 a=gaussian_filter(r.normal(size=(n,n)),sigma=(sy,sx),mode='wrap')
 return (a-a.mean())/(a.std()+1e-6)
warp=.022*noise(45,20)+.011*noise(85,7)+.018*np.sin(2*np.pi*(y*2.0+x*.79))
u=x+warp
p=2*np.pi*(11*u+.12*np.sin(2*np.pi*(5*x+2*y))+.045*noise(60,5))
p2=2*np.pi*(19*u+.13*np.sin(2*np.pi*(4*y+3*x))+.035*noise(35,4))
p3=2*np.pi*(37*u+.06*noise(10,3))
grain=.35*np.cos(p)+.20*np.cos(p2)+.11*np.cos(p3)+.05*noise(7,2)
fiss=np.exp(-((np.sin(p*.5)/.12)**2))*(.71+.29*np.tanh(noise(32,7)))
fiss2=np.exp(-((np.sin(p2*.5)/.09)**2))*.28
fiss3=np.exp(-((np.sin(p3*.5)/.105)**2))*.15
cracks=np.maximum(0.,fiss+fiss2+fiss3-0.04)
# Interrupted transverse cracks, smaller than longitudinal grooves
transverse=np.exp(-((np.sin(2*np.pi*(7*y+noise(20,38)*.16))/.09)**2))     *np.maximum(0,.15+.20*np.tanh(noise(40,17))) * (.5+.5*np.sin(p))
height=grain-1.18*cracks-.30*transverse+.03*noise(1.8,1.7)
bark=np.asarray(Image.open(src/'forest_bark_v31.jpg').convert('RGB').resize((n,n),Image.Resampling.LANCZOS),float)/255.
# Dark chocolate crevices and pale raw ridges. Original scan retains microtexture.
shade=np.clip(.94+grain*.31-cracks*.59-transverse*.11,.30,1.29)
brown=np.array([1.13,1.05,.89])
rgb=bark*brown*shade[...,None]
# Sparse muted moss and lichen islands follow shaded vertical hollows
moss_noise=noise(41,28)*.55+noise(11,8)*.28+noise(3,3)*.17
moss=np.clip((moss_noise-.63)*.57,0,.53)*(.55+.45*np.clip(-grain+.3,0,1))
moss_col=np.array([.18,.24,.079])
rgb=rgb*(1-moss[...,None])+moss_col[None,None,:]*moss[...,None]
rgb=np.clip(rgb,0,1)
Image.fromarray(np.uint8(rgb*255)).save(out/'witness_bark_color.jpg',quality=94,subsampling=0)
# Derive strongly directional normal, preserve actual scan micro normals.
dy,dx=np.gradient(height)
nx=-dx*14;ny=dy*14;nz=np.ones_like(nx)
normal=np.stack([nx,ny,nz],axis=-1);normal/=np.maximum(np.linalg.norm(normal,axis=-1,keepdims=True),1e-6)
sc=np.asarray(Image.open(src/'forest_bark_normal_v31.jpg').convert('RGB').resize((n,n),Image.Resampling.LANCZOS),float)/127.5-1.
normal[...,:2]+=sc[...,:2]*.35
normal/=np.maximum(np.linalg.norm(normal,axis=-1,keepdims=True),1e-6)
Image.fromarray(np.uint8(np.clip((normal*.5+.5)*255,0,255))).save(out/'witness_bark_normal.jpg',quality=94,subsampling=0)
print('textures',out)
