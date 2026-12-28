"""Keep interior scans from the existing CC0 cobble map and original woven
tavern runner. No external images, original floor/trim geometry and UVs intact."""
from pathlib import Path
from PIL import Image,ImageEnhance,ImageOps
import numpy as np
root=Path(__file__).resolve().parents[2];out=root/'assets/world/keep_materials_v150';out.mkdir(exist_ok=True)
im=Image.open(root/'assets/pbr/cobblestone_floor_04_diff.jpg').convert('RGB')
# Indoor stone has a very restrained neutral warmth, not green weeds.
im=ImageEnhance.Color(im).enhance(.10)
im=ImageEnhance.Brightness(im).enhance(.91)
im.save(out/'keep_floor_neutral.jpg',quality=92,subsampling=0)
r=Image.open(root/'assets/world/tavern_woven_runner_v109.jpg').convert('RGB')
patch=r.crop((75,368,203,496))
# Mirror edge continuity, a real woven microtexture without borrowing the
# runner's decorative motif or gold frame. Castle's original gold trim stays.
tile=Image.new('RGB',(256,256));tile.paste(patch,(0,0));tile.paste(ImageOps.mirror(patch),(128,0))
tile.paste(ImageOps.flip(patch),(0,128));tile.paste(ImageOps.flip(ImageOps.mirror(patch)),(128,128))
tile=ImageEnhance.Color(tile).enhance(1.1)
tile.save(out/'keep_woven_rug.jpg',quality=92,subsampling=0)
