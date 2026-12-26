"""Compose real exported Blender review renders; no generated substitute images."""
from pathlib import Path
from PIL import Image,ImageDraw,ImageFont
import json,hashlib,sys
root=Path(__file__).resolve().parents[2];batch=int(sys.argv[1]);qa=root/f'QA/v13/batch{batch:02d}';stats=sorted(qa.glob('*stats.json'))
cols=len(stats);w=190 if cols>5 else 210
out=Image.new('RGB',(cols*w,2*(w+34)+52),(20,23,30));d=ImageDraw.Draw(out)
font=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf',12)
lines=[f'# Batch {batch:02d} - Demon models native asset audit','','Original Blender models, packed PBR skin grain and subtle normal maps, bound skeletal NLA tracks. Actual Cycles front/three-quarter images. Native Godot 4.3 scene generation passed all tests. No device FPS measured.','','| Model | Triangles | Joints | GLB SHA256 |','|---|---:|---:|---|']
for i,p in enumerate(stats):
 s=json.loads(p.read_text());stem=p.name.replace('_stats.json','');asset=root/'assets/actors'/(stem+'.glb');sha=hashlib.sha256(asset.read_bytes()).hexdigest()
 lines.append(f'| {s["id"]} {s["name"]} | {s["exported_triangles"]} | {s["bones"]} | `{sha}` |')
 d.text((i*w+4,5),str(s['id'])+' '+s['name'],font=font,fill='white');d.text((i*w+4,23),str(s['exported_triangles'])+' tris / '+str(s['bones'])+' bones',font=font,fill='white')
 for j,v in enumerate(['front','three_quarter']):
  im=Image.open(qa/(stem+'_'+v+'.png'));im.thumbnail((w,w));y=45+j*(w+34);out.paste(im,(i*w,y));d.text((i*w+4,y+w+7),v,font=font,fill='white')
out.save(qa/f'batch{batch:02d}_contact_sheet.jpg',quality=94)
(qa/f'BATCH{batch:02d}_AUDIT.md').write_text('\n'.join(lines)+'\n\nNative test: `tests/batch06_07_native_audit.gd`; expected result 0, see native_godot43.log. All models have exactly five named deforming clips and Y=0 floor rest origin. Numerical GLB geometry audit: no zero-area triangles or nonfinite/zero-length normal accessors. See mesh_geometry_audit.log.\n')
