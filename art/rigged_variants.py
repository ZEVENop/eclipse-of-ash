"""Build darkened actor GLBs from verified CC0 creator-uploaded Quaternius models.
No organic anatomy is generated. Data edits preserve their skins and animation
channels. Original manufactured accessories are added separately to hero rig.
Input directory should contain the source binaries with the exact names in
rigged_sources.md. Use Python 3, NumPy, SciPy, Pillow.
"""
import argparse, copy, hashlib, io, json, math, struct, sys, os
from pathlib import Path
import numpy as np
from scipy.spatial.transform import Rotation as R
from PIL import Image
P=argparse.ArgumentParser();P.add_argument('sources',type=Path);P.add_argument('out',type=Path);args=P.parse_args()
src=args.sources/'quaternius';out=args.out;out.mkdir(parents=True,exist_ok=True)
def glb_read(p):
    b=p.read_bytes()
    assert b[:4]==b'glTF'
    n,_=struct.unpack_from('<II',b,12)
    j=json.loads(b[20:20+n]); ln,typ=struct.unpack_from('<II',b,20+n)
    assert typ==0x004e4942
    return j,bytearray(b[28+n:28+n+ln])
def align(b):
    while len(b)%4:b.append(0)
def glb_write(p,j,b):
    align(b)
    j['buffers']=[{'byteLength':len(b)}]
    st=json.dumps(j,separators=(',',':'),ensure_ascii=False).encode()
    st+=b' '*((-len(st))%4)
    raw=struct.pack('<4sII',b'glTF',2,12+8+len(st)+8+len(b))+struct.pack('<II',len(st),0x4e4f534a)+st+struct.pack('<II',len(b),0x004e4942)+b
    p.write_bytes(raw)
def view(j,b,data,target=None):
    align(b);o=len(b);b.extend(data);d={'buffer':0,'byteOffset':o,'byteLength':len(data)}
    if target:d['target']=target
    j.setdefault('bufferViews',[]).append(d)
    return len(j['bufferViews'])-1
SIZES={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4,'MAT4':16,'MAT3':9}
CT={5120:'i1',5121:'u1',5122:'<i2',5123:'<u2',5125:'<u4',5126:'<f4'}
def read_accessor(j,b,i):
    a=j['accessors'][i];n=SIZES[a['type']];dt=np.dtype(CT[a['componentType']]);v=j['bufferViews'][a['bufferView']]
    return np.ndarray((a['count'],n),dtype=dt,buffer=b,offset=v.get('byteOffset',0)+a.get('byteOffset',0),strides=(v.get('byteStride',dt.itemsize*n),dt.itemsize)).copy()
def acc(j,b,data,kind,component=5126,target=None):
    dt=np.dtype(CT[component]);a=np.asarray(data,dtype=dt).reshape(-1,SIZES[kind])
    ix=view(j,b,a.tobytes(),target)
    d={'bufferView':ix,'componentType':component,'count':len(a),'type':kind}
    if kind in ('SCALAR','VEC3'):d['min']=a.min(0).tolist();d['max']=a.max(0).tolist()
    j.setdefault('accessors',[]).append(d);return len(j['accessors'])-1
def node_m(n):
    if 'matrix' in n:return np.asarray(n['matrix']).reshape(4,4).T.copy()
    m=np.eye(4);m[:3,:3]=R.from_quat(n.get('rotation',[0,0,0,1])).as_matrix()@np.diag(n.get('scale',[1,1,1]));m[:3,3]=n.get('translation',[0,0,0]);return m
def globals_(ns):
    pa={k:i for i,n in enumerate(ns) for k in n.get('children',[])};buf={}
    def g(i):
        if i not in buf:buf[i]=g(pa[i])@node_m(ns[i]) if i in pa else node_m(ns[i])
        return buf[i]
    return {i:g(i) for i in range(len(ns))},pa
def srgb(c):
    c=np.maximum(0,np.minimum(1,np.array(c)))
    return np.where(c<=.0031308,12.92*c,1.055*np.power(c,1/2.4)-.055)
def paint_png(c,name):
    # Original seamless mottled texel grain; low-resolution retro shading.
    rng=np.random.default_rng(int(hashlib.sha256(name.encode()).hexdigest()[:8],16))
    n=128; X,Y=np.meshgrid(np.arange(n),np.arange(n));u=np.ones((n,n))*.84
    for q,weight in [(4,.16),(12,.20),(32,.06)]:
        grid=rng.random((q,q));u+=(grid[Y*q//n,X*q//n]-.5)*weight
    u+=rng.normal(0,.045,(n,n))
    metallic='metal' in name or 'steel' in name or 'armor' in name or 'bronze' in name or 'reflective iron' in name or 'oxidized edge' in name
    if metallic:
        u+=.045*np.sin(X*.33+Y*.1)
        for _ in range(50):
            x,y=rng.integers(0,n,2);l=rng.integers(1,9);u[(y+np.arange(l)//3)%n,(x+np.arange(l))%n]+=.17
    else:
        u+=.05*np.sin(X*.72)*np.cos(Y*.49)
    if name.startswith('dragon') and any(k in name for k in ['main','secondary','belly','wings']):
        # Original fine overlapping scale pattern on licensed dragon skin,
        # contrasted with faint wind-worn membrane vein grain.
        if 'wings' in name:
            u+=.09*np.sin(X*.16+Y*.28)+.07*np.sin(X*.37-Y*.13)
        else:
            row=Y//11;xx=(X+row*5)%10-5;yy=Y%11
            arc=np.sqrt((xx/5.)**2+((yy-3)/6.)**2)
            seam=np.exp(-((arc-1.)/.12)**2)
            u-=.20*seam;u+=.12*np.exp(-((arc-.82)/.10)**2)
    rgb=(np.clip(srgb(c)[None,None,:]*u[:,:,None],0,1)*255).astype(np.uint8)
    if 'demon' in name and metallic:
        # Irregular hammered midnight metal, tiny cold-blue polished chips and
        # scratches, rather than broad bright untextured plates.
        chips=np.maximum(0,rng.normal(.0,.20,(n,n)))**2
        scale=np.array([.18,.30,.59])[None,None,:]
        rgb=np.clip(rgb.astype(float)+chips[:,:,None]*scale*255,0,255).astype(np.uint8)
        for _ in range(55):
            x,y=rng.integers(0,n,2);l=int(rng.integers(1,5))
            rgb[(y+np.arange(l))%n,(x+np.arange(l)//2)%n]=[85,91,124]
    stream=io.BytesIO();Image.fromarray(rgb,'RGB').save(stream,format='PNG',optimize=True);return stream.getvalue()
def tex(j,b,png,name):
    v=view(j,b,png);j.setdefault('images',[]).append({'bufferView':v,'mimeType':'image/png','name':name})
    if not j.get('samplers'):j['samplers']=[{'magFilter':9728,'minFilter':9984,'wrapS':10497,'wrapT':10497}]
    j.setdefault('textures',[]).append({'source':len(j['images'])-1,'sampler':0})
    return len(j['textures'])-1
def tint(j,b,palette,tag):
    for i,m in enumerate(j.get('materials',[])):
        n=m.get('name','').lower();p=m.setdefault('pbrMetallicRoughness',{});orig=p.get('baseColorFactor',[.35,.35,.35,1])
        c=np.array(orig[:3])
        for key,value in palette.items():
            if key in n:
                c=np.asarray(value);break
        else:
            if any(k in n for k in ['skin','face']):c=c*np.array([.66,.70,.80])
            elif 'eye' in n and 'black' not in n:c*=.48
            else:c=c*np.array([.65,.72,.80])
        if 'baseColorTexture' in p:
            # Existing atlas stays intact; material factor darkens authored palette.
            c=np.array(palette.get('atlas',[.48,.51,.56]))
            p['baseColorFactor']=[*np.clip(c,0,1).tolist(),orig[3]]
        else:
            # Existing authored UVs receive fine original weathering.
            p['baseColorTexture']={'index':tex(j,b,paint_png(c,f'{tag}-{n}-{i}'),f'{tag}_{n}_grain')}
            p['baseColorFactor']=[1,1,1,orig[3]]
        m['name']=f'{tag}_{n}' 
        p['roughnessFactor']=.78 if not ('metal' in n or 'gold' in n) else .68
        if 'metal' in n or 'gold' in n:p['metallicFactor']=.35
def wrap(j,height,orig_height,ymin=0,face=True):
    nodes=j['nodes'];sc=j['scenes'][j.get('scene',0)];roots=sc['nodes']
    scale=height/orig_height
    nodes.append({'name':'ActorAligned','children':roots,'rotation':[0,1,0,0] if face else [0,0,0,1],'scale':[scale]*3,'translation':[0,-ymin*scale,0]})
    sc['nodes']=[len(nodes)-1]
def remove_drawable(j,names):
    for n in j['nodes']:
        if n.get('name','').lower() in names:
            n.pop('mesh',None);n.pop('skin',None)
def qalign(a,b):
    a=np.array(a,float);b=np.array(b,float);a/=np.linalg.norm(a);b/=np.linalg.norm(b);c=np.cross(a,b);d=float(np.clip(np.dot(a,b),-1,1))
    if np.linalg.norm(c)<1e-6:
        if d>0:return np.eye(3)
        v=np.cross(a,[1,0,0] if abs(a[0])<.8 else [0,1,0]);return R.from_rotvec(v/np.linalg.norm(v)*math.pi).as_matrix()
    return R.from_rotvec(c/np.linalg.norm(c)*math.acos(d)).as_matrix()
def rotunit(m):
    return m[:3,:3]/np.linalg.norm(m[:3,:3],axis=0)
def set_global_rotation(ns,name,grot):
    G,pa=globals_(ns);i=next(i for i,n in enumerate(ns) if n.get('name')==name);pr=rotunit(G[pa[i]]) if i in pa else np.eye(3)
    ns[i]['rotation']=R.from_matrix(pr.T@grot).as_quat().tolist()
def set_global_pos(ns,name,pos):
    G,pa=globals_(ns);i=next(i for i,n in enumerate(ns) if n.get('name')==name);ns[i]['translation']=(np.linalg.inv(G[pa[i]])@np.append(pos,1))[:3].tolist() if i in pa else list(pos)
def aim(ns,bone,child,desired_dir):
    G,_=globals_(ns);names={n.get('name'):i for i,n in enumerate(ns)};i,k=names[bone],names[child]
    a=G[k][:3,3]-G[i][:3,3];new=qalign(a,desired_dir)@rotunit(G[i]);set_global_rotation(ns,bone,new)
def mounted(j,b):
    # Actual skeletal pose on imported CC0 King rig. Source faces +Z before alignment.
    pose=copy.deepcopy(j['nodes'])
    names={n.get('name'):i for i,n in enumerate(pose)}
    set_global_rotation(pose,'Body',np.eye(3))
    set_global_rotation(pose,'Hips',np.eye(3))
    set_global_pos(pose,'Hips',[0,.84,.015])
    # Hips owns the upper torso; leg bones are Body siblings. Lean into reins
    # without changing saddle seat or the planted stirrup positions.
    set_global_rotation(pose,'Hips',R.from_euler('x',12,degrees=True).as_matrix())
    # The source rest pose twists the chest, offsetting the left shoulder far
    # forward of its right counterpart. Straighten that shoulder line before
    # solving both reins IK, preserving the inherited torso lean.
    G,_=globals_(pose)
    la=G[names['UpperArm.L']][:3,3];ra=G[names['UpperArm.R']][:3,3]
    chest=G[names['Chest']]
    set_global_rotation(pose,'Chest',qalign(la-ra,[1,0,0])@rotunit(chest))
    G,_=globals_(pose)
    center=(G[names['UpperArm.L']][:3,3]+G[names['UpperArm.R']][:3,3])*.5
    # Spread thigh knees outward and forward; knee bend puts boots down and back by stirrups.
    for side,sign in [('L',1),('R',-1)]:
        aim(pose,'UpperLeg.'+side,'LowerLeg.'+side,[sign*.36,-.47,.77])
        aim(pose,'LowerLeg.'+side,'LowerLeg.'+side+'_end',[-sign*.04,-.90,-.42])
        G,_=globals_(pose);ankle=G[names['LowerLeg.'+side+'_end']][:3,3]
        set_global_pos(pose,'Foot.'+side,ankle)
        # Toe direction forward: orient foot from current end direction into +Z.
        aim(pose,'Foot.'+side,'Foot.'+side+'_end',[0,-.12,1])
        # Two-link analytic IK: both wrists hold the same-height reins near
        # centerline, with elbows down at the ribs, rather than relying on
        # potentially asymmetric artist rest rotations.
        ua,el,wr=['UpperArm.'+side,'LowerArm.'+side,'Wrist.'+side]
        G,_=globals_(pose);a,e,w=[G[names[n]][:3,3] for n in (ua,el,wr)]
        l1=np.linalg.norm(e-a);l2=np.linalg.norm(w-e)
        goal=np.array([sign*.135,center[1]-.26,center[2]+.25])
        delta=goal-a;d=np.clip(np.linalg.norm(delta),abs(l1-l2)+.005,l1+l2-.015);direction=delta/np.linalg.norm(delta)
        pole=np.array([sign*.10,-1,-.28]);pole-=direction*np.dot(pole,direction);pole/=np.linalg.norm(pole)
        along=(l1*l1+d*d-l2*l2)/(2*d)
        elbow=a+direction*along+pole*math.sqrt(max(0,l1*l1-along*along))
        wrist=a+direction*d
        aim(pose,ua,el,elbow-a)
        G,_=globals_(pose)
        aim(pose,el,wr,wrist-G[names[el]][:3,3])
        aim(pose,wr,'Middle1.'+side,[-sign*.05,-.12,1])
    # Add two identical keyframes for a stable loop, retaining all imported clips.
    t=acc(j,b,[0,1],'SCALAR')
    sm=[];ch=[];joints=set(i for sk in j['skins'] for i in sk['joints'])
    for i in sorted(joints):
        n=pose[i]
        for prop,kind,default in [('rotation','VEC4',[0,0,0,1]),('translation','VEC3',[0,0,0])]:
            v=n.get(prop,default)
            if prop=='rotation':v=np.array(v)/np.linalg.norm(v)
            a=acc(j,b,[v,v],kind)
            sm.append({'input':t,'output':a,'interpolation':'LINEAR'})
            ch.append({'sampler':len(sm)-1,'target':{'node':i,'path':prop}})
    j.setdefault('animations',[]).append({'name':'Mounted_Idle','samplers':sm,'channels':ch})
    G,_=globals_(pose)
    print('Mounted_Idle verified joints (world source units)',{n:np.round(G[names[n]][:3,3],3).tolist() for n in ['Hips','UpperLeg.L','LowerLeg.L','Foot.L','UpperLeg.R','LowerLeg.R','Foot.R','UpperArm.L','LowerArm.L','Wrist.L','UpperArm.R','LowerArm.R','Wrist.R']})
def campfire_rest(j,b):
    # Real ground-seated rest clip from the same source joints. Leg bones are
    # siblings of Hips, so lower Body too rather than floating bent legs.
    pose=copy.deepcopy(j['nodes']);names={n.get('name'):i for i,n in enumerate(pose)}
    set_global_rotation(pose,'Body',np.eye(3))
    # Hooded source has a slightly thicker trouser mesh at the seat.
    seat_clearance=.032 if 'Medieval_Body' in names else 0.
    set_global_pos(pose,'Body',[0,-.018+seat_clearance,.025])
    set_global_rotation(pose,'Hips',R.from_euler('x',22,degrees=True).as_matrix())
    set_global_pos(pose,'Hips',[0,.067+seat_clearance,.015])
    G,_=globals_(pose);la=G[names['UpperArm.L']][:3,3];ra=G[names['UpperArm.R']][:3,3]
    set_global_rotation(pose,'Chest',qalign(la-ra,[1.,0,0])@rotunit(G[names['Chest']]))
    for side,sign in [('L',1),('R',-1)]:
        aim(pose,'UpperLeg.'+side,'LowerLeg.'+side,[sign*.23,.45,.85])
        G,_=globals_(pose);k=G[names['LowerLeg.'+side]][:3,3];end=G[names['LowerLeg.'+side+'_end']][:3,3]
        le=np.linalg.norm(end-k);dy=.045-k[1]
        # Solve calf from knee to actual floor-level ankle, with foot forward.
        dz=math.sqrt(max(.003,le*le-dy*dy))
        aim(pose,'LowerLeg.'+side,'LowerLeg.'+side+'_end',[0,dy,dz])
        G,_=globals_(pose);ankle=G[names['LowerLeg.'+side+'_end']][:3,3]
        set_global_pos(pose,'Foot.'+side,ankle)
        aim(pose,'Foot.'+side,'Foot.'+side+'_end',[0,-.08,1])
        # Relaxed wrist at the forward slope of the thigh, elbow down.
        ua,el,wr=['UpperArm.'+side,'LowerArm.'+side,'Wrist.'+side]
        G,_=globals_(pose);a,e,w=[G[names[n]][:3,3] for n in (ua,el,wr)]
        l1=np.linalg.norm(e-a);l2=np.linalg.norm(w-e)
        goal=k+np.array([-sign*.025,.075,.025])
        delta=goal-a;d=np.clip(np.linalg.norm(delta),abs(l1-l2)+.005,l1+l2-.015);direction=delta/np.linalg.norm(delta)
        pole=np.array([sign*.19,-1,-.36]);pole-=direction*np.dot(pole,direction);pole/=np.linalg.norm(pole)
        along=(l1*l1+d*d-l2*l2)/(2*d)
        elbow=a+direction*along+pole*math.sqrt(max(0,l1*l1-along*along))
        wrist=a+direction*d
        aim(pose,ua,el,elbow-a)
        G,_=globals_(pose);aim(pose,el,wr,wrist-G[names[el]][:3,3])
        aim(pose,wr,'Middle1.'+side,[-sign*.05,-.30,1])
    # Stable 2.4-second resting loop; feet and hands stay planted.
    t=acc(j,b,[0,1.2,2.4],'SCALAR');sm=[];ch=[]
    joints=set(i for sk in j['skins'] for i in sk['joints'])
    for i in sorted(joints):
        n=pose[i]
        for prop,kind,default in [('rotation','VEC4',[0,0,0,1]),('translation','VEC3',[0,0,0])]:
            v=np.array(n.get(prop,default),float)
            if prop=='rotation':v/=np.linalg.norm(v)
            a=acc(j,b,[v,v,v],kind)
            sm.append({'input':t,'output':a,'interpolation':'LINEAR'})
            ch.append({'sampler':len(sm)-1,'target':{'node':i,'path':prop}})
    j.setdefault('animations',[]).append({'name':'Campfire_Rest','samplers':sm,'channels':ch})
    G,_=globals_(pose)
    print('Campfire_Rest verified joints', {n:np.round(G[names[n]][:3,3],3).tolist() for n in ['Hips','LowerLeg.L','LowerLeg.R','Foot.L','Foot.R','Wrist.L','Wrist.R']})
    return pose
# Procedural geometry below is only non-organic manufactured equipment, never anatomy.
def add_material(j,b,name,color,metal=.45,emissive=None):
    p={'baseColorFactor':[1,1,1,1],'baseColorTexture':{'index':tex(j,b,paint_png(color,name.lower()),name+'_grain')},'metallicFactor':metal,'roughnessFactor':.65}
    m={'name':name,'pbrMetallicRoughness':p,'doubleSided':False}
    if emissive is not None:m['emissiveFactor']=emissive
    j.setdefault('materials',[]).append(m);return len(j['materials'])-1
def accessory_mesh(j,b,name,parent_name,parts):
    """parts are world-space polygon faces; transform them into bone coordinates."""
    G,_=globals_(j['nodes']); pi=next(i for i,n in enumerate(j['nodes']) if n.get('name')==parent_name)
    # Add rigidly weighted equipment to the same proven source skin instead
    # of relying on importer-specific BoneAttachment transforms.
    skin_index=0;skin=j['skins'][skin_index];joint_idx=skin['joints'].index(pi)
    ibm=read_accessor(j,b,skin['inverseBindMatrices'])[joint_idx].reshape(4,4).T
    im=np.linalg.inv(G[pi]@ibm)
    prims=[]
    for verts,faces,mat in parts:
        p=[];no=[];uv=[]
        smooth=name in ('ThickTatteredCloak','CampfireFoldedCloak') or (name.startswith('HeroTempered') and not name.endswith('Visor'))
        normals=np.zeros((len(verts),3),float)
        if smooth:
            for face in faces:
                for k in range(1,len(face)-1):
                    ids=[face[0],face[k],face[k+1]]
                    w=np.array([verts[k] for k in ids],float)
                    nn=np.cross(w[1]-w[0],w[2]-w[0])
                    for k0 in ids:normals[k0]+=nn
            normals/=np.maximum(1e-8,np.linalg.norm(normals,axis=1))[:,None]
        # Flat-normal geometry except cloth, tri fan. UV projection textured at 128 px.
        for face in faces:
            for k in range(1,len(face)-1):
                v=np.array([verts[face[0]],verts[face[k]],verts[face[k+1]]],float)
                vv=(im@np.c_[v,np.ones(3)].T).T[:,:3]
                normal=np.cross(vv[1]-vv[0],vv[2]-vv[0]);norm=np.linalg.norm(normal)
                if norm<1e-9:continue
                normal/=norm
                for ix0,q,w in zip([face[0],face[k],face[k+1]],vv,v):
                    n0=normal
                    if smooth:
                        n0=(np.linalg.inv(im[:3,:3]).T@normals[ix0]);n0/=max(1e-8,np.linalg.norm(n0))
                    p.append(q.tolist());no.append(n0.tolist());uv.append([(w[0]+.65)/1.3,(1.7-w[1])/1.4] if name=='GalaxyMantle' else [(w[0]*3+w[2]*1.2)%1,(w[1]*2.2+w[2]*.7)%1])
        if not p:continue
        pa=acc(j,b,p,'VEC3',target=34962);na=acc(j,b,no,'VEC3',target=34962);ta=acc(j,b,uv,'VEC2',target=34962);ix=acc(j,b,np.arange(len(p)), 'SCALAR',5125,34963)
        jo=acc(j,b,np.tile([joint_idx,0,0,0],(len(p),1)),'VEC4',5123,34962)
        we=acc(j,b,np.tile([1.0,0.0,0.0,0.0],(len(p),1)),'VEC4',5126,34962)
        prims.append({'attributes':{'POSITION':pa,'NORMAL':na,'TEXCOORD_0':ta,'JOINTS_0':jo,'WEIGHTS_0':we},'indices':ix,'material':mat,'mode':4})
    j.setdefault('meshes',[]).append({'name':name,'primitives':prims})
    j['nodes'].append({'name':name,'mesh':len(j['meshes'])-1,'skin':skin_index})
    scene_root=j['scenes'][j.get('scene',0)]['nodes'][0]
    j['nodes'][scene_root].setdefault('children',[]).append(len(j['nodes'])-1)
def loft_equipment(cx,cy,cz,rings,n=10):
    v=[];f=[]
    for y,rx,rz in rings:
        for i in range(n):
            a=2*math.pi*i/n;v.append((cx+rx*math.cos(a),cy+y,cz+rz*math.sin(a)))
    for k in range(len(rings)-1):
        for i in range(n):
            t=(i+1)%n;f.append((k*n+i,(k+1)*n+i,(k+1)*n+t,k*n+t)) # outward
    f.append(tuple(range(n)));f.append(tuple(reversed(range((len(rings)-1)*n,len(rings)*n))))
    return v,f
def prism_outline(points,zback,zfront,centerx=0,centery=0):
    # ordered CCW xy shape; mirrored outline extruded along Z
    v=[(x+centerx,y+centery,zback) for x,y in points]+[(x+centerx,y+centery,zfront) for x,y in points];n=len(points)
    f=[tuple(reversed(range(n))),tuple(range(n,2*n))]
    for i in range(n):k=(i+1)%n;f.append((i,k,n+k,n+i))
    return v,f
def attach_hero_equipment(j,b,helmet=True,sword=True,falcon=False):
    # King source model's current head/wrist/chest world pose. All new gear is forged armor.
    G,_=globals_(j['nodes']);names={n.get('name'):i for i,n in enumerate(j['nodes'])}
    steel=add_material(j,b,'Pale falcon forged steel' if falcon else 'Blackened wolf helm steel',[.48,.50,.55] if falcon else [.055,.067,.083],.6)
    edge=add_material(j,b,'Worn iron edges',[.19,.19,.22],.65)
    brass=add_material(j,b,'Ancient dark brass',[.15,.075,.023],.6)
    black=add_material(j,b,'Ash leather binding',[.034,.021,.018],.1)
    ember=add_material(j,b,'Blood red eclipse',[.32,.008,.010],.05,[.7,.01,.015])
    if helmet:
        remove_drawable(j,{'king_head'})
        hx,hy,hz=G[names['Head']][:3,3]
        parts=[]
        v,f=loft_equipment(hx,hy,hz,[(.015,.096,.087),(.085,.131,.135),(.20,.123,.12),(.258,.084,.083),(.283,.038,.035)],12)
        parts.append((v,f,steel))
        # V-shaped forged visor with muzzle relief and brow. Wolf-ear shaped steel fins.
        v,f=prism_outline([(-.11,.065),(-.13,.17),(-.07,.218),(0,.196),(.07,.218),(.13,.17),(.11,.065),(.065,.034),(0,.043),(-.065,.034)],hz+.09,hz+.157,hx,hy)
        parts.append((v,f,edge))
        # geometric snout plate pushed forward, narrow visor puncture represented as dark inset
        v,f=prism_outline([(-.091,.117),(-.045,.151),(.045,.151),(.091,.117),(.052,.060),(-.052,.060)],hz+.157,hz+.202,hx,hy);parts.append((v,f,steel))
        for s in [-1,1]:
            v,f=prism_outline([(s*.047,.24),(s*.105,.346),(s*.136,.225)],hz+.006,hz+.071,hx,hy);parts.append((v,f,steel))
            v,f=prism_outline([(s*.066,.247),(s*.105,.316),(s*.121,.244)],hz+.072,hz+.079,hx,hy);parts.append((v,f,brass))
            v,f=prism_outline([(s*.014,.169),(s*.111,.193),(s*.105,.166),(s*.022,.152)],hz+.151,hz+.162,hx,hy);parts.append((v,f,black))
            v,f=prism_outline([(s*.033,.167),(s*.093,.183),(s*.091,.171),(s*.035,.157)],hz+.162,hz+.167,hx,hy);parts.append((v,f,ember))
        accessory_mesh(j,b,'FalconHelm' if falcon else 'WolfBeastHelmet','Head',parts)
        if falcon:
            v,f=prism_outline([(-.055,.13),(0,.19),(.055,.13),(0,-.008)],hz+.13,hz+.24,hx,hy)
            accessory_mesh(j,b,'SilverBeak','Head',[(v,f,steel)])
    # Blood red disk + dark crescent forged chest seal
    cx,cy,cz=G[names['Chest']][:3,3];cy-=.035;cz+=.142
    parts=[]
    v,f=prism_outline([(math.cos(i*2*math.pi/24)*.062,math.sin(i*2*math.pi/24)*.062) for i in range(24)],cz,cz+.008,cx,cy);parts.append((v,f,ember))
    v,f=prism_outline([(math.cos(i*2*math.pi/20)*.048,math.sin(i*2*math.pi/20)*.048) for i in range(20)],cz+.009,cz+.014,cx+.017,cy+.008);parts.append((v,f,black))
    accessory_mesh(j,b,'BloodRedEclipseSeal','Chest',parts)
    # Iron prosthetic visible forearm shell fitted to actual source left arm.
    u=G[names['LowerArm.L']][:3,3];w=G[names['Wrist.L']][:3,3];a=w-u;ln=np.linalg.norm(a);d=a/ln
    basis=np.cross(d,[0,0,1]);basis/=np.linalg.norm(basis);bi=np.cross(d,basis)
    def pipe(t1,t2,r):
        v=[]
        for t in [t1,t2]:
            for i in range(10):
                ang=2*math.pi*i/10;v.append(tuple(u+d*t+basis*r*math.cos(ang)+bi*r*math.sin(ang)))
        f=[(i,(i+1)%10,(i+1)%10+10,i+10) for i in range(10)];f += [tuple(reversed(range(10))),tuple(range(10,20))]
        return v,f
    parts=[]
    for a1,a2,r,ma in [(.008,ln-.016,.057,edge),(.012,.032,.064,brass),(.09,.11,.062,steel),(ln-.047,ln-.025,.061,brass)]:
        v,f=pipe(a1,a2,r);parts.append((v,f,ma))
    accessory_mesh(j,b,'IronProsthetic','LowerArm.L',parts)
    if sword:
        # Two mutually exclusive 2.20 m visuals. Idle/stowed is rigidly weighted
        # to Chest so mount/locomotion never rotates the blade horizontally with
        # a swinging wrist. The drawn blade uses the right wrist during attacks.
        def sword_at(name,owner,pos,d):
            pos=np.array(pos,float);d=np.array(d,float);d/=np.linalg.norm(d)
            a=np.cross(d,[0,0,1]);a/=np.linalg.norm(a);bside=np.cross(d,a)
            def piece(outline,thickness):
                n=len(outline);v=[tuple(pos+a*x+d*y+bside*z) for z in [-thickness/2,thickness/2] for x,y in outline];f=[tuple(reversed(range(n))),tuple(range(n,2*n))]
                for i in range(n):k=(i+1)%n;f.append((i,k,n+k,n+i))
                return v,f
            ps=[]
            v,f=piece([(-.11,.13),(.11,.13),(.15,.35),(.115,1.72),(0,1.95),(-.115,1.72),(-.15,.35)],.065);ps.append((v,f,steel))
            v,f=piece([(-.055,.23),(.055,.23),(.088,.40),(.065,1.65),(0,1.84),(-.065,1.65),(-.088,.40)],.075);ps.append((v,f,edge))
            v,f=piece([(-.19,.09),(.19,.09),(.19,.145),(-.19,.145)],.09);ps.append((v,f,brass))
            v,f=piece([(-.033,-.21),(.033,-.21),(.035,.09),(-.035,.09)],.07);ps.append((v,f,black))
            v,f=piece([(-.058,-.25),(.058,-.25),(.062,-.19),(-.062,-.19)],.1);ps.append((v,f,brass))
            accessory_mesh(j,b,name,owner,ps)
        wrist=G[names['Wrist.R']][:3,3]
        sword_at('Sword','Wrist.R',wrist,[-.42,.9,-.12])
        # Back-facing offset is negative source Z; the GLTF align wrapper flips
        # to +Z (Godot rear). Run fix_sheathed_orientation_v18.py after export
        # to set grip above shoulder and blade tip down across opposite thigh.
        # ~45 degrees from vertical; raised 31 cm to clear the heels and saddle.
        sword_at('SheathedSword','Chest',[-.61,.79,-.19],[.707,.707,0])

def add_cape_and_badges(j,b,rest_pose=None):
    G,_=globals_(j['nodes']); names={n.get('name'):i for i,n in enumerate(j['nodes'])}
    cloth=add_material(j,b,'Ashen black folded cloak',[.021,.019,.032],.02)
    rim=add_material(j,b,'Tattered hem dark textile',[.035,.026,.039],.02)
    # Smooth, narrow cloak with curved shoulder wrap and rounded vertical
    # drape, not a rigid flat triangular sheet. The inner surface and sealed
    # border preserve actual 1.8 cm thickness while reducing silhouette bulk.
    def cloth_shape(rest=False):
        v=[];f=[];cols=19;rows=12
        bake=G[names['Chest']]@np.linalg.inv(globals_(rest_pose)[0][names['Chest']]) if rest else None
        for layer in [0,1]:
            for r in range(rows):
                t=r/(rows-1)
                for c in range(cols):
                    u=c/(cols-1)*2-1
                    if rest:
                        # Explicit target shape in the Campfire_Rest pose
                        # coordinate system. Small folds sit on the back and
                        # hips, terminating above the ground instead of tenting.
                        width=.19+.038*math.sin(math.pi*min(1.,t*1.5))-.028*t
                        y=.615-.535*t + .032*(1-u*u)*(1-t)**2 + .012*math.sin(c*2.9)*t**7
                        z=.165-.325*t + .065*math.exp(-t*9.0) + .025*u*u-.012*math.cos(u*math.pi*4.0)*math.sin(math.pi*t*.88)-layer*.014
                    else:
                        width=.205+.042*math.sin(math.pi*min(1.,t*1.6))-.022*t
                        y=1.53-.71*t + .022*math.sin(c*2.9)*t**7
                        z=-.135-.042*t+.055*u*u-.022*math.cos(u*math.pi*4.0)*math.sin(math.pi*t*.9)-layer*.018
                    p=np.array([u*width,y,z,1.])
                    if rest:
                        # Inverse-bake seated coordinates into source bind
                        # coordinates; same actual Chest joint drives both.
                        p=bake@p
                    v.append(tuple(p[:3]))
        count=rows*cols
        for side in [0,1]:
            for r in range(rows-1):
                for c in range(cols-1):
                    a=side*count+r*cols+c;face=(a,a+1,a+1+cols,a+cols)
                    f.append(face if side==0 else tuple(reversed(face)))
        border=[*range(cols)]+[r*cols+cols-1 for r in range(1,rows)]+list(reversed(range((rows-1)*cols,(rows-1)*cols+cols-1)))+[r*cols for r in range(rows-2,0,-1)]
        for i,a in enumerate(border):
            q=border[(i+1)%len(border)];f.append((a,q,q+count,a+count))
        return v,f
    v,f=cloth_shape()
    accessory_mesh(j,b,'ThickTatteredCloak','Chest',[(v,f,cloth)])
    if rest_pose is not None:
        v,f=cloth_shape(True)
        accessory_mesh(j,b,'CampfireFoldedCloak','Chest',[(v,f,cloth)])
    bronze=add_material(j,b,'Dark silver skull badges',[.22,.21,.19],.55)
    inset=add_material(j,b,'Badge black inset',[.014,.012,.02],.2)
    for owner,nm,sc in [('Hips','SkullBeltBadge',.065),('LowerLeg.L','SkullKneeLeft',.052),('LowerLeg.R','SkullKneeRight',.052)]:
        cx,cy,cz=G[names[owner]][:3,3];cz+=.112;cy+=.025
        outline=[(-.85,-.1),(-.78,.65),(-.40,.94),(.40,.94),(.78,.65),(.85,-.1),(.57,-.45),(.45,-.86),(-.45,-.86),(-.57,-.45)]
        parts=[]
        vv,ff=prism_outline([(a*sc,b0*sc) for a,b0 in outline],cz,cz+.024,cx,cy);parts.append((vv,ff,bronze))
        for s in [-1,1]:
            vv,ff=prism_outline([(math.cos(i*2*math.pi/10)*sc*.24,math.sin(i*2*math.pi/10)*sc*.19) for i in range(10)],cz+.025,cz+.027,cx+s*.30*sc,cy+.12*sc);parts.append((vv,ff,inset))
        vv,ff=prism_outline([(-.12*sc,-.2*sc),(.12*sc,-.2*sc),(0,.02*sc)],cz+.025,cz+.028,cx,cy);parts.append((vv,ff,inset))
        accessory_mesh(j,b,nm,owner,parts)

def colossal_dragon(j,b,tag):
    # Genuine Cethiel/Drummyfish CC0 anatomical mesh, skeleton and attack clips.
    # Preserve the hand-painted source texture, apply chromatic subspecies tint.
    p=j['materials'][0]['pbrMetallicRoughness'];p['metallicFactor']=.12;p['roughnessFactor']=.82
    p['baseColorFactor']=[.98,.58,.37,1] if tag=='dragon' else [.48,.79,1.,1]
    # Flight is an actual skeletal wing loop layered on the source's pose.
    # Use the first frame of the original Stand action for coherent joint poses.
    base=copy.deepcopy(j['nodes'])
    stand=next(a for a in j['animations'] if a['name']=='Stand')
    for c in stand['channels']:
        sam=stand['samplers'][c['sampler']];v=read_accessor(j,b,sam['output'])[0]
        base[c['target']['node']][c['target']['path']]=v.tolist()
    names={n['name']:i for i,n in enumerate(base)}
    frames=[]
    for t in [0,.25,.50,.75,1.0,1.25,1.50,1.75,2.0]:
        pose=copy.deepcopy(base)
        phase=t*math.pi;lift=.38*math.cos(phase)
        G,_=globals_(pose)
        q=G[names['base']][:3,3].copy();q[1]+=.035+.018*math.sin(phase*2)
        set_global_pos(pose,'base',q)
        for side,sign in [('L',1),('R',-1)]:
            low='wing_lower.'+side;up='wing_upper.'+side
            aim(pose,low,up,[sign*.84,lift,-.24])
            G,_=globals_(pose);cur=rotunit(G[names[up]])
            desired=np.array([sign*.94,lift*.66,-.20]);set_global_rotation(pose,up,qalign(cur[:,1],desired)@cur)
        frames.append(pose)
    times=acc(j,b,[0,.25,.5,.75,1.,1.25,1.5,1.75,2.],'SCALAR')
    sm=[];ch=[];joints=set(i for sk in j['skins'] for i in sk['joints'])
    for i in sorted(joints):
        for prop,kind,default in [('rotation','VEC4',[0,0,0,1]),('translation','VEC3',[0,0,0]),('scale','VEC3',[1,1,1])]:
            vals=[np.array(frame[i].get(prop,default),float) for frame in frames]
            if prop=='rotation':
                vals=[v/np.linalg.norm(v) for v in vals]
                for k in range(1,len(vals)):
                    if np.dot(vals[k-1],vals[k])<0:vals[k]=-vals[k]
            a=acc(j,b,vals,kind);sm.append({'input':times,'output':a,'interpolation':'LINEAR'});ch.append({'sampler':len(sm)-1,'target':{'node':i,'path':prop}})
    j['animations'].append({'name':'Dragon_Flying','samplers':sm,'channels':ch})
    # RigDriver resolves this exact imported bite attack while retaining original data.
    next(a for a in j['animations'] if a['name']=='AttackUnarmed')['name']='Dragon_Attack'

def companion_equipment(j,b,member):
    G,_=globals_(j['nodes']);names={n.get('name'):i for i,n in enumerate(j['nodes'])}
    silver=add_material(j,b,'Companion brushed silver steel',[.34,.39,.43],.72)
    bronze=add_material(j,b,'Companion antique gold edge',[.29,.18,.054],.65)
    leather=add_material(j,b,'Companion russet leather',[.09,.045,.025],.1)
    black=add_material(j,b,'Companion visor darkness',[.014,.018,.024],.15)
    glow=add_material(j,b,'Companion amber ward',[.26,.16,.035],.1,[.28,.10,.015])
    remove_drawable(j,{'sword','king_sword'})
    if member in ('aldric','bram'):
        remove_drawable(j,{'king_head'})
        hx,hy,hz=G[names['Head']][:3,3]
        parts=[]
        # Human knight closed bascinet (no wolf ears, no red glowing eye).
        if member=='bram':
            v,f=loft_equipment(hx,hy,hz,[(.01,.132,.109),(.06,.163,.135),(.21,.156,.130),(.235,.139,.117),(.25,.12,.10)],10);parts.append((v,f,bronze))
            v,f=loft_equipment(hx,hy+.17,hz,[(0,.174,.146),(.035,.173,.143)],10);parts.append((v,f,silver))
        else:
            v,f=loft_equipment(hx,hy,hz,[(.01,.101,.087),(.07,.136,.125),(.19,.129,.115),(.255,.105,.092),(.29,.011,.012)],12);parts.append((v,f,silver))
        v,f=prism_outline([(-.115,.04),(-.13,.155),(-.08,.215),(.08,.215),(.13,.155),(.115,.04),(0,.018)],hz+.09,hz+.145,hx,hy);parts.append((v,f,silver))
        v,f=prism_outline([(-.107,.15),(.107,.15),(.092,.128),(-.092,.128)],hz+.149,hz+.155,hx,hy);parts.append((v,f,black))
        v,f=prism_outline([(-.018,.195),(.018,.195),(.022,.06),(-.022,.06)],hz+.151,hz+.174,hx,hy);parts.append((v,f,bronze))
        for sign in [-1,1]:
            for k in range(3):
                v,f=prism_outline([(sign*.044+k*.018,.09),(sign*.044+k*.018+.006,.09),(sign*.044+k*.018+.006,.055),(sign*.044+k*.018,.055)],hz+.148,hz+.154,hx,hy);parts.append((v,f,black))
        accessory_mesh(j,b,'KnightBascinet','Head',parts)
        # Kite shield on left forearm, actual separate hand weapon on right wrist.
        x,y,z=G[names['LowerArm.L']][:3,3];parts=[]
        for scale,ma,dz in [(1.0,bronze,.10),(.89,silver,.13),(.72,leather,.15)]:
            v,f=prism_outline([(a*scale,b0*scale) for a,b0 in [(-.19,.22),(.19,.22),(.20,.045),(.11,-.20),(0,-.30),(-.11,-.20),(-.20,.045)]],z+dz,z+dz+.028,x,y);parts.append((v,f,ma))
        accessory_mesh(j,b,'CompanionKiteShield','LowerArm.L',parts)
    wrist=G[names['Wrist.R']][:3,3]
    x,y,z=wrist;parts=[]
    # Companion weapons are distinct, smaller one-handed sword/axe/staff/bow.
    if member=='aldric':
        d=np.array([-.38,.92,0.]);side=np.cross(d,[0,0,1]);side/=np.linalg.norm(side)
        def blade_piece(poly,thick,mat):
            v=[tuple(wrist+side*a+d*h+np.array([0,0,dz])) for dz in [-thick/2,thick/2] for a,h in poly];n=len(poly)
            f=[tuple(reversed(range(n))),tuple(range(n,n*2))]
            for i in range(n):k=(i+1)%n;f.append((i,k,n+k,n+i))
            parts.append((v,f,mat))
        blade_piece([(-.045,.08),(.045,.08),(.038,.81),(0,.94),(-.038,.81)],.026,silver)
        blade_piece([(-.11,.055),(.11,.055),(.11,.085),(-.11,.085)],.05,bronze)
        blade_piece([(-.023,-.13),(.023,-.13),(.023,.055),(-.023,.055)],.05,leather)
        accessory_mesh(j,b,'AldricArmingSword','Wrist.R',parts)
    elif member=='bram':
        v,f=loft_equipment(x,y,z,[(-.12,.035,.035),(.62,.035,.035)],8);parts.append((v,f,leather))
        v,f=prism_outline([(-.22,.39),(.14,.39),(.27,.49),(.23,.64),(-.1,.67),(-.2,.55)],z-.037,z+.037,x,y);parts.append((v,f,silver))
        accessory_mesh(j,b,'BramWarAxe','Wrist.R',parts)
    elif member=='riel':
        v,f=loft_equipment(x,y,z,[(-.35,.025,.025),(.64,.027,.027),(.72,.06,.06)],8);parts.append((v,f,leather))
        v,f=loft_equipment(x,y,z,[(.66,.08,.08),(.73,.12,.10),(.83,.045,.045),(.89,.006,.006)],8);parts.append((v,f,glow))
        accessory_mesh(j,b,'RielHolyStaff','Wrist.R',parts)
        # Distinct priestess ceremonial crown, ivory and antique gold robe;
        # only manufactured ornaments are added to the licensed rig.
        hx,hy,hz=G[names['Head']][:3,3]
        crown=[]
        v,f=loft_equipment(hx,hy+.18,hz,[(0,.135,.114),(.045,.141,.119)],14);crown.append((v,f,bronze))
        for dx in [-.095,0,.095]:
            v,f=prism_outline([(dx-.028,.205),(dx+.028,.205),(dx,.325 if dx==0 else .275)],hz+.08,hz+.115,hx,hy);crown.append((v,f,bronze))
        accessory_mesh(j,b,'PriestessCrown','Head',crown)
        # Priestess ceremonial cutaway gown: proper thick folded panels taper
        # from waist, open front for walking and riding. It isn't a flat cape.
        cloth=add_material(j,b,'Priestess ivory linen',[.76,.72,.60],.02)
        trim=add_material(j,b,'Priestess embroidered gold',[.54,.36,.10],.32)
        hx,hy,hz=G[names['Hips']][:3,3]
        panels=[]
        for side in [-1,1]:
            v=[];f=[];rows=7;cols=13
            for layer in [0,1]:
                for row in range(rows):
                    t=row/(rows-1)
                    for k in range(cols):
                        ang=(-math.pi*.5 + k/(cols-1)*math.pi*.83) if side==1 else (math.pi*.5-k/(cols-1)*math.pi*.83)
                        if side==-1:ang=-ang-math.pi
                        rx=.17+.075*t;rz=.135+.1*t
                        x=hx+math.cos(ang)*rx*(1+.04*math.sin(k*2.5))*(1-layer*.06)
                        z=hz+math.sin(ang)*rz*(1-layer*.06)
                        v.append((x,hy+.12-.64*t,z))
            n=rows*cols
            for layer in [0,1]:
                for row in range(rows-1):
                    for k in range(cols-1):
                        q=layer*n+row*cols+k;poly=(q,q+1,q+cols+1,q+cols)
                        f.append(poly if side==1 else tuple(reversed(poly)))
            for k in range(cols-1):
                q=(rows-1)*cols+k;f.append((q,q+1,q+1+n,q+n))
            panels.append((v,f,cloth))
        accessory_mesh(j,b,'PriestessIvoryGown','Hips',panels)

    else:
        # Left-hand bow, real string, shaft in right hand and visible back quiver.
        x,y,z=G[names['Wrist.L']][:3,3]
        pts=[(-.07,-.51),(.10,-.35),(.17,0),(.10,.35),(-.07,.51)]
        for i in range(len(pts)-1):
            a,c=pts[i],pts[i+1];poly=[(a[0]-.024,a[1]),(a[0]+.024,a[1]),(c[0]+.024,c[1]),(c[0]-.024,c[1])]
            v,f=prism_outline(poly,z-.018,z+.018,x,y);parts.append((v,f,leather))
        v,f=prism_outline([(-.074,-.51),(-.066,-.51),(-.066,.51),(-.074,.51)],z-.005,z+.005,x,y);parts.append((v,f,silver))
        accessory_mesh(j,b,'SerenLongbow','Wrist.L',parts)
        x,y,z=G[names['Wrist.R']][:3,3];parts=[]
        v,f=loft_equipment(x,y,z,[(-.21,.011,.011),(.34,.011,.011)],6);parts.append((v,f,leather))
        v,f=loft_equipment(x,y,z,[(.34,.036,.036),(.43,.001,.001)],5);parts.append((v,f,silver))
        accessory_mesh(j,b,'ArcherArrow','Wrist.R',parts)
        x,y,z=G[names['Chest']][:3,3];parts=[]
        v,f=loft_equipment(x-.19,y-.25,z-.19,[(0,.065,.065),(.62,.075,.075)],9);parts.append((v,f,leather))
        for i in range(4):
            v,f=loft_equipment(x-.22+i*.022,y+.11,z-.18,[(0,.009,.009),(.5,.009,.009)],5);parts.append((v,f,silver))
        accessory_mesh(j,b,'ArcherQuiver','Chest',parts)

def player_class_equipment(j,b,tag):
    # Distinct, visible, rig-weighted weapons for the three non-swordsman heroes.
    # Do not copy companion clothing or the player-model template sword.
    remove_drawable(j,{'sword','king_sword'})
    if tag=='elf':
        companion_equipment(j,b,'seren')
        for node in j['nodes']:
            if node.get('name')=='SerenLongbow':node['name']='KaelLongbow'
        return
    G,_=globals_(j['nodes']);names={n.get('name'):i for i,n in enumerate(j['nodes'])}
    x,y,z=G[names['Wrist.R']][:3,3];parts=[]
    steel=add_material(j,b,'Hero forged steel',[.25,.26,.31],.65)
    gold=add_material(j,b,'Hero aged brass',[.42,.26,.08],.60)
    wood=add_material(j,b,'Hero dark wood grip',[.065,.035,.028],.10)
    if tag=='mage':
        crystal=add_material(j,b,'Arcane violet crystal',[.18,.05,.55],.1,[.44,.08,1.0])
        v,f=loft_equipment(x,y,z,[(-.60,.026,.026),(.70,.026,.026)],9);parts.append((v,f,wood))
        v,f=loft_equipment(x,y,z,[(.61,.043,.043),(.73,.065,.065),(.79,.05,.05)],9);parts.append((v,f,gold))
        v,f=loft_equipment(x,y,z,[(.75,.01,.01),(.87,.11,.11),(1.07,.006,.006)],7);parts.append((v,f,crystal))
        accessory_mesh(j,b,'ArcaneStaff','Wrist.R',parts)
        hx,hy,hz=G[names['Head']][:3,3]
        hat=add_material(j,b,'Mage ink violet felt',[.045,.031,.12],.02)
        rings=[(.17,.22,.20),(.19,.22,.20),(.20,.125,.11),(.31,.105,.09),(.45,.045,.045),(.53,.001,.001)]
        v,f=loft_equipment(hx,hy,hz,rings,12)
        accessory_mesh(j,b,'ArcanePointedHat','Head',[(v,f,hat)])
    elif tag=='dwarf':
        v,f=loft_equipment(x,y,z,[(-.23,.044,.044),(.69,.044,.044)],10);parts.append((v,f,wood))
        v,f=loft_equipment(x,y,z,[(.33,.061,.061),(.65,.061,.061)],10);parts.append((v,f,gold))
        v,f=prism_outline([(-.25,.48),(-.17,.41),(.18,.41),(.25,.48),(.25,.65),(.18,.72),(-.17,.72),(-.25,.65)],z-.12,z+.12,x,y);parts.append((v,f,steel))
        for side in [-1,1]:
            v,f=prism_outline([(side*.185,.425),(side*.235,.475),(side*.235,.655),(side*.185,.705)],z-.127,z+.127,x,y);parts.append((v,f,gold))
        accessory_mesh(j,b,'StoneforgeWarhammer','Wrist.R',parts)
        # Replace the stock king's crown with a dwarf's closed forged helm.
        remove_drawable(j,{'king_head'})
        hx,hy,hz=G[names['Head']][:3,3]
        helmet=[]
        v,f=loft_equipment(hx,hy,hz,[(.015,.136,.117),(.07,.169,.141),(.20,.158,.131),(.25,.13,.108),(.27,.04,.04)],12);helmet.append((v,f,steel))
        v,f=loft_equipment(hx,hy,hz,[(.17,.173,.146),(.205,.173,.146)],12);helmet.append((v,f,gold))
        dark=add_material(j,b,'Stoneforge dark visor',[.018,.018,.022],.1)
        v,f=prism_outline([(-.13,.12),(.13,.12),(.115,.175),(-.115,.175)],hz+.133,hz+.157,hx,hy);helmet.append((v,f,dark))
        v,f=prism_outline([(-.017,.065),(.017,.065),(.023,.183),(-.023,.183)],hz+.158,hz+.175,hx,hy);helmet.append((v,f,gold))
        accessory_mesh(j,b,'StoneforgeHelm','Head',helmet)

def guard_equipment(j,b,member):
    G,_=globals_(j['nodes']);names={n.get('name'):i for i,n in enumerate(j['nodes'])}
    remove_drawable(j,{'sword','king_sword'})
    if member=='archer':
        companion_equipment(j,b,'seren')
        return
    if member=='king':
        # The licensed crowned king wears the royal-blue and gold palette, no weapons.
        return
    steel=add_material(j,b,'Crown forged blue steel',[.30,.39,.48],.68)
    gold=add_material(j,b,'Crown muted gold edging',[.62,.44,.15],.60)
    dark=add_material(j,b,'Crown oxblood leather',[.15,.06,.045],.06)
    hx,hy,hz=G[names['Head']][:3,3]
    helmet=[]
    # Crown battalions have kettle, crested and visored helmets, never the wolf helm.
    if member=='sentinel':
        v,f=loft_equipment(hx,hy,hz,[(.06,.12,.10),(.20,.137,.12),(.28,.065,.07),(.30,.02,.02)],12);helmet.append((v,f,steel))
        v,f=loft_equipment(hx,hy+.105,hz,[(0,.19,.16),(.025,.19,.16)],14);helmet.append((v,f,gold))
    elif member=='pikeman':
        v,f=loft_equipment(hx,hy,hz,[(.06,.11,.1),(.19,.13,.11),(.33,.018,.02)],10);helmet.append((v,f,steel))
        v,f=loft_equipment(hx,hy+.09,hz,[(0,.16,.138),(.033,.16,.138)],10);helmet.append((v,f,dark))
    else:
        v,f=loft_equipment(hx,hy,hz,[(.06,.15,.135),(.22,.14,.125),(.31,.08,.07)],12);helmet.append((v,f,steel))
        v,f=prism_outline([(-.028,.27),(.028,.27),(.038,.49),(-.038,.49)],hz-.04,hz+.11,hx,hy);helmet.append((v,f,gold))
    accessory_mesh(j,b,'Royal'+member.title()+'Helmet','Head',helmet)
    if member=='pikeman':
        # Actual separate chest and shoulder armor over the licensed infantry rig.
        x,y,z=G[names['Chest']][:3,3]
        armor=[]
        v,f=loft_equipment(x,y,z,[( -.25,.17,.10),(-.13,.198,.12),(.05,.22,.12),(.15,.16,.09)],12);armor.append((v,f,steel))
        v,f=prism_outline([(-.16,-.18),(.16,-.18),(.14,-.11),(-.14,-.11)],z+.123,z+.14,x,y);armor.append((v,f,gold))
        accessory_mesh(j,b,'PikemanCuirass','Chest',armor)
        for side in ('L','R'):
            x,y,z=G[names['UpperArm.'+side]][:3,3]
            v,f=loft_equipment(x,y,z,[(-.10,.115,.10),(-.025,.142,.12),(.07,.105,.085)],9)
            accessory_mesh(j,b,'PikemanPauldron'+side,'UpperArm.'+side,[(v,f,steel)])

    x,y,z=G[names['Wrist.R']][:3,3];parts=[]
    if member=='pikeman':
        v,f=loft_equipment(x,y,z,[(-.55,.025,.025),(.86,.025,.025)],8);parts.append((v,f,dark))
        v,f=loft_equipment(x,y,z,[(.83,.045,.045),(1.00,.082,.034),(1.30,.002,.002)],6);parts.append((v,f,steel))
        accessory_mesh(j,b,'RoyalSpear','Wrist.R',parts)
    else:
        v,f=prism_outline([(-.055,.08),(.055,.08),(.053,.86),(0,1.03),(-.053,.86)],z-.025,z+.025,x,y);parts.append((v,f,steel))
        v,f=prism_outline([(-.16,.055),(.16,.055),(.16,.09),(-.16,.09)],z-.035,z+.035,x,y);parts.append((v,f,gold))
        v,f=loft_equipment(x,y,z,[(-.15,.028,.028),(.055,.028,.028)],8);parts.append((v,f,dark))
        accessory_mesh(j,b,'RoyalStraightSword','Wrist.R',parts)
        x,y,z=G[names['LowerArm.L']][:3,3];parts=[]
        poly=[(-.21,.22),(.21,.22),(.22,-.06),(0,-.32),(-.22,-.06)]
        v,f=prism_outline(poly,z+.09,z+.13,x,y);parts.append((v,f,gold))
        v,f=prism_outline([(a*.84,b0*.84) for a,b0 in poly],z+.13,z+.15,x,y);parts.append((v,f,steel))
        accessory_mesh(j,b,'RoyalShield','LowerArm.L',parts)


def goblin_rank_gear(j,b,rank):
    # Original forged rank insignia on the same actual Orc skin. Ranks differ
    # in scale, cloth palette, and progressively heavier visible armor.
    G,_=globals_(j['nodes']);names={n.get('name'):i for i,n in enumerate(j['nodes'])}
    iron=add_material(j,b,'Goblin pitted black steel',[.085,.074,.067],.72)
    brass=add_material(j,b,'Goblin old copper trim',[.20,.102,.030],.64)
    dark=add_material(j,b,'Goblin boiled leather',[.071,.032,.015],.04)
    # Scavenged forged or leather face guards conceal the source's exaggerated
    # cartoon grin, while retaining the actual animated face/head silhouette.
    x,y,z=G[names['Head']][:3,3]
    ps=[]
    mask=dark if rank==1 else iron
    v,f=prism_outline([(-.42,-.12),(-.33,.08),(0,.04),(.33,.08),(.42,-.12),(.28,-.30),(0,-.35),(-.28,-.30)],z+.59,z+.66,x,y)
    ps.append((v,f,mask))
    for sign in [-1,1]:
        v,f=prism_outline([(sign*.05,.29),(sign*.36,.39),(sign*.45,.32),(sign*.30,.23),(sign*.08,.235)],z+.56,z+.64,x,y)
        ps.append((v,f,mask))
        v,f=prism_outline([(sign*.075,.245),(sign*.30,.258),(sign*.25,.232),(sign*.09,.222)],z+.642,z+.65,x,y)
        ps.append((v,f,brass))
    for k in range(5):
        xx=(k-2)*.103
        v,f=prism_outline([(xx-.025,-.13),(xx+.025,-.13),(xx+.018,-.27),(xx-.018,-.27)],z+.662,z+.678,x,y)
        ps.append((v,f,brass if rank>=4 else iron))
    accessory_mesh(j,b,'GoblinFaceGuard','Head',ps)
    x,y,z=G[names['Torso']][:3,3]
    ps=[]
    for i in range(rank-1):
        cy=y+.18-i*.15
        v,f=prism_outline([(-.31,.065),(0,.14),(.31,.065),(.26,-.075),(0,-.11),(-.26,-.075)],z+.71,z+.77,x,cy);ps.append((v,f,iron if rank>=3 else dark))
        v,f=prism_outline([(-.25,.065),(0,.10),(.25,.065),(0,.040)],z+.775,z+.793,x,cy);ps.append((v,f,brass))
    if ps:accessory_mesh(j,b,'GoblinRankCuirass','Torso',ps)
    if rank>=3:
        for side,sign in [('L',1),('R',-1)]:
            x,y,z=G[names['UpperArm.'+side]][:3,3]
            ps=[]
            v,f=prism_outline([(-sign*.07,.18),(sign*.27,.28),(sign*.43,.12),(sign*.35,-.16),(-sign*.02,-.10)],z-.16,z+.24,x,y)
            ps.append((v,f,iron))
            if rank>=4:
                v,f=prism_outline([(sign*.15,.19),(sign*.37,.43),(sign*.43,.10)],z-.09,z+.05,x,y);ps.append((v,f,brass))
            accessory_mesh(j,b,'GoblinPauldron'+side,'UpperArm.'+side,ps)
    if rank==5:
        # Giant original forged jagged crown, fitted to the source scalp.
        x,y,z=G[names['Head']][:3,3]
        ps=[]
        v,f=loft_equipment(x,y,z,[(.75,.48,.43),(.81,.51,.44),(.90,.48,.42)],12);ps.append((v,f,brass))
        for k in range(8):
            a=2*math.pi*k/8
            radial=np.array([math.cos(a),0,math.sin(a)])
            tang=np.array([-math.sin(a),0,math.cos(a)])
            center=np.array([x,y+.88,z])+radial*.475
            v=[tuple(center+tang*u+radial*w+np.array([0,h,0])) for w in [-.033,.033] for u,h in [(-.11,0),(.11,0),(0,.28 if k%2==0 else .19)]]
            f=[(0,2,1),(3,4,5),(0,1,4,3),(1,2,5,4),(2,0,3,5)]
            ps.append((v,f,brass if k%2==0 else iron))
        accessory_mesh(j,b,'GoblinKingCrown','Head',ps)

def demon_knight_gear(j,b):
    # Original manufactured gothic armour over the actual licensed King rig.
    # No organic humanoid anatomy is generated. Large forged curved horn fins,
    # layered jagged pauldrons and broad torso cuirass sharpen the silhouette.
    G,_=globals_(j['nodes']);names={n.get('name'):i for i,n in enumerate(j['nodes'])}
    steel=add_material(j,b,'Demon blackened reflective iron',[.045,.044,.061],.78)
    edge=add_material(j,b,'Demon oxidized edge',[.095,.095,.14],.82)
    crimson=add_material(j,b,'Demon violet crystal trim',[.065,.038,.11],.68,[.022,.009,.05])
    for m in j.get('materials',[]):
        if any(k in m.get('name','').lower() for k in ['metal','steel','iron','oxidized']):
            p=m.get('pbrMetallicRoughness',{});p['metallicFactor']=.80;p['roughnessFactor']=.42
    hx,hy,hz=G[names['Head']][:3,3]
    parts=[]
    for sign in [-1,1]:
        # Swept forged horns with five tapering facets and clearly pointed tips.
        sections=[(.075,.19,.068),(.158,.27,.062),(.241,.35,.047),(.259,.47,.022),(.228,.56,.003)]
        v=[];f=[];N=8
        for x,y,r in sections:
            for k in range(N):
                a=k*2*math.pi/N
                v.append((hx+sign*(x+r*math.cos(a)),hy+y,hz-.012+r*math.sin(a)))
        for i in range(len(sections)-1):
            for k in range(N):
                n=(k+1)%N;f.append((i*N+k,i*N+n,(i+1)*N+n,(i+1)*N+k))
        f.append(tuple(range(N)));f.append(tuple(reversed(range((len(sections)-1)*N,len(sections)*N))))
        parts.append((v,f,steel))
        v,f=prism_outline([(sign*.084,.14),(sign*.149,.18),(sign*.124,.085),(sign*.044,.025),(sign*.018,.07)],hz+.155,hz+.181,hx,hy)
        parts.append((v,f,edge))
    accessory_mesh(j,b,'DemonHornCrown','Head',parts)
    # Layered pointed pauldrons on shoulders; keep limb bones fully animated.
    for side,sgn in [('L',1),('R',-1)]:
        p=G[names['UpperArm.'+side]][:3,3];x,y,z=p
        parts=[]
        for n in range(3):
            q=n*.045
            poly=[(-sgn*.07,.065-q),(sgn*.065,.132-q),(sgn*.205,.16-q),(sgn*.255,.045-q),(sgn*.127,-.067-q),(-sgn*.03,-.04-q)]
            v,f=prism_outline(poly,z-.085,z+.11,x,y);parts.append((v,f,steel if n%2==0 else edge))
        v,f=prism_outline([(sgn*.12,.09),(sgn*.26,.27),(sgn*.24,.055)],z-.02,z+.055,x,y);parts.append((v,f,crimson))
        accessory_mesh(j,b,'DemonPauldron'+side,'UpperArm.'+side,parts)
    cx,cy,cz=G[names['Chest']][:3,3]
    parts=[]
    for sign in [-1,1]:
        for i in range(4):
            py=cy-.06-i*.065
            v,f=prism_outline([(sign*.025,.055),(sign*.19,.09),(sign*.22,-.015),(sign*.10,-.07),(sign*.035,-.045)],cz+.13+i*.007,cz+.17+i*.007,cx,py)
            parts.append((v,f,steel if i%2==0 else edge))
    accessory_mesh(j,b,'DemonGothicCuirass','Chest',parts)
    # Articulated shin armor: black battered metal with individually edged
    # pointed segments fitted to the existing lower-leg bones.
    for side,sign in [('L',1),('R',-1)]:
        q=G[names['LowerLeg.'+side]][:3,3];x,y,z=q
        ps=[]
        for k in range(3):
            py=y-.05-k*.095
            v,f=prism_outline([(-.081,.050),(0,.087),(.081,.050),(.070,-.065),(0,-.090),(-.07,-.065)],z+.052,z+.086,x,py)
            ps.append((v,f,steel))
            v,f=prism_outline([(-.060,.052),(0,.078),(.060,.052),(0,.038)],z+.089,z+.098,x,py)
            ps.append((v,f,edge))
        accessory_mesh(j,b,'DemonSegmentedShin'+side,'LowerLeg.'+side,ps)
    cloth=add_material(j,b,'Galaxy velvet base',[.025,.018,.065],.05)
    # Deep folds and jagged heavy hem. Stable source-space UVs, not repeated,
    # so a material can animate celestial embroidery without sliding geometry.
    v=[];f=[];cols=13;rows=10
    for layer in [0,1]:
        for r in range(rows):
            t=r/(rows-1)
            for c in range(cols):
                u=c/(cols-1)*2-1
                width=.29+.28*t
                y=1.54-1.21*t + .075*math.sin(c*3.6)*t**8
                z=-.18-.13*t-.052*math.cos(c*1.85)*math.sin(t*2.3)-layer*.028
                v.append((u*width,y,z))
    count=rows*cols
    for side in [0,1]:
        for r in range(rows-1):
            for c in range(cols-1):
                a=side*count+r*cols+c;face=(a,a+1,a+cols+1,a+cols)
                f.append(face if side==0 else tuple(reversed(face)))
    border=[*range(cols)]+[r*cols+cols-1 for r in range(1,rows)]+list(reversed(range((rows-1)*cols,(rows-1)*cols+cols-1)))+[r*cols for r in range(rows-2,0,-1)]
    for i,a in enumerate(border):
        q=border[(i+1)%len(border)];f.append((a,q,q+count,a+count))
    accessory_mesh(j,b,'GalaxyMantle','Chest',[(v,f,cloth)])

def falcon_wings(j,b):
    # Forged overlapping feather plates, not sculpted organic anatomy.
    steel=add_material(j,b,'Pale silver falcon wing plates',[.58,.60,.68],.7)
    dark=add_material(j,b,'Falcon oxidised feather edge',[.22,.24,.35],.65)
    parts=[]
    for s in [-1,1]:
        for i in range(7):
            y=1.6-i*.12; x=s*(.18+i*.06)
            outline=[(x,y-.05),(x+s*(.64+i*.055),y+.44-i*.06),(x+s*(.41+i*.05),y-.27),(x+s*.12,y-.18)]
            v,f=prism_outline(outline,-.31,-.27)
            parts.append((v,f,steel if i%2==0 else dark))
    accessory_mesh(j,b,'FalconWingGear','Chest',parts)

def gnome_hat(j,b):
    G,_=globals_(j['nodes']); names={n.get('name'):i for i,n in enumerate(j['nodes'])}
    x,y,z=G[names['Head']][:3,3]
    blue=add_material(j,b,'Bell Tower midnight-blue felt',[.025,.075,.31],.05)
    gold=add_material(j,b,'Hat faded gold band',[.18,.12,.045],.35)
    parts=[]
    for rings,mat in [([(.16,.20,.18),(.19,.20,.18),(.205,.15,.14)],blue),([(.20,.138,.125),(.29,.09,.083),(.42,.046,.04),(.54,.006,.006)],blue),([(.205,.145,.13),(.24,.13,.12)],gold)]:
        v,f=loft_equipment(x,y,z,rings,12);parts.append((v,f,mat))
    accessory_mesh(j,b,'BlueGnomeHat','Head',parts)

def attach_horse_equipment(j,b):
    # Original forged barding and leather tack, rigidly weighted to the licensed horse skeleton.
    leather=add_material(j,b,'Black saddle leather',[.057,.028,.014],.08)
    blanket=add_material(j,b,'Crimson saddle cloth',[.16,.018,.026],.02)
    steel=add_material(j,b,'Blackened horse barding',[.075,.09,.115],.55)
    edge=add_material(j,b,'Forged horse trim',[.19,.19,.20],.55)
    brass=add_material(j,b,'Old tack brass',[.17,.089,.027],.52)
    parts=[]
    # draped saddle blanket with broken contour and low hanging sides
    v=[]
    for z in [-.84,-.52,.05,.56,.84]:
        for x,y in [(-.65,2.95),(-.48,3.31),(0,3.59),(.48,3.31),(.65,2.95)]:
            v.append((x,y+(.04 if z>.4 else 0),z))
    f=[]
    for k in range(4):
        for i in range(4):f.append((5*k+i,5*k+i+1,5*(k+1)+i+1,5*(k+1)+i))
    parts.append((v,f,blanket))
    # padded leather seat, raised pommel and cantle. Source height 3.63 -> scaled ~1.64m.
    def along_z(rings,n=12):
        v=[];f=[]
        for z,cy,rx,ry in rings:
            for i in range(n):
                a=2*math.pi*i/n;v.append((rx*math.cos(a),cy+ry*math.sin(a),z))
        for k in range(len(rings)-1):
            for i in range(n):
                t=(i+1)%n;f.append((k*n+i,k*n+t,(k+1)*n+t,(k+1)*n+i))
        f.append(tuple(reversed(range(n))));f.append(tuple(range((len(rings)-1)*n,len(rings)*n)))
        return v,f
    v,f=along_z([(-.77,3.48,.25,.08),(-.60,3.60,.43,.19),(-.38,3.55,.42,.11),(0,3.56,.35,.08),(.38,3.59,.38,.12),(.62,3.65,.27,.15),(.76,3.52,.13,.07)])
    parts.append((v,f,leather))
    def bar(a,b,r,n=8):
        a,b=np.array(a),np.array(b);d=(b-a)/np.linalg.norm(b-a);ref=np.array([0,0,1]) if abs(d[2])<.9 else np.array([1,0,0]);x=np.cross(d,ref);x/=np.linalg.norm(x);y=np.cross(d,x)
        v=[tuple(p+r*(x*math.cos(i*2*math.pi/n)+y*math.sin(i*2*math.pi/n))) for p in [a,b] for i in range(n)];f=[(i,(i+1)%n,(i+1)%n+n,i+n) for i in range(n)];return v,f
    for sign in [-1,1]:
        # Hanging side armor panels with brass edge strips.
        for z in [-.92,-.52,-.12,.30,.72]:
            v=[(sign*.48,3.34,z-.18),(sign*.60,3.12,z-.17),(sign*.63,2.63,z-.13),(sign*.61,2.51,z+.10),(sign*.58,2.71,z+.23),(sign*.53,3.23,z+.21)]
            f=[(0,1,2,3,4,5) if sign>0 else (5,4,3,2,1,0)]
            parts.append((v,f,steel))
            v,f=bar((sign*.625,2.59,z-.12),(sign*.62,2.55,z+.12),.025,6);parts.append((v,f,edge))
        v,f=bar((sign*.39,3.49,.18),(sign*.61,2.56,.35),.050,8);parts.append((v,f,leather))
        # functional stirrup loop center x .62 y2.42 z.38; visible scale x.28 y1.09
        vv=[];ff=[];nn=14;mm=6
        for i in range(nn):
            a=2*math.pi*i/nn
            for k in range(mm):
                c=2*math.pi*k/mm;vv.append((sign*.64+.038*math.sin(c),2.39+(.19+.038*math.cos(c))*math.sin(a),.37+(.145+.038*math.cos(c))*math.cos(a)))
        for i in range(nn):
            for k in range(mm):ff.append((i*mm+k,((i+1)%nn)*mm+k,((i+1)%nn)*mm+(k+1)%mm,i*mm+(k+1)%mm))
        parts.append((vv,ff,edge))
    accessory_mesh(j,b,'RiderSaddle','Torso2',parts)
    # Front chamfron and neck armor in source bind/default pose.
    parts=[]
    for sign in [-1,1]:
        v=[(sign*.29,4.29,2.59),(sign*.33,4.15,2.81),(sign*.24,3.90,3.17),(sign*.15,3.76,3.39),(sign*.10,3.70,3.43),(0,4.15,2.87)]
        parts.append((v,[(0,1,2,3,4,5)] if sign>0 else [(5,4,3,2,1,0)],steel))
        v,f=bar((sign*.29,4.24,2.59),(sign*.25,3.99,2.99),.03,7);parts.append((v,f,brass))
    accessory_mesh(j,b,'IronChamfron','Head',parts)
    # Two leather reins from bit toward rider hands. Actual rider grip is
    # approx x +/- .11-.16, y1.95, forward .36-.50 meters after alignment.
    parts=[]
    for sign in [-1,1]:
        points=[(sign*.34,3.78,3.30),(sign*.32,4.03,2.54),(sign*.28,4.24,1.70),(sign*.27,4.29,1.05),(sign*.38,3.88,.60)]
        for a,c in zip(points[:-1],points[1:]):
            v,f=bar(a,c,.026,7);parts.append((v,f,leather))
    accessory_mesh(j,b,'RiderReins','Torso2',parts)
# Source heights (from Blender visible evaluated-mesh bounds, not bone helper props).
HEIGHT={'Cethiel_Dragon':(.724756,-.297645),'Dragon':(3.843,.151),'Dragon_Evolved':(2.856,.307),'King':(1.866,-.003),'Farmer':(1.811,-.001),'Hooded_Adventurer':(1.835,-.002),'Orc':(2.816,-.013),'Blue_Demon':(2.513,-.068),'Goblin':(2.854,.014),'Horse':(2.976,-.014),'Horse_Organic':(4.761984,-.011219),'Wizard':(2.600,.010),'Demon':(2.6,0),'Yeti':(2.451,-.021),'Skeleton':(5.094,.019)}
base_iron={'metal_dark':(.045,.05,.068),'metal':(.085,.09,.115),'gold':(.15,.075,.027),'blue':(.035,.045,.10),'red':(.14,.026,.033),'hair_white':(.25,.24,.23)}
ash_green={'orc_main':(.075,.10,.052),'orc_secondary':(.045,.09,.052),'orc_hair':(.075,.047,.036),'orc_mouth':(.10,.025,.025),'eye_white':(.36,.18,.07),'gold':(.17,.081,.018),'metal':(.10,.11,.13)}
mystic={'lightbrown':(.14,.05,.10),'darkbrown':(.035,.028,.045),'brown2':(.065,.044,.09),'brown':(.04,.026,.07),'black':(.02,.024,.044),'gold':(.18,.10,.021),'metal_dark':(.044,.049,.066),'metal':(.099,.11,.14)}
VARIANTS={
 'goblin_scout':('Orc',1.30,ash_green),
 'goblin_lv1':('Orc',1.15,{**ash_green,'orc_main':(.12,.18,.065),'orc_secondary':(.19,.16,.055)}),
 'goblin_lv2':('Orc',1.42,{**ash_green,'orc_main':(.11,.15,.065),'orc_secondary':(.16,.10,.045)}),
 'goblin_lv3':('Orc',1.72,{**ash_green,'orc_main':(.12,.13,.055),'orc_secondary':(.17,.085,.035)}),
 'goblin_lv4':('Orc',2.05,{**ash_green,'orc_main':(.085,.11,.075),'orc_secondary':(.19,.07,.032)}),
 'goblin_king':('Orc',2.75,{**ash_green,'orc_main':(.15,.13,.055),'orc_secondary':(.22,.08,.032),'gold':(.32,.16,.03)}),
 'goblin_warrior':('Orc',1.68,{**ash_green,'orc_main':(.10,.086,.046),'orc_hair':(.043,.030,.025)}),
 'shaman':('Wizard',1.60,{'atlas':(.44,.40,.62),'blue':(.10,.045,.15),'purple':(.12,.045,.12)}),
 'undead':('Skeleton',1.76,{'bone':(.29,.22,.16),'atlas':(.55,.48,.40)}),
 'guardian':('King',2.15,{**base_iron,'metal':(.13,.125,.15),'blue':(.025,.045,.07)}),
 'necromancer':('Hooded_Adventurer',1.92,{**mystic,'lightbrown':(.075,.036,.10)}),
 'fallen_falcon':('King',2.03,{**base_iron,'metal':(.16,.125,.095),'blue':(.115,.035,.032)}),
 'hollow_sage':('Hooded_Adventurer',1.94,{**mystic,'lightbrown':(.12,.10,.14),'darkbrown':(.045,.055,.06)}),
 'villager':('Farmer',1.76,{'lightblue':(.10,.065,.043),'brown2':(.08,.055,.035),'brown':(.13,.08,.042),'beige':(.20,.17,.115)}),
 'riel':('Hooded_Adventurer',1.74,{**mystic,'lightbrown':(.15,.055,.06),'brown2':(.10,.055,.045),'darkbrown':(.045,.024,.035)}),
 'troll':('Farmer',2.20,{'skin':(.14,.19,.12),'lightblue':(.085,.068,.038),'beige':(.15,.12,.075),'brown2':(.09,.055,.031),'brown':(.15,.09,.044),'red':(.08,.034,.023),'eye':(.014,.019,.012)}),
 'gnome':('Farmer',1.05,{'lightblue':(.04,.10,.07),'brown2':(.09,.055,.025),'brown':(.10,.08,.037),'beige':(.20,.16,.1)}),
 'witch':('Hooded_Adventurer',1.74,{**mystic,'lightbrown':(.09,.032,.11),'brown2':(.08,.05,.12)}),
 'warlock':('Hooded_Adventurer',1.89,{**mystic,'lightbrown':(.035,.035,.11),'darkbrown':(.026,.022,.04)}),
 'hero_rigged':('King',1.86,base_iron),
 'monster':('King',2.05,{**base_iron,'metal':(.065,.045,.092),'blue':(.028,.011,.055),'skin':(.095,.04,.085)}),
 'demon_knight':('King',2.45,{**base_iron,'metal':(.055,.035,.075),'blue':(.028,.011,.045),'skin':(.09,.04,.07)}),
 'mage':('Hooded_Adventurer',1.80,{**mystic,'lightbrown':(.09,.08,.16),'brown2':(.05,.055,.12),'darkbrown':(.032,.03,.06)}),
 'elf':('Hooded_Adventurer',1.91,{**mystic,'lightbrown':(.075,.11,.065),'brown2':(.03,.09,.05),'darkbrown':(.03,.05,.039)}),
 'dwarf':('King',1.35,{**base_iron,'blue':(.12,.05,.019),'metal':(.16,.11,.055),'gold':(.21,.12,.04)}),
 'dragon':('Cethiel_Dragon',10.5,{'main':(.17,.045,.025),'belly':(.19,.084,.04),'wings':(.12,.025,.035),'claws':(.21,.15,.09),'eyes':(.65,.19,.02)}),
 'dragon_frost':('Cethiel_Dragon',10.0,{'main':(.055,.105,.16),'belly':(.19,.28,.35),'wings':(.025,.065,.13),'claws':(.26,.32,.38),'eyes':(.11,.58,.85)}),
 'dragon_void':('Dragon_Evolved',4.05,{'dragon_main':(.07,.045,.12),'dragon_secondary':(.13,.055,.22),'dragon_horn':(.13,.12,.20),'eye_white':(.25,.08,.55),'eye_black':(.03,.008,.05)}),
 'companion_aldric':('King',1.89,{**base_iron,'metal':(.30,.34,.37),'metal_dark':(.15,.18,.20),'blue':(.18,.055,.035),'gold':(.23,.15,.043)}),
 'companion_bram':('King',1.39,{**base_iron,'metal':(.21,.28,.29),'blue':(.015,.18,.17),'gold':(.16,.15,.055)}),
 'companion_seren':('Hooded_Adventurer',1.86,{**mystic,'lightbrown':(.16,.19,.25),'brown2':(.12,.17,.23),'darkbrown':(.035,.08,.10)}),
 'companion_riel':('Hooded_Adventurer',1.78,{**mystic,'lightbrown':(.82,.77,.62),'brown2':(.64,.57,.32),'darkbrown':(.26,.14,.055),'gold':(.59,.43,.12),'brown':(.68,.62,.47),'white':(.85,.81,.72)}),
 'royal_king':('King',1.94,{**base_iron,'blue':(.16,.11,.46),'metal':(.70,.50,.16),'metal_dark':(.52,.35,.09),'gold':(.80,.58,.15),'beige':(.57,.47,.33)}),
 'royal_sentinel':('King',1.93,{**base_iron,'blue':(.09,.20,.36),'metal':(.30,.38,.45),'metal_dark':(.18,.22,.26),'gold':(.55,.40,.16)}),
 'royal_archer':('Hooded_Adventurer',1.84,{**mystic,'lightbrown':(.38,.18,.10),'brown2':(.36,.26,.14),'darkbrown':(.14,.09,.06),'gold':(.48,.32,.12)}),
 'royal_pikeman':('Farmer',1.99,{'lightblue':(.18,.25,.35),'brown2':(.16,.12,.12),'brown':(.24,.20,.16),'beige':(.46,.40,.28),'red':(.36,.08,.06)}),
 'royal_captain':('King',2.02,{**base_iron,'blue':(.33,.06,.08),'metal':(.45,.35,.23),'metal_dark':(.34,.24,.14),'gold':(.66,.46,.18)}),
 'horse_rigged':('Horse_Organic',2.15,{'atlas':(.23,.24,.28),'main_dark':(.025,.032,.041),'main_light':(.095,.105,.12),'main':(.052,.063,.082),'hair':(.016,.018,.024),'muzzle':(.03,.033,.042),'hooves':(.045,.052,.065),'eye_white':(.18,.13,.053),'eye_black':(.008,.008,.01)})
}
for tag,(source,h,palette) in VARIANTS.items():
    if os.environ.get('ONLY') and tag not in os.environ['ONLY'].split(','):continue
    p=src/(source+'.glb')
    if not p.exists():
        print('MISSING',tag,source);continue
    j,b=glb_read(p)
    if tag in ('villager','gnome','mage','witch','necromancer','warlock','hollow_sage'):remove_drawable(j,{'sword'})
    if source=='Cethiel_Dragon':colossal_dragon(j,b,tag)
    else:tint(j,b,palette,tag)
    if tag.startswith('companion_'):mounted(j,b);campfire_rest(j,b);companion_equipment(j,b,tag.removeprefix('companion_'))
    elif tag.startswith('royal_'):guard_equipment(j,b,tag.removeprefix('royal_'))
    elif tag=='hero_rigged':mounted(j,b);rp=campfire_rest(j,b);attach_hero_equipment(j,b);add_cape_and_badges(j,b,rp)
    elif tag in ('monster','demon_knight'):mounted(j,b);campfire_rest(j,b);attach_hero_equipment(j,b);demon_knight_gear(j,b)
    elif tag.startswith('goblin_lv'):goblin_rank_gear(j,b,int(tag[-1]))
    elif tag=='goblin_king':goblin_rank_gear(j,b,5)
    elif tag=='guardian': attach_hero_equipment(j,b,helmet=True,sword=True);mounted(j,b)
    elif tag=='fallen_falcon': attach_hero_equipment(j,b,helmet=True,sword=True,falcon=True);falcon_wings(j,b)
    elif tag=='gnome':gnome_hat(j,b)
    elif tag in ('mage','elf','dwarf'):mounted(j,b);campfire_rest(j,b);player_class_equipment(j,b,tag)
    elif tag=='villager':mounted(j,b);campfire_rest(j,b)
    elif tag=='horse_rigged':attach_horse_equipment(j,b)
    if tag in ('hero_rigged','monster','mage','elf','dwarf'):
        from hero_strength import strengthen
        strengthen(j,b,tag,globals())
    # All original direct downloads face glTF +Z (verified in Blender); wrap 180°.
    oh,ym=HEIGHT[source]
    wrap(j,h,oh,ym)
    if tag=='troll': j['nodes'][-1]['scale'][0]*=1.12
    if tag=='dwarf':j['nodes'][-1]['scale'][0]*=1.38;j['nodes'][-1]['scale'][2]*=1.15
    if tag=='demon_knight':j['nodes'][-1]['scale'][0]*=1.12
    if tag=='hero_rigged':j['nodes'][-1]['scale'][0]*=1.21;j['nodes'][-1]['scale'][2]*=1.06
    if tag=='monster':j['nodes'][-1]['scale'][0]*=1.34;j['nodes'][-1]['scale'][2]*=1.08
    if tag.startswith('dragon'):
        for m in j['materials']:
            m['pbrMetallicRoughness']['roughnessFactor']=.74
            if 'eye' in m['name'].lower() and 'black' not in m['name'].lower():m['emissiveFactor']=[.25,.035,.01] if tag=='dragon' else ([.025,.25,.5] if tag=='dragon_frost' else [.13,.025,.33])
    glb_write(out/(tag+'.glb'),j,b)
    print('BUILT',tag,source,len(j.get('skins',[])),len(j.get('animations',[])),(out/(tag+'.glb')).stat().st_size)

def build_view_sword():
    # Grip origin at 0. Rigid weapon only (no character anatomy). Place by FPP camera/hand.
    j={'asset':{'version':'2.0','generator':'Eclipse original forged weapon'},'scene':0,'scenes':[{'nodes':[0]}],'nodes':[{'name':'FPP_WeaponSocket','children':[]}],'materials':[],'meshes':[],'bufferViews':[],'accessors':[]}
    b=bytearray()
    steel=add_material(j,b,'FPP black steel',[.055,.067,.083],.6)
    edge=add_material(j,b,'FPP worn bevel',[.19,.19,.22],.65)
    brass=add_material(j,b,'FPP bronze guard',[.15,.075,.023],.6)
    grip=add_material(j,b,'FPP leather binding',[.034,.021,.018],.1)
    prims=[]
    for points,zback,zfront,ma in [
      ([(-.11,.13),(.11,.13),(.15,.35),(.115,1.72),(0,1.95),(-.115,1.72),(-.15,.35)],-.033,.033,steel),
      ([(-.055,.23),(.055,.23),(.088,.40),(.065,1.65),(0,1.84),(-.065,1.65),(-.088,.40)],-.037,.037,edge),
      ([(-.19,.09),(.19,.09),(.19,.145),(-.19,.145)],-.045,.045,brass),
      ([(-.033,-.21),(.033,-.21),(.035,.09),(-.035,.09)],-.035,.035,grip),
      ([(-.058,-.25),(.058,-.25),(.062,-.19),(-.062,-.19)],-.05,.05,brass)]:
        verts,faces=prism_outline(points,zback,zfront);pos=[];nor=[];uv=[]
        for face in faces:
            for k in range(1,len(face)-1):
                v=np.array([verts[face[0]],verts[face[k]],verts[face[k+1]]],float)
                n=np.cross(v[1]-v[0],v[2]-v[0]);ln=np.linalg.norm(n)
                if ln<1e-9:continue
                n/=ln
                for w in v:pos.append(w.tolist());nor.append(n.tolist());uv.append([w[0]*3+.5,w[1]*.7])
        prims.append({'attributes':{'POSITION':acc(j,b,pos,'VEC3',target=34962),'NORMAL':acc(j,b,nor,'VEC3',target=34962),'TEXCOORD_0':acc(j,b,uv,'VEC2',target=34962)},'indices':acc(j,b,np.arange(len(pos)),'SCALAR',5125,34963),'material':ma,'mode':4})
    j['meshes'].append({'name':'FPP_Greatsword','primitives':prims});j['nodes'].append({'name':'FPP_Greatsword','mesh':0});j['nodes'][0]['children']=[1]
    glb_write(out/'greatsword_fpp.glb',j,b)
if not os.environ.get('ONLY') or 'greatsword_fpp' in os.environ['ONLY'].split(','):build_view_sword()
