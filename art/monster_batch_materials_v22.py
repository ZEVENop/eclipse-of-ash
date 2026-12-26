"""Batch only same-material, same-schema, same-skin primitive geometry.
Cross-node merge restricted to sibling leaf meshes with identical transforms,
not animated nodes, and not named weapons/mouth/eyes/functional attachments.
No vertex transform or triangle count changes; original skeleton/clip data intact.
"""
from pathlib import Path
import sys,re,json,collections,copy
import numpy as np
import hero_wanderer_polish_v22 as u
from monster_material_rework_v22 import roster,compact,DRAGONS
PROTECT=re.compile(r'weapon|sword|blade|staff|shield|\bbow\b|longbow|crossbow stock|bolt case|arrow|axe|dagger|spear|halberd|censer|grimoire|mouth|jaw|eye|iris|socket|broom|horn|fang|tusk',re.I)
def schema(j,p):
    a=p['attributes']
    return (p.get('material',-1),p.get('mode',4),tuple((k,j['accessors'][i]['type'],j['accessors'][i]['componentType'],bool(j['accessors'][i].get('normalized'))) for k,i in sorted(a.items())))
def can(p):return 'indices'in p and not p.get('targets') and p.get('mode',4)==4 and not p.get('extensions')
def merge(j,b,prims):
    groups=collections.defaultdict(list);separate=[]
    for p in prims:
        if can(p):groups[schema(j,p)].append(p)
        else:separate.append(p)
    out=separate
    for key,ps in groups.items():
        if len(ps)==1:out.append(ps[0]);continue
        aa={key:[] for key in ps[0]['attributes']};ii=[];off=0
        for p in ps:
            a=p['attributes']
            for k in aa:aa[k].append(u.read_accessor(j,b,a[k]))
            indices=u.read_accessor(j,b,p['indices']).reshape(-1).astype(np.uint32)
            ii.append(indices+off);off+=len(aa['POSITION'][-1])
        attrs={}
        for k,vals in aa.items():
            orig=j['accessors'][ps[0]['attributes'][k]]
            ix=u.acc(j,b,np.concatenate(vals,axis=0),orig['type'],orig['componentType'],34962)
            if orig.get('normalized'):j['accessors'][ix]['normalized']=True
            attrs[k]=ix
        q={'attributes':attrs,'indices':u.acc(j,b,np.concatenate(ii),'SCALAR',5123 if off<65536 else 5125,34963),'material':ps[0]['material'],'mode':4}
        out.append(q)
    return out
def metrics(j):
    surf=tri=meshes=0
    for n in j['nodes']:
        if 'mesh'not in n:continue
        meshes+=1
        for p in j['meshes'][n['mesh']]['primitives']:
            surf+=1;tri+=j['accessors'][p['indices']]['count']//3 if 'indices'in p else j['accessors'][p['attributes']['POSITION']]['count']//3
    return meshes,surf,tri
def batch(j,b):
    # First combine repeated same-material primitives inside each mesh.
    for m in j['meshes']:m['primitives']=merge(j,b,m['primitives'])
    parent={k:i for i,n in enumerate(j['nodes']) for k in n.get('children',[])}
    animated={ch['target'].get('node') for a in j.get('animations',[]) for ch in a['channels']}
    groups=collections.defaultdict(list)
    for i,n in enumerate(j['nodes']):
        if 'mesh'not in n or 'skin'not in n or i in animated or n.get('children') or PROTECT.search(n.get('name','')):continue
        m=j['meshes'][n['mesh']]
        if any(not can(p) for p in m['primitives']):continue
        # Transparent blob layers must keep separate depth-sort instances.
        if any(j['materials'][p['material']].get('alphaMode')=='BLEND' for p in m['primitives']):continue
        key=(n['skin'],parent.get(i,-1),json.dumps({x:n.get(x) for x in ('matrix','translation','rotation','scale')},sort_keys=True))
        groups[key].append(i)
    for key,ids in groups.items():
        if len(ids)<2:continue
        ps=[p for i in ids for p in j['meshes'][j['nodes'][i]['mesh']]['primitives']]
        combined=merge(j,b,ps)
        if len(combined)>=len(ps):continue
        # Preserve node names/transforms as clean empty sockets; rendered
        # geometry lives in the first sibling, with unchanged skin binding.
        first=j['nodes'][ids[0]]
        j['meshes'].append({'name':first.get('name','V22')+' batched static rig skin','primitives':combined})
        first['mesh']=len(j['meshes'])-1
        first.setdefault('extras',{})['V22BatchedSiblingNodes']=[j['nodes'][i].get('name','') for i in ids[1:]]
        for i in ids[1:]:
            j['nodes'][i].pop('mesh',None);j['nodes'][i].pop('skin',None)
    return j,b
def run(src,dest,baseline):
    report=[]
    entries=[(n,id,rel) for n,id,rel in roster() if n not in DRAGONS]+[(51,'survival_crypt_zombie','assets/actors/survival_crypt_zombie.glb')]
    for num,id,rel in entries:
        p=src/rel
        if not p.exists():continue
        j,b=u.glb_read(p);before=metrics(j)
        old,ob=u.glb_read(baseline/Path(rel).name);original=metrics(old)
        j,b=batch(j,b);after=metrics(j)
        assert before[2]==after[2],(id,before,after)
        assert after[1]<=before[1]
        out=dest/rel;out.parent.mkdir(parents=True,exist_ok=True)
        b=compact(j,b);u.glb_write(out,j,b)
        report.append({'number':num,'id':id,'source_meshes':original[0],'source_surfaces':original[1],'source_triangles':original[2],'candidate_meshes':before[0],'candidate_surfaces':before[1],'candidate_triangles':before[2],'final_meshes':after[0],'final_surfaces':after[1],'final_triangles':after[2],'bytes':out.stat().st_size})
        print('MONSTER_BATCH',num,id,'surfaces',original[1],'>',before[1],'>',after[1],'tri',original[2],'>',after[2],flush=True)
    (dest/'batch_audit_v22.json').write_text(json.dumps(report,indent=2))
if __name__=='__main__':run(Path(sys.argv[1]),Path(sys.argv[2]),Path(sys.argv[3]))
