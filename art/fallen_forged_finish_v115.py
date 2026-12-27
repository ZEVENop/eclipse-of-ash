"""Deterministic derivative maps from the existing original/CC0 Fallen Knight assets.
No new geometry, no copied reference art. Roughness-only maps are smaller
512px greyscale derivatives; original separate metallic/normal maps stay intact.
"""
from pathlib import Path
from PIL import Image
import numpy as np
root=Path(__file__).resolve().parents[1]/'assets/actors/player_v22'
sources={
    'plate':('fallen_knight_Fallen_meadow_CC0_ORM.jpg',.68),
    'tempered':('fallen_knight_Fallen_meadow_ambientCG_Metal046A_ORM.png',.62),
    'steel':('fallen_knight_Knight steel RoughnessMetal.png',.50),
    'edge':('fallen_knight_Knight edge RoughnessMetal.png',.38),
    'trim':('fallen_knight_Knight trim RoughnessMetal.png',.38),
}
for key,(name,lo) in sources.items():
    image=Image.open(root/name).convert('RGB').getchannel('G')
    image=image.resize((512,512),Image.Resampling.LANCZOS)
    original=np.asarray(image,dtype=np.float32)/255.
    remapped=np.rint((lo+(1.-lo)*original)*255).astype(np.uint8)
    Image.fromarray(remapped,'L').save(root/f'fallen_forged_{key}_rough.png',optimize=True)
# Re-dye only the existing original authored ash weave. No external image.
image=Image.open(root/'fallen_ash_wool.png').convert('RGB')
a=np.asarray(image,dtype=np.float32)/255.
luminance=.2126*a[:,:,0]+.7152*a[:,:,1]+.0722*a[:,:,2]
v=luminance/float(np.median(luminance))
rgb=np.stack([np.clip(.225*v,0,.39),np.clip(.105*v,0,.20),np.clip(.095*v,0,.19)],axis=-1)
Image.fromarray(np.rint(rgb*255).astype(np.uint8)).save(root/'fallen_forged_oxblood.png',optimize=True)
