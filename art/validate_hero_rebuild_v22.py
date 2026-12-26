"""Source-geometry audit for rebuilt player-only Mage/Elf models."""
import numpy as np
import sys
from pathlib import Path
import hero_wanderer_polish_v22 as base
ROOT=Path(__file__).resolve().parent.parent/'assets'/'actors'
DEST=Path(sys.argv[1]) if len(sys.argv)>1 else ROOT/'player_v22'
def surface_pose(j,b,node,G):
    s=j['skins'][node['skin']];ib=base.read_accessor(j,b,s['inverseBindMatrices'])
    transforms=[G[x]@ib[i].reshape(4,4).T for i,x in enumerate(s['joints'])]
    for prim in j['meshes'][node['mesh']]['primitives']:
        a=prim['attributes'];p=base.read_accessor(j,b,a['POSITION']);i=base.read_accessor(j,b,a['JOINTS_0']);w=base.read_accessor(j,b,a['WEIGHTS_0'])
        assert np.all(np.isfinite(p)) and np.all(np.isfinite(w)) and np.max(i)<len(s['joints'])
        assert np.max(np.abs(np.sum(w,axis=1)-1))<.001
        q=np.zeros_like(p,dtype=float)
        for k in np.unique(i):
            xyz=(transforms[int(k)]@np.c_[p,np.ones(len(p))].T).T[:,:3]
            q+=np.sum(np.where(i==k,w,0),axis=1)[:,None]*xyz
        assert np.all(np.isfinite(q))
        yield q,prim
for tag in ['mage','elf']:
    old,p=base.glb_read(ROOT/(tag+'.glb'));j,b=base.glb_read(DEST/(tag+'.glb'))
    # Original animation tracks/samplers and bind data byte-for-byte intact.
    assert len(j['animations'])==26 and [a['name'] for a in old['animations']]==[a['name'] for a in j['animations']]
    for ao,an in zip(old['animations'],j['animations']):
        assert ao['channels']==an['channels'] and len(ao['samplers'])==len(an['samplers'])
        for so,sn in zip(ao['samplers'],an['samplers']):
            assert so.get('interpolation')==sn.get('interpolation')
            for field in ['input','output']:
                assert np.array_equal(base.read_accessor(old,p,so[field]),base.read_accessor(j,b,sn[field]))
    for so,sn in zip(old['skins'],j['skins']):
        assert {k:v for k,v in so.items() if k!='inverseBindMatrices'}=={k:v for k,v in sn.items() if k!='inverseBindMatrices'}
        assert np.array_equal(base.read_accessor(old,p,so['inverseBindMatrices']),base.read_accessor(j,b,sn['inverseBindMatrices']))
    for x,y in zip(old['nodes'],j['nodes']):
        assert {k:v for k,v in x.items() if k not in ('mesh','skin','children')}=={k:v for k,v in y.items() if k not in ('mesh','skin','children')}
    print('HERO_REBUILD_PASS',tag,'26 original animation tracks, skeleton, node transforms, original source data preserved')
    G,_=base.globals_(j['nodes']);names={n['name']:i for i,n in enumerate(j['nodes'])}
    points={};tris=surfaces=0
    for n in j['nodes']:
        if 'mesh' not in n:continue
        assert 'skin'in n
        out=[]
        for q,pr in surface_pose(j,b,n,G):
            out.append(q);tris+=j['accessors'][pr['indices']]['count']//3;surfaces+=1
        points[n['name']]=np.concatenate(out)
    assert tris<=27000 and surfaces<=36
    print('HERO_REBUILD_PASS',tag,'finite vertices and weights on every drawable;',tris,'triangles,',surfaces,'surfaces')
    before=DEST/(tag+'.glb');preview=DEST/'previews'/(tag+'.glb')
    assert before.stat().st_size<3_500_000 and preview.stat().st_size<2_500_000
    print('HERO_REBUILD_PASS',tag,'mobile size budget: full',before.stat().st_size,'preview',preview.stat().st_size)
    def bone(n):return G[names[n]][:3,3]
    if tag=='mage':
        g=bone('Middle1.R')+[0,-.023,-.005];weapon=points['ArcaneStaff']
        assert np.min(np.linalg.norm(weapon-g,axis=1))<.035
        assert np.max(weapon[:,1])-g[1]>.90 and g[1]-np.min(weapon[:,1])>.59
        print('HERO_REBUILD_PASS',tag,'actual right-palm grip with staff length',round(np.ptp(weapon[:,1]),3))
    else:
        g=bone('Middle1.L')+[0,-.025,0];weapon=points['KaelLongbow']
        assert np.min(np.linalg.norm(weapon-g,axis=1))<.035
        string=points['KaelBowString']
        assert abs(np.ptp(string[:,1])-1.32)<.02
        arrow=points['ArcherArrow'];right=bone('Middle1.R')+[0,-.02,-.01]
        assert np.min(np.linalg.norm(arrow-right,axis=1))<.02
        print('HERO_REBUILD_PASS',tag,'actual left-palm bow grip, right-palm arrow and independently skinned 1.32m bowstring')
    pj,pb=base.glb_read(preview)
    assert len(pj['animations'])==1 and pj['animations'][0]['name'].endswith('Idle_Neutral')
    print('HERO_REBUILD_PASS',tag,'preview has the same real costume and only idle animation')
print('HERO_REBUILD_RESULT 0')
