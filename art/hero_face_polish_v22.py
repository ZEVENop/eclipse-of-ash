"""Final visual head polish for Mage and Elf. Authentic adult anatomy source:
Blender Studio Human Base Meshes v1.4.1 CC0, local extracted subset; see
art/story_npc_v22/LICENSE.md. New original colors, brow, hair, elf ear sculpt.
No Dark Souls assets/copies; existing game body, costume, grip and rig unchanged.
"""
from pathlib import Path
import sys,copy,math,gzip,json
import numpy as np
ROOT=Path(__file__).resolve().parent.parent
sys.path.insert(0,str(ROOT/'art'/'story_npc_v22'))
import build_story_npcs as npc
from hero_classes_rebuild_v22 import rebuild,Builder,rings
from hero_preview_pack import prune
from monster_batch_materials_v22 import merge
from monster_material_rework_v22 import detail,normal_png
import hero_wanderer_polish_v22 as base
ORIGINAL_MALE=json.loads(gzip.decompress((ROOT/'art'/'hero_male_head_mobile_v22.json.gz').read_bytes()))
ROLES={
 'mage_hero':dict(sex='male',skin=(.30,.215,.161),hair=(.24,.225,.21),iris=(.095,.115,.12),face=(.98,1.02,.98),cap='hero'),
 'elf_hero':dict(sex='male',skin=(.32,.232,.168),hair=(.035,.024,.017),iris=(.09,.17,.115),face=(.96,1.03,1.00),cap='hero'),
}
def elf_ear_sculpt():
    src=copy.deepcopy(ORIGINAL_MALE);head=next(iter(src.values()))
    raw=np.array(head['v'],float)
    x=raw[:,0]-1.4627;y=raw[:,1]+.062;z=raw[:,2]-.632
    # Native anatomical ears are carefully tapered and raised, not
    # disconnected cartoon triangles. Affect outer auricle only.
    a=np.clip((np.abs(x)-.065)/.022,0,1);a=a*a*(3-2*a)
    a*=np.exp(-((z-.142)/.036)**2)
    a*=np.exp(-((y-.026)/.030)**2)
    raw[:,0]+=np.sign(x)*.047*a
    raw[:,2]+=.035*a
    raw[:,1]+=.006*a
    head['v']=raw.tolist()
    return src
def face_polish(tag,j,b):
    role=tag+'_hero';npc.ROLES[role]=ROLES[role]
    npc.HEADS['male']=elf_ear_sculpt() if tag=='elf' else copy.deepcopy(ORIGINAL_MALE)
    h,end,height=npc.add_head(j,b,role)
    portrait=next(n for n in reversed(j['nodes']) if n['name']=='StoryNPC_AdultPortrait')
    portrait['name']='V22AdultHeroPortrait'
    mesh=j['meshes'][portrait['mesh']];mesh['name']='V22AdultHeroPortrait'
    # Hero facial material has its own subtle, genuine original normal map.
    # Keep sclera naturally subdued instead of stark white on mobile lighting.
    skin_mat=next(m for m in j['materials'] if m['name']==role+' weathered natural skin')
    hmap,_=detail(role+'/fine natural skin pores','skin',128)
    skin_mat['normalTexture']={'index':base.tex(j,b,normal_png(hmap,.14),role+'_fine_skin_normal'),'scale':.16}
    sclera=next(m for m in j['materials'] if m['name']==role+' warm sclera')
    sclera['pbrMetallicRoughness']['baseColorFactor']=[.76,.80,.82,1]
    if tag=='elf':
        # NPC scalp cap generator may otherwise accidentally color the
        # enlarged pointed upper auricle as hair. Keep ear skin exposed.
        G,_=base.globals_(j['nodes']);names={n['name']:i for i,n in enumerate(j['nodes'])}
        sk=j['skins'][0];joint=sk['joints'].index(names['Head'])
        im=base.read_accessor(j,b,sk['inverseBindMatrices'])[joint].reshape(4,4).T
        trans=G[names['Head']]@im
        for pr in mesh['primitives']:
            if j['materials'][pr['material']]['name']!=role+' hair fiber':continue
            a=pr['attributes'];pos=base.read_accessor(j,b,a['POSITION'])
            q=(trans@np.c_[pos,np.ones(len(pos))].T).T[:,:3]
            f=base.read_accessor(j,b,pr['indices']).reshape(-1,3).astype(int)
            # Only face-adjacent side hair from the original scalp crop;
            # keep eyebrows and crown/back hair.
            d=q[f].mean(1)-h
            ear=(np.abs(d[:,0])>.081*height)&(d[:,1]>.060*height)&(d[:,1]<.225*height)&(d[:,2]>-.016*height)&(d[:,2]<.078*height)
            if np.any(ear):pr['indices']=base.acc(j,b,f[~ear].ravel(),'SCALAR',5125,34963)

    # Unify actual hand material and face flesh so hands aren't mismatched.
    ma=next(i for i,m in enumerate(j['materials']) if m['name']==role+' weathered natural skin')
    for n in j['nodes']:
        if n['name']=='Medieval_Body' and 'mesh'in n:
            for p in j['meshes'][n['mesh']]['primitives']:
                if j['materials'][p['material']]['name']==tag+'_skin':p['material']=ma
        if tag=='elf' and n['name']=='V22RangerHood' and 'mesh'in n:
            # The authentic ear sculpt supersedes the preliminary pointed
            # triangle ear pieces. Retain folded hood and headband.
            j['meshes'][n['mesh']]['primitives']=[p for p in j['meshes'][n['mesh']]['primitives'] if j['materials'][p['material']]['name'] not in (tag+'_skin','V22_elf_leather','V22_elf_metal')]
    if tag=='elf':
        # Original short layered temple locks, real attachment to Head.
        # Do not hide the tapered adult ears or cover facial landmarks.
        B=Builder(j,b);hair=next(i for i,m in enumerate(j['materials']) if m['name']==role+' hair fiber')
        for side in [-1,1]:
            for k in range(2):
                x=side*(.058+.006*k)*height
                pts=[h+[x,.228*height,-.030*height],h+[x*1.15,.183*height,-.056*height],h+[x*1.13,.132*height,-.055*height],h+[x*.93,(.066+.012*k)*height,-.036*height]]
                r=(.007-.001*k)*height
                rings(B,pts,[(r*.75,r*.68),(r,r*.68),(r*.86,r*.55),(r*.25,r*.25)],hair,'Head',14,fold=.025)
        B.flush('V22ElfTempleHair')
    # Combine duplicate eye/iris/brow primitives under same material/format.
    mesh['primitives']=merge(j,b,mesh['primitives'])
    return j,b
def compact_full_hero(j,b):
    # Keep all combat clips but remove obsolete hidden stock head, stock
    # weapons and orphan image buffers to meet mobile source size budget.
    used=sorted({n['mesh'] for n in j['nodes'] if 'mesh' in n});mp={k:i for i,k in enumerate(used)}
    j['meshes']=[j['meshes'][k] for k in used]
    for n in j['nodes']:
        if 'mesh' in n:n['mesh']=mp[n['mesh']]
    prims=[p for m in j['meshes'] for p in m['primitives']]
    used=sorted({p['material'] for p in prims});mp={k:i for i,k in enumerate(used)}
    j['materials']=[j['materials'][k] for k in used]
    for p in prims:p['material']=mp[p['material']]
    texrefs=[]
    for m in j['materials']:
        for block in [m,m.get('pbrMetallicRoughness',{})]:
            for k,v in block.items():
                if k.endswith('Texture') and isinstance(v,dict) and 'index' in v:texrefs.append(v)
    used=sorted({a['index'] for a in texrefs});mp={k:i for i,k in enumerate(used)}
    j['textures']=[j['textures'][k] for k in used]
    for a in texrefs:a['index']=mp[a['index']]
    used=sorted({t['source'] for t in j['textures']});mp={k:i for i,k in enumerate(used)}
    j['images']=[j['images'][k] for k in used]
    for t in j['textures']:t['source']=mp[t['source']]
    refs=[]
    for p in prims:
        refs.extend((p['attributes'],k) for k in p['attributes'])
        for morph in p.get('targets',[]):refs.extend((morph,k) for k in morph)
        if 'indices' in p:refs.append((p,'indices'))
    for sk in j['skins']:
        if 'inverseBindMatrices' in sk:refs.append((sk,'inverseBindMatrices'))
    for a in j['animations']:
        for sm in a['samplers']:refs.extend([(sm,'input'),(sm,'output')])
    used=sorted({o[k] for o,k in refs});mp={k:i for i,k in enumerate(used)}
    j['accessors']=[j['accessors'][k] for k in used]
    for o,k in refs:o[k]=mp[o[k]]
    views=[a for a in j['accessors']+j['images'] if 'bufferView' in a]
    used=sorted({a['bufferView'] for a in views});mp={k:i for i,k in enumerate(used)}
    dst=bytearray();vv=[]
    for i in used:
        v=j['bufferViews'][i].copy();start=v.get('byteOffset',0);ln=v['byteLength']
        base.align(dst);v['byteOffset']=len(dst);dst.extend(b[start:start+ln]);vv.append(v)
    for v in views:v['bufferView']=mp[v['bufferView']]
    j['bufferViews']=vv
    return j,dst

if __name__=='__main__':
    dest=Path(sys.argv[1]) if len(sys.argv)>1 else ROOT/'assets'/'actors'/'player_v22'
    dest.mkdir(parents=True,exist_ok=True);(dest/'previews').mkdir(exist_ok=True)
    for tag in ['mage','elf']:
        j,b=rebuild(tag);j,b=face_polish(tag,j,b);j,b=compact_full_hero(j,b)
        base.glb_write(dest/(tag+'.glb'),j,b)
        prune(dest/(tag+'.glb'),dest/'previews'/(tag+'.glb'))
        print('ADULT_FACE',tag,len(j['animations']),'original clips',flush=True)
