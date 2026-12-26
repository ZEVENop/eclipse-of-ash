"""Crops original Poly Haven texture atlas regions into game foliage cards.
No generated content; mask isolates intact leaf/twig islands from unrelated UV regions.
"""
from PIL import Image, ImageDraw, ImageFilter
import numpy as np
from pathlib import Path
from scipy import ndimage as ndi
import sys
src=Path(sys.argv[1])
out=Path(sys.argv[2]);out.mkdir(parents=True,exist_ok=True)
# Broadleaf: the center-right twig. Mask polygon coordinates measured against preview of this exact crop.
im=Image.open(src/'tree_small_02/foliage_rgba.png').crop((534,18,875,685))
# coordinate system 204x400 preview, exact relative mapping to source crop.
poly=[
 [(99,17),(127,15),(141,23),(143,46),(137,66),(118,89),(105,98),(97,90),(95,60),(99,39)],
 [(99,95),(92,110),(84,104),(70,88),(44,80),(25,85),(18,96),(23,111),(40,126),(65,133),(84,132),(95,126)],
 [(110,154),(122,126),(143,102),(162,92),(178,96),(188,109),(189,125),(181,148),(161,162),(140,168),(114,171)],
 [(104,199),(92,181),(67,169),(44,169),(28,178),(25,191),(38,211),(57,219),(79,219),(96,213)],
 [(115,245),(132,223),(155,211),(181,205),(199,211),(203,223),(194,242),(174,252),(151,258),(128,257),(114,254)],
 [(109,281),(91,269),(66,256),(43,254),(28,266),(26,280),(42,295),(61,303),(84,303),(102,295)],
 [(118,314),(131,302),(151,293),(178,293),(189,299),(188,313),(174,326),(154,333),(135,333),(114,333)],
 [(106,346),(90,336),(68,320),(47,320),(35,330),(35,342),(52,354),(74,358),(93,355),(107,354)]
]
mask=Image.new('L',im.size,0);d=ImageDraw.Draw(mask);sx=im.width/204;sy=im.height/400
for ps in poly:d.polygon([(round(x*sx),round(y*sy)) for x,y in ps],fill=255)
d.line([(round(x*sx),round(y*sy)) for x,y in [(110,399),(106,351),(110,315),(108,275),(109,235),(103,194),(105,153),(101,126),(100,95),(112,69)]],fill=255,width=15)
mask=mask.filter(ImageFilter.GaussianBlur(.8));a=np.minimum(np.array(im.getchannel('A')),np.array(mask));im.putalpha(Image.fromarray(a))
# Needle sprig: select component not unrelated UV islands. Original 1K alpha.
pine=Image.open(src/'pine_tree_01/foliage_rgba.png')
a=np.asarray(pine.getchannel('A'));lab,n=ndi.label(a>128);comp=(lab==2)
# nearest alpha edge 1 pixel; preserve antialias.
mask=ndi.binary_dilation(comp,iterations=2)
pine.putalpha(Image.fromarray(np.where(mask,a,0).astype('uint8')))
pine=pine.crop((32,39,231,459))
# Two square atlas halves, vertically correct ratio of twig. 512x512 per tile
# use 256x512 cards and exact UV half.
atlas=Image.new('RGBA',(512,512),(0,0,0,0))
for j,t in enumerate([im,pine]):
 # fit 236x488 region with edge gutter;
 t.thumbnail((236,488),Image.Resampling.LANCZOS)
 # Put stem base near bottom, centered.
 x=j*256+(256-t.width)//2;y=500-t.height
 atlas.alpha_composite(t,(x,y))
# bleed RGB into transparent pixels to prevent mip black halos
a=np.asarray(atlas).copy();opaque=a[:,:,3]>8
_,idx=ndi.distance_transform_edt(~opaque,return_indices=True)
a[:,:,:3]=a[idx[0],idx[1],:3]
atlas=Image.fromarray(a);atlas.save(out/'forest_twigs_v31.png',optimize=True)
for name,file in [('forest_bark_v31.jpg','bark_diff.jpg'),('forest_bark_normal_v31.jpg','bark_nor_gl.jpg')]:
 (out/name).write_bytes((src/'pine_tree_01'/file).read_bytes())
b=Image.new('RGBA',atlas.size,(80,80,80,255));b.alpha_composite(atlas);b.convert('RGB').save(out/'atlas-review.jpg')
print('alpha per card',[(a[:,j*256:(j+1)*256,3]>128).mean() for j in range(2)])
