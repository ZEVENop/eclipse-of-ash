"""Dedicated original adult NPC variants: CC0 adult anatomy + existing proven
skeletal rig. No shared hero/monster/legacy NPC asset is modified. Materials,
hair, cloth layers and conversation motion are generated specifically here."""
from pathlib import Path
import ast, gzip, hashlib, io, json, math, struct, sys, copy
import numpy as np
from PIL import Image
from scipy.spatial.transform import Rotation as R
HERE=Path(__file__).resolve().parent;ROOT=HERE.parent.parent
SOURCES=ROOT/'assets/actors'; DEST=SOURCES/'story_npc_v22'
tree=ast.parse((ROOT/'art/rigged_variants.py').read_text())
defs=[n for n in tree.body if isinstance(n,ast.FunctionDef) or isinstance(n,ast.Assign) and any(isinstance(x,ast.Name) and x.id in {'SIZES','CT'} for x in n.targets)]
exec(compile(ast.Module(defs,type_ignores=[]),'rigged_variants_utilities','exec'))
HEADS={g:json.loads(gzip.decompress((HERE/(g+'_head.json.gz')).read_bytes())) for g in ['male','female']}
# Linear colour palette values; distinct mature appearances, natural skin and hair.
ROLES={
 'mara':dict(base='villager',sex='female',skin=(.39,.23,.16),hair=(.068,.035,.024),cloth=(.17,.095,.055),accent=(.42,.35,.21),iris=(.16,.09,.045),width=.94,face=(1.02,1.06,.99),cap='bun'),
 'riel':dict(base='riel',sex='female',skin=(.40,.26,.21),hair=(.12,.082,.044),cloth=(.055,.09,.137),accent=(.29,.25,.13),iris=(.055,.15,.16),width=.96,face=(.96,1.04,1.02),cap='hood'),
 'sera':dict(base='riel',sex='female',skin=(.32,.18,.12),hair=(.33,.30,.24),cloth=(.085,.145,.085),accent=(.32,.28,.16),iris=(.13,.09,.052),width=1.00,face=(1.04,.99,1.02),cap='hood'),
 'brann':dict(base='villager',sex='male',skin=(.36,.20,.13),hair=(.08,.055,.038),cloth=(.10,.085,.071),accent=(.31,.14,.06),iris=(.095,.067,.041),width=1.12,face=(1.10,1.05,1.08),cap='beard'),
 'ivo':dict(base='gnome',sex='male',skin=(.46,.30,.23),hair=(.40,.36,.28),cloth=(.10,.13,.11),accent=(.20,.14,.075),iris=(.10,.13,.15),width=1.04,face=(1.04,.99,1.04),cap='longbeard'),
 'aurelian':dict(base='royal_king',sex='male',skin=(.43,.26,.19),hair=(.36,.34,.29),cloth=(.12,.085,.19),accent=(.42,.27,.080),iris=(.06,.12,.18),width=1.,face=(.97,1.09,1.0),cap='beard'),
}
def tex_role(j,b,name,color,kind='cloth',metal=0.,rough=.84):
    n=256; rng=np.random.default_rng(int(hashlib.sha256(name.encode()).hexdigest()[:8],16))
    x,y=np.meshgrid(np.arange(n),np.arange(n))
    wave=np.zeros((n,n))
    for q,amt in [(4,.12),(12,.10),(35,.055)]:
        grid=rng.random((q,q));wave+=(grid[y*q//n,x*q//n]-.5)*amt
    texel=rng.normal(0,.016,(n,n))
    if kind=='cloth':texel+=.052*np.sin(x*math.pi*.67)*np.cos(y*math.pi*.67)+.035*np.sin(x*math.pi*.5+y*.38)
    elif kind=='leather':texel+=.028*np.sin(x*.24+y*.35)+.026*np.cos(y*.66-x*.31)
    elif kind=='hair':texel+=.08*np.sin(x*.72+y*.048)+.03*np.sin(x*1.74)
    elif kind=='skin':texel+=.010*np.sin(x*.89+y*.48)
    elif kind=='metal':texel+=.035*np.sin(x*.32+y*.1)
    base=srgb(np.array(color));rgb=(np.clip(base[None,None,:]*(.94+wave+texel)[:,:,None],0,1)*255).astype(np.uint8)
    png=io.BytesIO();Image.fromarray(rgb,'RGB').save(png,format='PNG',optimize=True)
    mat={'name':name,'pbrMetallicRoughness':{'baseColorFactor':[1,1,1,1],'baseColorTexture':{'index':tex(j,b,png.getvalue(),name+'_albedo')},'metallicFactor':metal,'roughnessFactor':rough},'doubleSided':False}
    j.setdefault('materials',[]).append(mat);return len(j['materials'])-1
def normal_array(v,f):
    v=np.asarray(v,float);f=np.asarray(f,int);n=np.zeros_like(v)
    a=np.cross(v[f[:,1]]-v[f[:,0]],v[f[:,2]]-v[f[:,0]])
    for k in range(3):np.add.at(n,f[:,k],a)
    return n/np.maximum(np.linalg.norm(n,axis=1)[:,None],1.e-9)
def triangulate(f):
    return np.asarray([(face[0],face[i],face[i+1]) for face in f for i in range(1,len(face)-1)],dtype=int)
def meshpart(v,f,m,c=None):
    return (np.asarray(v,float),triangulate(f) if np.asarray(f,dtype=object).ndim!=2 or len(f[0])!=3 else np.asarray(f,int),m,c)
def append_skinned(j,b,name,bone,parts):
    G,_=globals_(j['nodes']); i=next(i for i,n in enumerate(j['nodes']) if n.get('name')==bone)
    skin=j['skins'][0]; ji=skin['joints'].index(i)
    ibm=read_accessor(j,b,skin['inverseBindMatrices'])[ji].reshape(4,4).T; im=np.linalg.inv(G[i]@ibm)
    prim=[]
    for v,f,mat,colors in parts:
        if len(v)==0 or len(f)==0:continue
        v=np.asarray(v,float);f=np.asarray(f,int)
        # Repeated pole vertices are natural in lofts; omit zero-area faces
        # before export so the importer and LOD generator get finite normals.
        ar=np.linalg.norm(np.cross(v[f[:,1]]-v[f[:,0]],v[f[:,2]]-v[f[:,0]]),axis=1)
        f=f[ar>1.e-10]
        if len(f)==0:continue
        ids=np.unique(f);mp=np.full(len(v),-1,dtype=int);mp[ids]=np.arange(len(ids))
        v=v[ids];f=mp[f]
        if colors is not None:colors=np.asarray(colors)[ids]
        n=normal_array(v,f)
        bad=np.linalg.norm(n,axis=1)<1.e-6
        n[bad]=[0.,1.,0.]
        w=(im@np.c_[v,np.ones(len(v))].T).T[:,:3]
        nn=(np.linalg.inv(im[:3,:3]).T@n.T).T
        nn/=np.maximum(np.linalg.norm(nn,axis=1)[:,None],1.e-8)
        uv=np.c_[(v[:,0]*5.+v[:,2]*1.1)%1,(v[:,1]*5.7+v[:,2]*.4)%1]
        attrs={'POSITION':acc(j,b,w,'VEC3',target=34962),'NORMAL':acc(j,b,nn,'VEC3',target=34962),'TEXCOORD_0':acc(j,b,uv,'VEC2',target=34962),'JOINTS_0':acc(j,b,np.tile([ji,0,0,0],(len(v),1)),'VEC4',5123,34962),'WEIGHTS_0':acc(j,b,np.tile([1.,0.,0.,0.],(len(v),1)),'VEC4',5126,34962)}
        if colors is not None:attrs['COLOR_0']=acc(j,b,np.asarray(colors,float),'VEC4',target=34962)
        prim.append({'attributes':attrs,'indices':acc(j,b,f.ravel(),'SCALAR',5125,34963),'material':mat,'mode':4})
    if not prim:return
    j['meshes'].append({'name':name,'primitives':prim})
    j['nodes'].append({'name':name,'mesh':len(j['meshes'])-1,'skin':0})
    j['nodes'][j['scenes'][j.get('scene',0)]['nodes'][0]].setdefault('children',[]).append(len(j['nodes'])-1)
def crop_mesh(v,f,mask):
    f=f[np.all(mask[f],axis=1)]
    ids=np.unique(f)
    remap=np.full(len(v),-1,dtype=int);remap[ids]=np.arange(len(ids))
    return v[ids],remap[f],ids
def ellipsoid(center,radii,mat,seg=28,rings=18,ridge=0.):
    v=[];f=[]
    for r in range(rings+1):
        a=math.pi*r/rings
        for k in range(seg):
            t=2*math.pi*k/seg
            wave=1+ridge*math.sin(t*9+a*2)
            v.append(np.array(center)+np.array([radii[0]*math.sin(a)*math.cos(t)*wave,radii[1]*math.cos(a),radii[2]*math.sin(a)*math.sin(t)*wave]))
    for r in range(rings):
        for k in range(seg):
            n=(k+1)%seg;f.append((r*seg+k,r*seg+n,(r+1)*seg+n,(r+1)*seg+k))
    return meshpart(v,f,mat)
def disk(c,r,dep,mat,n=28):
    v=[tuple(c)]
    for k in range(n):
        theta=2*math.pi*k/n;v.append((c[0]+r*math.cos(theta),c[1]+r*math.sin(theta),c[2]+dep))
    # front normal -Z
    f=[(0,(k+1)%n+1,k+1) for k in range(n)]
    return meshpart(v,f,mat)
def strip(points,width,mat):
    v=[];f=[]
    for i,p in enumerate(points):
        p=np.array(p);a=np.array(points[max(0,i-1)]);z=np.array(points[min(len(points)-1,i+1)])
        d=z-a;d[2]=0;d/=max(np.linalg.norm(d),1.e-9);off=np.array([-d[1],d[0],0.])*width*.5
        v.extend((p+off,p-off))
    for i in range(len(points)-1):f.append((2*i,2*i+2,2*i+3,2*i+1))
    return meshpart(v,f,mat)
def mat_recolor(j,b,role):
    r=ROLES[role];orig=j['materials'][:]
    palette={'brown2':(.05,.036,.025),'brown':r['cloth'],'lightblue':(.095,.098,.085),'beige':r['accent'],'lightbrown':r['cloth'],'darkbrown':r['cloth'],'black':(.036,.039,.043),'white':(.29,.25,.18),'blue':r['cloth'],'metal':(.24,.24,.23),'metal_dark':(.09,.09,.085),'gold':(.36,.24,.088)}
    for i,src in enumerate(orig):
        n=src.get('name','').lower();suffix=n.split('_',1)[-1]
        if suffix=='skin':col=r['skin'];kind='skin';met=0.;rough=.81
        elif 'metal' in suffix or suffix=='gold':col=palette.get(suffix,(.18,.17,.145));kind='metal';met=.55;rough=.54
        else:col=palette.get(suffix,r['cloth']);kind='leather' if suffix in ['brown2','lightbrown','darkbrown'] else 'cloth';met=0.;rough=.88
        new=tex_role(j,b,role+' '+suffix,col,kind,met,rough)
        j['materials'][i]=j['materials'].pop()
        assert new==len(j['materials'])
def add_head(j,b,role):
    r=ROLES[role];G,_=globals_(j['nodes']);names={n.get('name'):i for i,n in enumerate(j['nodes'])}
    h=G[names['Head']][:3,3];end=G[names['Head_end']][:3,3];height=(end[1]-h[1])/.246
    source=list(HEADS[r['sex']].values());raw=np.array(source[0]['v']);tri=np.array(source[0]['f'])
    if r['sex']=='male':
        raw,tri,_=crop_mesh(raw,tri,raw[:,2]>.632)
        cx=1.4627;cy=-.062;zmax=.880307
    else:
        cx=-1.3399;cy=-.060;zmax=1.641334
    sx,sy,sz=np.array(r['face'])*height
    top=end[1]+.012*height
    def trans(arr):
        q=np.array(arr,float);local=q.copy()
        local[:,0]=h[0]+(q[:,0]-cx)*sx
        local[:,1]=top-(zmax-q[:,2])*sy
        local[:,2]=h[2]+(q[:,1]-cy)*sz
        # Distinct subtle adult facial proportions and asymmetry, not giant eyes.
        yr=(q[:,2]-raw[:,2].min())/(zmax-raw[:,2].min())
        if role=='mara':local[:,0]+=(q[:,0]-cx)*sx*.035*np.exp(-((yr-.43)/.20)**2)
        if role=='sera':local[:,0]+=(q[:,0]-cx)*sx*.035*np.exp(-((yr-.62)/.15)**2)
        if role=='brann':local[:,0]+=(q[:,0]-cx)*sx*.045*np.exp(-((yr-.32)/.19)**2)
        return local
    v=trans(raw);f=tri[:,::-1]
    n=normal_array(v,f)
    eye_centers=[trans(np.array(d['v']).mean(0,keepdims=True))[0] for d in source[1:3]]
    eye_y=np.mean([e[1] for e in eye_centers]);mouth_y=eye_y-.061*height;head_z=h[2]
    skin=tex_role(j,b,role+' weathered natural skin',r['skin'],'skin',0,.81)
    hair=tex_role(j,b,role+' hair fiber',r['hair'],'hair',0,.86)
    eye=tex_role(j,b,role+' warm sclera',(.43,.39,.32),'skin',0,.43)
    iris=tex_role(j,b,role+' iris',r['iris'],'skin',0,.40)
    pupil=tex_role(j,b,role+' pupil',(.008,.006,.005),'skin',0,.32)
    colors=np.ones((len(v),4),float)
    front=np.clip((head_z-v[:,2]-.014*height)/(.078*height),0,1)
    x=(v[:,0]-h[0])/height;y=(v[:,1]-eye_y)/height
    lip=np.exp(-((y+.062)/.010)**2-(x/.033)**4)*front
    blush=np.exp(-((np.abs(x)-.050)/.028)**2-((y+.028)/.037)**2)*front
    under=np.exp(-((np.abs(x)-.032)/.020)**2-((y+.011)/.011)**2)*front
    colors[:,:3]*=(1-lip[:,None]*np.array([.14,.35,.27]))
    colors[:,:3]*=(1-blush[:,None]*np.array([.018,.105,.11]))
    colors[:,:3]*=(1-under[:,None]*np.array([.095,.12,.08]))
    # Sun and years of travel: fine natural tonal variation, no plastic uniformity.
    rnd=.97+.025*np.sin(v[:,0]*95+v[:,1]*49)+.014*np.sin(v[:,2]*141-v[:,1]*76)
    colors[:,:3]*=rnd[:,None];colors=np.clip(colors,.20,1.)
    parts=[(v,f,skin,colors)]
    neck_bottom=h[1]-.125*height
    neck_top=float(v[:,1].min())+.032*height
    if neck_top>neck_bottom:
        nv,nf=loft_equipment(h[0],h[1],h[2]+.018*height,[(neck_bottom-h[1],.061*height,.055*height),((neck_bottom+neck_top)*.5-h[1],.046*height,.045*height),(neck_top-h[1],.049*height,.045*height)],24)
        parts.append(meshpart(nv,nf,skin))
    for d,e in zip(source[1:3],eye_centers):
        ev=trans(np.array(d['v']));ef=np.array(d['f'])[:,::-1];parts.append((ev,ef,eye,None))
        rr=.0061*height
        z=float(ev[:,2].min())+.00015*height
        parts.append(disk((e[0],e[1],z-.0008*height),rr,.0016*height,iris))
        parts.append(disk((e[0],e[1],z-.0010*height),rr*.40,.0004*height,pupil))
    # Scalp cap follows authentic skull geometry, with combed fiber texture.
    fraction=(v[:,1]-eye_y)/height
    hairline=.042 if role in ['mara','riel','sera'] else .070
    scalp=(fraction>hairline)|((v[:,2]>head_z+.008*height)&(fraction>-.038))|((np.abs(x)>.055)&(fraction>.008))
    if role=='aurelian':scalp &= (fraction>.09)|((v[:,2]>head_z+.02*height)&(fraction>-.04))
    hv,hf,ids=crop_mesh(v,f,scalp)
    if len(hv):
        hv=hv+n[ids]*(.0038*height)
        hc=np.ones((len(hv),4));hc[:,:3]*=(.82+.16*(.5+.5*np.sin(hv[:,0]*160+hv[:,1]*70)))[:,None]
        parts.append((hv,hf,hair,hc))
    if r['cap']=='bun':
        parts.append(ellipsoid((h[0],eye_y+.006*height,head_z+.089*height),(.042*height,.038*height,.032*height),hair,28,18,.05))
    # Eyebrows use the actual forehead surface with individual taper rather
    # than floating painted rectangles; dark strands stay narrow in portrait.
    for sign in [-1,1]:
        curve=[]
        for u in np.linspace(0,1,11):
            px=h[0]+sign*(.013+.045*u)*height
            py=eye_y+(.017+.006*math.sin(math.pi*u)-.003*u)*height
            ds=((v[:,0]-px)/(.022*height))**2+((v[:,1]-py)/(.018*height))**2
            candidates=np.argsort(ds)[:10];pz=float(np.min(v[candidates,2]))-.0012*height
            curve.append((px,py,pz))
        parts.append(strip(curve,.0035*height,hair))
    if r['cap'] in ['beard','longbeard']:
        beard_mask=(y<-.064)&(y>-.145)&(np.abs(x)<.078)&(v[:,2]<head_z-.013*height)
        # Keep lips uncovered. Cheeks and jaw get a short shaped beard.
        beard_mask &= ~((np.abs(x)<.037)&(y>-.077))
        bv,bf,ids=crop_mesh(v,f,beard_mask)
        if len(bv):
            bv=bv+n[ids]*(.0027*height if role!='ivo' else .006*height)
            parts.append((bv,bf,hair,None))
        # Tapered moustache bands across the upper lip.
        for side in [-1,1]:
            pts=[]
            for u in np.linspace(0,1,8):
                px=h[0]+side*(.006+.025*u)*height;py=mouth_y+(.009-.003*u)*height
                ds=(v[:,0]-px)**2+(v[:,1]-py)**2
                idx=np.argsort(ds)[:8];pz=np.min(v[idx,2])-.0022*height
                pts.append((px,py,pz))
            parts.append(strip(pts,.0042*height,hair))
        if role=='ivo':
            # Elder bell keeper's tapered pointed beard, integrated below chin.
            center=(h[0],mouth_y-.054*height,head_z-.062*height)
            parts.append(ellipsoid(center,(.046*height,.062*height,.026*height),hair,22,14,.035))
    # Remove original toy-like head but preserve authored hood or crown alone.
    for node in j['nodes']:
        if node.get('name') in ('Farmer_Head','Medieval_Head','King_Head') and 'mesh' in node:
            keep=[]
            if node['name']=='Medieval_Head' and r['cap']=='hood':
                keep=[p for p in j['meshes'][node['mesh']]['primitives'] if j['materials'][p['material']]['name'].endswith('darkbrown')]
            if node['name']=='King_Head' and role=='aurelian':
                keep=[p for p in j['meshes'][node['mesh']]['primitives'] if j['materials'][p['material']]['name'].endswith('gold')]
            if keep:j['meshes'][node['mesh']]['primitives']=keep
            else:node.pop('mesh',None);node.pop('skin',None)
    append_skinned(j,b,'StoryNPC_AdultPortrait','Head',parts)
    return h,end,height
def apron_grid(cx,y0,y1,z0,z1,w0,w1,mat,rows=12,cols=16):
    v=[];f=[]
    for j in range(rows+1):
        u=j/rows;w=(w0+(w1-w0)*u)
        for i in range(cols+1):
            x=(i/cols*2-1)*w
            fold=.009*math.sin(i/cols*math.pi*8+.55*u)*u
            v.append((cx+x,y0+(y1-y0)*u,z0+(z1-z0)*u+fold+.018*(abs(x)/max(w,.01))**2))
    for j in range(rows):
        for i in range(cols):
            k=j*(cols+1)+i;f.append((k,k+1,k+cols+2,k+cols+1))
    return meshpart(v,f,mat)
def decorate(j,b,role,head,returned_soldier=False):
    r=ROLES[role];G,_=globals_(j['nodes']);names={n.get('name'):i for i,n in enumerate(j['nodes'])}
    chest=G[names['Chest']][:3,3];hip=G[names['Hips']][:3,3]
    _,_,scale=head
    brass=tex_role(j,b,role+' worn brass findings',(.36,.24,.105),'metal',.58,.51)
    leather=tex_role(j,b,role+' weathered hide',(.095,.053,.029),'leather',0,.91)
    wool=tex_role(j,b,role+' heavy woven mantle',r['cloth'],'cloth',0,.9)
    thread=tex_role(j,b,role+' hand stitched trim',r['accent'],'cloth',0,.85)
    apr=tex_role(j,b,role+' working apron',r['accent'],'leather' if role=='brann' else 'cloth',0,.88)
    for m in [wool,thread,apr,leather]:j['materials'][m]['doubleSided']=True
    if role in ['mara','brann','sera']:
        # Upper and lower apron pieces follow real chest/hip bones. The
        # visible stitched seam, separate tool belt and folds read as fabric.
        cx,cy,cz=chest
        w=.145*scale*(1.10 if role=='brann' else 1.)
        z=cz-.165*scale
        upper=apron_grid(cx,cy+.067*scale,cy-.25*scale,z,z+.020*scale,w*.68,w,apr)
        v0=[(cx-w*.68,cy+.067*scale,z-.002),(cx-w,cy-.25*scale,z+.018)]
        v1=[(cx+w*.68,cy+.067*scale,z-.002),(cx+w,cy-.25*scale,z+.018)]
        parts=[upper,strip(v0,.010*scale,thread),strip(v1,.010*scale,thread)]
        # Thin shoulder straps and metal rings, no modern hardware.
        for side in [-1,1]:
            pts=[(cx+side*.076*scale,cy+.145*scale,z+.045*scale),(cx+side*.082*scale,cy+.034*scale,z-.005*scale)]
            parts.append(strip(pts,.027*scale,leather))
            parts.append(disk((cx+side*.082*scale,cy+.048*scale,z-.008*scale),.012*scale,.001*scale,brass))
        append_skinned(j,b,'StoryNPC_UpperApron','Chest',parts)
        cx,hy,hz=hip;top=cy-.24*scale
        rz=hz-.128*scale
        lower=apron_grid(cx,top,hy-.26*scale,rz,rz-.035*scale,w,w*1.18,apr)
        parts=[lower,strip([(cx-w,top,rz-.004),(cx+w,top,rz-.004)],.045*scale,leather)]
        parts.append(disk((cx,top+.003*scale,rz-.012*scale),.020*scale,.002*scale,brass))
        append_skinned(j,b,'StoryNPC_WorkApronAndBelt','Hips',parts)
    if role in ['riel','sera','mara']:
        cx,cy,cz=chest
        # A short layered shoulder mantle. Front drape stays away from the
        # head and allows the skeletal arms their full gesture range.
        v=[];f=[];rings=[(.074,.066,.136),(.13,.113,.098),(.18,.151,.045),(.205,.167,-.005)]
        for rx,rz,yy in rings:
            for i in range(36):
                a=2*math.pi*i/36
                v.append((cx+rx*scale*math.cos(a),cy+scale*(yy-.035*max(0,-math.sin(a))),cz+rz*scale*math.sin(a)))
        for q in range(len(rings)-1):
            for k in range(36):f.append((q*36+k,q*36+(k+1)%36,(q+1)*36+(k+1)%36,(q+1)*36+k))
        parts=[meshpart(v,f,wool)]
        # One broad stitched edge, a clasp, not costume-like glitter.
        border=[]
        for a in np.linspace(math.pi,2*math.pi,24):
            border.append((cx+.207*scale*math.cos(a),cy+scale*(-.005-.035*max(0,-math.sin(a))),cz+.17*scale*math.sin(a)-.002*scale))
        parts.append(strip(border,.009*scale,thread))
        parts.append(disk((cx,cy+.016*scale,cz-.175*scale),.023*scale,.002*scale,brass))
        append_skinned(j,b,'StoryNPC_ArchivistMantle','Chest',parts)
    if role in ['sera','riel','mara','brann']:
        cx,hy,hz=hip
        # Real small strapped leather pouch at hip, dedicated accessories.
        pos=(cx+.18*scale,hy+.04*scale,hz-.07*scale)
        parts=[ellipsoid(pos,(.055*scale,.075*scale,.038*scale),leather,16,12),
               strip([(pos[0]-.04*scale,pos[1]+.038*scale,pos[2]-.036*scale),(pos[0]+.04*scale,pos[1]+.038*scale,pos[2]-.036*scale)],.018*scale,thread),
               disk((pos[0],pos[1]+.012*scale,pos[2]-.040*scale),.008*scale,.002*scale,brass)]
        if role=='sera':
            glass=tex_role(j,b,'Sera dark herbal glass',(.10,.22,.12),'metal',.08,.42)
            for off in [-.06,.05]:
                c=(pos[0]+off*scale,pos[1]+.05*scale,pos[2]-.023*scale)
                parts.append(ellipsoid(c,(.018*scale,.035*scale,.019*scale),glass,12,10))
        append_skinned(j,b,'StoryNPC_RolePouch','Hips',parts)
    if role=='ivo' and returned_soldier:
        # The same elder bell keeper has retained the worn remnants of his
        # soldier's coat in the guided story. Preserve his original head,
        # faded blue felt hat, stature, skinning and existing speech clips.
        cx,cy,cz=chest; hx,hy,hz=hip
        mantle=tex_role(j,b,'Ivo weathered midnight wool',(.050,.076,.096),'cloth',0,.94)
        lining=tex_role(j,b,'Ivo old russet leather',(.108,.066,.038),'leather',0,.93)
        brass_dark=tex_role(j,b,'Ivo tarnished bell bronze',(.25,.16,.070),'metal',.47,.64)
        seam=tex_role(j,b,'Ivo missing patch red stitches',(.29,.047,.033),'cloth',0,.95)
        for m in [mantle,lining,seam]:j['materials'][m]['doubleSided']=True
        # Layered short wool cape curved around the actual chest skeleton.
        # Irregular scallops and folded hem give it a physical silhouette.
        v=[];f=[];rings=[(.082,.071,.137),(.14,.120,.103),(.195,.158,.050),(.224,.180,-.020),(.205,.174,-.095)]
        for k,(rx,rz,yy) in enumerate(rings):
            for i in range(48):
                a=2*math.pi*i/48
                front=max(0,-math.sin(a))
                fold=(.005+.006*k)*math.sin(a*7+.4*k)+.005*math.sin(a*11-.8*k)
                drop=(.009*math.sin(a*5+.9)+.008*math.sin(a*9))*k/4
                v.append((cx+(rx+fold)*scale*math.cos(a),cy+scale*(yy-.025*front+drop),cz+(rz+fold)*scale*math.sin(a)))
        for k in range(len(rings)-1):
            for i in range(48):f.append((k*48+i,k*48+(i+1)%48,(k+1)*48+(i+1)%48,(k+1)*48+i))
        parts=[meshpart(v,f,mantle)]
        edge=[]
        for a in np.linspace(math.pi,2*math.pi,37):
            edge.append((cx+.206*scale*math.cos(a),cy+scale*(-.095-.025*max(0,-math.sin(a))),cz+.176*scale*math.sin(a)-.001*scale))
        parts.append(strip(edge,.012*scale,lining))
        # Chest diagonal remnant of a leather carrying harness, not an
        # ornamental superhero costume. Worn clasp and small stitching.
        z=cz-.190*scale
        strap=[(cx-.118*scale,cy+.06*scale,z+.015*scale),(cx-.03*scale,cy-.070*scale,z),(cx+.110*scale,cy-.206*scale,z+.010*scale)]
        parts.append(strip(strap,.043*scale,lining))
        parts.append(disk((cx-.061*scale,cy-.027*scale,z-.005*scale),.025*scale,.0024*scale,brass_dark))
        # The coat patch is missing, but three original red thread ends
        # remain at the seam. They connect the visible NPC to Mara's clue.
        for k in range(3):
            px=cx+.081*scale+k*.013*scale;py=cy-.133*scale+(k%2)*.007*scale
            parts.append(strip([(px-.005*scale,py-.009*scale,z+.002*scale),(px+.005*scale,py+.007*scale,z+.003*scale)],.0045*scale,seam))
        append_skinned(j,b,'StoryNPC_Ivo_ReturnedSoldierCoat','Chest',parts)
        # Worn belt, small pouch, and a physically shaped hand bell. They
        # move with Hips and do not alter the old animation or ground rig.
        belt_v,belt_f=loft_equipment(hx,hy,hz,[(.12*scale,.183*scale,.145*scale),(.147*scale,.183*scale,.145*scale)],32)
        belt_parts=[meshpart(belt_v,belt_f,lining),
            disk((hx,hy+.133*scale,hz-.148*scale),.028*scale,.003*scale,brass_dark)]
        pos=(hx+.121*scale,hy+.055*scale,hz-.10*scale)
        belt_parts.append(ellipsoid(pos,(.060*scale,.077*scale,.042*scale),leather,18,12,.025))
        bell=(hx-.159*scale,hy+.007*scale,hz-.066*scale)
        bell_v,bell_f=loft_equipment(bell[0],bell[1],bell[2],[(-.025*scale,.045*scale,.045*scale),(-.012*scale,.038*scale,.038*scale),(.028*scale,.024*scale,.024*scale),(.044*scale,.012*scale,.012*scale)],24)
        belt_parts.append(meshpart(bell_v,bell_f,brass_dark))
        belt_parts.append(ellipsoid((bell[0],bell[1]-.027*scale,bell[2]),(.010*scale,.015*scale,.010*scale),brass_dark,12,10))
        append_skinned(j,b,'StoryNPC_Ivo_BellAndTravelBelt','Hips',belt_parts)
def add_talk(j,b,role):
    src=next(a for a in j['animations'] if 'idle_neutral' in a['name'].lower())
    # A gentle true skeletal loop based on source breathing/standing motion.
    # Deliberate neck, head, chest and forearm gestures instead of frozen NPCs.
    clone=copy.deepcopy(src);clone['name']='NPC_Talk'
    curves={'Head':(3.1,1.0,2.2),'Neck':(1.2,1.4,.9),'Chest':(1.0,1.7,1.2),'LowerArm.L':(3.1,3.0,4.3),'LowerArm.R':(4.8,2.7,5.2),'Wrist.R':(2.8,3.2,1.8)}
    for ch in clone['channels']:
        target=ch['target'];bone=j['nodes'][target['node']].get('name','')
        if target['path']!='rotation' or bone not in curves:continue
        samp=clone['samplers'][ch['sampler']];t=read_accessor(j,b,samp['input']).ravel()
        q=read_accessor(j,b,samp['output'])
        if len(q)!=len(t) or len(t)<2:continue
        a=(t-t[0])/max(t[-1]-t[0],.01)
        phase=2*math.pi*a
        degrees=np.array(curves[bone]);osc=np.c_[np.sin(phase),.65*np.sin(phase*2),np.sin(phase+.55)-math.sin(.55)]*degrees
        rotated=(R.from_quat(q)*R.from_euler('xyz',osc,degrees=True)).as_quat()
        samp['output']=acc(j,b,rotated,'VEC4')
    j['animations'].append(clone)
def compact(j,b):
    # Keep only genuine idle, talk and gesture clips on noncombat residents,
    # preserving walk for any reused role. Remove dead geometry/texture data.
    keep={'idle','idle_neutral','interact','wave','walk','run','death','npc_talk'}
    j['animations']=[a for a in j['animations'] if a['name'].lower().split('|')[-1] in keep]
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
            for key,val in block.items():
                if key.endswith('Texture') and isinstance(val,dict) and 'index' in val:texrefs.append(val)
    used=sorted({a['index'] for a in texrefs});mp={k:i for i,k in enumerate(used)}
    j['textures']=[j['textures'][k] for k in used]
    for a in texrefs:a['index']=mp[a['index']]
    used=sorted({t['source'] for t in j['textures']});mp={k:i for i,k in enumerate(used)}
    j['images']=[j['images'][k] for k in used]
    for t in j['textures']:t['source']=mp[t['source']]
    refs=[]
    for p in prims:
        refs.extend((p['attributes'],k) for k in p['attributes'])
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
        align(dst);v['byteOffset']=len(dst);dst.extend(b[start:start+ln]);vv.append(v)
    for v in views:v['bufferView']=mp[v['bufferView']]
    j['bufferViews']=vv;return j,dst
def build(role,returned_soldier=False):
    if returned_soldier:
        # The guided variant extends the actual shipped (including its
        # refined normal data) Ivo asset instead of regenerating his body.
        j,b=glb_read(DEST/'ivo.glb')
        G,_=globals_(j['nodes']);names={n.get('name'):i for i,n in enumerate(j['nodes'])}
        h=G[names['Head']][:3,3];end=G[names['Head_end']][:3,3]
        decorate(j,b,'ivo',(h,end,(end[1]-h[1])/.246),True)
        j,b=compact(j,b)
        output=DEST/'ivo_story.glb';glb_write(output,j,b)
        print(output.name,round(output.stat().st_size/1e6,2),'MB',len(j['animations']),'clips',flush=True)
        return
    r=ROLES[role];j,b=glb_read(SOURCES/(r['base']+'.glb'))
    root=j['nodes'][j['scenes'][j.get('scene',0)]['nodes'][0]]
    root['scale'][0]*=r['width']
    # Keep source body and animations; remove visible equipment not appropriate for civilians.
    for n in j['nodes']:
        if n.get('name','') in ['Sword','SheathedSword','MageStaff','Bow','Shield']:
            n.pop('mesh',None);n.pop('skin',None)
    mat_recolor(j,b,role)
    head=add_head(j,b,role);decorate(j,b,role,head,returned_soldier);add_talk(j,b,role)
    j,b=compact(j,b)
    output=DEST/(('ivo_story' if returned_soldier else role)+'.glb')
    glb_write(output,j,b)
    print(output.name,round(output.stat().st_size/1e6,2),'MB',len(j['animations']),'clips',flush=True)
if __name__=='__main__':
    DEST.mkdir(exist_ok=True)
    for role in (sys.argv[1:] or ROLES.keys()):build("ivo",True) if role=="ivo_story" else build(role)
