"""Two new royal horse coat tones from the already authorized existing
CC-BY anatomically-aligned warhorse grain. Original texture detail and
anatomy regions preserved, no fetched art and no new copyrighted model."""
from pathlib import Path
import sys
import numpy as np
from PIL import Image
project=Path(sys.argv[1]);output=Path(sys.argv[2]) if len(sys.argv)>2 else project
src=project/'assets/actors/player_v37';dst=output/'assets/actors/royal_cavalry';dst.mkdir(parents=True,exist_ok=True)
coats={
 'bay':{'main':(113,70,45),'main_dark':(83,48,32),'main_light':(143,96,60),'hair':(39,28,22),'muzzle':(60,40,33)},
 'iron':{'main':(116,122,126),'main_dark':(83,90,97),'main_light':(154,158,156),'hair':(68,71,73),'muzzle':(69,69,67)}
}
for coat,colors in coats.items():
 for region,tint in colors.items():
  p=src/f'knight_warhorse_BH_Horse_horse_rigged_{region}_Albedo.png'
  a=np.asarray(Image.open(p).convert('RGB'),dtype=float);lum=a@np.array([.2126,.7152,.0722])
  # Keep native fur-grain contrast without reusing the player's blue-black color.
  l=(lum-np.mean(lum))*1.16
  yy,xx=np.mgrid[0:a.shape[0],0:a.shape[1]]
  slow=(np.sin((xx+yy*.27)*2*np.pi/a.shape[1])*np.cos((yy-xx*.20)*2*np.pi/a.shape[0]))
  if coat=='iron' and region.startswith('main'):l+=slow*4.0
  elif coat=='bay' and region.startswith('main'):l+=slow*2.2
  out=np.uint8(np.clip(np.array(tint)[None,None,:]+l[:,:,None],0,255))
  Image.fromarray(out).save(dst/f'{coat}_{region}.png',compress_level=9)
