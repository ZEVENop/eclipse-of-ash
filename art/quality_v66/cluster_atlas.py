"""Make native 512x512 branch-cluster atlas using ONLY existing licensed CC0
Poly Haven scanned twig cutouts. Real branch photographs resampled in groups.
The runtime uses the same one alpha-scissor material and existing card meshes.
"""
from PIL import Image
from scipy import ndimage as ndi
import numpy as np
from pathlib import Path
import hashlib, sys
source=Path(sys.argv[1]); output=Path(sys.argv[2])
src=Image.open(source).convert("RGBA")
assert src.size==(512,512)
def place(canvas,sprig,base,angle,height,mirror=False,brightness=1.):
    # Twig alpha is premultiplied for filtered resampling; transparent borders
    # are bled once after the completed cluster, not black-filled halos.
    a=sprig.copy()
    if mirror:a=a.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
    w=round(a.width*height/a.height)
    a=a.convert("RGBa").resize((w,height),Image.Resampling.LANCZOS).convert("RGBA")
    b=np.array(a);b[:,:,:3]=np.clip(b[:,:,:3].astype(float)*brightness,0,255).astype(np.uint8)
    a=Image.fromarray(b,"RGBA")
    # Work in a padded plane, rotate an entire photographed branch around
    # its stem endpoint; all photographed stems meet plausible junctions.
    layer=Image.new("RGBA",(512,768))
    bx,by=256,600
    layer.alpha_composite(a,(bx-w//2,by-height))
    layer=layer.convert("RGBa").rotate(angle,resample=Image.Resampling.BICUBIC,center=(bx,by)).convert("RGBA")
    canvas.alpha_composite(layer,(round(base[0]-bx),round(base[1]-by)))
atlas=Image.new("RGBA",(512,512))
for i in range(2):
    a=src.crop((i*256,0,(i+1)*256,512))
    bbox=a.getchannel("A").getbbox()
    sprig=a.crop(bbox)
    # Native cards are 2:1, so five short natural branchlets compose one
    # fuller bough. Long stem is visible; smaller leaflets appear in scale.
    c=Image.new("RGBA",(360,512))
    if i==0:
        branches=[((128,501),2,390,False,.88),((126,462),-29,223,True,.93),
                  ((130,410),28,252,False,1.02),((129,314),-24,193,False,1.08),
                  ((125,266),20,188,True,.96)]
    else:
        branches=[((128,501),0,410,False,.88),((128,449),-30,222,True,.94),
                  ((128,400),27,259,False,.99),((128,320),-25,210,False,1.06),
                  ((128,273),21,166,True,.98)]
    for b,angle,h,mirror,brightness in branches:place(c,sprig,(b[0]+52,b[1]),angle,h,mirror,brightness)
    # Fit the complete silhouette, never cut the outer leaves at UV edges.
    cropped=c.crop(c.getchannel("A").getbbox()).convert("RGBa")
    cropped.thumbnail((250,496),Image.Resampling.LANCZOS)
    cropped=cropped.convert("RGBA")
    c=Image.new("RGBA",(256,512))
    c.alpha_composite(cropped,((256-cropped.width)//2,503-cropped.height))
    # Maintain 3-pixel transparent gutters between existing atlas half UVs.
    rgba=np.array(c);rgba[:,:3,3]=0;rgba[:,-3:,3]=0;rgba[:3,:,3]=0;rgba[-3:,:,3]=0
    atlas.alpha_composite(Image.fromarray(rgba),(i*256,0))
pixels=np.array(atlas)
opaque=pixels[:,:,3]>8
_,idx=ndi.distance_transform_edt(~opaque,return_indices=True)
pixels[:,:,:3]=pixels[idx[0],idx[1],:3]
Image.fromarray(pixels).save(output,optimize=True)
print("source_sha256",hashlib.sha256(source.read_bytes()).hexdigest())
for j in range(2):
    s=np.array(src)[:,j*256:(j+1)*256,3]
    n=pixels[:,j*256:(j+1)*256,3]
    print("coverage",j,float((s>94).mean()),float((n>94).mean()))
print("new_sha256",hashlib.sha256(output.read_bytes()).hexdigest())
