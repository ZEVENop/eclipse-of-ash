"""Update original authored dragon GLB palettes, leaving all geometry,
skeletons, animations, UVs, normals, emissive detail and normal maps intact.
Use original pre-color GLBs as input; outputs are self-contained GLBs."""
from pathlib import Path
from PIL import Image
import numpy as np, struct, json, io, argparse
# Original pixels carry painted/scale texture lightness. Re-map luminance to a
# defined sRGB color with enough variation to keep scale seams and surface grain.
PALETTES = {
 "Ember scorched obsidian horn": ((48,12,17), .17,.47),
 "Ember magma throat belly": ((118,18,24), .18,.58),
 "Ember carbon red lava scales": ((152,15,24), .19,.54),
 "Ember burnt oxblood wing leather": ((108,10,19), .04,.59),
 "Ember black oral socket": ((31,6,11), .02,.71),
 "Ancient glacial ivory horns": ((160,170,178), .43,.43),
 "Frost pale plated underbelly": ((190,195,199), .57,.40),
 "Frost glacier slate scales": ((165,173,181), .60,.37),
 "Frost icy blue dark leather": ((110,117,123), .30,.50),
 "Frost deep jaw socket": ((40,45,51), .10,.65),
 "Onyx soot steel horns": ((27,27,30), .36,.40),
 "Onyx crimson obsidian plated belly": ((26,25,28), .31,.45),
 "Onyx pitch black crimson scale veins": ((15,16,19), .36,.42),
 "Onyx deep blood-black wing leather": ((13,14,16), .09,.58),
 "Onyx deep mouth": ((13,9,11), .04,.70),
}
def recolor(src,dest):
    data=src.read_bytes()
    jlen=struct.unpack_from('<I',data,12)[0]
    j=json.loads(data[20:20+jlen]); blob=data[28+jlen:]
    replacements={}
    for mat in j['materials']:
        name=mat['name']
        if name not in PALETTES: continue
        target,metal,rough=PALETTES[name]
        pbr=mat['pbrMetallicRoughness'];pbr['metallicFactor']=metal;pbr['roughnessFactor']=rough
        idx=pbr['baseColorTexture']['index']; im=j['images'][j['textures'][idx]['source']]; vi=im['bufferView']
        v=j['bufferViews'][vi]; a=np.asarray(Image.open(io.BytesIO(blob[v.get('byteOffset',0):v.get('byteOffset',0)+v['byteLength']])).convert('RGB')).astype(float)
        # Use original strongest lightness channel, not hue, preserving
        # painted scale/shadow variations. Slight contrast for readable detail.
        lum=np.dot(a,[.299,.587,.114]); med=np.median(lum)
        ratio=np.clip(lum/max(1,med),.22,1.8)**.92
        arr=np.uint8(np.clip(ratio[:,:,None]*np.array(target)[None,None,:],0,255))
        enc=io.BytesIO();Image.fromarray(arr).save(enc,format='PNG',optimize=True);replacements[vi]=enc.getvalue()
        print(src.name,name,'median',np.median(arr,axis=(0,1)).astype(int).tolist())
    # Repack all existing buffer views using original order, keeping their
    # exact bytes except base-color PNG views. No accessor index/mesh change.
    out=bytearray()
    for vi,v in sorted(enumerate(j['bufferViews']),key=lambda kv:kv[1].get('byteOffset',0)):
        old=v.get('byteOffset',0); size=v['byteLength']
        payload=replacements.get(vi,blob[old:old+size])
        while len(out)%4:out.append(0)
        v['byteOffset']=len(out);v['byteLength']=len(payload);out.extend(payload)
    while len(out)%4:out.append(0)
    j['buffers'][0]['byteLength']=len(out)
    # Onyx's dorsal obsidian spines are neutral charcoal with red embers;
    # no purple body tint or major emission boost.
    for mat in j['materials']:
        if mat['name']=="Onyx obsidian crimson sharp spines":mat['pbrMetallicRoughness']['baseColorFactor']=[.025,.027,.031,1]
        if mat['name']=="Ember blackened amber scale spines":mat['pbrMetallicRoughness']['baseColorFactor']=[.25,.035,.025,1]
        if mat['name']=="Glacier crystal ice spines":mat['pbrMetallicRoughness']['baseColorFactor']=[.37,.57,.67,1]
    js=json.dumps(j,separators=(',',':'),ensure_ascii=False).encode();js+=b' '*((-len(js))%4)
    dest.write_bytes(struct.pack('<4sII',b'glTF',2,12+8+len(js)+8+len(out))+struct.pack('<I4s',len(js),b'JSON')+js+struct.pack('<I4s',len(out),b'BIN\x00')+out)

if __name__=='__main__':
    ap=argparse.ArgumentParser();ap.add_argument('source',type=Path);ap.add_argument('destination',type=Path);o=ap.parse_args()
    for src in sorted(o.source.glob('b05_*dragon*.glb')):recolor(src,o.destination/src.name)
