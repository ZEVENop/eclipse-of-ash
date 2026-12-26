"""Original deterministic medieval woven carpet + velvet textures."""
from pathlib import Path
import math,sys
import numpy as np
from PIL import Image,ImageDraw
root=Path(sys.argv[1]);out=root/'assets/world';out.mkdir(parents=True,exist_ok=True)
rng=np.random.default_rng(15372)
W,H=384,2048
im=Image.new("RGB",(W,H),(27,35,52));d=ImageDraw.Draw(im)
# Hand-drawn geometric gilded border, worn antique gold and claret lines.
gold=(146,111,57);oldgold=(99,77,44);pale=(185,147,85);wine=(63,35,42);navy=(31,40,62)
for s in [0,W-1]:
 sign=1 if s==0 else -1
 def x(a):return s+sign*a
 d.rectangle((min(x(5),x(33)),0,max(x(5),x(33)),H),fill=wine)
 for a,c,w in [(5,oldgold,2),(9,gold,2),(31,gold,2),(35,oldgold,2),(42,pale,1)]:
  d.line([(x(a),0),(x(a),H)],fill=c,width=w)
 for y in range(-31,H+32,42):
  pts=[(x(19),y-17),(x(29),y),(x(19),y+17),(x(10),y),(x(19),y-17)]
  d.line(pts,fill=gold,width=2);d.ellipse((min(x(17),x(21)),y-2,max(x(17),x(21)),y+2),fill=pale)
for y in range(128,H,256):
 cx=W//2
 # Original eclipse-inspired eight-point medallion; no copied logo.
 pts=[]
 for i in range(16):
  a=-math.pi/2+math.pi*i/8
  r=88 if i%2==0 else 59
  pts.append((cx+math.cos(a)*r,y+math.sin(a)*r))
 d.polygon(pts,fill=(44,50,67),outline=oldgold)
 d.line(pts+[pts[0]],fill=gold,width=2)
 d.ellipse((cx-48,y-48,cx+48,y+48),outline=oldgold,width=2)
 d.arc((cx-36,y-36,cx+36,y+36),35,325,fill=gold,width=3)
 d.arc((cx-19,y-35,cx+47,y+31),70,286,fill=pale,width=2)
 for sx in [-1,1]:
  for sy in [-1,1]:
   x0=cx+sx*67;y0=y+sy*67
   d.line([(x0,y0-16),(x0+sx*10,y0),(x0,y0+16),(x0-sx*10,y0),(x0,y0-16)],fill=oldgold,width=1)
   d.ellipse((x0-3,y0-3,x0+3,y0+3),fill=gold)
 # Slim intermedallion chevron with leaves.
 yy=y+128
 d.line([(cx-55,yy),(cx,yy-12),(cx+55,yy),(cx,yy+12),(cx-55,yy)],fill=oldgold,width=2)
 d.ellipse((cx-4,yy-4,cx+4,yy+4),fill=gold)
arr=np.asarray(im).astype(np.float32);y,x=np.mgrid[0:H,0:W]
threads=np.sin(x*np.pi/2)*.055+np.sin(y*np.pi)*.021
wear=(.94+.055*np.sin(x*2*np.pi/W*3+y*2*np.pi/H*3)+.032*np.sin(x*2*np.pi/W*7-y*2*np.pi/H*5))
wear*=1-.11*np.exp(-((x-W*.5)/(W*.23))**2)
v=wear+threads+rng.normal(0,.024,(H,W))
arr=np.clip(arr*v[...,None],0,255).astype(np.uint8)
Image.fromarray(arr).save(out/'royal_hall_carpet_cu.png',optimize=True)
N=256;y,x=np.mgrid[0:N,0:N]
velvet=(.89+np.sin(x*np.pi/2)*.063+np.sin(y*np.pi/2+.9)*.032+
        np.sin(x*2*np.pi/N*3+y*2*np.pi/N)*.055+rng.normal(0,.021,(N,N)))
base=np.array([37,43,62]);arr=np.clip(velvet[...,None]*base,0,255).astype(np.uint8)
Image.fromarray(arr).save(out/'royal_hall_velvet_cu.png',optimize=True)
print("Original 384x2048 carpet + 256x256 navy velvet")
# Original blue/amber leaded glass: irregular colored antique glass, matte
# black lead lines, soft transmitted light. Repeats without neon.
W,H=384,512
y,x=np.mgrid[0:H,0:W]
u=(x/W*4+y/H*5);v=(x/W*4-y/H*5)
a=np.floor(u).astype(int);b=np.floor(v).astype(int)
palette=np.array([[66,96,128],[82,114,135],[124,102,61],[159,125,71],[51,74,107],[110,133,139]],dtype=float)
idx=(a*11+b*7)%len(palette)
color=palette[idx]
grain=.91+.10*np.sin(x*.07+y*.013)+.06*np.cos(y*.11-x*.027)+.035*rng.normal(size=(H,W))
color*=grain[...,None]
edge=np.minimum(np.minimum(u%1,1-u%1),np.minimum(v%1,1-v%1))
lead=np.array([30,28,27.],dtype=float)
blend=np.clip((edge-.025)/.028,0,1)[...,None]
color=color*blend+lead*(1-blend)
Image.fromarray(np.clip(color,0,255).astype(np.uint8)).save(out/'royal_hall_glass_cu.png',optimize=True)
print("Original antique blue/amber leaded glass")
