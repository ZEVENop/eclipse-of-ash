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
    metallic='metal' in name or 'steel' in name or 'armor' in name or 'bronze' in name
    if metallic:
        u+=.045*np.sin(X*.33+Y*.1)
        for _ in range(50):
            x,y=rng.integers(0,n,2);l=rng.integers(1,9);u[(y+np.arange(l)//3)%n,(x+np.arange(l))%n]+=.17
    else:
        u+=.05*np.sin(X*.72)*np.cos(Y*.49)
    rgb=(np.clip(srgb(c)[None,None,:]*u[:,:,None],0,1)*255).astype(np.uint8);stream=io.BytesIO();Image.fromarray(rgb,'RGB').save(stream,format='PNG',optimize=True);return stream.getvalue()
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
    a=np.array(a);b=np.array(b);a/=np.linalg.norm(a);b/=np.linalg.norm(b);c=np.cross(a,b);d=float(np.clip(np.dot(a,b),-1,1))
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
    # Spread thigh knees outward and forward; knee bend puts boots down and back by stirrups.
    for side,sign in [('L',1),('R',-1)]:
        aim(pose,'UpperLeg.'+side,'LowerLeg.'+side,[sign*.36,-.47,.77])
        aim(pose,'LowerLeg.'+side,'LowerLeg.'+side+'_end',[-sign*.04,-.90,-.42])
        G,_=globals_(pose);ankle=G[names['LowerLeg.'+side+'_end']][:3,3]
        set_global_pos(pose,'Foot.'+side,ankle)
        # Toe direction forward: orient foot from current end direction into +Z.
        aim(pose,'Foot.'+side,'Foot.'+side+'_end',[0,-.12,1])
        # Upper arms relaxed in front, forearms reach reins at chest-abdomen level.
        aim(pose,'UpperArm.'+side,'LowerArm.'+side,[sign*.10,-.90,.39])
        aim(pose,'LowerArm.'+side,'Wrist.'+side,[-sign*.13,-.31,.94])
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
    print('Mounted_Idle verified joints (world source units)',{n:np.round(G[names[n]][:3,3],3).tolist() for n in ['Hips','UpperLeg.L','LowerLeg.L','Foot.L','UpperLeg.R','LowerLeg.R','Foot.R','Wrist.L','Wrist.R']})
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
        # Flat-normal geometry, tri fan. UV projection textured at 128 px.
        for face in faces:
            for k in range(1,len(face)-1):
                v=np.array([verts[face[0]],verts[face[k]],verts[face[k+1]]],float)
                vv=(im@np.c_[v,np.ones(3)].T).T[:,:3]
                normal=np.cross(vv[1]-vv[0],vv[2]-vv[0]);norm=np.linalg.norm(normal)
                if norm<1e-9:continue
                normal/=norm
                for q,w in zip(vv,v):
                    p.append(q.tolist());no.append(normal.tolist());uv.append([(w[0]*3+w[2]*1.2)%1,(w[1]*2.2+w[2]*.7)%1])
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
        # to +Z (Godot rear). Blade points diagonally UP across opposite shoulder.
        # ~45 degrees from vertical; closer centerline and rear torso mount.
        sword_at('SheathedSword','Chest',[-.61,.48,-.19],[.707,.707,0])

def add_cape_and_badges(j,b):
    G,_=globals_(j['nodes']); names={n.get('name'):i for i,n in enumerate(j['nodes'])}
    cloth=add_material(j,b,'Ashen black folded cloak',[.021,.019,.032],.02)
    rim=add_material(j,b,'Tattered hem dark textile',[.035,.026,.039],.02)
    # Volumetric sewn cloth, 5 folded columns, 4 rows, 3.5 cm extruded thickness.
    v=[]; f=[]; cols=9; rows=7
    for side in [0,1]:
        for r in range(rows):
            t=r/(rows-1)
            for c in range(cols):
                u=(c/(cols-1)*2-1)
                width=.285-.025*t+.035*math.sin(t*math.pi)
                y=1.50-.78*t + (0.045*math.sin(c*4.1)*t**5)
                zz=-.15-.052*t-.036*math.cos(c*2.1)*math.sin(t*2.5)-side*.025
                v.append((u*width,y,zz))
    layer=rows*cols
    for side in [0,1]:
        off=side*layer
        for r in range(rows-1):
            for c in range(cols-1):
                a=off+r*cols+c
                face=(a,a+1,a+1+cols,a+cols)
                f.append(face if side==0 else tuple(reversed(face)))
    border=[*range(cols)]+[r*cols+cols-1 for r in range(1,rows)]+list(reversed(range((rows-1)*cols,(rows-1)*cols+cols-1)))+[r*cols for r in range(rows-2,0,-1)]
    for i,a in enumerate(border):
        bb=border[(i+1)%len(border)];f.append((a,bb,bb+layer,a+layer))
    accessory_mesh(j,b,'ThickTatteredCloak','Chest',[(v,f,cloth)])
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
HEIGHT={'King':(1.866,-.003),'Farmer':(1.811,-.001),'Hooded_Adventurer':(1.835,-.002),'Orc':(2.816,-.013),'Blue_Demon':(2.513,-.068),'Goblin':(2.854,.014),'Horse':(2.976,-.014),'Horse_Organic':(4.761984,-.011219),'Wizard':(2.600,.010),'Demon':(2.6,0),'Yeti':(2.451,-.021),'Skeleton':(5.094,.019)}
base_iron={'metal_dark':(.045,.05,.068),'metal':(.085,.09,.115),'gold':(.15,.075,.027),'blue':(.035,.045,.10),'red':(.14,.026,.033),'hair_white':(.25,.24,.23)}
ash_green={'orc_main':(.075,.10,.052),'orc_secondary':(.045,.09,.052),'orc_hair':(.075,.047,.036),'orc_mouth':(.10,.025,.025),'eye_white':(.36,.18,.07),'gold':(.17,.081,.018),'metal':(.10,.11,.13)}
mystic={'lightbrown':(.14,.05,.10),'darkbrown':(.035,.028,.045),'brown2':(.065,.044,.09),'brown':(.04,.026,.07),'black':(.02,.024,.044),'gold':(.18,.10,.021),'metal_dark':(.044,.049,.066),'metal':(.099,.11,.14)}
VARIANTS={
 'goblin_scout':('Orc',1.30,ash_green),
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
 'mage':('Hooded_Adventurer',1.80,{**mystic,'lightbrown':(.09,.08,.16),'brown2':(.05,.055,.12),'darkbrown':(.032,.03,.06)}),
 'elf':('Hooded_Adventurer',1.91,{**mystic,'lightbrown':(.075,.11,.065),'brown2':(.03,.09,.05),'darkbrown':(.03,.05,.039)}),
 'dwarf':('King',1.35,{**base_iron,'blue':(.12,.05,.019),'metal':(.16,.11,.055),'gold':(.21,.12,.04)}),
 'horse_rigged':('Horse_Organic',2.15,{'atlas':(.23,.24,.28),'main_dark':(.025,.032,.041),'main_light':(.095,.105,.12),'main':(.052,.063,.082),'hair':(.016,.018,.024),'muzzle':(.03,.033,.042),'hooves':(.045,.052,.065),'eye_white':(.18,.13,.053),'eye_black':(.008,.008,.01)})
}
for tag,(source,h,palette) in VARIANTS.items():
    if os.environ.get('ONLY') and tag not in os.environ['ONLY'].split(','):continue
    p=src/(source+'.glb')
    if not p.exists():
        print('MISSING',tag,source);continue
    j,b=glb_read(p)
    if tag in ('villager','gnome','mage','witch','necromancer','warlock','hollow_sage'):remove_drawable(j,{'sword'})
    tint(j,b,palette,tag)
    if tag=='hero_rigged':mounted(j,b);attach_hero_equipment(j,b);add_cape_and_badges(j,b)
    elif tag=='guardian': attach_hero_equipment(j,b,helmet=True,sword=True)
    elif tag=='fallen_falcon': attach_hero_equipment(j,b,helmet=True,sword=True,falcon=True);falcon_wings(j,b)
    elif tag=='gnome':gnome_hat(j,b)
    elif tag in ('mage','elf','dwarf'):mounted(j,b)
    elif tag=='horse_rigged':attach_horse_equipment(j,b)
    # All original direct downloads face glTF +Z (verified in Blender); wrap 180°.
    oh,ym=HEIGHT[source]
    wrap(j,h,oh,ym)
    if tag=='troll': j['nodes'][-1]['scale'][0]*=1.12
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
