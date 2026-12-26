"""Playable Mage/Elf original costume redesign, with unchanged CC0 adult skeleton
and animation channels. No external artwork or textures.
Builds genuinely weighted multilayer garments, practical arms and equipment.
Rerunnable: reads untouched base mage/elf only; NPC/creator assets stay intact.
"""
from pathlib import Path
import sys, math, hashlib, io
import numpy as np
from PIL import Image
import hero_wanderer_polish_v22 as base
from hero_preview_pack import prune
ROOT=Path(__file__).resolve().parent.parent
SRC=ROOT/'assets/actors'
DEST=SRC/'player_v22'
TAU=math.tau
def unit(a):
    a=np.asarray(a,float);return a/max(1e-10,np.linalg.norm(a))
def mix(a,b,t):return (1-t)*np.asarray(a)+t*np.asarray(b)
def ease(x):return max(0.,min(1.,x))**2*(3-2*max(0.,min(1.,x)))
def tex_surface(color,name,style):
    # Original periodic multi-octave weathering + subtle textile details.
    n=192; yy,xx=np.mgrid[0:n,0:n];x=xx/n;y=yy/n
    rng=np.random.default_rng(int(hashlib.sha256(name.encode()).hexdigest()[:8],16))
    f=np.zeros_like(x)
    for count,amp in ((2,.14),(4,.10),(8,.07),(16,.035)):
        for k in range(3):
            f+=amp/3*np.sin(TAU*(x*int(rng.integers(1,count+1))+y*int(rng.integers(1,count+1)))+rng.uniform(0,TAU))
    f+=rng.normal(0,.025,(n,n))
    if style=="cloth":
        f+=.035*np.sin(TAU*xx/3)*np.sin(TAU*yy/4)+.035*np.sin(TAU*yy/5)
    elif style=="leather":
        f+=.045*np.sin(TAU*(xx+yy)/9)*np.sin(TAU*(xx-yy)/7)+.025*np.sin(TAU*x*27)
    elif style=="wood":
        f+=.11*np.sin(TAU*(x*13+.17*np.sin(TAU*y*2)))+.045*np.sin(TAU*(x*37+y*2))
    elif style=="metal":
        f+=.05*np.sin(TAU*x*26)+.02*np.sin(TAU*y*6)
        for k in range(120):
            a,b=rng.integers(0,n,2);i=np.arange(int(rng.integers(1,8)));f[(a+i)%n,(b+i//3)%n]+=.15
    rgb=np.clip(base.srgb(color)[None,None,:]*(.90+f[:,:,None])*255,0,255).astype('uint8')
    out=io.BytesIO();Image.fromarray(rgb).save(out,format='PNG',optimize=True);return out.getvalue()
def material(j,b,name,color,style,metal=0.,rough=.88,emit=None):
    tx=base.tex(j,b,tex_surface(color,name,style),name+'_original')
    m={'name':name,'pbrMetallicRoughness':{'baseColorFactor':[1,1,1,1],'baseColorTexture':{'index':tx},'metallicFactor':metal,'roughnessFactor':rough},'doubleSided':True}
    if emit:m['emissiveFactor']=emit
    j['materials'].append(m)
    return len(j['materials'])-1

class Builder:
    """Writes actual GLTF skin geometry. Per-vertex inverse blending maps the
    desired assembled rest shape to original bind coordinates. Same joints and
    inverse bind matrices; animations unchanged, including mount and roll."""
    def __init__(self,j,b):
        self.j=j;self.b=b;self.G,_=base.globals_(j['nodes'])
        self.names={n['name']:i for i,n in enumerate(j['nodes']) if 'name'in n}
        self.skin=j['skins'][0];self.joint={j['nodes'][i]['name']:k for k,i in enumerate(self.skin['joints'])}
        ib=base.read_accessor(j,b,self.skin['inverseBindMatrices'])
        self.mtx=[self.G[i]@ib[k].reshape(4,4).T for k,i in enumerate(self.skin['joints'])]
        self.parts={}
    def pos(self,n):return self.G[self.names[n]][:3,3].copy()
    def add(self,v,f,uv,mat,w):
        if isinstance(w,str):ww=[{w:1.} for _ in v]
        elif callable(w):ww=[w(np.array(p)) for p in v]
        else:ww=w
        self.parts.setdefault(mat,[]).append((np.array(v,float),f,uv,ww))
    def flush(self,name,replace=False):
        prims=[]
        for ma,parts in self.parts.items():
            pp=[];nn=[];tt=[];jj=[];ww=[];ii=[];offset=0
            for v,f,uv,weights in parts:
                normals=np.zeros_like(v);tris=[]
                for face in f:
                    for k in range(1,len(face)-1):
                        ids=(face[0],face[k],face[k+1]);a,c,d=v[list(ids)]
                        n=np.cross(c-a,d-a)
                        if np.linalg.norm(n)<1e-10:continue
                        for idx in ids:normals[idx]+=n
                        tris.append(ids)
                normals=np.array([unit(n) if np.linalg.norm(n)>1e-8 else np.array([0.,1,0]) for n in normals])
                for p,n,t,ws in zip(v,normals,uv,weights):
                    pairs=[(self.joint[k],float(val)) for k,val in ws.items() if val>1e-6]
                    pairs=sorted(pairs,key=lambda x:-x[1])[:4]
                    total=sum(w for _,w in pairs)
                    pairs=[(i,w/total) for i,w in pairs]
                    transform=sum(self.mtx[i]*w for i,w in pairs)
                    pos=(np.linalg.inv(transform)@np.r_[p,1])[:3]
                    normal=unit(transform[:3,:3].T@n)
                    pp.append(pos);nn.append(normal);tt.append(t)
                    jj.append([i for i,w in pairs]+[0]*(4-len(pairs)))
                    ww.append([w for i,w in pairs]+[0.]*(4-len(pairs)))
                ii.extend([offset+i for tri in tris for i in tri]);offset+=len(v)
            at={'POSITION':base.acc(self.j,self.b,pp,'VEC3',target=34962),
                'NORMAL':base.acc(self.j,self.b,nn,'VEC3',target=34962),
                'TEXCOORD_0':base.acc(self.j,self.b,tt,'VEC2',target=34962),
                'JOINTS_0':base.acc(self.j,self.b,jj,'VEC4',5123,34962),
                'WEIGHTS_0':base.acc(self.j,self.b,ww,'VEC4',5126,34962)}
            inds=base.acc(self.j,self.b,ii,'SCALAR',5123 if offset<65536 else 5125,34963)
            prims.append({'attributes':at,'indices':inds,'material':ma,'mode':4})
        self.j['meshes'].append({'name':name,'primitives':prims})
        if replace:
            self.j['nodes'][self.names[name]]['mesh']=len(self.j['meshes'])-1
        else:
            self.j['nodes'].append({'name':name,'mesh':len(self.j['meshes'])-1,'skin':0})
            root=self.j['scenes'][self.j.get('scene',0)]['nodes'][0]
            self.j['nodes'][root].setdefault('children',[]).append(len(self.j['nodes'])-1)
            self.names[name]=len(self.j['nodes'])-1
        self.parts={}
def rings(B,centers,radii,ma,w,n=24,ang0=0,ang1=TAU,fold=.0,closed=True):
    """Loft along articulated centerlines. Closed shell normals, organic
    cross-section, continuous UVs, local seam orientation."""
    v=[];f=[];uv=[];count=n+1
    for k,(c,rr) in enumerate(zip(centers,radii)):
        c=np.array(c,float)
        d=unit(np.array(centers[min(k+1,len(centers)-1)])-np.array(centers[max(0,k-1)]))
        r=unit(np.cross(d,[0,0,1]))
        if abs(np.dot(d,[0,0,1]))>.98:r=unit(np.cross(d,[1,0,0]))
        b=unit(np.cross(d,r))
        for i in range(count):
            a=ang0+(ang1-ang0)*i/n
            t=k/max(1,len(centers)-1)
            wr=1+fold*(.60*math.cos(a*7+t*3)+.40*math.cos(a*11-t*2))
            pt=c+r*(rr[0]*math.cos(a)*wr)+b*(rr[1]*math.sin(a)*wr)
            v.append(pt);uv.append((i/n*1.7,t*2.0))
    for k in range(len(centers)-1):
        for i in range(n):
            a=k*count+i;f.append((a,a+1,a+count+1,a+count))
    if closed and abs(ang1-ang0-TAU)<.01:
        f.append(tuple(reversed(range(n))))
        f.append(tuple((len(centers)-1)*count+i for i in range(n)))
    B.add(v,f,uv,ma,w)
def vertical(B,c,ys,xr,zr,ma,w,n=32,fold=.05,arc=None):
    """Centered garment ellipses in world X/Z with y-varying draping folds."""
    if arc is None:a0,a1=0.,TAU
    else:a0,a1=arc
    v=[];f=[];uv=[];cols=n+1
    for k,y in enumerate(ys):
        t=k/max(1,len(ys)-1)
        for i in range(cols):
            a=a0+(a1-a0)*i/n
            wr=1+fold*(math.cos(a*10+t*2.2)*.65+math.cos(a*5-t*.8)*.35)
            v.append([c[0]+xr[k]*math.cos(a)*wr,y,c[2]+zr[k]*math.sin(a)*wr])
            uv.append((i/n*1.6,t*2))
    for k in range(len(ys)-1):
        for i in range(n):
            ix=k*cols+i;f.append((ix,ix+cols,ix+cols+1,ix+1))
    B.add(v,f,uv,ma,w)
def cord(B,points,r,ma,w,n=6):
    radii=[(r,r)]*len(points);rings(B,points,radii,ma,w,n,fold=0.)
def beam(B,a,z,rad,ma,w,n=10):
    rings(B,[a,z],[(rad,rad),(rad,rad)],ma,w,n,fold=0.)
def strip(B,points,width,ma,w):
    v=[];f=[];uv=[]
    for i,p in enumerate(points):
        p=np.array(p,float)
        t=unit(np.array(points[min(len(points)-1,i+1)])-np.array(points[max(0,i-1)]))
        d=unit(np.cross(t,[0,0,1]))*width*.5
        v.extend([p+d,p-d]);uv.extend([(0.,i*.4),(1.,i*.4)])
    for i in range(len(points)-1):f.append((2*i,2*i+1,2*i+3,2*i+2))
    B.add(v,f,uv,ma,w)
def plate(B,c,rx,ry,depth,ma,w,n=18):
    # Beveled convex ornament in front XY plane, depth along -Z.
    rings(B,[np.array(c)+[0,0,.004],c,np.array(c)+[0,0,-depth]],[(rx*.82,ry*.82),(rx,ry),(rx*.77,ry*.77)],ma,w,n)
def ornate_box(B,c,scale,ma,w):
    # Compact seam-bounded pouch using a rounded elliptical cross-section.
    a=np.array(c)
    ys=[a[1]-.07*scale,a[1]-.06*scale,a[1]+.015*scale,a[1]+.057*scale,a[1]+.065*scale]
    vertical(B,a,ys,[.055*scale,.079*scale,.081*scale,.072*scale,.052*scale],[.033*scale,.045*scale,.054*scale,.048*scale,.035*scale],ma,w,20,.02)
def garment_weights(B,p):
    cy=B.pos('Chest')[1];hy=B.pos('Hips')[1]
    k=ease((p[1]-hy-.06)/(cy-hy-.09))
    return {'Chest':k,'Hips':1-k}
def leg_weights(B,p,side,amount=1.):
    up=B.pos('UpperLeg.'+side);kne=B.pos('LowerLeg.'+side)
    t=ease((up[1]+.040-p[1])/(.255 if side=='L' else .255))
    l=ease((kne[1]+.07-p[1])/.19)
    return {'Hips':1-t*amount,'UpperLeg.'+side:t*amount*(1-l),'LowerLeg.'+side:t*amount*l}
def arm_weights(B,p,side):
    sh=B.pos('UpperArm.'+side);el=B.pos('LowerArm.'+side);wr=B.pos('Wrist.'+side)
    t=ease((el[1]+.075-p[1])/.13)
    return {'UpperArm.'+side:1-t,'LowerArm.'+side:t}
def torso(B,C,tag):
    h=B.pos('Hips');c=B.pos('Chest');n=B.pos('Neck');sx=(1.06 if tag=='elf' else 1.0)
    center=(c+h)*.5;center[2]=-.065*sx
    ys=np.linspace(h[1]-.02,n[1]+.028,18)
    widths=np.interp(ys,[h[1]-.02,h[1]+.05,c[1]-.13,c[1]+.02,n[1]-.035,n[1]+.028],[.174,.171,.142,.182,.175,.082])*sx
    depths=np.interp(ys,[h[1]-.02,h[1]+.05,c[1]-.10,c[1]+.06,n[1]+.028],[.129,.142,.137,.158,.084])*sx
    vertical(B,center,ys,widths,depths,C['main'],lambda p:garment_weights(B,p),40,.045)
    # Heavy collar and chest seams follow cloth rather than hard barrel plates.
    paths=[]
    for side in [-1,1]:
        paths.append([(center[0]+side*.05*sx,n[1]-.02,center[2]-.10*sx),(center[0]+side*.105*sx,c[1]+.06,center[2]-.142*sx),(center[0]+side*.077*sx,c[1]-.10,center[2]-.137*sx),(center[0]+side*.063*sx,h[1]+.075,center[2]-.137*sx)])
    for p in paths:cord(B,p,.006,C['thread'],lambda p:garment_weights(B,p))
    # Thick belt over waist; real seam edging and fastened central buckle.
    by=h[1]+.045
    vertical(B,center,[by-.039,by-.031,by+.030,by+.038],[.172*sx,.177*sx,.177*sx,.169*sx],[.144*sx,.150*sx,.150*sx,.143*sx],C['leather'],'Hips',32,.018)
    for y in [by-.028,by+.028]:
        vertical(B,center,[y-.004,y+.004],[.178*sx]*2,[.151*sx]*2,C['thread'],'Hips',32,0)
    plate(B,np.array([center[0],by,center[2]-.151*sx]),.045,.030,.013,C['metal'],'Hips',8)
    plate(B,np.array([center[0],by,center[2]-.164*sx]),.029,.017,.005,C['shadow'],'Hips',8)
    for side in [-1,1]:
        a=np.array([center[0]+side*.14*sx,by-.065,center[2]-.115*sx])
        ornate_box(B,a,.81 if tag=='mage' else .95,C['leather'],'Hips')
        # Pouch flap seam and buckle.
        cord(B,[a+[-.045,.027,-.044],a+[0,.005,-.055],a+[.045,.027,-.044]],.006,C['thread'],'Hips')
        plate(B,a+[0,.012,-.055],.015,.017,.006,C['metal'],'Hips',8)
def sleeves(B,C,tag):
    for side in ('L','R'):
        s=B.pos('UpperArm.'+side);e=B.pos('LowerArm.'+side);w=B.pos('Wrist.'+side)
        # Cloth from shoulder to wrist. Articulated seam sits above wrist bone.
        end=mix(e,w,.92);start=mix(s,e,-.12)
        centers=[mix(s,e,t) for t in [-.13,0,.12,.35,.65,.86,1.0]]+[mix(e,w,t) for t in [.14,.34,.56,.75,.91]]
        radii=[(.091,.088),(.102,.095),(.103,.097),(.091,.086),(.082,.075),(.067,.066),(.067,.061),(.068,.065),(.062,.060),(.057,.053),(.052,.049),(.048,.047)]
        rings(B,centers,radii,C['sleeve'],lambda p:arm_weights(B,p,side),20,fold=.045)
        # Layered vambraces/cuffs, slimmer for Mage, practical for archer.
        r=.056 if tag=='mage' else .066
        t0=.64 if tag=='mage' else .20
        centers=[mix(e,w,t) for t in [t0,t0+.04,(t0+.92)*.5,.86,.92]]
        rads=[(r*.91,r*.88),(r,r*.94),(r*.95,r*.9),(r*.86,r*.80),(r*.88,r*.83)]
        rings(B,centers,rads,C['leather'],'LowerArm.'+side,20,fold=.018)
        for t in [t0+.045,.87]:
            a=mix(e,w,t-.015);z=mix(e,w,t+.015)
            rr=r*(1.0 if t<.7 else .88)
            rings(B,[a,z],[(rr,rr*.94)]*2,C['thread'],'LowerArm.'+side,20,fold=0)
        # Grounded wrapped leather shoulder cap on Elf, soft cloth collar on Mage.
        if tag=='elf' and side=='R':
            for t,rr in [(-.10,.112),(.12,.106),(.32,.094)]:
                cen=[mix(s,e,t+i) for i in [0,.045,.18,.23]]
                rings(B,cen,[(rr*.84,rr*.79),(rr,rr*.95),(rr*.91,rr*.87),(rr*.79,rr*.76)],C['leather'],'UpperArm.'+side,20,fold=0)
                rings(B,[mix(s,e,t+.16),mix(s,e,t+.19)],[(rr*.94,rr*.9)]*2,C['thread'],'UpperArm.'+side,16)
def trousers(B,C):
    for side in ('L','R'):
        a=B.pos('UpperLeg.'+side);e=B.pos('LowerLeg.'+side);f=B.pos('Foot.'+side)
        centers=[mix(a,e,t) for t in [-.06,.1,.26,.50,.75,.92,1.0]]+[mix(e,f,t) for t in [.13,.31,.51,.71,.88,.94]]
        radii=[(.095,.102),(.099,.105),(.096,.098),(.085,.09),(.074,.08),(.064,.068),(.063,.066),(.061,.064),(.057,.063),(.051,.054),(.048,.050),(.046,.048),(.043,.046)]
        def w(p):
            t=ease((e[1]+.09-p[1])/.17);return {'UpperLeg.'+side:1-t,'LowerLeg.'+side:t}
        rings(B,centers,radii,C['shadow'],w,24,fold=.04)
        # Boots are separate from linen trousers; elongated leather greaves.
        pts=[mix(e,f,s) for s in [.28,.34,.54,.76,.91,.96]]
        rings(B,pts,[(.062,.063),(.064,.065),(.057,.06),(.052,.054),(.048,.051),(.048,.05)],C['leather'],'LowerLeg.'+side,22,fold=.02)
        for s in [.34,.55,.75]:
            r=.063-(s-.34)*.023
            rings(B,[mix(e,f,s-.018),mix(e,f,s+.018)],[(r,r),(r,r)],C['thread'],'LowerLeg.'+side,18,fold=0)
def skirt(B,C,tag):
    h=B.pos('Hips');center=h.copy();center[2]=-.075
    # Four cutaway panels; splits along the legs permit actual walk/run/roll.
    # All panels blend Hips to matching thigh and lower leg; no rigid long cone.
    mage=tag=='mage'
    by=h[1]+.005
    # panel at +X and -X, split front/back; broad flaring coat.
    for side,s in [('L',-1),('R',1)]:
        for front in [True,False]:
            if s==1: a0=(-math.pi/2+.30 if front else .070);a1=(-.070 if front else math.pi/2-.16)
            else:a0=(math.pi+.070 if front else math.pi/2+.16);a1=(math.pi*1.5-.30 if front else math.pi-.070)
            depth=.70 if mage else .31
            if mage and not front:depth=.76
            if not mage and not front:depth=.41
            rows=17 if mage else 11;cols=21
            v=[];uv=[];faces=[]
            for r in range(rows):
                t=r/(rows-1);y=by-depth*t
                for i in range(cols):
                    u=i/(cols-1);a=a0+(a1-a0)*u
                    knee=B.pos('LowerLeg.'+side)
                    # Open sides taper into leg, while weighted sides follow stride.
                    cx=center[0]+s*.028*t
                    rx=.183+( .085 if mage else .034)*t
                    rz=.164+(.112 if mage else .060)*t
                    wr=1+.048*math.cos(u*math.pi*8+t*2)+.03*math.sin(u*math.pi*3-t*4)
                    yy=y+(.045 if mage else .032)*t*(abs(2*u-1)**1.6)+.016*t*math.sin(u*TAU*2.2)
                    v.append((cx+rx*math.cos(a)*wr,yy,center[2]+rz*math.sin(a)*wr))
                    uv.append((u*1.2,t*2.1))
            for r in range(rows-1):
                for i in range(cols-1):
                    q=r*cols+i;faces.append((q,q+cols,q+cols+1,q+1))
            def w(p,side=side):
                return leg_weights(B,p,side,.90 if mage else .78)
            B.add(v,faces,uv,C['skirt'],w)
            # subtle seam and hem edging: separate generated geometry, same bones.
            for i in (0,cols-1):cord(B,[v[r*cols+i] for r in range(rows)],.0055,C['thread'],w)
            cord(B,[v[(rows-1)*cols+i] for i in range(cols)],.006,C['thread'],w)
            # Raised broad outer fold seam along back edge, dark low contrast.
            if mage:
                cord(B,[v[r*cols+cols//2] for r in range(1,rows-1)],.0038,C['weave'],w)
def capelet(B,C,tag):
    sh=B.pos('Chest');ne=B.pos('Neck');center=sh.copy();center[2]=-.065
    mage=tag=='mage'
    # Rolled traveler mantle, no stiff shoulder wings. Organic scallops.
    rows=[(.080,.073,ne[1]+.035,0),(.097,.096,ne[1]+.010,.014),(.158,.150,ne[1]-.048,.044),(.220,.182,ne[1]-.105,.067),(.224,.187,ne[1]-.125,.080)]
    n=40;v=[];f=[];uv=[]
    for k,(rx,rz,y,drop) in enumerate(rows):
        for i in range(n+1):
            a=TAU*i/n;t=k/(len(rows)-1)
            rr=1+.035*t*math.cos(a*10+.2*t)
            # Elf mantle asymmetrical, opposite archer draw arm.
            asym=.035*t*max(0,math.cos(a)) if not mage else 0
            v.append((center[0]+rx*math.cos(a)*rr,y-drop*max(0,-math.sin(a))**1.5-asym,center[2]+rz*math.sin(a)*rr))
            uv.append((i/n*1.5,t*.6))
    for k in range(len(rows)-1):
        for i in range(n):
            q=k*(n+1)+i;f.append((q,q+1,q+n+2,q+n+1))
    B.add(v,f,uv,C['mantle'],'Chest')
    cord(B,[v[-(n+1)+i] for i in range(n+1)],.007,C['thread'],'Chest')
    # Brooch and clasp at the neckline; no glowing sci-fi circles.
    c=np.array([center[0],ne[1]-.135,center[2]-.192])
    plate(B,c,.037,.042,.015,C['metal'],'Chest',10)
    plate(B,c+[0,0,-.015],.023,.028,.008,C['gem'],'Chest',10)
    if not mage:
        # Original diagonal practical carry harness, not armor borrowed from game.
        y=sh[1];p=[(center[0]+.16,y+.087,center[2]-.135),(center[0]+.075,y+.003,center[2]-.174),(center[0]-.040,y-.110,center[2]-.161),(center[0]-.125,B.pos('Hips')[1]+.075,center[2]-.129)]
        strip(B,p,.061,C['leather'],lambda p:garment_weights(B,p))
        for k in [-.022,.022]:cord(B,[(x+k,y,z-.006) for x,y,z in p],.004,C['thread'],lambda p:garment_weights(B,p))
        c=np.array(p[2]);plate(B,c+[0,0,-.009],.036,.027,.012,C['metal'],'Chest',8)
        plate(B,c+[0,0,-.025],.024,.017,.003,C['shadow'],'Chest',8)
def elf_head(B,C):
    h=B.pos('Head')
    # Hunter's hood is folded back around the neck. This exposes the distinct
    # natural elven ears, angular adult face and dark ash-brown hair.
    center=[h[0],0,h[2]+.015]
    vertical(B,center,[h[1]-.075,h[1]-.050,h[1]-.025,h[1]+.005,h[1]+.039,h[1]+.047],
             [.100,.132,.153,.153,.143,.123],[.102,.130,.159,.172,.162,.139],
             C['mantle'],'Head',36,.055,arc=(-.10,math.pi+.10))
    # Folded hood hem rises around the back, with subtle thread edge.
    pts=[]
    for k in range(32):
        a=-.10+(math.pi+.20)*k/31
        pts.append([h[0]+.126*math.cos(a),h[1]+.048,h[2]+.015+.142*math.sin(a)])
    cord(B,pts,.005,C['thread'],'Head')
    # Small original anatomical ear additions, not giant cartoon elf fins.
    skin=C['face']
    for sign in [-1,1]:
        c=h+np.array([sign*.088,.136,-.031])
        tip=h+np.array([sign*.172,.182,.008])
        m1=mix(c,tip,.32)+[0,.032,-.015]
        m2=mix(c,tip,.44)+[0,-.030,-.006]
        mid=mix(c,tip,.46)+[0,.0,-.021]
        back=mix(c,tip,.40)+[0,0,.010]
        v=[c,m1,tip,m2,mid,back]
        f=[(0,1,4),(1,2,4),(2,3,4),(3,0,4),(0,5,1),(1,5,2),(2,5,3),(3,5,0)]
        if sign<0:f=[tuple(reversed(a)) for a in f]
        B.add(v,f,[(0,0),(0,1),(1,.5),(0,.25),(.45,.50),(.4,.5)],skin,'Head')
        # Subtle inner-ear seam follows curvature, same skin material.
        cord(B,[c+[0,0,-.012],mid,tip],.0045,skin,'Head',5)
    # Leather cord across the forehead and around the hair. Held slim to avoid
    # masking the brows, and a small dull brass keeper above the temple.
    ys=[h[1]+.207,h[1]+.215,h[1]+.224]
    vertical(B,[h[0],0,h[2]-.003],ys,[.108,.112,.108],[.123,.127,.123],C['leather'],'Head',32,.008,arc=(math.pi+.22,TAU-.22))
    p=np.array([h[0]+.060,h[1]+.215,h[2]-.106])
    plate(B,p,.011,.011,.003,C['metal'],'Head',8)
def hood(B,C,tag):
    h=B.pos('Head');mage=tag=='mage'
    if not mage:
        elf_head(B,C);return
    # Hood covers the sides/back of adult face; open slit is unobscured.
    # Mage top taller, with cloth point and front edge; Elf has a lower hunting hood.
    top=h[1]+(.305 if mage else .303)
    rows=[(h[1]-.040,.122,.118,-.015),(h[1]+.025,.153,.150,-.018),(h[1]+.105,.168,.163,-.015),(h[1]+.180,.170,.171,-.006),(h[1]+.235,.138,.144,.003),(top-.030,.077,.083,.008),(top,.009,.012,.012)]
    n=40;v=[];f=[];uv=[]
    for k,(y,rx,rz,zshift) in enumerate(rows):
        t=k/(len(rows)-1)
        for i in range(n+1):
            u=i/n; a=-.90+(math.pi+1.80)*u
            rr=1+.025*math.cos(a*11+t*3)
            v.append([h[0]+rx*math.cos(a)*rr,y,h[2]+zshift+rz*math.sin(a)*rr])
            uv.append((u*1.5,t*1.2))
    for k in range(len(rows)-1):
        for i in range(n):
            q=k*(n+1)+i;f.append((q,q+1,q+n+2,q+n+1))
    B.add(v,f,uv,C['mantle'],'Head')
    for i in [0,n]:
        cord(B,[v[k*(n+1)+i] for k in range(len(rows))],.008,C['thread'],'Head')
    # A close-fitting scarf obscures the simplified lower face, preserving the
    # visible eyes and making the characters feel human and grounded.
    y0=h[1]-.036
    y1=h[1]+(.085 if mage else .035)
    # Front mask is curved with three fabric folds, not a flat plate.
    a0=math.pi+.22; a1=TAU-.22
    vertical(B,[h[0],0,h[2]-.020],[y0-.006,y0,y0+.035,y0+.070,y1],[.102,.112,.115,.113,.106],[.101,.120,.137,.139,.132],C['shadow'],'Head',25,.018,arc=(a0,a1))
    # Tailored top seam, follows the actual crown rather than floating above it.
    if mage:
        cord(B,[v[k*(n+1)+n//2] for k in range(len(rows))],.0045,C['weave'],'Head')
def staff(B,C):
    w=B.pos('Wrist.R');middle=B.pos('Middle1.R')
    grip=middle+np.array([0,-.023,-.005]);c=grip.copy()
    # Practical wood shaft: actual grip remains attached to right wrist.
    ys=[c[1]-.61,c[1]-.59,c[1]-.38,c[1]-.14,c[1]+.10,c[1]+.37,c[1]+.62,c[1]+.68]
    vertical(B,c,ys,[.015,.020,.019,.021,.022,.018,.021,.024],[.016,.019,.019,.020,.020,.018,.021,.024],C['wood'],'Wrist.R',20,.03)
    for dy,r,mat in [(-.58,.027,C['metal']),(-.08,.027,C['leather']),(.04,.027,C['leather']),(.12,.026,C['metal']),(.60,.035,C['metal']),(.65,.038,C['metal'])]:
        vertical(B,c,[c[1]+dy-.014,c[1]+dy+.014],[r,r],[r,r],mat,'Wrist.R',18,0)
    # Spiral binding in palm, visible handhold on close view.
    p=[]
    for i in range(76):
        t=i/75;a=t*TAU*5
        p.append([c[0]+.024*math.cos(a),c[1]-.12+t*.25,c[2]+.024*math.sin(a)])
    cord(B,p,.0038,C['thread'],'Wrist.R',5)
    # A restrained caged crystal above wrought fork, not enormous neon diamond.
    y=c[1]+.73
    vertical(B,c,[y,y+.025,y+.065,y+.087,y+.145,y+.205],[.031,.054,.060,.056,.043,.008],[.031,.051,.060,.054,.042,.008],C['gem'],'Wrist.R',9,.025)
    for i in range(4):
        a=TAU*i/4
        p=[(c[0]+r*math.cos(a+t*.1),y+h,c[2]+r*math.sin(a+t*.1)) for t,(r,h) in enumerate([(.032,-.02),(.061,.02),(.071,.065),(.067,.124),(.043,.171)])]
        cord(B,p,.006,C['metal'],'Wrist.R',7)
    B.flush('ArcaneStaff',True)
def bow(B,C):
    w=B.pos('Wrist.L');g=B.pos('Middle1.L')+np.array([0,-.025,0.0])
    # Handgrip centered on actual palm (old bow had ~17cm lateral gap).
    # Bow plane YZ: limbs and taut string stay clear of the legs at idle.
    path=[];rs=[]
    for y in np.linspace(-.66,.66,45):
        t=abs(y)/.66
        offset=.185*(t**1.8)-.036*(math.sin(math.pi*t)**2)
        path.append([g[0]-.84*offset,g[1]+y,g[2]+.54*offset]);r=.017*(1-.58*t)
        rs.append((r*.76,r))
    rings(B,path,rs,C['wood'],'Wrist.L',12,fold=.015)
    # Horn laminations and narrow leather grip over smooth tapered bow.
    for sign in [-1,1]:
        p=path[:14] if sign<0 else path[-14:]
        cord(B,[[x-.009,y,z-.001] for x,y,z in p],.0045,C['metal'],'Wrist.L',5)
    h=slice(19,26);rings(B,path[h],[(.023,.023)]*len(path[h]),C['leather'],'Wrist.L',18)
    for y in np.linspace(-.058,.058,5):
        rings(B,[g+[0,y-.002,0],g+[0,y+.002,0]],[(.024,.024)]*2,C['thread'],'Wrist.L',14)
    B.flush('KaelLongbow',True)
    # Independently addressable taut string, same Wrist.L joint. Runtime can
    # hide it and substitute two dynamic strands during the draw pose.
    beam(B,path[0],path[-1],.0033,C['thread'],'Wrist.L',8)
    B.flush('KaelBowString')
    # Actual right-hand arrow, visible wooden shaft and original broadhead.
    g=B.pos('Middle1.R')+np.array([0,-.02,-.01])
    rings(B,[g+[0,-.29,0],g,g+[0,.41,0]],[(.006,.006)]*3,C['wood'],'Wrist.R',8)
    vertical(B,g,[g[1]+.385,g[1]+.420,g[1]+.485],[.010,.022,.001],[.010,.010,.001],C['metal'],'Wrist.R',8,0)
    for a in [0,TAU/3,2*TAU/3]:
        d=np.array([math.cos(a),0,math.sin(a)])
        v=[g+[0,-.26,0],g+[0,-.23,0]+d*.022,g+[0,-.16,0]+d*.021,g+[0,-.12,0]]
        B.add(v,[(0,1,2,3)],[(0,0),(1,0),(1,1),(0,1)],C['thread'],'Wrist.R')
    B.flush('ArcherArrow',True)
    # Leather tubular quiver inclines along back rather than a plastic cylinder.
    chest=B.pos('Chest')
    low=chest+np.array([.11,-.31,.20]);hi=chest+np.array([.22,.32,.20])
    pts=[mix(low,hi,t) for t in [0,.035,.22,.60,.91,.98,1.0]]
    rings(B,pts,[(.05,.049),(.067,.062),(.069,.067),(.071,.069),(.070,.067),(.076,.071),(.068,.064)],C['leather'],'Chest',24,fold=.018,closed=False)
    for t in [.06,.36,.74,.94]:
        rr=.074 if t<.9 else .079
        rings(B,[mix(low,hi,t-.017),mix(low,hi,t+.017)],[(rr,rr*.95)]*2,C['thread'],'Chest',20,fold=0)
    for i in range(5):
        a=TAU*i/5
        p=hi+np.array([math.cos(a)*.034,-.07,math.sin(a)*.033]);q=p+np.array([.038,.30+(i%2)*.042,0])
        beam(B,p,q,.006,C['wood'],'Chest',7)
        for j in range(3):
            b=TAU*j/3;d=np.array([math.cos(b),0,math.sin(b)])
            vv=[q+[0,-.105,0],q+d*.018+[0,-.078,0],q+d*.019+[0,-.021,0],q]
            B.add(vv,[(0,1,2,3)],[(0,0),(1,0),(1,1),(0,1)],C['thread'],'Chest')
    B.flush('ArcherQuiver',True)
def smooth_source_surface(j,b,pr):
    a=pr['attributes']
    if 'NORMAL' not in a:return
    p=base.read_accessor(j,b,a['POSITION'])
    n=base.read_accessor(j,b,a['NORMAL'])
    groups={}
    for i,pt in enumerate(p):
        key=tuple(np.round(pt,7));groups.setdefault(key,[]).append(i)
    for ix in groups.values():
        if len(ix)<2:continue
        # Average only common/similar normals; preserve actual lip/finger creases.
        for i in ix:
            similar=[k for k in ix if np.dot(n[i],n[k])>.25]
            n[i]=unit(np.mean(n[similar],axis=0))
    a['NORMAL']=base.acc(j,b,n,'VEC3',target=34962)

def rebuild(tag):
    j,b=base.glb_read(SRC/(tag+'.glb'))
    base.tune(j,tag)
    B=Builder(j,b)
    if tag=='mage':
        palette={'main':([.079,.064,.107],'cloth',0,.91),'sleeve':([.059,.046,.076],'cloth',0,.91),'skirt':([.055,.043,.073],'cloth',0,.92),'mantle':([.100,.078,.140],'cloth',0,.91),'shadow':([.030,.026,.035],'cloth',0,.93),'weave':([.085,.070,.101],'cloth',0,.92),'leather':([.072,.044,.032],'leather',0,.82),'thread':([.245,.182,.103],'cloth',0,.80),'metal':([.255,.190,.097],'metal',.58,.52),'wood':([.070,.042,.025],'wood',0,.8),'gem':([.17,.12,.33],'metal',.15,.45)}
    else:
        palette={'main':([.081,.100,.065],'cloth',0,.91),'sleeve':([.076,.067,.046],'cloth',0,.92),'skirt':([.069,.086,.056],'cloth',0,.93),'mantle':([.063,.095,.054],'cloth',0,.91),'shadow':([.036,.037,.030],'cloth',0,.92),'weave':([.099,.110,.073],'cloth',0,.86),'leather':([.118,.063,.033],'leather',0,.85),'thread':([.229,.165,.094],'cloth',0,.80),'metal':([.24,.23,.14],'metal',.65,.49),'wood':([.128,.074,.035],'wood',0,.78),'gem':([.10,.12,.09],'metal',.1,.55)}
    C={k:material(j,b,f'V22_{tag}_{k}',*v,emit=([.20,.10,.35] if k=='gem' and tag=='mage' else None)) for k,v in palette.items()}
    C['face']=next(i for i,m in enumerate(j['materials']) if m['name']==tag+'_skin')
    if tag=='elf':
        hair=next(m for m in j['materials'] if m['name']=='elf_white')
        hair['pbrMetallicRoughness']['baseColorFactor']=[.22,.16,.10,1]
    # Remove only stock torso clothes and stock baggy trousers; actual hands,
    # head, boots and the CC0 original skeleton remain. New tailored geometry
    # has its own UVs and blended skin. Existing head eyes and hair retained.
    body=j['nodes'][B.names['Medieval_Body']]
    j['meshes'][body['mesh']]['primitives']=[p for p in j['meshes'][body['mesh']]['primitives'] if j['materials'][p['material']]['name'].endswith('_skin')]
    legs=j['nodes'][B.names['Medieval_Legs']];legs.pop('mesh',None);legs.pop('skin',None)
    head=j['nodes'][B.names['Medieval_Head']]
    j['meshes'][head['mesh']]['primitives']=[p for p in j['meshes'][head['mesh']]['primitives'] if not j['materials'][p['material']]['name'].endswith('_darkbrown')]
    # Original boot toes remain rigged to Foot; remove stock shin geometry
    # which otherwise cuts through new greaves. Reuse visual leather material.
    feet=j['nodes'][B.names['Medieval_Feet']]
    j['meshes'][feet['mesh']]['primitives']=[p for p in j['meshes'][feet['mesh']]['primitives'] if j['materials'][p['material']]['name'].endswith('_lightbrown')]
    for p in j['meshes'][feet['mesh']]['primitives']:p['material']=C['leather']
    for p in j['meshes'][head['mesh']]['primitives']+j['meshes'][body['mesh']]['primitives']:
        if j['materials'][p['material']]['name'].endswith(('_skin','_white')):smooth_source_surface(j,b,p)

    if tag=='mage':
        old=j['nodes'][B.names['ArcanePointedHat']];old.pop('mesh',None);old.pop('skin',None)
    torso(B,C,tag);sleeves(B,C,tag);trousers(B,C);skirt(B,C,tag);capelet(B,C,tag)
    B.flush('V22PilgrimShoulderMantle' if tag=='mage' else 'V22RangerCarryHarness')
    hood(B,C,tag);B.flush('V22PilgrimHood' if tag=='mage' else 'V22RangerHood')
    if tag=='mage':staff(B,C)
    else:bow(B,C)
    return j,b
if __name__=='__main__':
    DEST.mkdir(exist_ok=True);(DEST/'previews').mkdir(exist_ok=True)
    for tag in ['mage','elf']:
        j,b=rebuild(tag)
        base.glb_write(DEST/(tag+'.glb'),j,b)
        prune(DEST/(tag+'.glb'),DEST/'previews'/(tag+'.glb'))
        print('REDESIGN',tag,'meshes',len(j['meshes']),'material',len(j['materials']))
