"""Original semantic texture / relief first pass for the 46 non-dragon authored
enemies. Designed to be reviewed per-model, not a substitute for silhouette
redesign. No third-party pixels. Existing skin, animation, mesh topology,
emissive colors, translucent alpha and gear remain intact.
"""
import io,sys,os,re,math,json,hashlib,collections
from pathlib import Path
import numpy as np
from PIL import Image
import hero_wanderer_polish_v22 as u
ROOT=Path(__file__).resolve().parent.parent
DRAGONS={29,30,31,48}
def roster(root=ROOT):
    s=(root/'world/monster_roster_v13.gd').read_text().split('const AUTHORED_MODELS:Dictionary={',1)[1].split('}',1)[0]
    return [(i,id,path) for i,(id,path) in enumerate(re.findall(r'"([^"]+)":"res://([^"]+)"',s),1)]
def classify(name):
    s=name.lower()
    if any(k in s for k in ['emissive','glow','luminous','hottest','heat core','eye slit','fissure light','ember red','core',' glints','rune eye','crystal','emerald gem','glowing','eye','iris','pupil','socket','deep shadow','gem setting','recess']):return 'accent'
    if any(k in s for k in ['gel','bubble','meniscus','suspended']):return 'gel'
    if any(k in s for k in ['moss','vine','leaf','bark','moss scab']):return 'moss'
    if any(k in s for k in ['bone','ivory','tooth','teeth','tines','fang','horn','talon','tusk','claw']):return 'bone'
    if any(k in s for k in ['fur','mane','bristle','hair','feather','ruff']):return 'fur'
    if any(k in s for k in ['membrane','wing leather','wing panel']):return 'membrane'
    if any(k in s for k in ['silk','linen','cloth','wool','velvet','fabric','parchment','thread','flax','cord','shroud']):return 'cloth'
    if any(k in s for k in ['wood','yew','staff','haft','twig','deadwood']):return 'wood'
    if any(k in s for k in ['bronze','brass','gold','steel','iron','forged','metal','polished','rivet','honed','blade','bronze']):return 'metal'
    if any(k in s for k in ['stone','granite','rock','slate','obsidian','volcanic','basalt','lava crust','chitin','carapace','mineral']):return 'stone'
    if any(k in s for k in ['leather','hide and cloth','leathery','scar ridges']):return 'leather'
    if any(k in s for k in ['skin','hide','corpse','muzzle','face','tendon','discoloration','living','folds']):return 'skin'
    return 'leather'
def srgb(linear):return np.where(linear<=.0031308,12.92*linear,1.055*np.power(np.clip(linear,0,1),1/2.4)-.055)
def lin(s):return np.where(s<=.04045,s/12.92,np.power((s+.055)/1.055,2.4))
def noise(rng,n,k,ky=None):
    if ky is None:ky=k
    # Periodic smooth interpolation of original random lattice.
    yy,xx=np.mgrid[0:n,0:n];x=xx*k/n;y=yy*ky/n
    i=np.floor(x).astype(int);j=np.floor(y).astype(int)
    a=x-i;b=y-j;a=a*a*(3-2*a);b=b*b*(3-2*b)
    grid=rng.uniform(-1,1,(ky,k))
    return (grid[j%ky,i%k]*(1-a)*(1-b)+grid[j%ky,(i+1)%k]*a*(1-b)+grid[(j+1)%ky,i%k]*(1-a)*b+grid[(j+1)%ky,(i+1)%k]*a*b)
def crack(rng,n,cells):
    yy,xx=np.mgrid[0:n,0:n];x=xx*cells/n;y=yy*cells/n;i=np.floor(x).astype(int);j=np.floor(y).astype(int)
    px=rng.uniform(.18,.82,(cells,cells));py=rng.uniform(.18,.82,(cells,cells))
    d0=np.full_like(x,100.);d1=d0.copy()
    for a in [-1,0,1]:
        for b in [-1,0,1]:
            xi=i+a;yj=j+b
            d=(xi+px[yj%cells,xi%cells]-x)**2+(yj+py[yj%cells,xi%cells]-y)**2
            less=d<d0;d1=np.where(less,d0,np.minimum(d1,d));d0=np.minimum(d0,d)
    return np.exp(-((np.sqrt(d1)-np.sqrt(d0))/.045)**2)
def detail(name,role,n):
    rng=np.random.default_rng(int(hashlib.sha256(name.encode()).hexdigest()[:8],16))
    y,x=np.mgrid[0:n,0:n]/n
    macro=noise(rng,n,3)*.7+noise(rng,n,7)*.3
    mid=noise(rng,n,17)*.65+noise(rng,n,39)*.35
    fine=rng.normal(0,.13,(n,n))
    if role=='skin':
        pores=crack(rng,n,35)
        veins=np.exp(-((np.sin(2*np.pi*(x*3.0+y*.23)+macro*2.2))/.25)**2)
        height=.37*macro+.27*mid+.19*fine-.075*pores-.05*veins
        tint=.048*macro
    elif role in ('stone','moss'):
        cracks=crack(rng,n,8)+.22*crack(rng,n,19)
        height=.35*macro+.24*mid+.13*fine-.27*cracks
        tint=.025*macro
        if role=='moss':height+=.16*noise(rng,n,22);tint=.11*macro
    elif role=='bone':
        stria=np.sin(2*np.pi*(x*19.+.38*np.sin(y*math.tau*3)+.8*macro))
        height=.29*macro+.14*mid+.13*stria-.06*crack(rng,n,13)+.10*fine
        tint=.020*macro
    elif role=='metal':
        pits=crack(rng,n,29)
        scratch=np.zeros_like(x)
        for k in range(n//3):
            a,b=rng.integers(0,n,2);length=int(rng.integers(2,13));ind=np.arange(length)
            scratch[(a+ind//4)%n,(b+ind)%n]+=rng.uniform(.18,.52)
        height=.27*macro+.21*mid-.12*pits+.24*scratch+.14*fine+.045*np.sin(2*np.pi*x*33)
        tint=.015*macro
    elif role=='cloth':
        warp=np.sin(2*np.pi*x*(n//4));weft=np.sin(2*np.pi*y*(n//4))
        weave=.12*warp*.8+.10*weft*.8+.10*warp*weft
        height=.27*macro+.15*mid+weave+.12*fine
        tint=.025*macro
    elif role=='leather':
        grain=crack(rng,n,27)
        height=.25*macro+.19*mid-.10*grain+.16*fine
        tint=.04*macro
    elif role=='fur':
        streak=noise(rng,n,47,5)*.9+noise(rng,n,69,11)*.3
        height=.20*macro+.17*mid+.32*streak+.10*fine
        tint=.025*macro
    elif role=='membrane':
        vein=np.exp(-((np.sin(2*np.pi*(x*4.+.24*np.sin(y*2*math.pi)+.20*macro)))/.18)**2)
        height=.28*macro+.17*mid+.16*vein+.10*fine
        tint=.07*macro
    elif role=='wood':
        streak=np.sin(2*np.pi*(x*15.+.15*np.sin(2*np.pi*y*2)+.28*macro))
        height=.25*macro+.20*mid+.20*streak+.10*fine
        tint=.04*macro
    elif role=='gel':
        swirl=np.sin(2*np.pi*(x*2+y*.5)+macro*2.5)*.2
        height=.30*macro+.18*mid+swirl+.04*fine
        tint=.05*macro
    else:height=.26*macro+.15*mid+.1*fine;tint=.01*macro
    height=np.clip(height,-1,1);return height,tint
def encode(im):
    b=io.BytesIO();im.save(b,format='PNG',optimize=True);return b.getvalue()
def image_data(j,b,i):
    im=j['images'][i]
    if 'bufferView' not in im:return None
    v=j['bufferViews'][im['bufferView']];p=v.get('byteOffset',0)
    try:return Image.open(io.BytesIO(b[p:p+v['byteLength']])).copy()
    except:return None
def normal_png(h,scale=.36):
    dx=(np.roll(h,-1,axis=1)-np.roll(h,1,axis=1))*scale
    dy=(np.roll(h,-1,axis=0)-np.roll(h,1,axis=0))*scale
    a=np.stack([-dx,-dy,np.ones_like(h)],axis=-1)
    a/=np.linalg.norm(a,axis=2)[:,:,None]
    return encode(Image.fromarray(np.uint8(np.clip(a*.5+.5,0,1)*255),'RGB'))
def tex(j,b,image,name,sampler):
    j.setdefault('images',[]).append({'name':name,'bufferView':u.view(j,b,image),'mimeType':'image/png'})
    j.setdefault('textures',[]).append({'source':len(j['images'])-1,'sampler':sampler})
    return len(j['textures'])-1
def images_usage(j):
    counts=collections.Counter()
    for t in j.get('textures',[]):
        if 'source'in t:counts[t['source']]+=1
    return counts
def uv_fallback(j,b,pr,role):
    a=pr['attributes']
    if 'TEXCOORD_0'in a:return False
    pos=u.read_accessor(j,b,a['POSITION']).astype(float)
    span=np.ptp(pos,axis=0)
    if role=='gel' and np.min(span)>1e-6:
        p=pos-(pos.min(0)+pos.max(0))*.5
        # Most assets are y-up in GLTF, but this sphere UV is visual only.
        r=np.maximum(np.linalg.norm(p,axis=1),1e-6)
        uv=np.c_[np.arctan2(p[:,2],p[:,0])/math.tau+.5,np.arccos(np.clip(p[:,1]/r,-1,1))/math.pi]
    else:
        axes=np.argsort(span)[-2:]
        vv=pos[:,axes];ext=np.maximum(np.ptp(vv,axis=0),1e-6)
        uv=(vv-vv.min(0))/ext
    a['TEXCOORD_0']=u.acc(j,b,uv,'VEC2',target=34962)
    return True
def compact(j,b):
    refs=[(a,'bufferView') for a in j.get('accessors',[]) if 'bufferView'in a]+[(a,'bufferView') for a in j.get('images',[]) if 'bufferView'in a]
    for a in j.get('accessors',[]):
        if 'sparse'in a:
            refs.extend([(a['sparse']['indices'],'bufferView'),(a['sparse']['values'],'bufferView')])
    used=sorted({a[k] for a,k in refs});mapping={x:i for i,x in enumerate(used)}
    bb=bytearray();views=[]
    for i in used:
        v=j['bufferViews'][i].copy();start=v.get('byteOffset',0);size=v['byteLength'];u.align(bb);v['byteOffset']=len(bb);bb.extend(b[start:start+size]);views.append(v)
    for a,k in refs:a[k]=mapping[a[k]]
    j['bufferViews']=views
    return bb
def rework(p,id):
    j,b=u.glb_read(p)
    # Only add normals to prominent surfaces, max 3 per actor. Existing detail
    # normals on demon hides are kept. Emissive eyes/cracks are never diluted.
    material_tris=collections.Counter();primitives=[]
    for n in j['nodes']:
        if 'mesh' not in n:continue
        for pr in j['meshes'][n['mesh']]['primitives']:
            mi=pr.get('material')
            if mi is not None:
                material_tris[mi]+=j['accessors'][pr['indices']]['count']//3 if 'indices'in pr else j['accessors'][pr['attributes']['POSITION']]['count']//3
                primitives.append(pr)
    sampler_cfg={'magFilter':9729,'minFilter':9987,'wrapS':10497,'wrapT':10497}
    samplers=j.setdefault('samplers',[]);sampler=len(samplers);samplers.append(sampler_cfg)
    usage=images_usage(j);maps=0;normal_count=0;added_uv=0;improved=[]
    ranked=[]
    for i,m in enumerate(j.get('materials',[])):
        role=classify(m.get('name',''));n=material_tris[i]
        if role not in ('accent','gel') and 'normalTexture' not in m and n>=95:ranked.append((n,i))
    normal_mats={i for n,i in sorted(ranked,reverse=True)[:3]}
    for i,m in enumerate(j.get('materials',[])):
        if i not in material_tris:continue
        name=m.get('name','material '+str(i));role=classify(name);pbr=m.setdefault('pbrMetallicRoughness',{})
        if role=='accent':continue
        old_ref=pbr.get('baseColorTexture',{});old_tex=old_ref.get('index',None);old_im=None;im_index=None
        if old_tex is not None:
            im_index=j['textures'][old_tex].get('source')
            if im_index is not None:old_im=image_data(j,b,im_index)
        # Keep original image name when replacing embedded source so existing
        # Godot imported extraction path is overwritten instead of duplicated.
        n=256 if material_tris[i]>=400 and role not in ('gel',) else 128
        if old_im is not None and max(old_im.size)>n:n=max(old_im.size)
        h,tint=detail(id+'/'+name,role,n)
        col=np.array(pbr.get('baseColorFactor',[1,1,1,1]),float)
        if len(col)==3:col=np.r_[col,1.]
        alpha=None
        if old_im is not None:
            im=old_im.convert('RGBA').resize((n,n),Image.Resampling.BICUBIC)
            old=np.array(im,dtype=float)/255
            alpha=old[:,:,3]
            color=lin(old[:,:,:3])*col[:3]
            strength=.23 if role=='gel' else .30
        else:
            color=np.ones((n,n,3))*col[:3]
            strength=.65 if role=='gel' else .70
        factor=np.clip(1+strength*h,.58,1.40)
        color=color*factor[:,:,None]
        # Tiny original color variation to evoke oxidized / living surface;
        # native vertex colors still multiply this exactly as before.
        color=color*np.stack([1+tint,1-tint*.2,1-tint*.75],axis=2)
        color=np.clip(color,0,1)
        out=np.uint8(np.clip(srgb(color)*255,0,255))
        if alpha is not None and np.min(alpha)<.999:out=np.dstack([out,np.uint8(alpha*255)])
        data=encode(Image.fromarray(out,'RGBA' if out.shape[2]==4 else 'RGB'))
        if old_im is not None and usage[im_index]==1:
            j['images'][im_index]['bufferView']=u.view(j,b,data);j['images'][im_index]['mimeType']='image/png'
            j['textures'][old_tex]['sampler']=sampler
            texture=old_tex
        else:
            texture=tex(j,b,data,'v22_'+id+'_'+str(i)+'_'+role,sampler)
        ref=old_ref.copy();ref['index']=texture;pbr['baseColorTexture']=ref
        pbr['baseColorFactor']=[1,1,1,float(col[3])]
        rough=float(pbr.get('roughnessFactor',1.))
        if role=='metal':
            pbr['roughnessFactor']=max(.31 if 'edge' in name.lower() or 'honed' in name.lower() else .42,rough)
        elif role=='gel':
            pbr['roughnessFactor']=max(.23,rough)
        elif role in ('skin','fur','cloth','leather','moss','bone','wood','membrane'):
            pbr['metallicFactor']=min(float(pbr.get('metallicFactor',0)),.12 if role=='bone' else .06)
            pbr['roughnessFactor']=max(.57 if role=='bone' else .68,rough)
        maps+=1
        if i in normal_mats:
            hh=h if n==128 else detail(id+'/'+name,role,128)[0]
            ni=tex(j,b,normal_png(hh,.45),'v22_'+id+'_'+str(i)+'_normal',sampler)
            m['normalTexture']={'index':ni,'scale':.34 if role in ('stone','metal') else .25}
            normal_count+=1
        for pr in primitives:
            if pr.get('material')==i:added_uv+=uv_fallback(j,b,pr,role)
        improved.append({'name':name,'role':role,'texture_size':n,'normal_added':i in normal_mats,'had_texture':old_im is not None})
    b=compact(j,b)
    return j,b,dict(maps=maps,new_normals=normal_count,new_uv=added_uv,details=improved)
if __name__=='__main__':
    baseline=Path(sys.argv[1]);dest=Path(sys.argv[2]);ids=set(sys.argv[3].split(',')) if len(sys.argv)>3 else None
    report=[]
    for i,id,rel in roster():
        if i in DRAGONS or (ids is not None and id not in ids):continue
        src=baseline/Path(rel).name
        j,b,data=rework(src,id);out=dest/rel;out.parent.mkdir(parents=True,exist_ok=True)
        u.glb_write(out,j,b)
        data.update(number=i,id=id,path=rel,bytes_before=src.stat().st_size,bytes_after=out.stat().st_size)
        report.append(data)
        print('MONSTER_MATERIAL',i,id,'maps',data['maps'],'normals',data['new_normals'],'UV',data['new_uv'],'size',out.stat().st_size,flush=True)
    (dest/'material_audit_v22.json').write_text(json.dumps(report,indent=2))
