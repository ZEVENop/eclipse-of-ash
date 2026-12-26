"""Style-guided angular overlapping dragon scale PBR pass. Original skinned
mesh, UVs, joints, animation, all accessors retained byte-identical. This
repaints existing 512px packed albedo/normal/vein textures, no added polygons.
Input: previous color-corrected GLBs. Output: final gameplay GLBs."""
import argparse,io,json,struct
from pathlib import Path
import numpy as np
from PIL import Image
from recolor_dragon_pbr_v15 import PALETTES
N=512
def smooth(lo,hi,a):
    t=np.clip((a-lo)/(hi-lo),0,1);return t*t*(3-2*t)
def save(a):
    f=io.BytesIO();Image.fromarray(np.uint8(np.clip(a,0,255)),mode='RGB').save(f,format='PNG',compress_level=5);return f.getvalue()
def scale_texture(name,idx):
    rng=np.random.default_rng(5317+idx)
    Y,X=np.mgrid[0:N,0:N]
    belly='belly' in name
    horn='horn' in name
    oral='mouth' in name or 'socket' in name
    # Fewer, broad, angular shield scales with a distinct bevel and a pointed
    # overlapping bottom lip. Each row is half a cell offset like roof tiles.
    cols,rows=(11,18) if belly else ((15,21) if horn else (14,18))
    if oral:cols,rows=18,22
    u=X/N*cols;v=Y/N*rows
    row=np.floor(v).astype(int);vc=v-row
    shifted=u+.5*(row%2)
    cell=np.floor(shifted).astype(int);xc=2*(shifted-cell)-1
    # Downward pointed shield: shoulders broad, lower edge narrows to wedge.
    # A thin recessed seam and broad raised, beveled plate make a shingle.
    tip=.91-.23*np.abs(xc)**1.25
    width=1.0-.18*smooth(.48,1.,vc)
    dist=np.minimum.reduce([(width-np.abs(xc))*.55,vc+.016,(tip-vc)])
    face=smooth(-.015,.11,dist)
    beveled=smooth(.015,.17,dist)
    central=(1-np.abs(xc))**1.35
    ridge=central*smooth(.06,.3,vc)*(1-smooth(.72,.98,vc))
    broad=face*(.12+.47*beveled+.35*ridge)
    lip=face*np.exp(-((dist-.065)/.047)**2)*smooth(.36,.9,vc)
    h=broad+.14*lip
    # Sparse subtle scratches and per-plate color variability avoid a
    # uniform tiled look. Wrapped cell indexing preserves seam continuity.
    tint=rng.uniform(.79,1.20,(rows,cols))
    cellshade=tint[row%rows,cell%cols]
    grain=rng.random((N,N))
    micro=.025*np.sin((xc*15+vc*4)*np.pi)+.02*(grain-.5)
    h+=face*micro
    dy,dx=np.gradient(h)
    # Genuine tangent-space normal from pronounced raised armor relief.
    # Normal is normalized per texel; moderate smooth map prevents aliasing.
    nv=np.stack([-dx*9.3,dy*9.3,np.ones_like(dx)],axis=-1)
    nv/=np.linalg.norm(nv,axis=-1,keepdims=True)
    normal=(nv*.5+.5)*255
    # Baked occluded grooves + highlights supplement actual light response.
    shade=(.25+.58*face+.31*beveled+.24*ridge+.15*lip)*cellshade
    shade*=.93+.14*grain
    if 'Ember' in name:
        target=(91,8,14) if not belly else (73,11,13)
        if horn:target=(39,14,17)
        if oral:target=(25,6,10)
    elif 'Frost' in name or 'glacial' in name.lower():
        target=(131,140,151) if not belly else (156,164,171)
        if horn:target=(142,151,163)
        if oral:target=(37,43,53)
    else:
        target=(18,20,23) if not belly else (25,26,29)
        if horn:target=(30,31,35)
        if oral:target=(15,12,13)
    rgb=np.array(target)[None,None,:]*shade[:,:,None]
    # Local hard plate edges, not white highlights over body hue.
    if 'Onyx' in name:rgb+=beveled[:,:,None]*np.array([3.,4.,5.])
    if 'Frost' in name or 'glacial' in name.lower():
        rgb+=lip[:,:,None]*np.array([8.,10.,13.])
    # Keep sparse molten seams aligned with new plate layout instead of old
    # emission geometry. Dark between scales, occasional bright junction.
    seam=1-smooth(-.02,.045,dist)
    sparks=(tint[row%rows,cell%cols]>.99)*smooth(.4,.94,vc)
    glow=np.clip(seam*sparks*(.44+.3*grain),0,1)
    ec=np.array([235,30,8] if 'Ember' in name else [106,4,11])
    em=glow[:,:,None]*ec[None,None,:]
    return rgb,normal,em
def read_img(j,b,ti):
    im=j['images'][j['textures'][ti]['source']];v=j['bufferViews'][im['bufferView']];off=v.get('byteOffset',0)
    return im['bufferView'],np.asarray(Image.open(io.BytesIO(b[off:off+v['byteLength']])).convert('RGB')).astype(float)
def run(src,dest):
    data=src.read_bytes();n=struct.unpack_from('<I',data,12)[0];j=json.loads(data[20:20+n]);blob=data[28+n:]
    repl={}
    for idx,mat in enumerate(j['materials']):
        name=mat['name'];p=mat['pbrMetallicRoughness']
        if name not in PALETTES:continue
        bv,old=read_img(j,blob,p['baseColorTexture']['index'])
        if 'normalTexture' in mat:
            rgb,norm,em=scale_texture(name,idx)
            repl[bv]=save(rgb)
            nb,_=read_img(j,blob,mat['normalTexture']['index'])
            repl[nb]=save(norm);mat['normalTexture']['scale']=.95
            # More diffuse micro-surface in Ember and tighter, less shiny
            # highlights on obsidian. Frost remains cold metallic plate.
            if 'Ember' in name:p['roughnessFactor']=.66 if 'horn' not in name else .57;p['metallicFactor']=.12
            elif 'Frost' in name or 'glacial' in name.lower():p['roughnessFactor']=.49;p['metallicFactor']=.44
            else:p['roughnessFactor']=.56;p['metallicFactor']=.28
            if 'emissiveTexture' in mat:
                eb,_=read_img(j,blob,mat['emissiveTexture']['index']);repl[eb]=save(em)
                mat['emissiveFactor']=[.85,.85,.85]
            print(src.name,name,'median',np.median(rgb,axis=(0,1)).astype(int),'normal scale .95')
        else:
            # Preserve the already authored membrane's vein patterns, deepen
            # shadows and reduce gloss. Existing Onyx red capillaries remain.
            lum=np.dot(old,[.299,.587,.114]);raw=np.clip(lum/max(np.median(lum),1),.2,1.9)
            pigment=(66,7,12) if 'Ember' in name else ((83,91,102) if 'Frost' in name else (13,15,18))
            rgb=raw[:,:,None]**1.22*np.array(pigment)[None,None,:]
            repl[bv]=save(rgb);p['roughnessFactor']=.72 if 'Frost' not in name else .63
    out=bytearray()
    for vi,v in sorted(enumerate(j['bufferViews']),key=lambda x:x[1].get('byteOffset',0)):
        old=v.get('byteOffset',0);s=v['byteLength'];payload=repl.get(vi,blob[old:old+s])
        while len(out)%4:out.append(0)
        v['byteOffset']=len(out);v['byteLength']=len(payload);out.extend(payload)
    while len(out)%4:out.append(0)
    j['buffers'][0]['byteLength']=len(out)
    js=json.dumps(j,separators=(',',':'),ensure_ascii=False).encode();js+=b' '*((-len(js))%4)
    dest.write_bytes(struct.pack('<4sII',b'glTF',2,12+8+len(js)+8+len(out))+struct.pack('<I4s',len(js),b'JSON')+js+struct.pack('<I4s',len(out),b'BIN\x00')+out)
if __name__=='__main__':
    ap=argparse.ArgumentParser();ap.add_argument('source',type=Path);ap.add_argument('destination',type=Path);o=ap.parse_args()
    for f in sorted(o.source.glob('b05_*dragon*.glb')):run(f,o.destination/f.name)
