"""Exact preserved-rig, topology budget, weapon attachment and skin audit."""
import sys,json,math,re
from pathlib import Path
import numpy as np
import hero_wanderer_polish_v22 as u
from monster_material_rework_v22 import roster,DRAGONS
from monster_batch_materials_v22 import metrics,PROTECT
def world_skin(j,b,n,pr,G):
    a=pr['attributes'];p=u.read_accessor(j,b,a['POSITION']).astype(float)
    if 'skin'not in n:return p
    s=j['skins'][n['skin']];ib=u.read_accessor(j,b,s['inverseBindMatrices']);joint=u.read_accessor(j,b,a['JOINTS_0']);w=u.read_accessor(j,b,a['WEIGHTS_0']).astype(float)
    if j['accessors'][a['WEIGHTS_0']].get('normalized'):
        w=w/(255. if j['accessors'][a['WEIGHTS_0']]['componentType']==5121 else 65535.)
    assert np.max(joint)<len(s['joints']) and np.all(np.isfinite(w)) and np.max(np.abs(w.sum(1)-1))<.018
    q=np.zeros_like(p,dtype=float)
    for k in np.unique(joint):
        mat=G[s['joints'][int(k)]]@ib[int(k)].reshape(4,4).T
        val=(mat@np.c_[p,np.ones(len(p))].T).T[:,:3]
        q+=np.sum(np.where(joint==k,w,0),axis=1)[:,None]*val
    return q
def bounds(j,b):
    G,_=u.globals_(j['nodes']);lo=np.full(3,np.inf);hi=-lo
    for n in j['nodes']:
        if 'mesh'not in n:continue
        for p in j['meshes'][n['mesh']]['primitives']:
            q=world_skin(j,b,n,p,G);assert np.all(np.isfinite(q));lo=np.minimum(lo,q.min(0));hi=np.maximum(hi,q.max(0))
            if 'indices'in p:
                ids=u.read_accessor(j,b,p['indices']).reshape(-1)
                assert np.max(ids)<len(q)
    return lo,hi
def validate(src,baseline):
    out=[]
    entries=[(n,id,rel) for n,id,rel in roster() if n not in DRAGONS]+[(51,'survival_crypt_zombie','assets/actors/survival_crypt_zombie.glb')]
    for n,id,rel in entries:
        old,ob=u.glb_read(baseline/Path(rel).name);j,b=u.glb_read(src/rel)
        assert old['animations']==j['animations'],('animation JSON changed',id)
        assert old['skins']==j['skins'],('skin JSON changed',id)
        # All original bone transforms and every animated source accessor byte
        # preserved even after compacting unreferenced image buffer views.
        ignore={'mesh','skin','children','extras'}
        for a,c in zip(old['nodes'],j['nodes']):
            assert {k:v for k,v in a.items() if k not in ignore}=={k:v for k,v in c.items() if k not in ignore},('node transform',id,a.get('name'))
        refs=set(s['input'] for a in old['animations'] for s in a['samplers'])|set(s['output'] for a in old['animations'] for s in a['samplers'])|set(s['inverseBindMatrices'] for s in old['skins'])
        for a in refs:assert np.array_equal(u.read_accessor(old,ob,a),u.read_accessor(j,b,a)),('bone/clip data',id,a)
        original=metrics(old);after=metrics(j)
        assert after[2]<16500,('triangle budget',id,after)
        assert after[1]<=max(original[1]+1,34),('draw budget',id,after)
        lo,hi=bounds(j,b);oldlo,oldhi=bounds(old,ob)
        h=max(oldhi[1]-oldlo[1],.01)
        assert abs(lo[1]-oldlo[1])<h*.12+0.04,('ground origin changed',id,lo,oldlo)
        assert .76<(hi[1]-lo[1])/h<1.18,('height changed too much',id,hi,lo,oldhi,oldlo)
        # Weapon node rigid transforms unchanged and exact world vertex positions
        # preserved for explicitly weapon named pieces. Material batching can
        # merge primitives in same node, so compare coordinate sets not order.
        names={x['name']:x for x in j['nodes'] if 'name'in x}
        weapon_count=0
        for node in old['nodes']:
            if 'mesh'not in node or re.search(r'headgear|elbow|harness|waist|socket|robe|mantle|shoulder|joint|armor|quiver',node.get('name',''),re.I) or not re.search(r'weapon|sword|blade|staff|shield|longbow|\bbow\b|crossbow stock|bolt case|arrow|axe|dagger|spear|halberd|censer|grimoire',node.get('name',''),re.I):continue
            new=names[node['name']]
            assert 'mesh'in new,('weapon node lost',id,node['name'])
            def points(src,bb,nn):
                return np.concatenate([u.read_accessor(src,bb,p['attributes']['POSITION']) for p in src['meshes'][nn['mesh']]['primitives']])
            a=points(old,ob,node);c=points(j,b,new)
            a=np.unique(np.round(a,6),axis=0);c=np.unique(np.round(c,6),axis=0)
            assert a.shape==c.shape and np.array_equal(a,c),('weapon geometry moved',id,node['name'])
            weapon_count+=1
        rec=dict(number=n,id=id,bones=sum(len(x['joints']) for x in j['skins']),clips=len(j['animations']),source_draws=original[1],draws=after[1],source_triangles=original[2],triangles=after[2],weapons_exact=weapon_count,bounds_min=lo.tolist(),bounds_max=hi.tolist())
        out.append(rec)
        print('MONSTER_VALID_PASS',n,id,'rigs',len(j['skins']),'clips',rec['clips'],'draw',original[1],'>',after[1],'tri',original[2],'>',after[2],'weapons exact',weapon_count,flush=True)
    print('MONSTER_VALID_RESULT',len(out),'zero failures')
    (src/'validated_audit_v22.json').write_text(json.dumps(out,indent=2))
if __name__=='__main__':validate(Path(sys.argv[1]),Path(sys.argv[2]))
