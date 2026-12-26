"""Original deterministic procedural material art for Eclipse Blade v0.22.
No sourced/copyrighted artwork is copied; all shapes and noise are generated.
"""
from PIL import Image, ImageDraw, ImageFilter
from pathlib import Path
import numpy as np, math, random
OUT=Path(__file__).resolve().parents[1]/'assets'/'world'
N=512; rng=np.random.default_rng(2207); rand=random.Random(2207)
def smooth_noise(w, h):
    grid=(rng.random((h,w))*255).astype('uint8')
    return np.asarray(Image.fromarray(grid).resize((N,N),Image.Resampling.BICUBIC),dtype=float)/255
def save(a,name):
    Image.fromarray(np.uint8(np.clip(a,0,255))).save(OUT/name,optimize=True)
def normal(height,name,strength=2.4):
    dy,dx=np.gradient(height)
    v=np.stack([-dx*strength,dy*strength,np.ones_like(dx)],-1)
    v/=np.linalg.norm(v,axis=-1,keepdims=True)
    save((v*.5+.5)*255,name)
# Rough bark: branching vertical fissures, hand-sculpted whorls and scuffed ridges.
y,x=np.mgrid[0:N,0:N]/N
wide=smooth_noise(28,7);fine=smooth_noise(68,18);grit=smooth_noise(128,128)
warped=x+(.010*np.sin(2*np.pi*(y*1.8+wide))+.006*np.sin(2*np.pi*(y*5+fine)))
veins=.5+.5*np.sin(2*np.pi*(warped*27+fine*.26))
fibres=smooth_noise(160,12)
fracture=smooth_noise(96,37)
cracks=np.clip((veins-.83+.13*(fracture-.5))*8.0,0,1)
ridge=.41+.23*wide+.20*fine+.20*fibres+.12*grit-.43*cracks
for kx,ky in [(.19,.27),(.73,.68),(.47,.91)]:
    dx=(x-kx)*4.1;dy=(y-ky)*8.2;dist=np.sqrt(dx*dx+dy*dy)
    mask=np.exp(-dist**2*2.8)
    knots=.5+.5*np.sin(dist*28+wide*2)
    ridge-=mask*(.16+.13*knots)
ridge=np.clip(ridge,.03,.94)
base=np.array([61,50,40])[None,None,:]+ridge[:,:,None]*np.array([83,76,65])
base+=grit[:,:,None]*8-4
save(base,'bark_weathered_v22.png')
normal(ridge,'bark_weathered_normal_v22.png',7.0)
# Dense original oak-like leaves with tapered/serrated edges, overlapping
# silhouettes, veins and subtle natural color shifts, all seamlessly wrapped.
leaf=Image.new('RGB',(N,N),(26,35,20));d=ImageDraw.Draw(leaf)
def paint_leaf(cx,cy,ang,length,width,base_color):
    dx,dy=math.cos(ang),math.sin(ang); px,py=-dy,dx
    pts=[]
    for side,indices in [(1,range(11)),(-1,range(10,-1,-1))]:
      for j in indices:
        t=j/10; w=width*math.sin(math.pi*t)**.86*(.83+.15*math.sin(j*2.7))
        pts.append((cx+dx*(t-.5)*length+px*w*side,cy+dy*(t-.5)*length+py*w*side))
    for ox in [-N,0,N]:
      for oy in [-N,0,N]:
        poly=[(a+ox,b+oy) for a,b in pts]
        if max(a for a,b in poly)<0 or min(a for a,b in poly)>N or max(b for a,b in poly)<0 or min(b for a,b in poly)>N:continue
        d.polygon(poly,fill=base_color)
        # tapered lighter central vein and short branch veins
        light=tuple(min(255,int(c*1.22+8)) for c in base_color)
        line=[(cx-dx*length*.40+ox,cy-dy*length*.40+oy),(cx+dx*length*.40+ox,cy+dy*length*.40+oy)]
        d.line(line,fill=light,width=1)
        for t in [-.24,-.05,.14,.29]:
          w=width*math.sin(math.pi*(t+.5))*.67
          a=(cx+dx*t*length+ox,cy+dy*t*length+oy)
          for s in [-1,1]:
            b=(cx+dx*(t+.12)*length+px*w*s+ox,cy+dy*(t+.12)*length+py*w*s+oy)
            d.line([a,b],fill=light,width=1)
for _ in range(980):
    l=rand.uniform(13,39);w=l*rand.uniform(.12,.25)
    c=rand.uniform(.72,1.24)
    hue=np.array([63,83,41])*c+np.array([rand.uniform(-5,11),0,rand.uniform(-4,8)])
    paint_leaf(rand.uniform(0,N),rand.uniform(0,N),rand.uniform(0,math.tau),l,w,tuple(map(int,hue)))
a=np.asarray(leaf,dtype=float)+((fine-.5)*11+ (grit-.5)*9)[:,:,None]
save(a,'oak_leaf_cluster_v22.png')
# Mottled fungal cap: natural fine-grained pigment, radial fibrils and
# very small pale mineral/scaly spots rather than flat saturated purple.
grain=smooth_noise(105,105); mott=smooth_noise(20,20); coarse=smooth_noise(8,8)
radial=.5+.5*np.sin(2*np.pi*(x*33+.5*np.sin(y*16)+mott*.36))
pig=.34+.37*mott+.20*coarse+.12*grain+.12*radial
cap=np.array([54,39,72])[None,None,:]+pig[:,:,None]*np.array([100,79,111])
img=Image.fromarray(np.uint8(np.clip(cap,0,255))); d=ImageDraw.Draw(img)
for i in range(240):
    cx=rand.uniform(0,N);cy=rand.uniform(0,N);r=rand.uniform(.9,3.6)
    dot=(int(135+rand.random()*24),int(115+rand.random()*24),int(145+rand.random()*21))
    d.ellipse((cx-r,cy-r*.7,cx+r,cy+r*.7),fill=dot)
img=img.filter(ImageFilter.GaussianBlur(.28));img.save(OUT/'mushroom_cap_organic_v22.png',optimize=True)
normal(pig,'mushroom_cap_normal_v22.png',4.7)
# Original amber leaded window glass: individually irregular tinted panes
# with thin dark solder/leading and weathered translucent texture.
pane_design=(.5+.5*np.sin((x+y)*math.pi*8))*(.5+.5*np.cos((x-y)*math.pi*8))
g1=np.abs(np.sin((x+y)*math.pi*5));g2=np.abs(np.sin((x-y)*math.pi*5))
lead=np.clip((np.minimum(g1,g2)-.052)/.12,0,1)
rim=np.clip(np.minimum.reduce([x,1-x,y,1-y])*65,0,1)
mask=lead*rim
color=(np.array([110,57,18])[None,None,:]+(.35+pane_design*.41+fine*.21)[:,:,None]*np.array([117,112,75]))
glass=mask[:,:,None]*color+(1-mask[:,:,None])*np.array([29,25,22])
save(glass,'gothic_leaded_glass_v22.png')
