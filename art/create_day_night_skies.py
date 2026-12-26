"""Original procedural equirectangular daylight cloud and galaxy paintings.
No downloaded photographs, reference pixels, or copied artwork.
Run from project root: python art/create_day_night_skies.py
"""
import math
from pathlib import Path
import numpy as np
from PIL import Image, ImageFilter

OUT=Path(__file__).resolve().parent.parent/"assets"/"sky"
OUT.mkdir(parents=True,exist_ok=True)
W,H=2048,1024
rng=np.random.default_rng(947201)
yy,xx=np.mgrid[0:H,0:W]
u=xx/W
v=yy/H
tau=2*math.pi
def fbm(resolutions,seed):
    rs=np.random.default_rng(seed)
    acc=np.zeros((H,W),np.float32)
    total=0.0
    for i,(nx,ny) in enumerate(resolutions):
        a=rs.integers(0,256,(ny,nx),dtype=np.uint8)
        # Longitude wraps cleanly: interpolate a three-tile repeated grid,
        # then crop the middle tile. Latitude is nonperiodic.
        tile=np.concatenate([a,a,a],axis=1)
        full=Image.fromarray(tile).resize((W*3,H),Image.Resampling.BICUBIC)
        f=np.asarray(full)[:,W:2*W].astype(np.float32)/255
        amp=.66**i
        acc+=amp*f;total+=amp
    return acc/total
def clamp(x): return np.clip(x,0,1)
def smooth(a,b,x):
    t=clamp((x-a)/(b-a))
    return t*t*(3-2*t)
# --- Day: calm blue zenith, golden haze, layered cumulus and cirrus ---
n=fbm([(5,4),(13,9),(31,18),(67,42),(140,88),(272,170),(470,300)],260)
m=fbm([(9,3),(24,8),(58,18),(114,34),(221,65),(460,132)],261)
q=fbm([(4,3),(11,7),(22,14),(54,28),(113,57)],263)
# broad billows with turbulent cloud edges and warm light from the upper right
cloud_field=n*.74+m*.26+.06*np.sin(tau*(u*5+v*3))
horizon=smooth(.10,.51,v)
zenith=np.array([30,87,163])[None,None,:]
ground=np.array([172,210,229])[None,None,:]
clear=zenith*(1-horizon[...,None])+ground*horizon[...,None]
haze=np.exp(-((v-.50)/.105)**2)
clear+=haze[...,None]*np.array([16,7,-4])
cloud_region=(smooth(.035,.14,v)*(1-smooth(.48,.58,v))) * (.84+.16*np.sin(tau*(u+v*.4)))
cloud=smooth(.47,.63,cloud_field)*cloud_region
# Highlight cloud puffs against shaded blue-grey undersides.
light=np.roll(cloud_field,5,axis=1)-np.roll(cloud_field,-5,axis=1)
shade=np.roll(cloud_field,8,axis=0)-cloud_field
puff=clamp(.70+1.75*light+1.8*shade+.38*(q-.4))
lit=np.array([250,238,213])[None,None,:]
shadow=np.array([108,147,190])[None,None,:]
cloudcol=shadow*(1-puff[...,None])+lit*puff[...,None]
day=clear*(1-cloud[...,None]*.93)+cloudcol*cloud[...,None]*.93
cirrus=smooth(.56,.71,m)*(.50+.50*np.sin(tau*(8*u+v*21+q*2)))*smooth(.04,.18,v)*(1-smooth(.35,.55,v))
day=day*(1-cirrus[...,None]*.29)+np.array([231,242,249])*cirrus[...,None]*.29
# Lower hemisphere muted blue-gray, avoiding black void at terrain horizon.
below=smooth(.54,.90,v)
day=day*(1-below[...,None])+np.array([74,96,128])*below[...,None]
Image.fromarray(np.uint8(np.clip(day,0,255))).save(OUT/'day_clouds.jpg',quality=94)
# --- Night: deep indigo with textured spiral galactic ribbons and star clusters ---
n=fbm([(5,3),(13,7),(33,16),(78,40),(162,88),(351,175),(590,310)],689)
m=fbm([(8,4),(18,9),(43,22),(91,47),(193,95),(420,230)],691)
dust=fbm([(4,3),(17,9),(38,22),(88,45),(194,97),(430,222)],693)
fine=fbm([(30,14),(76,39),(170,82),(370,182),(690,320)],695)
curve=.30+.13*np.sin(tau*u*1.0+.81)+.105*np.sin(tau*u*2.0-1.14)+.055*np.sin(tau*u*4.0)
d=v-curve+(m-.49)*.23
band=np.exp(-((d)/.136)**2)
core=np.exp(-((d+.026+.044*np.sin(tau*u*7.0))/0.049)**2)
gas=clamp((n-.32)*2.35)*band
ridges=clamp((.72-abs(dust-.48)*5.5))*band
threads=clamp((fine-.41)*2.2)*core
light=clamp((m-.47)*3.65)*core
lane=np.exp(-((d-.021*np.sin(tau*u*3.0))/0.022)**2)*smooth(.48,.66,dust)*.75
base=np.broadcast_to(np.array([7.0,7.0,26.0]),(H,W,3)).copy()
base+=band[...,None]*np.array([7,9,35])
base+=gas[...,None]*np.array([35,58,149])
base+=ridges[...,None]*np.array([40,17,87])*.55
base+=threads[...,None]*np.array([61,110,172])*.72
base+=light[...,None]*np.array([95,39,101])
base*=1-lane[...,None]
halo=np.exp(-((v-.49)/.11)**2)*.32
base+=halo[...,None]*np.array([21,17,58])
base=np.clip(base,0,255)
# A dense, coherent star field: clustered blue/white and amber subpixels
# with sparse diffraction spikes, in equirectangular textures.
for i in range(10600):
    y=int(rng.integers(5,int(H*.71)))
    x=int(rng.integers(0,W))
    if i%4==0:
        x=int(rng.integers(0,W))
        cy=int(np.clip((curve[0,x] if curve.ndim==2 else curve[x])*H,0,H-1))
        y=int(np.clip(rng.normal(cy,95),0,H-1))
    strength=float(rng.uniform(75,210))
    warm=rng.random()<.14
    col=np.array([strength, strength*.88, strength*.67]) if warm else np.array([strength*.80,strength*.92,strength])
    base[y,x]=np.maximum(base[y,x],col)
    if i%44==0:
        for dx,dy in [(1,0),(-1,0),(0,1),(0,-1)]:
            if 0<=y+dy<H:base[y+dy,(x+dx)%W]=np.maximum(base[y+dy,(x+dx)%W],col*.34)
    if i%211==0:
        for dy in range(-5,6):
            for dx in range(-5,6):
                if not 0<=y+dy<H:continue
                rr=dx*dx+dy*dy
                glow=math.exp(-rr/4.1)*.64
                spike=(.22*math.exp(-max(abs(dx),abs(dy))/1.7)) if dx==0 or dy==0 else 0
                base[y+dy,(x+dx)%W]+=col*(glow+spike)
        base[y,x]=np.array([248,248,255])
# Earth-facing hemisphere fades to violet horizon.
dark=smooth(.61,.87,v)
base=base*(1-dark[...,None])+np.array([10,9,31])*dark[...,None]
Image.fromarray(np.uint8(np.clip(base,0,255))).save(OUT/'galaxy_night.jpg',quality=94)
print("Generated",OUT/'day_clouds.jpg',OUT/'galaxy_night.jpg')
