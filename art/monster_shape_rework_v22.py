"""Rig-preserving silhouette first pass after material review.
No new clips or bone transforms. Improves obviously oversized goblin/skull heads,
softens low-poly organic anatomy with curved subdivision, and keeps metal/weapon
and articulated armor geometry exact. Candidate-only until render review.
"""
import math,sys,json,collections,re,copy
from pathlib import Path
import numpy as np
import hero_wanderer_polish_v22 as u
from monster_material_rework_v22 import roster,classify,compact,DRAGONS
GOBLINS={4,5,10,11,12,13}
SKULLS={14,15,17,18}
ARCANE={25,26,27}
SLIMES={1,2,3,7,8,9}
ORGANIC={4,5,10,11,12,13,14,15,16,17,18,19,20,21,23,24,25,26,27,32,33,34,35,36,37,38,39,40,41,42,43}
def unit(v):
    return v/np.maximum(np.linalg.norm(v,axis=-1,keepdims=True),1e-10)
def matrix_for_skin(j,b,G,skin):
    s=j['skins'][skin];ib=u.read_accessor(j,b,s['inverseBindMatrices'])
    return [G[x]@ib[k].reshape(4,4).T for k,x in enumerate(s['joints'])]
def weights_by_name(j,skin,attrs,b,name):
    joints=j['skins'][skin]['joints'];lookup=[i for i,x in enumerate(joints) if j['nodes'][x]['name'].lower()==name.lower()]
    if not lookup:return None
    ix=u.read_accessor(j,b,attrs['JOINTS_0']);w=u.read_accessor(j,b,attrs['WEIGHTS_0'])
    return np.sum(np.where(np.isin(ix,lookup),w,0),axis=1)
def skin_matrices(j,b,skin,G,a):
    ix=u.read_accessor(j,b,a['JOINTS_0']);ww=u.read_accessor(j,b,a['WEIGHTS_0'])
    ms=np.array(matrix_for_skin(j,b,G,skin))
    return np.sum(ms[ix]*ww[:,:,None,None],axis=1)
def head_reform(j,b,n,pr,G,number):
    if number not in GOBLINS|SKULLS|ARCANE|{16}:return 0
    a=pr['attributes'];skin=n.get('skin')
    if skin is None or 'JOINTS_0'not in a:return 0
    w=weights_by_name(j,skin,a,b,'Head')
    if w is None or np.max(w)<.3:return 0
    if number in GOBLINS:
        f=np.array([.76,.80,.80]) if number!=5 else np.array([.80,.84,.82])
    elif number in SKULLS:f=np.array([.70,.68,.78])
    elif number in ARCANE:f=np.array([.91,.91,.94])
    else:f=np.array([.90,.95,.92])
    # Preserve source crown/helmet/ears by changing every head-weighted
    # garment/face piece around the same actual head-joint origin.
    sk=j['skins'][skin];head=next(i for i in sk['joints'] if j['nodes'][i]['name'].lower()=='head')
    center=G[head][:3,3]
    p=u.read_accessor(j,b,a['POSITION']).astype(float);mat=skin_matrices(j,b,skin,G,a)
    q=(mat@np.c_[p,np.ones(len(p))][:,:,None])[:,0:3,0]
    t=np.clip((w-.24)/.76,0,1);t=t*t*(3-2*t)
    d=q-center
    result=center+d*(1+t[:,None]*(f-1))
    # Small lower cheek taper, reducing the round cartoon nose bulge, with
    # consistent eye/headgear motion because every head region moves.
    if number in GOBLINS:
        yy=d[:,1];extent=np.maximum(np.max(np.abs(d[w>.5,1])) if np.any(w>.5) else .1,.03)
        dd=np.clip((extent*.18-yy)/(extent*.70),0,1)
        result[:,0]=center[0]+(result[:,0]-center[0])*(1-.07*dd*t)
    out=(np.linalg.inv(mat)@np.c_[result,np.ones(len(p))][:,:,None])[:,:3,0]
    a['POSITION']=u.acc(j,b,out,'VEC3',target=34962)
    if 'NORMAL'in a:
        nn=u.read_accessor(j,b,a['NORMAL']).astype(float)
        world_n=unit((np.linalg.inv(mat[:,:3,:3]).transpose(0,2,1)@nn[:,:,None])[:,:,0])
        world_n=unit(world_n/np.maximum(.4,1+t[:,None]*(f-1)))
        new=unit((mat[:,:3,:3].transpose(0,2,1)@world_n[:,:,None])[:,:,0])
        a['NORMAL']=u.acc(j,b,new,'VEC3',target=34962)
    return int(np.sum(w>.3))
def smooth_normals(pos,norm,joints=None,weights=None,threshold=.05):
    groups=collections.defaultdict(list)
    scale=max(np.ptp(pos,axis=0).max(),1e-5)
    dec=max(3,int(-math.log10(scale))+5)
    for i,p in enumerate(pos):
        key=tuple(np.round(p,dec))
        if joints is not None:
            key+=tuple(joints[i])+tuple(np.round(weights[i],3))
        groups[key].append(i)
    out=norm.copy()
    for ids in groups.values():
        if len(ids)<2:continue
        vv=norm[ids]
        dot=vv@vv.T
        for k,i in enumerate(ids):
            ix=np.where(dot[k]>threshold)[0]
            if len(ix)>0:out[i]=unit(np.sum(vv[ix],axis=0))
    return out
def morph_slime(j,b,n,pr,number):
    if number not in SLIMES:return 0
    name=n['name'].lower()
    if not any(k in name for k in ['gel membrane','gel body','body','main membrane','sculpted','slime shell','living gel']):return 0
    a=pr['attributes'];p=u.read_accessor(j,b,a['POSITION']).astype(float)
    if len(p)<100:return 0
    c=(p.max(0)+p.min(0))*.5;e=np.maximum(np.ptp(p,axis=0)*.5,1e-7);q=(p-c)/e
    ang=np.arctan2(q[:,2],q[:,0]);x=np.clip(q[:,1]+1,0,2)*.5
    # Deliberate organic asymmetry concentrated away from grounded contact.
    amp=.028*(np.sin(ang*7+x*4)+.6*np.sin(ang*3-x*5))
    amp*=np.clip(x*3,0,1)
    out=c+(p-c)*(1+amp[:,None])
    a['POSITION']=u.acc(j,b,out,'VEC3',target=34962)
    return len(p)
def midpoint_weights(joints,weights,i,k):
    d=collections.defaultdict(float)
    for ix,w in zip(joints[i],weights[i]):d[int(ix)]+=float(w)*.5
    for ix,w in zip(joints[k],weights[k]):d[int(ix)]+=float(w)*.5
    v=sorted(d.items(),key=lambda x:-x[1])[:4];s=sum(w for i,w in v)
    if s<1e-8:v=[(0,1.)];s=1.
    return [x for x,w in v]+[0]*(4-len(v)),[w/s for x,w in v]+[0.]*(4-len(v))
def curve_primitive(j,b,pr,mode):
    a=pr['attributes']
    if 'NORMAL'not in a or 'POSITION'not in a or 'indices'not in pr or pr.get('mode',4)!=4:return (0,0)
    if 'targets'in pr:return (0,0)
    pos=u.read_accessor(j,b,a['POSITION']).astype(float);norm=u.read_accessor(j,b,a['NORMAL']).astype(float)
    jt=u.read_accessor(j,b,a['JOINTS_0']) if 'JOINTS_0'in a else None;wt=u.read_accessor(j,b,a['WEIGHTS_0']) if jt is not None else None
    smooth=smooth_normals(pos,unit(norm),jt,wt,.05 if mode=='curve' else .23)
    changed=int(np.sum(np.linalg.norm(smooth-norm,axis=1)>.02))
    if mode!='curve':
        if changed:a['NORMAL']=u.acc(j,b,smooth,'VEC3',target=34962)
        return (0,changed)
    # One curved triangle refinement. Curvature tangents bulge smooth organic
    # forms without moving the original silhouette anchors or weapon vertices.
    ind=u.read_accessor(j,b,pr['indices']).reshape(-1,3).astype(int)
    attrs={key:u.read_accessor(j,b,ix) for key,ix in a.items() if key!='TANGENT'}
    if set(attrs)-{'POSITION','NORMAL','TEXCOORD_0','TEXCOORD_1','COLOR_0','JOINTS_0','WEIGHTS_0'}:return (0,changed)
    new={k:list(v) for k,v in attrs.items()};new['NORMAL']=list(smooth)
    edge={};tris=[]
    def midpoint(i,k):
        key=(min(i,k),max(i,k))
        if key in edge:return edge[key]
        m=len(new['POSITION']);edge[key]=m
        d=pos[k]-pos[i];n0=smooth[i];n1=smooth[k]
        t0=d-np.dot(d,n0)*n0;t1=d-np.dot(d,n1)*n1
        bend=(t0-t1)*.125
        if np.dot(n0,n1)<.20:bend*=.25
        new['POSITION'].append((pos[i]+pos[k])*.5+bend)
        new['NORMAL'].append(unit(n0+n1))
        if jt is not None:
            jj,ww=midpoint_weights(jt,wt,i,k);new['JOINTS_0'].append(jj);new['WEIGHTS_0'].append(ww)
        for attr in attrs:
            if attr in ('POSITION','NORMAL','JOINTS_0','WEIGHTS_0'):continue
            new[attr].append((attrs[attr][i].astype(float)+attrs[attr][k].astype(float))*.5)
        return m
    for i,k,z in ind:
        a0=midpoint(i,k);b0=midpoint(k,z);c0=midpoint(z,i)
        tris.extend([(i,a0,c0),(a0,k,b0),(c0,b0,z),(a0,b0,c0)])
    at={}
    for key,values in new.items():
        old=j['accessors'][a[key]]
        kind=old['type'];ct=old['componentType']
        ix=u.acc(j,b,np.array(values),kind,ct,34962)
        if old.get('normalized'):j['accessors'][ix]['normalized']=True
        at[key]=ix
    pr['attributes']=at;pr['indices']=u.acc(j,b,np.array(tris).reshape(-1),'SCALAR',5123 if len(new['POSITION'])<65536 else 5125,34963)
    return (len(tris)-len(ind),changed)
def run(src,dest):
    report=[]
    for number,id,rel in roster():
        if number in DRAGONS:continue
        p=src/rel
        if not p.exists():continue
        j,b=u.glb_read(p);G,_=u.globals_(j['nodes'])
        head=curved=smoothed=slime=0
        done=set()
        for n in j['nodes']:
            if 'mesh'not in n:continue
            m=j['meshes'][n['mesh']]
            # Some assets reuse an identical source mesh instance. Only
            # change once; all identical instances retain same topology.
            if n['mesh']in done:continue
            done.add(n['mesh'])
            for pr in m['primitives']:
                a=pr['attributes'];name=j['materials'][pr['material']]['name'];role=classify(name)
                head+=head_reform(j,b,n,pr,G,number)
                slime+=morph_slime(j,b,n,pr,number)
                # Armor/metal, glowing eyes, weapon edges remain exact.
                # Curved refinement only on low-poly anatomy; bosses retain
                # a strict mobile triangle budget and aren't subdivided.
                organic=number in ORGANIC and role in ('skin','fur','bone') and pr.get('indices') is not None
                tri=j['accessors'][pr['indices']]['count']//3 if 'indices'in pr else 0
                node=n['name'].lower()
                protect=any(k in node for k in ['weapon','sword','blade','dagger','bow','axe','staff','shield','crown','eye','socket','claw','tooth','tusk','horn'])
                if organic and not protect and tri>=20:
                    # Source rig already has native smooth skin. Use one
                    # refinement only, preserving binding and hard edges.
                    delta,sc=curve_primitive(j,b,pr,'curve' if number not in {4,5,10,11,12,13,14,15,17,18,25,26,27} or role in ('skin','bone') else 'smooth')
                    curved+=delta;smoothed+=sc
                elif role in ('skin','fur','bone','gel'):
                    _,sc=curve_primitive(j,b,pr,'smooth');smoothed+=sc
        out=dest/rel;out.parent.mkdir(parents=True,exist_ok=True)
        b=compact(j,b);u.glb_write(out,j,b)
        report.append(dict(number=number,id=id,head_vertices=head,organic_triangles_added=curved,normal_vertices_smoothed=smoothed,gel_vertices=slime))
        print('MONSTER_SHAPE',number,id,'head',head,'tri+',curved,'smooth',smoothed,'gel',slime,flush=True)
    (dest/'shape_audit_v22.json').write_text(json.dumps(report,indent=2))
if __name__=='__main__':run(Path(sys.argv[1]),Path(sys.argv[2]))
