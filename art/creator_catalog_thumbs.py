"""Downsample exact in-project authored-monster QA renders, no runtime 3D preview cost."""
from pathlib import Path
import json,re
from PIL import Image,ImageOps
root=Path(__file__).resolve().parents[1]
text=(root/'world/monster_roster_v13.gd').read_text()
mapping=json.loads(re.search(r'const AUTHORED_MODELS:Dictionary=(\{[^\n]+\})',text).group(1))
names=list((root/'QA').rglob('*.png'))
out=root/'ui/creator_thumbs';out.mkdir(exist_ok=True)
manifest={}
for id,path in mapping.items():
 stem=Path(path).stem
 images=[n for n in names if stem in n.name and ('front' in n.name or 'three' in n.name)]
 if images:
  images.sort(key=lambda n: ('three' not in n.name, str(n)))
 else:
  images=[n for n in names if n.name in (id+'.png',stem+'.png') or stem in n.name]
  images.sort(key=lambda n: ('pilot_integration' not in str(n), str(n)))
 if not images:raise RuntimeError(f'No matching render {id}')
 p=images[0];im=Image.open(p).convert('RGB')
 if 'pilot_integration' in str(p):
  w,h=im.size;im=im.crop((int(w*.25),int(h*.09),int(w*.75),int(h*.94)))
 im.thumbnail((112,112),Image.Resampling.LANCZOS)
 frame=Image.new('RGB',(112,112),(22,27,36))
 frame.paste(im,((112-im.width)//2,(112-im.height)//2))
 frame.save(out/(id+'.png'),optimize=True)
 manifest[id]=str(p.relative_to(root))
assert len(manifest)==50
print('Created',len(manifest),'exact-model catalog thumbnails')
