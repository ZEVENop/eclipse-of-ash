"""Original authored cut-glass leaded pattern, deterministic and asset-independent.
No external photographs, brands or copied design. Shared existing window UVs.
"""
from pathlib import Path
from PIL import Image, ImageDraw
import math,random,numpy as np
root=Path(__file__).resolve().parents[2];out=root/'assets/world/keep_stained_glass_v153';out.mkdir(exist_ok=True)
W,H=384,768;scale=2;lead=(13,17,23)
palettes={'blue':[(34,66,96),(49,91,128),(69,112,139),(91,130,151),(52,75,101),(109,123,121),(121,88,45)],'violet':[(49,35,78),(70,51,109),(90,64,123),(105,84,137),(61,48,92),(107,103,132),(124,92,53)],'amber':[(92,56,25),(129,80,35),(152,100,45),(178,122,63),(113,75,37),(158,129,75),(82,99,111)]}
def render(name,colors,seed):
 rng=random.Random(seed);im=Image.new('RGB',(W*scale,H*scale),lead);d=ImageDraw.Draw(im)
 def xy(points):return [(int(x*scale),int(y*scale)) for x,y in points]
 def shape(points,c,width=3):
  shade=rng.uniform(.86,1.10);c=tuple(min(255,max(0,int(x*shade))) for x in c)
  d.polygon(xy(points),fill=c);d.line(xy(points+[points[0]]),fill=lead,width=width*scale,joint='curve')
 # Wide leaded perimeter protects fine artwork at a distance.
 d.rectangle((10*scale,10*scale,(W-10)*scale,(H-10)*scale),fill=(89,71,43));d.rectangle((19*scale,19*scale,(W-19)*scale,(H-19)*scale),fill=lead)
 # Repeated pointed, cut diamond panes; each pane is individually tinted.
 for y in range(-48,H+66,96):
  for x in range(-48,W+48,96):
   shape([(x,y),(x+48,y-48),(x+96,y),(x+48,y+48)],rng.choice(colors[:5]),4)
   shape([(x+48,y),(x+75,y-21),(x+96,y),(x+75,y+21)],colors[5],3)
 # Gold perimeter over the tessellation, actual readable stylized stone-edge leading.
 d.rectangle((8*scale,8*scale,(W-8)*scale,(H-8)*scale),outline=lead,width=8*scale)
 d.rectangle((19*scale,20*scale,(W-19)*scale,(H-20)*scale),outline=(111,82,46),width=6*scale)
 for u in [31,W-31]: d.line([(u*scale,25*scale),(u*scale,(H-25)*scale)],fill=lead,width=4*scale)
 # Large rose window motif, original eclipse icon at the center, not franchise imagery.
 cx,cy=W/2,H/2;rad=117 if name=='blue' else 101
 d.ellipse(((cx-rad-12)*scale,(cy-rad-12)*scale,(cx+rad+12)*scale,(cy+rad+12)*scale),fill=lead)
 d.ellipse(((cx-rad-7)*scale,(cy-rad-7)*scale,(cx+rad+7)*scale,(cy+rad+7)*scale),fill=(116,88,46),outline=lead,width=3*scale)
 for i in range(12):
  a=2*math.pi*i/12; b=a+math.pi/6; mid=(a+b)/2
  def point(r,t):return(cx+r*math.cos(t),cy+r*math.sin(t))
  shape([point(48,a),point(rad*.72,a),point(rad,mid),point(rad*.72,b),point(48,b)],colors[i%5],4)
  shape([point(51,mid),point(rad*.82,mid-.075),point(rad-7,mid),point(rad*.82,mid+.075)],colors[6],3)
 d.ellipse(((cx-48)*scale,(cy-48)*scale,(cx+48)*scale,(cy+48)*scale),fill=(112,82,43),outline=lead,width=5*scale)
 d.ellipse(((cx-34)*scale,(cy-34)*scale,(cx+34)*scale,(cy+34)*scale),fill=(32,42,54),outline=lead,width=4*scale)
 # The crest is an original gold ring surrounding an opaque dark disk.
 d.arc(((cx-29)*scale,(cy-29)*scale,(cx+29)*scale,(cy+29)*scale),35,330,fill=(189,147,72),width=5*scale)
 # Fine mottled glass variation, muted not neon. Keep lead lines dark.
 im=im.resize((W,H),Image.Resampling.LANCZOS);a=np.array(im,dtype=np.float32);rngn=np.random.default_rng(seed)
 coarse=rngn.uniform(.83,1.16,(30,16));t=np.array(Image.fromarray((coarse*128).astype('uint8')).resize((W,H),Image.Resampling.BICUBIC),dtype=np.float32)/128
 yy,xx=np.indices((H,W));v=(.92+.08*np.cos((xx-W/2)/W*np.pi))*(.96+.04*np.cos((yy-H/2)/H*np.pi));factor=t*v+rngn.normal(0,.025,(H,W));a=np.clip(a*factor[:,:,None],0,255).astype('uint8');Image.fromarray(a).resize((256,512),Image.Resampling.LANCZOS).save(out/f'{name}_leaded_glass.png',optimize=True)
for i,(name,colors) in enumerate(palettes.items()):render(name,colors,153+i)
