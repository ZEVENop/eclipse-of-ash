"""Repair demonstrably invalid original black material bakes.
Original intended species palette taken from the local authored CFG sources;
new original texture/valid tangent normal generated from deterministic fields.
"""
import sys,json,hashlib,io,re
from pathlib import Path
import numpy as np
from PIL import Image
import hero_wanderer_polish_v22 as u
from monster_material_rework_v22 import roster,detail,normal_png,crack,noise,lin,srgb,encode,image_data,compact,classify
ROOT=Path(__file__).resolve().parent.parent
ORIGINAL_SKIN={
 'abyssal_demon_grunt':'#424048','ash_imp':'#55434a','hellhound':'#403942','blood_fiend':'#5e242b','obsidian_gargoyle':'#494650','shadow_stalker':'#403b50',
 'abyssal_knight':'#36343c','brimstone_brute':'#4c3937','hellfire_warlock':'#5c3739','soul_reaper':'#887e70','crimson_banshee':'#99737a',
 'void_eye_beholder':'#513449','cerberus':'#473638','magma_colossus':'#4b3631','fallen_archangel':'#6e6878','demon_king':'#49353e'
}
def black(im):
    if im is None:return False
    p=np.array(im.convert('RGB'))
    return p.max()<=1
def palette(h):return lin(np.array([int(h[x:x+2],16)/255. for x in [1,3,5]]))
def repair(p,id):
    j,b=u.glb_read(p); count=0;normal=0;processed=set()
    for m in j['materials']:
        pbr=m.get('pbrMetallicRoughness',{});ref=pbr.get('baseColorTexture')
        role=classify(m.get('name',''))
        if m.get('name','').lower().startswith('living ') and 'hide' in m.get('name','').lower():role='stone' if id in ('magma_colossus','brimstone_brute','obsidian_gargoyle') else 'skin'
        if ref and role!='accent':
            tx=j['textures'][ref['index']];ix=tx.get('source');im=image_data(j,b,ix)
            if black(im):
                # Source textures were 128x128 opaque black pixels, never
                # valid skin. Use original artist palette and physically
                # varying colored dermis / weathered mineral relief.
                n=256;name=m.get('name','unknown');h,tint=detail(id+'/'+name+'/fixedvalid',role,n)
                rng=np.random.default_rng(int(hashlib.sha256(id.encode()).hexdigest()[:8],16))
                y,x=np.mgrid[0:n,0:n]/n
                blotch=noise(rng,n,6)*.35+noise(rng,n,15)*.15
                c=palette(ORIGINAL_SKIN[id])
                if 'horn' in name.lower():c=palette('#66535a')
                elif 'plate' in name.lower() or 'armor' in name.lower():c=palette('#302b36')
                elif 'chitin' in name.lower():c=palette('#3a3239')
                # Original absolute color, not multiplication against zero.
                fac=1.03+.77*h+.46*blotch
                if role in ('stone','skin','leather'):
                    fiss=crack(rng,n,12)
                    fac-=.15*fiss
                color=c[None,None,:]*np.clip(fac,.58,1.50)[:,:,None]
                color=color*np.stack([1+tint*2.5,1-tint*.5,1-tint*1.8],axis=2)
                rgba=np.uint8(np.clip(srgb(np.clip(color,0,1))*255,0,255))
                data=encode(Image.fromarray(rgba,'RGB'))
                j['images'][ix]['bufferView']=u.view(j,b,data);j['images'][ix]['mimeType']='image/png'
                pbr['baseColorFactor']=[1,1,1,pbr.get('baseColorFactor',[1,1,1,1])[-1]]
                pbr['metallicFactor']=.08 if role=='skin' else pbr.get('metallicFactor',.1)
                pbr['roughnessFactor']=max(.64,pbr.get('roughnessFactor',.65)) if role=='skin' else pbr.get('roughnessFactor',.65)
                count+=1
        ref=m.get('normalTexture')
        if ref:
            tx=j['textures'][ref['index']];ix=tx.get('source')
            if ix in processed:continue
            im=image_data(j,b,ix)
            if black(im):
                h,_=detail(id+'/valid normal','stone' if id in ['magma_colossus','brimstone_brute','obsidian_gargoyle'] else 'skin',256)
                j['images'][ix]['bufferView']=u.view(j,b,normal_png(h,.60));j['images'][ix]['mimeType']='image/png'
                processed.add(ix);normal+=1
    for m in j['materials']:
        if m.get('normalTexture') and j['textures'][m['normalTexture']['index']].get('source') in processed:
            m['normalTexture']['scale']=max(float(m['normalTexture'].get('scale',.25)),.30)
    b=compact(j,b);u.glb_write(p,j,b)
    return count,normal
if __name__=='__main__':
    dest=Path(sys.argv[1]);report=[]
    for n,id,rel in roster():
        if id not in ORIGINAL_SKIN:continue
        p=dest/rel;a,b=repair(p,id);report.append({'number':n,'id':id,'repaired_black_albedo':a,'repaired_black_normal':b});print('REPAIR_BAKE',id,'albedo',a,'normal',b)
    (dest/'repaired_bakes_v22.json').write_text(json.dumps(report,indent=2))
