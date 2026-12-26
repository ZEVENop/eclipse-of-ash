"""Generate original mobile-friendly transparent sky illustrations.
Animated in Godot as geometry, not a baked video; no external reference pixels."""
import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageFilter
from pathlib import Path
import math
OUT=Path(__file__).resolve().parent.parent/"assets/sky"; OUT.mkdir(exist_ok=True)
N=768
rng=np.random.default_rng(1928)
y,x=np.meshgrid(np.linspace(-1,1,N),np.linspace(-1,1,N),indexing="ij")
r=np.sqrt(x*x+y*y);theta=np.arctan2(y,x)
def noise(size):
    a=(rng.uniform(0,255,(size,size))).astype(np.uint8)
    return np.asarray(Image.fromarray(a).resize((N,N),Image.Resampling.BICUBIC),np.float32)/255
n1=noise(31);n2=noise(89);n3=noise(228);n4=noise(11)
grain=.34*n1+.27*n2+.22*n3+.17*n4
def save(name,rgb,alpha):
    rgba=np.concatenate([np.clip(rgb,0,1),np.clip(alpha[...,None],0,1)],-1)
    Image.fromarray(np.uint8(rgba*255+.5),"RGBA").save(OUT/name,optimize=True)
def gal():
    # Grand design spiral with luminous star lanes and branching filaments.
    phase=theta+4.65*np.log(.08+r)+.22*(n1-.5)
    arm=np.exp(-(np.sin(phase*1.5)**2)/(.075+.16*r))*np.exp(-r*1.85)
    branch=np.exp(-(np.sin(phase*2.6+.3)**2)/.04)*np.exp(-r*2.5)*.30
    halo=np.exp(-r*r*4.8)*.36
    core=np.exp(-(r/.13)**2)*1.7
    f=(arm+branch+halo)*(grain*.90+.65)+core
    f*=np.clip((1-r)*5,0,1)
    rgb=np.stack([.36+.64*n2,.47+.50*n3,np.ones_like(r)],-1)
    rgb=rgb*(.75+.25*np.clip(f,0,1))[...,None]
    alpha=np.clip(f*1.05,0,1)
    # Dense pinpoints along the spiral arms, hand-authored deterministic.
    for i in range(1700):
        px=rng.uniform(-.93,.93);py=rng.uniform(-.93,.93)
        j=int(px*(N-1)/2+(N-1)/2);k=int(py*(N-1)/2+(N-1)/2)
        if f[k,j]<rng.uniform(.1,.8):continue
        rad=int(rng.integers(1,3));sl=(slice(max(k-rad,0),k+rad+1),slice(max(j-rad,0),j+rad+1))
        dist=(x[sl]-px)**2+(y[sl]-py)**2
        st=np.exp(-dist/(rad*2/N)**2)*rng.uniform(.4,1)
        rgb[sl]=np.maximum(rgb[sl],st[...,None]*1.7);alpha[sl]=np.maximum(alpha[sl],st)
    save("retro_spiral_v10.png",rgb,alpha)
def hole():
    phase=theta+r*17+.8*n1
    bands=.5+.5*np.sin(phase*2+.8*n2)
    core=r<.226
    rim=np.exp(-((r-.245)/.027)**2)
    acc=(np.exp(-((r-.32)/.11)**2)*bands+.40*np.exp(-((r-.55)/.19)**2)*bands)*(.45+1.1*grain)
    swirl=acc*(.35+.65*np.maximum(0,np.cos(theta-.8+r*8)))*np.clip((1-r)*7,0,1)
    rgb=np.zeros((N,N,3),np.float32)
    rgb += (swirl*.85)[...,None]*[.68,.15,1]
    rgb += (rim*.92+np.maximum(0,swirl-.15)*.65)[...,None]*[1,.37,.043]
    rgb+=np.exp(-((r-.27)/.06)**2)[...,None]*[.20,.035,.24]
    rgb[core]=0
    alpha=np.maximum(np.clip((swirl+rim)*2.0,0,1),core)
    save("retro_blackhole_v10.png",rgb,alpha)
def clock():
    # Transparent center fits a live 3D moon sculpture.
    im=Image.new("RGBA",(N,N));d=ImageDraw.Draw(im)
    c=N/2
    def ellipse(radius,fill=None,outline=None,width=1):
        d.ellipse((c-radius,c-radius,c+radius,c+radius),fill=fill,outline=outline,width=width)
    ellipse(c-15,(44,23,8,255));ellipse(c-25,(155,92,25,255));ellipse(c-40,(255,189,61,255))
    ellipse(c-53,(104,53,10,255));ellipse(c-60,(30,18,30,255))
    ellipse(c-66,(178,163,199,255));ellipse(c-118,(70,39,16,255));ellipse(c-130,(204,137,40,255))
    ellipse(c-145,(12,10,25,255));ellipse(c-158,(0,0,0,0))
    font=ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSerif.ttf",39)
    nums=["XII","I","II","III","IV","V","VI","VII","VIII","IX","X","XI"]
    for i,num in enumerate(nums):
        a=i*math.tau/12-math.pi/2;R=c-96
        px=c+R*math.cos(a);py=c+R*math.sin(a)
        d.text((px,py),num,font=font,fill=(20,12,43,255),anchor="mm",stroke_width=1)
    for i in range(60):
        a=i*math.tau/60
        r0=c-(48 if i%5 else 37);r1=c-22
        d.line((c+r0*math.cos(a),c+r0*math.sin(a),c+r1*math.cos(a),c+r1*math.sin(a)),fill=(247,216,115,255) if i%5==0 else (95,51,16,255),width=6 if i%5==0 else 3)
    for i in range(12):
        a=i*math.tau/12-math.pi/2;rr=c-13
        px=c+rr*math.cos(a);py=c+rr*math.sin(a)
        d.ellipse((px-10,py-10,px+10,py+10),fill=(226,143,38,255),outline=(255,219,111,255),width=3)
    im.save(OUT/"retro_clock_v10.png",optimize=True)
gal();hole();clock()
