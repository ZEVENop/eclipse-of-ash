"""Original weathered painted heater shield face; texture atlas only.
The broken eclipse and ruined keep are original Eclipse Blade heraldry.
No external images or reference media.
"""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFilter
import numpy as np
rng=np.random.default_rng(8317)
W,H=512,1024 # front half, physically taller by UV projection
def noise(size,seed,filters=(7,29,101,251)):
 r=np.random.default_rng(seed); x=np.zeros((size[1],size[0]),np.float32)
 for count,weight in zip(filters,[.45,.32,.17,.06]):
  a=r.random((max(2,int(count*size[1]/size[0])),count),dtype=np.float32)
  im=Image.fromarray(a,mode='F').resize(size,Image.Resampling.BICUBIC)
  x+=np.asarray(im,dtype=np.float32)*weight
 return x
Y,X=np.mgrid[0:H,0:W];u=X/(W-1);v=Y/(H-1)
n=noise((W,H),8317);fine=noise((W,H),8320,(47,111,251,480))
# hand-painted faded iron-dark navy; old leather under the paint.
shine=np.clip(.87+(n-.5)*.47+(fine-.5)*.16, .55,1.22)
color=np.array([48,57,63],np.float32)[None,None,:]*shine[:,:,None]
# dark soot stains and water runs, no artificial radial glow
stain=np.exp(-((u-.23)/.18)**2-((v-.17)/.34)**2)*.25+np.exp(-((u-.79)/.14)**2-((v-.73)/.19)**2)*.26
color*=1-stain[:,:,None]
# Original worn gold design at readable gameplay scale. Draw on a large
# canvas to preserve edges at small resolution.
mask=Image.new('L',(W,H),0); d=ImageDraw.Draw(mask)
# The original physical silver crest is already on the shield. Paint a
# broken eclipse around it rather than overlap it with a second emblem.
# Tall atlas ellipse projects to a near circle on the actual heater.
cx,cy=256,494;rx,ry=158,194
d.arc((cx-rx,cy-ry,cx+rx,cy+ry),start=20,end=163,fill=255,width=15)
d.arc((cx-rx,cy-ry,cx+rx,cy+ry),start=198,end=340,fill=255,width=15)
# Narrow old gilded inner arcs reinforce the eclipse's worn outline.
d.arc((cx-rx+14,cy-ry+19,cx+rx-14,cy+ry-19),start=31,end=151,fill=136,width=5)
d.arc((cx-rx+14,cy-ry+19,cx+rx-14,cy+ry-19),start=209,end=330,fill=136,width=5)
# Three scratched crimson marks near the point. Mask separate below.
# worn double edge detail on the crest (not the shield itself)
m=np.asarray(mask.filter(ImageFilter.GaussianBlur(.5)),np.float32)/255
# irregular abrasions, aging, peeled enamel: remove pigment from noise peaks
chip=np.clip((n-.46)*2.6+(fine-.5)*.95,0,1)
wear=np.clip(.82-chip*.60,0,.85)
# scorched damage cuts horizontally through top-right ring
scar=np.exp(-((u-.69-(v-.27)*.5)/.064)**2-((v-.32)/.17)**2)
wear*=1-.70*scar
# coarse hairline abrasions and sparse chipped corners
scr=Image.new('L',(W,H),0); sd=ImageDraw.Draw(scr)
for i in range(45):
 x,y=rng.integers([0,0],[W,H]);l=int(rng.integers(8,78))
 angle=rng.uniform(-.7,.5);x2=x+l*np.cos(angle);y2=y+l*np.sin(angle)
 sd.line((x,y,x2,y2),fill=int(rng.integers(28,105)),width=int(rng.choice([1,1,1,2])))
s=np.asarray(scr,np.float32)/255
wear*=1-s*.78
alpha=np.clip(m*wear,0,1)
gold=np.array([163,132,82],np.float32)[None,None,:]*(.79+(n-.5)*.48+(fine-.5)*.15)[:,:,None]
color=color*(1-alpha[:,:,None])+gold*alpha[:,:,None]
# Tiny old scratched lines below the physical silver crest. Resist a
# brightly saturated/logo-like finish; red has already worn into iron.
redmask=Image.new('L',(W,H),0);rd=ImageDraw.Draw(redmask)
for dx in [-21,0,20]:rd.line((256+dx,783,250+dx,805),fill=165,width=5)
red=np.asarray(redmask.filter(ImageFilter.GaussianBlur(.4)),np.float32)/255*wear
color=color*(1-red[:,:,None])+np.array([103,55,44],np.float32)*red[:,:,None]
# quieter raw abrasion lines without shiny plastic highlights
color+=s[:,:,None]*np.array([18,19,18])
color=np.clip(color,0,255).astype('uint8')
# matte roughness field, faded gold has slightly lower roughness
rough=np.clip(216 + 30*(n-.5)+16*(fine-.5)-31*alpha+18*s,150,245).astype('uint8')
# Back and side half retain mottled dark grain, no duplicated coat of arms
backnoise=noise((W,H),8333)
back=np.array([41,38,34],np.float32)[None,None,:]*(.85+(backnoise-.5)*.55)[:,:,None]
back=np.clip(back,0,255).astype('uint8')
atlas=np.concatenate((color,back),axis=1)
rr=np.concatenate((rough,np.clip(228+23*(backnoise-.5),190,248).astype('uint8')),axis=1)
# glTF metallic/roughness uses roughness green and metallic blue, no metal
# on the leather/paint layer; original steel, lip and fittings remain metal.
orm=np.stack((np.full_like(rr,255),rr,np.zeros_like(rr)),axis=-1)
Image.fromarray(atlas).save('fallen_crest_atlas.png',optimize=True)
Image.fromarray(orm).save('fallen_crest_roughness.png',optimize=True)
Image.fromarray(color).resize((384,640),Image.Resampling.LANCZOS).save('front_preview.png')
# Fine painted-leather grain and pigment chips, restrained normal perturbation.
# No fake deep dents or weapon hit geometry.
height=(fine-.5)*.14 + (n-.5)*.11 + alpha*.075 - s*.036
backheight=(backnoise-.5)*.12
height=np.concatenate((height,backheight),axis=1)
dy,dx=np.gradient(height)
normal=np.stack((-dx*5.,-dy*5.,np.ones_like(height)),axis=-1)
normal/=np.linalg.norm(normal,axis=-1,keepdims=True)
Image.fromarray(np.clip((normal*.5+.5)*255,0,255).astype('uint8')).save('fallen_crest_normal.png',optimize=True)
# Mobile shader inputs: preserve full 1024 albedo, halve scalar and
# subtle micro-normal textures, preserving alignment and reducing APK size.
for path in ('fallen_crest_roughness.png','fallen_crest_normal.png'):
 im=Image.open(path);im.resize((512,512),Image.Resampling.LANCZOS).save(path,optimize=True)
