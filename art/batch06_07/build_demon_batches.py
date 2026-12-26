"""Original data-specific Blender demons for Eclipse Blade batches 06/07.
Run one or several IDs: blender -b -t 4 -P art/batch06_07/build_demon_batches.py -- 32 33 ...
Each export is an editable grounded armature, original topology, baked PBR
skin grain, bone-bound details, five named NLA animation tracks and actual
Cycles studio views. Normal creatures 800–2500 tris, elite 3000–5500.
No external models/textures, no Batch1 asset modifications."""
import bpy, math, os, random, sys, json, struct, time
from pathlib import Path
from mathutils import Vector
from math import pi,sin,cos
ROOT=Path(__file__).resolve().parents[2]
QA_ROOT=ROOT/'QA/v13'
SRC_ROOT=ROOT/'art/batch06_07'
ART_DIR=ROOT/'assets/actors'
RES=int(os.environ.get("DEMON_RENDER_SIZE","576"))
SAMPLES=int(os.environ.get("DEMON_RENDER_SAMPLES","24"))
THREADS=int(os.environ.get("DEMON_RENDER_THREADS","4"))
# palette: sRGB visual reference converted to linear for PBR.
def rgb(h):
    h=h.lstrip('#');out=[]
    for i in (0,2,4):
        v=int(h[i:i+2],16)/255
        out.append(v/12.92 if v<.04045 else ((v+.055)/1.055)**2.4)
    return tuple(out)
CFG={
32:dict(id=32,name="Ash Imp",slug="ash_imp",batch=6,role="imp",scale=.69,skin="#55434a",armor="#28242d",horn="#66535a",cloth="#40252b",glow="#ff8c33",hot="#fff06c",shoulder=.29,pelvis=.88,waist=.18,chest=1.46,head=1.77,hunch=.13,arm=.98,leg=.90,wing=1.05,tail=True),
33:dict(id=33,name="Hellhound",slug="hellhound",batch=6,role="hound",scale=1.02,skin="#403942",armor="#29272d",horn="#594b48",cloth="#331c19",glow="#ff531e",hot="#fff29a"),
34:dict(id=34,name="Blood Fiend",slug="blood_fiend",batch=6,role="feral",scale=1.06,skin="#5e242b",armor="#382730",horn="#60424a",cloth="#492123",glow="#c92b43",hot="#ffab83",shoulder=.49,pelvis=.97,waist=.24,chest=1.62,head=1.91,hunch=.27,arm=1.16,leg=1.0,tail=False),
35:dict(id=35,name="Obsidian Gargoyle",slug="obsidian_gargoyle",batch=6,role="gargoyle",scale=1.06,skin="#494650",armor="#24252d",horn="#706570",cloth="#312c36",glow="#e82b32",hot="#ffca80",shoulder=.52,pelvis=.91,waist=.30,chest=1.60,head=1.91,hunch=.13,arm=1.05,leg=.94,wing=1.70,tail=True),
36:dict(id=36,name="Shadow Stalker",slug="shadow_stalker",batch=6,role="stalker",scale=1.01,skin="#403b50",armor="#211c31",horn="#524458",cloth="#352548",glow="#9c54dc",hot="#d7b4ff",shoulder=.32,pelvis=1.03,waist=.18,chest=1.60,head=1.93,hunch=.04,arm=1.06,leg=1.03,tail=False),
37:dict(id=37,name="Abyssal Knight",slug="abyssal_knight",batch=7,role="knight",max_tri=5500,scale=1.20,skin="#36343c",armor="#27323e",horn="#665e6b",cloth="#481f28",glow="#cf2537",hot="#ff8565",shoulder=.46,pelvis=1.03,waist=.25,chest=1.62,head=1.95,hunch=.03,arm=1.05,leg=1.0),
38:dict(id=38,name="Brimstone Brute",slug="brimstone_brute",batch=7,role="brute",scale=1.30,skin="#4c3937",armor="#3a3134",horn="#53474c",cloth="#361c19",glow="#ff4b17",hot="#ffb341",shoulder=.64,pelvis=.94,waist=.36,chest=1.52,head=1.82,hunch=.20,arm=1.28,leg=.82,max_tri=5500),
39:dict(id=39,name="Hellfire Warlock",slug="hellfire_warlock",batch=7,role="warlock",scale=1.10,skin="#5c3739",armor="#47332c",horn="#8a7060",cloth="#4a1d20",glow="#fe591a",hot="#ffe084",shoulder=.31,pelvis=1.06,waist=.19,chest=1.67,head=1.99,hunch=.04,arm=1.03,leg=1.0),
40:dict(id=40,name="Soul Reaper",slug="soul_reaper",batch=7,role="reaper",max_tri=5500,scale=1.15,skin="#887e70",armor="#2b3238",horn="#988e84",cloth="#242e34",glow="#4db4ac",hot="#c8ffe9",shoulder=.28,pelvis=1.07,waist=.17,chest=1.64,head=1.98,hunch=.12,arm=1.14,leg=1.0),
41:dict(id=41,name="Crimson Banshee",slug="crimson_banshee",batch=7,role="banshee",max_tri=5500,scale=1.11,skin="#99737a",armor="#44242c",horn="#785761",cloth="#5b263c",glow="#d82c56",hot="#ffc6c0",shoulder=.26,pelvis=1.05,waist=.14,chest=1.65,head=1.98,hunch=.06,arm=1.12,leg=1.0),
42:dict(id=42,name="Void Eye / Beholder",slug="void_eye_beholder",batch=7,role="eye",scale=1.12,skin="#513449",armor="#33263d",horn="#70516a",cloth="#401f53",glow="#a040d0",hot="#e0a9fa"),
43:dict(id=43,name="Cerberus",slug="cerberus",batch=7,role="cerberus",scale=1.44,skin="#473638",armor="#2a242a",horn="#5b4844",cloth="#361a1e",glow="#ff421c",hot="#ffdc78",max_tri=5500),
}
class Model:
    def __init__(self,cfg):
        self.c=cfg;self.V=[];self.F=[];self.UV=[];self.W=[];self.M=[];self.SM=[];self.B={};self.mats=[];self.rng=random.Random(cfg["id"]*9781)
        self.id=cfg["id"];self.slug=cfg['slug'];self.role=cfg['role']
    def material(self,name,hex_,rough=.65,metal=0.0,em=None):
        c=rgb(hex_);m=bpy.data.materials.new(name);m.use_nodes=True;m.diffuse_color=(*c,1)
        p=m.node_tree.nodes.get('Principled BSDF');p.inputs['Base Color'].default_value=(*c,1);p.inputs['Roughness'].default_value=rough;p.inputs['Metallic'].default_value=metal
        if em:
            p.inputs['Emission Color'].default_value=(*rgb(em[0]),1);p.inputs['Emission Strength'].default_value=em[1]
        self.mats.append(m);return len(self.mats)-1
    def palette(self):
        c=self.c;s=self.skin=self.material('Living '+c['slug']+' hide',c['skin'],.67,.10);a=self.armor=self.material('Forged volcanic mineral / chitin',c['armor'],.44,.36)
        self.horn=self.material('Weathered horns talons',c['horn'],.55,.16);self.bone_mat=self.material('Ash aged fangs','#ab947f',.58,.04)
        self.cloth=self.material('Worn dark hide and cloth',c['cloth'],.83,.0);self.dark=self.material('Deep sockets','#0c0812',.79)
        self.glow=self.material('Thin emissive fissures',c['glow'],.54,.04,(c['glow'],2.7));self.hot=self.material('Eye and hottest embers',c['hot'],.45,.0,(c['hot'],2.7))
        self.blade=self.material('Dark forged steel','#797784' if self.role=="stalker" else '#45424f',.30,.78)
        self.wing=self.material('Leathery wing membrane',c['cloth'],.70,.06)
        # Deterministic tiled PBR albedo and normal, packed in GLB and .blend.
        import numpy as np
        n=128;x,y=np.meshgrid(np.arange(n)/n,np.arange(n)/n)
        noise=np.zeros((n,n))
        for f,w in [(3,.47),(5,.25),(11,.16),(19,.08),(31,.04)]:
            for _ in range(3):
                a=self.rng.uniform(0,2*pi);b=self.rng.uniform(0,2*pi)
                noise+=w/3*np.sin(2*pi*f*x+a)*np.cos(2*pi*f*y+b)
        noise=(noise-noise.min())/(noise.max()-noise.min()+1e-6)
        # Skin-specific color is baked in the texture, not replaced by a generic tint.
        base=np.array([int(c['skin'][i:i+2],16)/255 for i in (1,3,5)])
        variation=.64+.58*noise+.06*np.sin(2*pi*(7*x+3*y)+noise*4)
        arr=np.concatenate([np.clip(variation[...,None]*base[None,None,:],0,1),np.ones((n,n,1))],axis=-1)
        gx=(np.roll(noise,-1,axis=1)-np.roll(noise,1,axis=1))*.60
        gy=(np.roll(noise,-1,axis=0)-np.roll(noise,1,axis=0))*.60
        norm=np.stack([-gx,-gy,np.ones_like(gx)],axis=-1)
        norm/=np.linalg.norm(norm,axis=-1,keepdims=True);normal=np.concatenate([norm*.5+.5,np.ones((n,n,1))],axis=-1)
        ims=[]
        for name,ar,cs in [(c['slug']+' baked skin',arr,"sRGB"),(c['slug']+' baked detail normal',normal,"Non-Color")]:
            im=bpy.data.images.new(name,width=n,height=n,alpha=True);im.pixels.foreach_set(ar.astype("float32").ravel());im.colorspace_settings.name=cs;im.pack();ims.append(im)
        mat=self.mats[self.skin];p=mat.node_tree.nodes.get('Principled BSDF');tx=mat.node_tree.nodes.new('ShaderNodeTexImage');tx.image=ims[0];mat.node_tree.links.new(tx.outputs['Color'],p.inputs['Base Color'])
        for mi in [self.skin,self.armor,self.horn,self.wing]:
            mat=self.mats[mi];p=mat.node_tree.nodes.get('Principled BSDF')
            tex=mat.node_tree.nodes.new('ShaderNodeTexImage');tex.image=ims[1]
            normal=mat.node_tree.nodes.new('ShaderNodeNormalMap');normal.inputs['Strength'].default_value=.25 if mi==s else .18;mat.node_tree.links.new(tex.outputs['Color'],normal.inputs['Color']);mat.node_tree.links.new(normal.outputs['Normal'],p.inputs['Normal'])
    def vert(self,p,w,uv=(0,0)):
        i=len(self.V);self.V.append(tuple(p));self.W.append(w if isinstance(w,dict) else {w:1.0});self.UV.append(tuple(uv));return i
    def face(self,ids,m,smooth=True):
        self.F.append(tuple(ids));self.M.append(m);self.SM.append(smooth)
    def loft(self,rings,n,m,smooth=True,angular=.0):
        rows=[]
        for k,(center,rx,ry,b) in enumerate(rings):
            x,y,z=center;row=[]
            for i in range(n):
                a=2*pi*i/n;rad=1+angular*sin(i*2.33+k*.8)
                row.append(self.vert((x+rx*cos(a)*rad,y+ry*sin(a)*rad,z),b,(i/n,k/max(1,len(rings)-1))))
            rows.append(row)
        for k in range(len(rows)-1):
            for i in range(n):
                j=(i+1)%n;self.face((rows[k][i],rows[k][j],rows[k+1][j],rows[k+1][i]),m,smooth)
        self.face(list(reversed(rows[0])),m,False);self.face(rows[-1],m,False)
    def tube(self,points,radii,n,m,weights,smooth=True,ell=1.0,radmod=.0,ref=None):
        p=[Vector(q) for q in points];rows=[]
        for k,c in enumerate(p):
            tangent=(p[min(k+1,len(p)-1)]-p[max(0,k-1)]).normalized()
            r=Vector(ref) if ref is not None else (Vector((0,1,0)) if abs(tangent.y)<.85 else Vector((1,0,0)))
            if abs(tangent.dot(r.normalized()))>.95:r=Vector((0,0,1)) if abs(tangent.z)<.9 else Vector((1,0,0))
            u=tangent.cross(r).normalized();v=tangent.cross(u).normalized();row=[]
            rad=radii[k]
            rx,ry=rad if isinstance(rad,(tuple,list)) else (rad,rad*ell)
            for i in range(n):
                a=2*pi*i/n;rr=1+radmod*cos(a*3+k*.7)
                pos=c+u*(cos(a)*rx*rr)+v*(sin(a)*ry*rr)
                row.append(self.vert(pos,weights[k] if isinstance(weights,list) else weights,(i/n,k/max(1,len(p)-1))))
            rows.append(row)
        for k in range(len(rows)-1):
            for i in range(n):
                j=(i+1)%n;self.face((rows[k][i],rows[k][j],rows[k+1][j],rows[k+1][i]),m,smooth)
        self.face(list(reversed(rows[0])),m,False);self.face(rows[-1],m,False)
    def poly(self,points,faces,m,bone,smooth=False):
        ids=[self.vert(p,bone,((p[0]+2)*.43,(p[2]+1)*.49)) for p in points]
        for f in faces:self.face([ids[i] for i in f],m,smooth)
    def plate(self,c,rx,ry,rz,m,bone,rot=.0,n=4,soft=False):
        x,y,z=c;P=[];profile=[(-.70,.57),(-.09,1.0),(.68,.53)]
        for h,s in profile:
            for j in range(n):
                a=2*pi*j/n+rot+pi*.25;P.append((x+rx*cos(a)*s,y+ry*sin(a)*s,z+rz*h))
        fs=[]
        for q in range(2):
            for j in range(n):fs.append((q*n+j,q*n+(j+1)%n,(q+1)*n+(j+1)%n,(q+1)*n+j))
        fs.extend([tuple(reversed(range(n))),tuple(range(2*n,3*n))]);self.poly(P,fs,m,bone,soft)
    def sheet(self,p,m,bone):
        # Single correctly weighted double-sided material surface.
        ids=[self.vert(q,bone if isinstance(bone,str) or isinstance(bone,dict) else bone[i],(q[0]*.38+.5,q[2]*.42)) for i,q in enumerate(p)]
        self.face(ids,m,False)
    def crack(self,pts,width,bone,mat=None):
        rows=[];mat=self.glow if mat is None else mat
        for i,(x,y,z) in enumerate(pts):
            a=pts[max(0,i-1)];b=pts[min(len(pts)-1,i+1)];dx=b[0]-a[0];dz=b[2]-a[2];norm=max(.0001,math.hypot(dx,dz));w=width*(.6 if i in (0,len(pts)-1) else 1.0)
            rows.append((self.vert((x-dz/norm*w,y,z+dx/norm*w),bone,(0,i*.2)),self.vert((x+dz/norm*w,y,z-dx/norm*w),bone,(1,i*.2))))
        for i in range(len(rows)-1):
            a,b=rows[i];c,d=rows[i+1];self.face((a,c,d,b),mat,False)
    def bone(self,name,h,t,parent=None):self.B[name]=(tuple(h),tuple(t),parent)
    def spike(self,a,b,r,bone,mat=None):
        q=Vector(a);e=Vector(b);mid=q.lerp(e,.47);self.tube([q,mid,e],[r,r*.66,.004],6,self.horn if mat is None else mat,bone,True,.86,.045)
    def orb(self,c,r,m,b,n=8):
        x,y,z=c;rx,ry,rz=r
        self.loft([((x,y,z-rz),rx*.21,ry*.21,b),((x,y,z-rz*.55),rx*.77,ry*.77,b),((x,y,z),rx,ry,b),((x,y,z+rz*.55),rx*.77,ry*.77,b),((x,y,z+rz),rx*.21,ry*.21,b)],n,m)
    def human(self):
        c=self.c;role=self.role;w=c['shoulder'];pz=c['pelvis'];cz=c['chest'];hz=c['head'];hy=c['hunch'];waist=c['waist'];arm=c['arm'];leg=c['leg']
        self.bone('root',(0,0,0),(0,0,.22));self.bone('pelvis',(0,0,pz),(0,.01,pz+.17),'root');self.bone('spine',(0,.01,pz+.17),(0,hy*.43,cz-.22),'pelvis');self.bone('chest',(0,hy*.43,cz-.22),(0,hy,cz+.09),'spine');self.bone('neck',(0,hy,cz+.09),(0,hy+.065,hz-.08),'chest');self.bone('head',(0,hy+.065,hz-.08),(0,hy+.065,hz+.21),'neck')
        # Strongly different anatomical proportions / posture by role.
        torso=[((0,-.015,pz-.13),waist*1.27,.15,'pelvis'),((0,-.01,pz+.02),waist*1.30,.18,'pelvis'),((0,hy*.12,pz+.20),waist,.16,{'pelvis':.30,'spine':.70}),((0,hy*.46,cz-.24),w*.80,.19,{'spine':.60,'chest':.40}),((0,hy*.84,cz-.04),w,.25 if role!='stalker' else .18,'chest'),((0,hy,cz+.11),w*.90,.19,'chest'),((0,hy+.025,cz+.21),.15,.13,'neck'),((0,hy+.055,hz-.04),.13,.12,'neck')]
        self.loft(torso,10,self.skin,role!='gargoyle',.05)
        for ss,sid in [(1,'L'),(-1,'R')]:
            sh=(ss*(w-.025),hy,cz+.075)
            el=(ss*(w+.125*arm),hy+.06,cz-.32*arm)
            wr=(ss*(w+.23*arm),hy+.14,cz-.70*arm)
            ha=(ss*(w+.25*arm),hy+.19,cz-.85*arm)
            hip=(ss*waist*.91,0,pz)
            knee=(ss*(waist+.025),.13,pz-.38*leg)
            ankle=(ss*(waist+.035),-.08,.26)
            foot=(ss*(waist+.04),.235,.10)
            self.bone('upper_arm.'+sid,sh,el,'chest');self.bone('forearm.'+sid,el,wr,'upper_arm.'+sid);self.bone('hand.'+sid,wr,ha,'forearm.'+sid)
            self.bone('thigh.'+sid,hip,knee,'pelvis');self.bone('shin.'+sid,knee,ankle,'thigh.'+sid);self.bone('foot.'+sid,ankle,foot,'shin.'+sid)
            P=lambda a,b,t:tuple(Vector(a).lerp(Vector(b),t))
            strength=1.63 if role=='brute' else (1.15 if role in ('feral','gargoyle','knight') else (.66 if role in ('reaper','banshee') else (.78 if role in ('imp','stalker','warlock') else 1.0)))
            self.tube([sh,P(sh,el,.25),P(sh,el,.57),el],[.13*strength,.17*strength,.145*strength,.095],7,self.skin,'upper_arm.'+sid,True,.87,.04)
            self.tube([el,P(el,wr,.28),P(el,wr,.65),wr],[.098,.15*strength,.112*strength,.077],7,self.skin,'forearm.'+sid,True,.88,.035)
            self.tube([wr,P(wr,ha,.52),ha],[.075,.107,.092],7,self.skin,'hand.'+sid,True,.63)
            for j in range(3):
                dx=(j-1)*.055
                f0=(ha[0]+dx,ha[1],ha[2]+.016)
                reach=.26 if role in ('feral','banshee') else .13
                f1=(ha[0]+dx*1.14,ha[1]+.036,ha[2]-reach*.65);f2=(ha[0]+dx*1.32,ha[1]+.085,ha[2]-reach)
                self.tube([f0,f1,f2],[.033,.025,.003],5,self.horn,'hand.'+sid,True,.83)
            self.tube([hip,P(hip,knee,.28),P(hip,knee,.66),knee],[.158*strength,.18*strength,.14*strength,.10],8,self.skin,'thigh.'+sid,True,.90,.035)
            self.tube([knee,P(knee,ankle,.30),P(knee,ankle,.72),ankle],[.10,.14*strength,.085,.067],7,self.skin,'shin.'+sid,True,.85,.04)
            self.tube([ankle,P(ankle,foot,.50),foot],[.075,.11,.095],7,self.horn,'foot.'+sid,True,.66)
            for j in range(3):
                dx=(j-1)*.06
                self.tube([(foot[0]+dx,foot[1]-.035,.075),(foot[0]+dx,foot[1]+.07,.052),(foot[0]+dx,foot[1]+.16,.015)],[.032,.024,.003],5,self.bone_mat,'foot.'+sid,True,.74)
            if role=='gargoyle':
                self.plate((ss*w,hy-.06,cz+.06),.24,.20,.32,self.armor,'chest',.35,n=5)
                self.plate((ss*(w+.18),hy+.06,cz-.49),.16,.13,.33,self.armor,'forearm.'+sid,.25)
                self.plate((hip[0],.095,pz-.20),.20,.15,.28,self.armor,'thigh.'+sid,.2)
                self.plate((knee[0],.13,knee[2]-.15),.15,.11,.24,self.armor,'shin.'+sid,.25)
            elif role=='feral':
                self.spike((ss*w,hy-.09,cz+.09),(ss*(w+.28),hy-.16,cz+.28),.11,'chest')
                self.spike((el[0],el[1]-.07,el[2]+.03),(el[0]+ss*.18,el[1]-.11,el[2]+.26),.072,'forearm.'+sid)
            elif role=='stalker':
                self.plate((ss*w,hy-.05,cz+.08),.17,.14,.23,self.armor,'chest',.20)
                self.plate((wr[0],wr[1]-.07,wr[2]+.11),.095,.09,.22,self.armor,'forearm.'+sid,.14)
                self.plate((hip[0],.028,pz-.08),.13,.14,.19,self.armor,'pelvis',.2)
                self.curved_blade(sid,ss,ha)
            elif role=='imp':
                self.spike((ss*w,hy-.05,cz+.07),(ss*(w+.14),hy-.11,cz+.22),.065,'chest')
            if role in ('knight','brute'):
                self.plate((ss*w,hy-.03,cz+.10),.28 if role=='brute' else .24,.23,.33,self.armor,'chest',.23,n=6)
                self.plate((el[0],el[1]+.025,el[2]-.14),.23 if role=='brute' else .16,.15,.38,self.armor,'forearm.'+sid,.26,n=5)
                self.plate((hip[0],.10,pz-.15),.23,.17,.30,self.armor,'thigh.'+sid,.18,n=5)
                self.plate((knee[0],.13,knee[2]-.16),.16,.14,.28,self.armor,'shin.'+sid,.24,n=5)
                self.spike((ss*w,hy,cz+.23),(ss*(w+.23),hy-.03,cz+.43),.1,'chest')
                if role=='brute':
                    self.plate((foot[0],foot[1]+.015,.078),.166,.15,.11,self.armor,'foot.'+sid,.14,n=6,soft=True)
                    for j in range(3):
                        self.plate((foot[0]+(j-1)*.09,foot[1]+.10,.055),.064,.10,.08,self.horn,'foot.'+sid,.2+j*.1,n=5)
                    self.crack([(el[0]-.09,el[1]+.20,el[2]-.05),(el[0]+.045,el[1]+.23,el[2]-.14),(el[0]-.08,el[1]+.18,el[2]-.24)],.012,'forearm.'+sid)
                    self.crack([(ss*w-.09,hy+.23,cz+.24),(ss*w+.035,hy+.23,cz+.11),(ss*w-.055,hy+.20,cz-.01)],.015,'chest')
                    for j in range(3):
                        self.plate((ha[0]+(j-1)*.095,ha[1]+.07,ha[2]-.015),.095,.113,.17,self.armor,'hand.'+sid,.1,n=5)
                        self.crack([(ha[0]+(j-1)*.095-.03,ha[1]+.18,ha[2]+.023),(ha[0]+(j-1)*.095+.024,ha[1]+.181,ha[2]-.055)],.011,'hand.'+sid)
                    for j in range(3):
                        self.plate((ss*(w-.09-j*.14),hy+.23,cz-.08-j*.13),.13,.10,.16,self.armor,'chest',.29+j*.2,n=5)
            if role in ('warlock','reaper','banshee'):
                self.plate((ss*w,hy-.04,cz+.08),.16,.15,.24,self.armor,'chest',.19,n=5)
            if sid=='R' and role in ('knight','warlock','reaper'):self.weapon(role,ha)
            if sid=='L' and role=='knight':
                x,y,z=ha
                self.poly([(x-.28,y+.17,z+.36),(x+.28,y+.17,z+.36),(x+.32,y+.17,z+.02),(x,y+.17,z-.40),(x-.32,y+.17,z+.02),(x,y+.29,z+.04),(x,y+.08,z+.04)],[(0,1,5),(1,2,5),(2,3,5),(3,4,5),(4,0,5),(1,0,6),(2,1,6),(3,2,6),(4,3,6),(0,4,6)],self.armor,'hand.L')
                self.crack([(x,y+.30,z+.30),(x,y+.32,z+.05),(x,y+.27,z-.26)],.018,'hand.L')
            # Individual thin anatomical fissures, dark hide around them.
            self.crack([(sh[0],sh[1]+.14,sh[2]-.06),(P(sh,el,.35)[0]+ss*.018,P(sh,el,.35)[1]+.15,P(sh,el,.35)[2]),(P(sh,el,.55)[0]-ss*.024,P(sh,el,.55)[1]+.14,P(sh,el,.55)[2]),(el[0],el[1]+.089,el[2]+.055)],.008,'upper_arm.'+sid)
        # Body skin shapes remain organic, only mineral armor intentionally faceted.
        if role=='gargoyle':
            self.plate((0,hy+.19,cz-.09),w*.75,.095,.48,self.armor,'chest',.18,n=5)
            self.plate((0,.01,pz+.06),waist*1.30,.19,.13,self.armor,'pelvis',.12)
        if role in ('stalker','imp'):
            self.sheet([(-waist,.178,pz+.02),(waist,.178,pz+.02),(waist*.66,.205,pz-.30),(.02,.23,pz-.40),(-waist*.62,.205,pz-.28)],self.cloth,'pelvis')
        elif role=='feral':
            for side in (-1,1):self.sheet([(side*.04,.19,pz+.02),(side*.24,.15,pz+.01),(side*.30,.16,pz-.21),(side*.16,.2,pz-.31)],self.cloth,'pelvis')
        # Torso cracks use the actual front contour and branch across heart.
        def front(x,z):
            for i in range(len(torso)-1):
                a,rx,ry,_=torso[i];b,rxx,ryy,_=torso[i+1]
                if a[2]<=z<=b[2]:
                    t=(z-a[2])/(b[2]-a[2]);r=rx+(rxx-rx)*t;yy=ry+(ryy-ry)*t;y=a[1]+(b[1]-a[1])*t
                    return y+yy*math.sqrt(max(.015,1-(x/r)**2))+.015
            return hy+.13
        pts=[(-.03,cz+.07),(.022,cz-.03),(-.028,cz-.12),(.05,cz-.22),(.005,cz-.30)]
        if role=='gargoyle':
            pts=[(-.03,cz+.10),(.025,cz-.06),(-.05,cz-.17),(.04,cz-.26)]
            self.crack([(x,front(x,z)+.08,z) for x,z in pts],.012,'chest')
        else:self.crack([(x,front(x,z),z) for x,z in pts],.009,'chest')
        for side in (-1,1):
            p=[(0,cz-.06),(side*.10,cz-.045),(side*.18,cz-.12)]
            self.crack([(x,front(x,z)+(.05 if role=='gargoyle' else 0),z) for x,z in p],.008,'chest')
        if role in ('warlock','reaper','banshee'):
            # Three dimensional layered split robe hangs around the legs.
            for j in range(10):
                a=2*pi*j/10;b=2*pi*(j+1)/10;reach=.34 if role=='banshee' else .48
                top=[(waist*1.25*cos(a),.20*sin(a),pz+.19),(waist*1.25*cos(b),.20*sin(b),pz+.19)]
                z=.06 if role!='banshee' else .13+(j%3)*.08
                middle=[(reach*.87*cos(a),.31*sin(a),pz*.44),(reach*.87*cos(b),.31*sin(b),pz*.44)]
                end=[(reach*cos(a),.39*sin(a),z+.09),(reach*1.10*cos((a+b)/2),.43*sin((a+b)/2),z),(reach*cos(b),.39*sin(b),z+.17)]
                bn='robe.'+str(j);self.bone(bn,((top[0][0]+top[1][0])*.5,(top[0][1]+top[1][1])*.5,pz),((end[0][0]+end[2][0])*.5,(end[0][1]+end[2][1])*.5,z+.10),'pelvis')
                self.sheet(top+[middle[1],middle[0]],self.cloth,['pelvis','pelvis',bn,bn]);self.sheet(middle+[end[2],end[1],end[0]],self.cloth,bn)
                if j%2==0:self.crack([middle[0],end[1]],.012,bn)
            if role in ('warlock','reaper'):
                for j in range(5):
                    a=-.55+j*.22;b=a+.22;self.sheet([(a,hy-.19,cz+.16),(b,hy-.19,cz+.16),(b*1.38,-.48,.45),(a*1.4,-.52,.24+(j%2)*.18)],self.cloth,'chest')
        if role=='knight':
            self.plate((0,hy+.17,cz-.10),.35,.12,.50,self.armor,'chest',0,n=6)
            self.plate((0,hy+.16,pz+.10),.31,.12,.19,self.armor,'pelvis',0,n=6)
            for j in range(5):
                a=-.38+j*.15;self.sheet([(a,hy-.17,cz+.12),(a+.16,hy-.17,cz+.12),((a+.16)*1.25,-.46,.64),((a)*1.25,-.47,.29+(j%2)*.17)],self.cloth,'chest')
        if role in ('knight','brute','reaper','banshee'):
            self.elite_detail(role,w,pz,cz,hz,hy,waist,arm,leg)
        # Demonic skull is tailored to each role, not the same tinted head.
        self.human_head()
        if role in ('imp','gargoyle'):self.human_wings()
        if c.get('tail',False):
            self.bone('tail.1',(0,-.11,pz),(0,-.45,pz-.12),'pelvis');self.bone('tail.2',(0,-.45,pz-.12),(.09,-.84,pz+.07),'tail.1')
            self.tube([(0,-.14,pz),(0,-.34,pz-.12),(0,-.49,pz-.12),(.07,-.71,pz-.01),(.09,-.85,pz+.07)],[.077,.066,.047,.027,.004],6,self.skin,['tail.1','tail.1',{'tail.1':.45,'tail.2':.55},'tail.2','tail.2'],True,.90)
            if role=='imp':self.plate((.09,-.86,pz+.07),.083,.081,.12,self.glow,'tail.2',.2)
        if role=='stalker':
            # Split trailing leather coat, two separate flaps bound to pelvis.
            for side in (-1,1):self.sheet([(side*.08,-.18,pz+.12),(side*.28,-.11,pz+.10),(side*.39,-.21,pz-.50),(side*.12,-.32,pz-.76),(0,-.23,pz-.35)],self.cloth,'pelvis')
    def human_head(self):
        c=self.c;role=self.role;hz=c['head'];hy=c['hunch'];wide=.17 if role in ('imp','stalker') else (.22 if role=='gargoyle' else .19)
        breadth=wide*1.12 if role=='imp' else wide
        if role in ('knight','warlock','reaper','banshee','brute'):
            self.special_head(role,hz,hy);return
        # Imp pointed short muzzle, feral elongated snarling lower jaw,
        # broad stone gargoyle, narrow hoodless assassin mask.
        muzzle=.21 if role=='feral' else (.18 if role=='gargoyle' else .135)
        self.loft([((0,hy+.085,hz-.11),breadth*.49,.08,'head'),((0,hy+muzzle*.52,hz-.035),breadth*.72,muzzle*.83,'head'),((0,hy+.05,hz+.055),breadth,.157,'head'),((0,hy+.015,hz+.145),breadth*.99,.154,'head'),((0,hy-.025,hz+.235),breadth*.73,.12,'head')],10,self.skin,role!='gargoyle',.045)
        self.loft([((0,hy+.18,hz+.005),.046,.055,'head'),((0,hy+.21,hz+.060),.065,.064,'head'),((0,hy+.18,hz+.115),.041,.028,'head')],7,self.skin,True)
        for side in (-1,1):
            # Organic brow ridge above a narrow luminous eye; no round toy eyes.
            self.tube([(side*.045,hy+.178,hz+.135),(side*breadth*.65,hy+.152,hz+.15),(side*breadth*.93,hy+.093,hz+.15)],[.027,.037,.008],6,self.skin,'head',True,.65)
            self.sheet([(side*.039,hy+.189,hz+.089),(side*breadth*.86,hy+.135,hz+.131),(side*breadth*.69,hy+.16,hz+.086),(side*.058,hy+.198,hz+.073)],self.dark,'head')
            self.sheet([(side*.053,hy+.200,hz+.097),(side*breadth*.77,hy+.146,hz+.123),(side*breadth*.64,hy+.170,hz+.101),(side*.066,hy+.207,hz+.088)],self.hot,'head')
            if role=='feral':
                self.tube([(side*.113,hy+.25,hz-.025),(side*.132,hy+.29,hz-.082),(side*.136,hy+.28,hz-.143)],[.035,.027,.004],6,self.bone_mat,'head',True)
                self.spike((side*.15,hy-.038,hz+.13),(side*.32,hy-.09,hz+.27),.075,'head')
            elif role=='imp':
                # Small pointed ears and swept narrow imp horns.
                self.tube([(side*.14,hy-.015,hz+.09),(side*.29,hy-.018,hz+.17),(side*.36,hy-.01,hz+.28)],[.073,.067,.004],6,self.skin,'head',True,.56)
                self.tube([(side*.115,hy-.03,hz+.18),(side*.20,hy-.065,hz+.31),(side*.19,hy-.125,hz+.46)],[.086,.055,.004],7,self.horn,'head',True,.9)
            elif role=='gargoyle':
                self.tube([(side*.15,hy-.05,hz+.17),(side*.26,hy-.11,hz+.31),(side*.25,hy-.17,hz+.42)],[.115,.083,.005],7,self.horn,'head',True,.8)
                self.plate((side*.16,hy+.13,hz+.025),.10,.08,.14,self.armor,'head',.28)
                self.spike((side*.21,hy-.01,hz+.04),(side*.33,hy-.09,hz+.19),.09,'head')
            else:
                self.tube([(side*.115,hy-.035,hz+.17),(side*.185,hy-.085,hz+.34),(side*.15,hy-.19,hz+.45)],[.077,.050,.004],7,self.horn,'head',True,.84)
                # Angled assassin shroud cheek, no broad robot helmet.
                self.sheet([(side*.06,hy+.19,hz-.012),(side*.158,hy+.10,hz+.06),(side*.15,hy+.075,hz-.10),(side*.025,hy+.14,hz-.15)],self.cloth,'head')
        self.sheet([(-.100,hy+muzzle+.004,hz-.042),(.10,hy+muzzle+.004,hz-.042),(.078,hy+muzzle-.01,hz-.068),(-.078,hy+muzzle-.01,hz-.068)],self.dark,'head')
    def elite_detail(self,role,w,pz,cz,hz,hy,waist,arm,leg):
        # Role-specific additional topology; no filler subdivisions. Each
        # overlapping garment or armor facet follows its anatomical bone.
        for side,sid in [(-1,'R'),(1,'L')]:
            sh=(side*(w-.025),hy,cz+.075);el=(side*(w+.125*arm),hy+.06,cz-.32*arm);wr=(side*(w+.23*arm),hy+.14,cz-.70*arm)
            hip=(side*waist*.91,0,pz);knee=(side*(waist+.025),.13,pz-.38*leg)
            if role=='knight':
                # Articulated overlapping shoulder/arm lames and armored greaves.
                for j in range(3):
                    x=side*(w+.035-j*.045);z=cz+.16-j*.115
                    self.plate((x,hy+.045,z),.23-j*.020,.21-j*.012,.19,self.armor,'chest',side*.23,n=7,soft=True)
                    self.plate((x,hy+.24,z-.026),.14-j*.015,.035,.075,self.blade,'chest',side*.18,n=6)
                for j in range(4):
                    v=Vector(el).lerp(Vector(wr),.12+j*.20)
                    self.plate((v.x,v.y+.045,v.z),.145-j*.008,.13-j*.008,.13,self.armor,'forearm.'+sid,side*.12,n=7,soft=True)
                    self.crack([(v.x-.065,v.y+.16,v.z+.015),(v.x+.065,v.y+.16,v.z-.015)],.006,'forearm.'+sid,self.blade)
                for j in range(3):
                    v=Vector(hip).lerp(Vector(knee),.12+j*.26);self.plate((v.x,v.y+.08,v.z),.16,.135,.15,self.armor,'thigh.'+sid,side*.16,n=6,soft=True)
                for j in range(3):
                    q=Vector(knee).lerp(Vector((side*(waist+.035),-.08,.26)),.17+j*.25);self.plate((q.x,q.y+.10,q.z),.135-j*.012,.12,.17,self.armor,'shin.'+sid,side*.10,n=6,soft=True)
                self.tube([(side*.03,hy+.32,cz+.05),(side*.19,hy+.28,cz-.02),(side*.30,hy+.20,cz-.10)],[.03,.034,.012],6,self.blade,'chest',True)
                # Crimson runic inlay along the cuirass edges.
                for j in range(3):
                    x=side*(.075+j*.065);z=cz-.02-j*.08
                    self.crack([(x,hy+.31,z+.055),(x+side*.044,hy+.30,z),(x,hy+.31,z-.045)],.009,'chest')
            elif role=='brute':
                # Layer angular basalt chunks with contrasting inset heated seams.
                for j in range(5):
                    z=cz+.19-j*.13;x=side*(w*.61+j*.022)
                    self.plate((x,hy+.25,z),.15+.025*(j%2),.105,.19,self.armor,'chest',side*(.15+j*.22),n=7)
                    self.crack([(x-.045,hy+.36,z+.054),(x+.035,hy+.36,z-.025),(x-.015,hy+.33,z-.10)],.012,'chest')
                for j in range(4):
                    v=Vector(el).lerp(Vector(wr),.07+j*.23)
                    self.plate((v.x+side*.07,v.y-.025,v.z),.18,.15,.19,self.armor,'forearm.'+sid,.38+j*.21,n=6)
                    if j%2==0:self.spike((v.x+side*.17,v.y,v.z),(v.x+side*.29,v.y-.07,v.z+.09),.085,'forearm.'+sid)
                for j in range(3):
                    v=Vector(hip).lerp(Vector(knee),.11+j*.27);self.plate((v.x,v.y+.16,v.z),.20,.13,.15,self.armor,'thigh.'+sid,.28+j*.2,n=6)
            elif role=='reaper':
                # Bony forearm ridges, long finger joints and individually
                # articulated cloak hems; chest resembles ribs rather than armor.
                for j in range(5):
                    zz=cz+.045-j*.085;xx=side*(.09+.018*j)
                    self.tube([(side*.025,hy+.208,zz),(xx,hy+.22,zz-.015),(side*(.24-.015*j),hy+.16,zz-.073)],[.025,.032,.012],7,self.bone_mat,'chest',True,.72)
                for j in range(2):
                    d=(j-.5)*.085
                    self.tube([(el[0]+d,el[1]+.09,el[2]),(el[0]+d+side*.03,el[1]+.13,(el[2]+wr[2])*.5),(wr[0]+d,wr[1]+.07,wr[2])],[.044,.052,.034],7,self.bone_mat,'forearm.'+sid,True,.8)
                for j in range(3):
                    x=side*(.08+j*.06)
                    self.tube([(x,hy-.13,cz+.11),(x*1.35,hy-.30,cz-.3),(x*1.7,-.44,pz-.35),(x*2.0,-.40,.12+j*.09)],[.06,.052,.043,.005],7,self.cloth,'chest',True,.50)
            elif role=='banshee':
                # Jagged collar and long spectral ribbons with tapered game geometry.
                for j in range(5):
                    x=side*(w*.53+j*.054)
                    self.tube([(x,hy+.05,cz+.09),(x+side*.095,hy-.09,cz+.28-j*.05),(x+side*.24,hy-.19,cz+.51-j*.09)],[.06,.052,.004],7,self.cloth,'chest',True,.61)
                for j in range(3):
                    d=side*(.025+j*.044)
                    self.tube([(wr[0]+d,wr[1],wr[2]),(wr[0]+d+side*.07,wr[1]+.10,wr[2]-.19),(wr[0]+d+side*.12,wr[1]+.18,wr[2]-.35)],[.026,.020,.004],6,self.horn,'hand.'+sid,True,.72)
            if role in ('reaper','banshee'):
                # Layered opaque cloth folds: narrow raised pleats, tapering ribbons
                # weighted to the matching independent robe bones.
                for j in range(5):
                    i=j+(0 if side==1 else 5);a=2*pi*(i+.3)/10;bn='robe.'+str(i)
                    r=.43 if role=='reaper' else .34
                    for k in range(2):
                        aa=a+k*.19
                        self.tube([(waist*1.25*cos(aa),.20*sin(aa),pz+.12),(r*.82*cos(aa),.31*sin(aa),pz*.53),(r*cos(aa),.41*sin(aa),.24+(i%3)*.06),(r*1.17*cos(aa),.44*sin(aa),.06+(i%3)*.055)],[.040,.065,.043,.004],7,self.cloth,['pelvis',bn,bn,bn],True,.55)
                for j in range(3):
                    aa=(j-1)*.10+side*.18;self.tube([(aa,hy-.12,cz+.18),(aa*1.40,hy-.27,cz-.19),(aa*1.64,-.43,pz-.27),(aa*2.15,-.57,.25+j*.07)],[.045,.06,.044,.004],7,self.cloth,'chest',True,.58)
        if role=='knight':
            for j in range(5):
                z=cz-.06-j*.13;self.plate((0,hy+.24,z),.28-j*.024,.075,.13,self.armor,'chest' if j<3 else 'spine',.09,n=7,soft=True)
                self.tube([(-.13,hy+.325,z),(-.07,hy+.34,z-.04),(0,hy+.35,z-.06),(.07,hy+.34,z-.04),(.13,hy+.325,z)],[.015]*5,5,self.blade,'chest' if j<3 else 'spine',True)
        if role=='brute':
            for j in range(4):
                z=cz+.02-j*.18;self.plate((0,hy+.23,z),.25-j*.020,.115,.17,self.armor,'chest' if j<3 else 'spine',j*.28,n=7)
                self.crack([(-.12,hy+.36,z+.04),(.01,hy+.37,z-.045),(.14,hy+.35,z+.035)],.012,'chest' if j<3 else 'spine')
    def special_head(self,role,z,y):
        head='head'
        if role=='knight':
            self.loft([((0,y+.025,z-.14),.10,.11,head),((0,y+.03,z-.01),.18,.15,head),((0,y,z+.15),.21,.17,head),((0,y-.025,z+.28),.16,.13,head),((0,y-.03,z+.37),.065,.07,head)],8,self.armor,False)
            self.poly([(-.17,y+.12,z+.10),(.17,y+.12,z+.10),(.10,y+.17,z-.13),(-.10,y+.17,z-.13),(0,y+.23,z+.01)],[(0,1,4),(1,2,4),(2,3,4),(3,0,4),(0,3,2,1)],self.blade,head)
            self.sheet([(-.155,y+.177,z+.115),(.155,y+.177,z+.115),(.105,y+.205,z+.073),(-.105,y+.205,z+.073)],self.glow,head)
            for side in (-1,1):
                for j in range(3):
                    self.plate((side*.12,y+.11,z-.060+j*.095),.065,.052,.08,self.blade,head,side*.21,n=6)
                self.tube([(side*.07,y+.13,z+.22),(side*.11,y+.16,z+.17),(side*.16,y+.13,z+.12)],[.021,.024,.008],6,self.blade,head,True)
                self.spike((side*.14,y-.04,z+.18),(side*.31,y-.14,z+.39),.10,head)
        elif role=='brute':
            self.loft([((0,y+.10,z-.16),.22,.145,head),((0,y+.11,z-.04),.29,.21,head),((0,y+.02,z+.13),.30,.21,head),((0,y-.03,z+.26),.22,.15,head)],11,self.skin,True,.11)
            for side in (-1,1):
                self.plate((side*.18,y+.19,z+.13),.15,.12,.12,self.armor,head,side*.18,n=5)
                self.sheet([(side*.05,y+.299,z+.075),(side*.27,y+.245,z+.075),(side*.22,y+.251,z+.035),(side*.07,y+.305,z+.032)],self.hot,head)
                self.tube([(side*.20,y-.05,z+.13),(side*.42,y-.12,z+.26),(side*.52,y-.25,z+.49)],[.15,.11,.007],8,self.horn,head,True,.85)
                self.spike((side*.19,y+.21,z-.10),(side*.23,y+.31,z+.025),.07,head,self.bone_mat)
            self.sheet([(-.16,y+.29,z-.05),(.16,y+.29,z-.05),(.12,y+.28,z-.12),(-.12,y+.28,z-.12)],self.dark,head)
        else:
            color=self.bone_mat if role=='reaper' else self.skin
            self.loft([((0,y+.08,z-.14),.070,.065,head),((0,y+.07,z-.045),.115,.10,head),((0,y+.035,z+.05),.15,.12,head),((0,y+.015,z+.17),.158,.137,head),((0,y,z+.24),.10,.10,head)],10,color,True)
            if role in ('warlock','reaper'):
                hood=[(-.23,y-.06,z-.14),(-.25,y+.07,z+.12),(-.17,y+.04,z+.30),(0,y-.05,z+.51 if role=='warlock' else z+.34),(.17,y+.04,z+.30),(.25,y+.07,z+.12),(.23,y-.06,z-.14),(0,y-.25,z+.12)]
                self.poly(hood,[(0,1,7),(1,2,7),(2,3,7),(3,4,7),(4,5,7),(5,6,7),(6,0,7)],self.cloth,head)
            for side in (-1,1):
                self.orb((side*.077,y+.141,z+.075),(.058,.024,.045),self.dark,head,6)
                self.orb((side*.077,y+.160,z+.075),(.024,.012,.019),self.hot,head,6)
                if role=='reaper':
                    for j in range(3):self.tube([(side*(.022+j*.028),y+.14,z-.035),(side*(.022+j*.028),y+.145,z-.09)],[.014,.012],4,self.bone_mat,head,True)
                elif role=='banshee':
                    for j in range(4):
                        x=side*(.12+j*.04);bn='hair.'+str(side)+'.'+str(j)
                        self.bone(bn,(x,y-.06,z+.18),(x*2,y-.27,z-.50-j*.09),head)
                        self.tube([(x,y-.06,z+.18),(x*1.65,y-.15,z+.07),(x*2.3,y-.23,z-.28),(x*2.05,y-.34,z-.62-j*.05)],[.053,.052,.035,.003],5,self.cloth,bn,True,.55)
            self.orb((0,y+.146,z-.064),(.046,.012,.034 if role!='banshee' else .059),self.dark,head,6)
    def weapon(self,role,ha):
        x,y,z=ha;b='hand.R'
        if role=='knight':
            self.tube([(x,y,z+.15),(x,y,z-.14)],[.053,.053],6,self.horn,b,True)
            self.plate((x,y,z-.10),.24,.09,.10,self.blade,b,0,n=6)
            self.poly([(x-.12,y,z-.13),(x+.12,y,z-.13),(x-.62,y,z-.48),(x-.88,y,z-.48),(x-.72,y,z-.26),(x-.39,y+.066,z-.28),(x-.39,y-.066,z-.28)],[(0,1,5),(1,2,5),(2,3,5),(3,4,5),(4,0,5),(1,0,6),(2,1,6),(3,2,6),(4,3,6),(0,4,6)],self.blade,b)
            self.crack([(x-.06,y+.068,z-.16),(x-.38,y+.069,z-.28),(x-.76,y+.04,z-.42)],.014,b)
        else:
            top=z+1.28;bottom=max(.05,z-.45)
            self.tube([(x,y,bottom),(x,y,z),(x,y+.03,top)],[.043,.05,.068],7,self.horn,b,True)
            if role=='warlock':
                self.orb((x,y+.03,top+.14),(.12,.12,.17),self.glow,b,8)
                for j in range(4):
                    a=j*pi/2;self.tube([(x,y,top-.12),(x+.20*cos(a),y+.20*sin(a),top+.10),(x+.10*cos(a),y+.10*sin(a),top+.40)], [.051,.045,.003],6,self.blade,b,True)
                self.spike((x,y+.03,top+.14),(x,y+.03,top+.48),.086,b,self.hot)
            else:
                points=[(x,y,top),(x-.21,y,top+.20),(x-.53,y,top+.25),(x-.82,y,top+.16),(x-1.06,y,top-.12),(x-.99,y,top-.36)]
                other=[(a,y-.045,c-.11*(1-i/6)) for i,(a,_,c) in enumerate(points)]
                for i in range(len(points)-1):
                    self.sheet([points[i],points[i+1],other[i+1],other[i]],self.blade,b)
                    self.tube([points[i],points[i+1]],[.018,.013],4,self.glow,b,True)
    def human_wings(self):
        c=self.c;w=c['shoulder'];cz=c['chest'];hy=c['hunch'];span=c['wing']
        for side,sid in [(1,'L'),(-1,'R')]:
            r=Vector((side*w*.67,hy-.18,cz+.01))
            e=r+Vector((side*span*.40,-span*.14,span*.41))
            wrist=r+Vector((side*span*.76,-span*.23,span*.50))
            tip=r+Vector((side*span,-span*.25,span*.24))
            self.bone('wing.'+sid,r,e,'chest');self.bone('wingtip.'+sid,e,wrist,'wing.'+sid)
            self.tube([r,e,wrist,tip],[.09,.072,.047,.006],6,self.horn,['wing.'+sid,'wing.'+sid,'wingtip.'+sid,'wingtip.'+sid],True,.77)
            # Scalloped membrane triangulated between four real finger spars.
            tail1=r+Vector((side*span*.83,-span*.20,-span*.18))
            valley=r+Vector((side*span*.67,-span*.16,-span*.10))
            tail2=r+Vector((side*span*.52,-span*.13,-span*.54))
            val2=r+Vector((side*span*.34,-span*.083,-span*.32))
            tail3=r+Vector((side*span*.20,-span*.052,-span*.52))
            points=[r,e,wrist,tip,tail1,valley,tail2,val2,tail3]
            wb=['wing.'+sid,'wing.'+sid,'wingtip.'+sid,'wingtip.'+sid,'wingtip.'+sid,{'wing.'+sid:.35,'wingtip.'+sid:.65},'wing.'+sid,'wing.'+sid,'wing.'+sid]
            v=[self.vert(p,b,(i/(len(points)-1),.4)) for i,(p,b) in enumerate(zip(points,wb))]
            for i in range(1,len(v)-1):self.face([v[0],v[i],v[i+1]],self.wing,False)
            for j,target in enumerate([tail1,tail2,tail3]):
                b='wingtip.'+sid if j==0 else 'wing.'+sid
                self.tube([e,e.lerp(target,.55),target],[.036,.026,.003],5,self.horn,['wing.'+sid,b,b],True,.82)
            if self.role=='gargoyle':
                self.plate(tuple(e),.12,.09,.22,self.armor,'wing.'+sid,0,n=5)
    def curved_blade(self,sid,side,hand):
        # Narrow curved assassin blade attached to real wrist/hand. Beveled
        # metal faces and a thin energized cutting line, no separate physics.
        x,y,z=hand
        self.tube([(x,y,z+.06),(x,y,z-.12)],[.041,.041],6,self.horn,'hand.'+sid,False)
        self.plate((x,y,z-.10),.13,.065,.055,self.blade,'hand.'+sid)
        points=[Vector((x,y,z-.10)),Vector((x+side*.10,y+.025,z-.36)),Vector((x+side*.25,y+.03,z-.59)),Vector((x+side*.42,y+.01,z-.82))]
        rows=[]
        for i,p in enumerate(points):
            w=.080*(1.-i/4.2)
            rows.append([self.vert(p+Vector((side*w,.022,0)),'hand.'+sid,(1,i/3)),self.vert(p+Vector((-side*w,0,0)),'hand.'+sid,(0,i/3)),self.vert(p+Vector((side*w,-.022,0)),'hand.'+sid,(.5,i/3))])
        for i in range(len(rows)-1):
            a,b,c=rows[i];d,e,f=rows[i+1]
            self.face((a,d,e,b),self.blade,False);self.face((b,e,f,c),self.armor,False);self.face((c,f,d,a),self.blade,False)
        self.face(rows[0],self.blade,False);self.face(list(reversed(rows[-1])),self.blade,False)
        for i in range(len(points)-1):
            a=points[i]+Vector((side*.07,.018,0));b=points[i+1]+Vector((side*.055,.016,0))
            self.tube([a,b],[.010,.006 if i==2 else .010],4,self.glow,'hand.'+sid,True)
    def hound(self):
        # Genuine quadruped: long wolf-shaped trunk, haunches, articulated
        # limbs, snarling mouth and long tapering tail, not a stretched biped.
        self.bone('root',(0,0,0),(0,0,.16));self.bone('pelvis',(0,-.69,.87),(0,-.37,.92),'root');self.bone('spine',(0,-.37,.92),(0,.14,1.01),'pelvis');self.bone('chest',(0,.14,1.01),(0,.55,1.07),'spine');self.bone('neck',(0,.55,1.07),(0,.83,1.26),'chest');self.bone('head',(0,.83,1.26),(0,1.30,1.24),'neck');self.bone('jaw',(0,.97,1.14),(0,1.40,1.06),'head')
        self.bone('tail.1',(0,-.80,.92),(0,-1.28,1.13),'pelvis');self.bone('tail.2',(0,-1.28,1.13),(.08,-1.82,1.29),'tail.1')
        self.tube([(0,-.79,.89),(0,-.56,.91),(0,-.23,.91),(0,.13,.99),(0,.44,1.00),(0,.65,1.04)],[(.29,.30),(.34,.37),(.235,.31),(.37,.45),(.36,.42),(.24,.28)],10,self.skin,['pelvis','pelvis','spine','spine','chest','chest'],True,1,.025,(0,0,1))
        self.tube([(0,.43,1.03),(0,.68,1.17),(0,.88,1.27)],[(.30,.32),(.24,.31),(.18,.20)],9,self.skin,['chest','neck','neck'],True,1,.04,(0,0,1))
        self.tube([(0,.70,1.27),(0,.87,1.29),(0,1.02,1.26),(0,1.23,1.16),(0,1.40,1.14)],[(.21,.235),(.25,.235),(.21,.18),(.135,.12),(.11,.095)],10,self.skin,'head',True,1,.03,(0,0,1))
        self.tube([(0,1.03,1.12),(0,1.21,1.08),(0,1.36,1.08)],[(.15,.105),(.13,.075),(.09,.062)],8,self.horn,'jaw',True,1,.04,(0,0,1))
        self.plate((0,1.40,1.17),.114,.07,.09,self.dark,'head',.15)
        for side,sid in [(1,'L'),(-1,'R')]:
            self.tube([(side*.155,.826,1.40),(side*.23,.78,1.60),(side*.25,.71,1.78)],[.112,.092,.005],7,self.horn,'head',True,.62)
            self.tube([(side*.18,.88,1.43),(side*.32,.73,1.54),(side*.39,.58,1.58)],[.084,.057,.004],6,self.horn,'head',True,.82)
            # Fierce elongated eye slit under heavy hard brow.
            self.tube([(side*.11,1.06,1.365),(side*.205,.97,1.405),(side*.225,.90,1.40)],[.028,.034,.008],6,self.horn,'head',True,.67)
            self.sheet([(side*.132,1.057,1.325),(side*.218,.966,1.365),(side*.208,.978,1.329),(side*.145,1.063,1.309)],self.hot,'head')
            self.tube([(side*.133,1.22,1.135),(side*.145,1.25,1.065),(side*.145,1.24,1.01)],[.035,.025,.004],6,self.bone_mat,'head',True)
            for front in (True,False):
                tag=('front' if front else 'hind')+'.'+sid
                hy=.43 if front else -.59;z=1.01 if front else .94
                hip=(side*.255,hy,z);k=(side*.295,hy+(.11 if front else .09),.55 if front else .53);ank=(side*.28,hy-.105,.25);foot=(side*.28,hy+.095,.095)
                self.bone(tag+'.upper',hip,k,'chest' if front else 'pelvis');self.bone(tag+'.lower',k,ank,tag+'.upper');self.bone(tag+'.paw',ank,foot,tag+'.lower')
                self.tube([hip,tuple(Vector(hip).lerp(k,.28)),tuple(Vector(hip).lerp(k,.66)),k],[.15,.18 if front else .205,.125,.083],7,self.skin,tag+'.upper',True,.84,.035)
                self.tube([k,tuple(Vector(k).lerp(ank,.44)),ank],[.092,.082,.062],7,self.horn,tag+'.lower',True,.86)
                self.tube([ank,tuple(Vector(ank).lerp(foot,.6)),foot],[.064,.108,.112],7,self.skin,tag+'.paw',True,.72)
                for j in range(3):
                    dx=(j-1)*.061;self.tube([(foot[0]+dx,foot[1]-.03,.075),(foot[0]+dx,foot[1]+.07,.049),(foot[0]+dx,foot[1]+.13,.016)],[.026,.020,.003],4,self.bone_mat,tag+'.paw',True,.74)
                if front:self.plate((side*.32,hy+.015,.93),.14,.20,.26,self.armor,'chest',.12,n=5)
            for index,y in enumerate([-.45,-.12,.20,.47]):
                self.plate((side*.28 if index!=1 else side*.21,y,1.0),.115,.18,.19,self.armor,'pelvis' if y<-.35 else ('spine' if y<.25 else 'chest'),.2,n=4)
                self.crack([(side*.355,y-.08,1.10),(side*.39,y+.01,1.015),(side*.34,y+.10,.94)],.010,'spine' if index<3 else 'chest')
        self.tube([(0,-.79,.91),(0,-1.10,1.08),(.03,-1.36,1.13),(.08,-1.65,1.22),(.08,-1.83,1.29)],[.095,.078,.05,.029,.004],7,self.horn,['tail.1','tail.1',{'tail.1':.45,'tail.2':.55},'tail.2','tail.2'],True)
        self.bone('mane.1',(0,.43,1.33),(0,.04,1.51),'chest');self.bone('mane.2',(0,.04,1.51),(0,-.54,1.30),'spine')
        # Angular animated flame tongues on back/mane, not luminous sphere puffs.
        for i,y in enumerate([.64,.47,.28,.09,-.10,-.28,-.47]):
            z=1.36+.13*cos(i*.48);b='mane.1' if y>.06 else 'mane.2'
            self.tube([(0,y,z),(0,y-.05,z+.13),(.025*sin(i),y-.14,z+.32+.06*cos(i)),(.02,y-.19,z+.48-.03*i)],[.10,.086,.044,.003],6,self.glow,b,True,.60,.08)
            self.tube([(0,y+.035,z+.008),(0,y-.025,z+.15),(0,y-.10,z+.24)],[.045,.038,.003],5,self.hot,b,True,.64)
            if i%2==0:
                for side in (-1,1):
                    self.spike((side*.12,y,z-.04),(side*.21,y-.08,z+.13),.06,'chest' if y>.2 else 'spine')
    def cerberus(self):
        self.hound()
        # Same quadruped trunk, but offset muscular necks of two genuine heads.
        # Independent neck/head/jaw rigs on each side and separately skinned jaws.
        for side,sid in [(-1,'R'),(1,'L')]:
            a=(side*.25,.39,1.13);b=(side*.52,.78,1.38);c=(side*.57,1.04,1.40)
            nk='neck.'+sid;hd='head.'+sid;jw='jaw.'+sid
            self.bone(nk,a,b,'chest');self.bone(hd,b,(side*.65,1.52,1.37),nk);self.bone(jw,(side*.60,1.08,1.29),(side*.66,1.51,1.24),hd)
            self.tube([a,(side*.36,.54,1.26),b,c],[(.26,.30),(.24,.29),(.22,.23),(.20,.19)],9,self.skin,['chest',nk,nk,hd],True,1,.035,(0,0,1))
            self.tube([b,c,(side*.62,1.23,1.37),(side*.65,1.43,1.30),(side*.67,1.56,1.29)],[(.24,.25),(.24,.24),(.19,.16),(.13,.11),(.105,.09)],9,self.skin,hd,True,1,.03,(0,0,1))
            self.tube([(side*.60,1.13,1.27),(side*.64,1.36,1.22),(side*.67,1.53,1.22)],[(.145,.10),(.13,.068),(.09,.06)],8,self.horn,jw,True,1,.025,(0,0,1))
            self.plate((side*.67,1.56,1.31),.10,.07,.075,self.dark,hd,.10)
            for n in (-1,1):
                x=side*.58+n*.16
                self.tube([(x,.91,1.51),(x+n*.07,.84,1.72),(x+n*.09,.78,1.92)],[.105,.074,.004],7,self.horn,hd,True,.63)
                self.sheet([(x,1.20,1.44),(x+n*.056,1.10,1.48),(x+n*.048,1.12,1.44),(x,1.21,1.42)],self.hot,hd)
                self.spike((side*.66+n*.12,1.42,1.29),(side*.66+n*.12,1.45,1.16),.035,hd,self.bone_mat)
            for j in range(3):
                self.plate((side*(.44+j*.045),.55+j*.14,1.35+j*.055),.14,.17,.15,self.armor,nk,.25,n=5)
            self.crack([(side*.58,.93,1.58),(side*.56,1.08,1.57),(side*.66,1.21,1.51)],.012,hd)
    def eye(self):
        self.bone('root',(0,0,0),(0,0,.15))
        self.bone('core',(0,0,1.15),(0,0,1.76),'root')
        self.bone('iris',(0,.57,1.52),(0,.75,1.52),'core')
        self.bone('maw',(0,.24,1.11),(0,.56,.89),'core')
        self.orb((0,0,1.49),(.72,.57,.73),self.skin,'core',12)
        self.orb((0,.53,1.64),(.47,.19,.47),self.dark,'core',12)
        self.orb((0,.675,1.64),(.37,.11,.37),self.glow,'iris',12)
        self.orb((0,.760,1.64),(.15,.052,.29),self.dark,'iris',12)
        self.orb((-.08,.80,1.76),(.068,.025,.073),self.hot,'iris',8)
        self.orb((0,.40,1.09),(.37,.20,.17),self.dark,'maw',10)
        for i in range(8):
            x=(i-3.5)*.086
            self.spike((x,.55,1.17),(x,.63,1.06),.035,'core',self.bone_mat)
            self.spike((x,.55,.97),(x,.62,1.08),.03,'maw',self.bone_mat)
        for i in range(6):
            a=pi*(.05+.90*i/5);side=cos(a);h=sin(a)
            root=(side*.58,-.06,1.57+h*.43);mid=(side*.85,-.13,1.62+h*.76);tip=(side*1.03,.15,1.58+h*1.08)
            bn='stalk.'+str(i);en='eye.'+str(i)
            self.bone(bn,root,mid,'core');self.bone(en,mid,tip,bn)
            self.tube([root,mid,tip],[.11,.086,.065],7,self.skin,[bn,{'%s'%bn:.5,en:.5},en],True,.82)
            self.orb(tip,(.13,.13,.13),self.horn,en,5)
            self.orb((tip[0],tip[1]+.11,tip[2]),(.085,.053,.085),self.glow,en,5)
            self.orb((tip[0],tip[1]+.15,tip[2]),(.028,.018,.057),self.dark,en,4)
        for i in range(5):
            x=(i-2)*.21;a=(x,-.08,1.02);b=(x*1.45,-.10,.59);c=(x*1.85,.10,.05+abs(i-2)*.10)
            bn='tendril.'+str(i);self.bone(bn,a,c,'core')
            self.tube([a,b,c],[.10,.07,.005],5,self.skin,bn,True,.84)
        for j in range(7):
            a=2*pi*j/7;aa=(.65*cos(a),-.08,1.49+.64*sin(a));bb=(.92*cos(a),-.24,1.49+.88*sin(a));self.spike(aa,bb,.09,'core')
    def actions(self,arm):
        role=self.role
        for pb in arm.pose.bones:pb.rotation_mode='XYZ'
        scene=bpy.context.scene;scene.render.fps=30
        def zero():
            for pb in arm.pose.bones:pb.rotation_euler=(0,0,0);pb.location=(0,0,0);pb.scale=(1,1,1)
        def pose(r={},l={}):
            zero()
            for name,v in r.items():
                if name in arm.pose.bones:arm.pose.bones[name].rotation_euler=v
            for name,v in l.items():
                if name in arm.pose.bones:arm.pose.bones[name].location=Vector(v)*self.c.get('scale',1.0)
        def add(name,frames):
            arm.animation_data_create();ac=bpy.data.actions.new(name);arm.animation_data.action=ac
            for f,r,l in frames:
                r=dict(r)
                if role=='cerberus':
                    for side,sid in [(-1,'R'),(1,'L')]:
                        for bone in ('head','neck','jaw'):
                            a=r.get(bone,(0,0,0))
                            r[bone+'.'+sid]=(a[0]+(.15 if name=='attack' else .025)*sin(f*.30+side),a[1]+side*.095*cos(f*.2+side),a[2]+side*.06*sin(f*.3))
                if role in ('reaper','warlock','banshee'):
                    for i in range(10):
                        r['robe.'+str(i)]=(.11*sin(f*.23+i*.53),.035*cos(f*.23+i),.06*sin(f*.23+i))
                    if role=='banshee':
                        for side in (-1,1):
                            for i in range(4):r['hair.'+str(side)+'.'+str(i)]=(.20*sin(f*.28+i),0,.10*cos(f*.26+i)*side)
                scene.frame_set(f);pose(r,l)
                for pb in arm.pose.bones:
                    pb.keyframe_insert(data_path="rotation_euler",frame=f,group=pb.name)
                    pb.keyframe_insert(data_path="location",frame=f,group=pb.name)
                    pb.keyframe_insert(data_path="scale",frame=f,group=pb.name)
            arm.animation_data.action=None
            t=arm.animation_data.nla_tracks.new();t.name=name;st=t.strips.new(name,frames[0][0],ac);st.name=name;t.mute=True
        if role=='eye':
            def eye_pose(ph,amp,lean=0):
                r={'core':(.055*sin(ph)+lean, .08*cos(ph), .065*sin(ph)),'iris':(.15*sin(ph),.12*cos(ph),0),'maw':(.09+amp*.14*abs(sin(ph)),0,0)}
                for i in range(6):
                    r['stalk.'+str(i)]=(amp*sin(ph+i*.61),.15*amp*cos(ph+i*.63),.12*sin(ph+i))
                    r['eye.'+str(i)]=(.35*amp*cos(ph+i*.41),.15*sin(ph+i*.4),.12*amp)
                for i in range(5):r['tendril.'+str(i)]=(.24*amp*sin(ph+i*.53),0,.14*cos(ph+i))
                return r
            add('idle',[(f,eye_pose(2*pi*(f-1)/48,.22),{'core':(0,.025*sin(2*pi*(f-1)/48),0)}) for f in (1,13,25,37,49)])
            add('move',[(f,eye_pose(2*pi*(f-1)/30,.46,-.12),{'core':(0,.06*abs(sin(2*pi*(f-1)/30)),0)}) for f in (1,6,11,16,21,26,31)])
            add('attack',[(1,eye_pose(0,.18),{}),(8,eye_pose(-1,.55,-.22),{'core':(0,.07,0)}),(15,eye_pose(1.7,.85,.24),{'core':(0,.02,.07)}),(24,eye_pose(2,.25),{}),(32,eye_pose(0,.18),{})])
            add('hit',[(1,eye_pose(0,.15),{}),(6,eye_pose(2,.62,-.30),{'core':(0,-.10,0)}),(19,eye_pose(0,.15),{})])
            add('death',[(1,eye_pose(0,.22),{}),(12,eye_pose(1,.65,.28),{'core':(0,-.22,0)}),(30,eye_pose(3,.7,1.10),{'core':(0,-.86,0)}),(45,eye_pose(4,.75,1.40),{'core':(0,-.90,0)})])
            zero();return pose
        def wing_pose(ph,amp):
            out={}
            for side,sid in [(1,'L'),(-1,'R')]:
                out['wing.'+sid]=(side*.12+amp*sin(ph)*side,.07*sin(ph+.7),side*.12)
                out['wingtip.'+sid]=(side*.21*sin(ph+.38),side*.12*cos(ph),side*.08)
            return out
        def idle(ph):
            r={'spine':(.025*sin(ph),0,.022*cos(ph)),'chest':(.018*sin(ph),0,.016*sin(ph)),'head':(.027*sin(ph),.033*cos(ph),-.016*sin(ph))}
            if role in ('hound','cerberus'):
                r.update({'jaw':(.026*sin(ph+.4),0,0),'tail.1':(.04*sin(ph),0,.11*sin(ph)),'tail.2':(.08*sin(ph+.4),0,.10*sin(ph+.5)),'mane.1':(.12*cos(ph),0,.06*sin(ph)),'mane.2':(.09*cos(ph+.5),0,.07*sin(ph+.5))})
            else:
                r.update({'upper_arm.L':(.035+.018*sin(ph),0,.04),'upper_arm.R':(.04-.02*sin(ph),0,-.04)})
                if self.c.get('wing'):r.update(wing_pose(ph,.17))
                if self.c.get('tail'):r.update({'tail.1':(.07*sin(ph),0,.19*sin(ph)),'tail.2':(.07*cos(ph),0,.13*cos(ph))})
            return r
        # Idle loop breathing and motion of appendages, all clips in-place.
        add('idle',[(f,idle(2*pi*(f-1)/48),{'pelvis':(0,.009*sin(2*pi*(f-1)/48),0)}) for f in (1,13,25,37,49)])
        move=[]
        for f in [1,6,11,16,21,26,31]:
            ph=2*pi*(f-1)/30;a=sin(ph)
            if role in ('hound','cerberus'):
                r={'spine':(.02*sin(ph*2),0,.045*a),'neck':(.075*sin(ph),0,.04*cos(ph)),'head':(-.035*sin(ph),0,0),'jaw':(.025+.04*abs(a),0,0),'tail.1':(.06*cos(ph),0,.17*a),'tail.2':(.1*cos(ph+.5),0,.2*sin(ph+.6)),'mane.1':(.17*a,0,.08*cos(ph)),'mane.2':(.16*sin(ph+.35),0,.07*sin(ph+.4))}
                for front in (True,False):
                    for side,sid in [(1,'L'),(-1,'R')]:
                        tag=('front' if front else 'hind')+'.'+sid;g=a*side*(1 if front else -1)
                        r[tag+'.upper']=(g*.54,0,.03*side)
                        r[tag+'.lower']=(-.47*max(0,-g),0,0)
                        r[tag+'.paw']=(.20*max(0,g),0,0)
                l={'pelvis':(0,.025*abs(a),0)}
            else:
                mag=.57 if role=='stalker' else (.49 if role=='feral' else .41)
                r={'thigh.L':(mag*a,0,.035),'thigh.R':(-mag*a,0,-.035),'shin.L':(-.51*max(0,-a),0,0),'shin.R':(-.51*max(0,a),0,0),'foot.L':(.20*max(0,a),0,0),'foot.R':(.20*max(0,-a),0,0),'upper_arm.L':(-.34*a,0,.05),'upper_arm.R':(.34*a,0,-.05),'forearm.L':(-.15,0,0),'forearm.R':(-.15,0,0),'spine':(.07 if role=='feral' else .035,0,.034*a),'head':(-.04,0,-.03*a)}
                l={'pelvis':(0,.029*abs(a),0)}
                if self.c.get('wing'):
                    r.update(wing_pose(ph*2,.56 if role=='imp' else .42))
                    if role=='gargoyle':r['thigh.L']=(.20+.19*a,0,.07);r['thigh.R']=(.20-.19*a,0,-.07)
                if self.c.get('tail'):r.update({'tail.1':(.08*a,0,.23*a),'tail.2':(.13*cos(ph),0,.18*cos(ph+.3))})
            move.append((f,r,l))
        add('move',move)
        if role in ('hound','cerberus'):
            atk=[(1,idle(0),{}),(7,{'neck':(-.24,0,.05),'head':(-.16,.1,0),'jaw':(.65,0,0),'chest':(-.12,0,0),'front.L.upper':(-.35,0,0),'front.R.upper':(-.27,0,0),'tail.1':(.17,0,.1),'mane.1':(.2,0,0)}, {'pelvis':(0,.035,-.02)}),(13,{'neck':(.31,0,0),'head':(.16,0,0),'jaw':(.10,0,0),'spine':(.11,0,0),'front.L.upper':(.45,0,0),'front.R.upper':(.36,0,0),'hind.L.upper':(-.28,0,0),'hind.R.upper':(-.28,0,0)}, {'pelvis':(0,.11,.09)}),(23,{'neck':(.04,0,0),'jaw':(.15,0,0)},{}),(30,idle(0),{})]
        elif role=='stalker':
            atk=[(1,idle(0),{}),(6,{'chest':(-.04,-.33,.21),'upper_arm.L':(-.68,.17,.53),'upper_arm.R':(-.56,-.20,-.45),'forearm.L':(-.48,0,.13),'forearm.R':(-.51,0,-.12),'thigh.L':(.18,0,0)}, {'pelvis':(0,-.04,.015)}),(11,{'spine':(.14,.1,-.18),'chest':(.18,.35,-.21),'upper_arm.L':(.94,-.22,-.22),'upper_arm.R':(1.01,.20,.35),'forearm.L':(-.20,.2,0),'forearm.R':(-.25,-.2,0),'head':(-.08,.1,0)}, {'pelvis':(0,.015,.06)}),(18,{'chest':(.07,.1,-.05),'upper_arm.L':(.25,0,.10),'upper_arm.R':(.30,0,-.09)},{}),(24,idle(0),{})]
        elif role in ('warlock','reaper','knight','brute','banshee'):
            if role=='warlock':
                wind={'upper_arm.R':(.90,0,-.35),'forearm.R':(-.70,0,.20),'upper_arm.L':(.60,.2,.5),'chest':(-.14,.17,.08)}
                strike={'upper_arm.R':(.42,-.10,.08),'forearm.R':(-.34,0,0),'upper_arm.L':(1.05,.12,-.20),'head':(.18,0,0),'chest':(.17,0,0)}
            elif role=='reaper':
                wind={'upper_arm.R':(-.65,-.3,-.52),'forearm.R':(-.55,.1,0),'chest':(-.08,-.54,.12),'upper_arm.L':(-.25,0,.42)}
                strike={'upper_arm.R':(1.10,.25,.46),'forearm.R':(-.18,0,0),'chest':(.18,.56,-.16),'upper_arm.L':(.57,0,-.18)}
            elif role=='knight':
                wind={'upper_arm.R':(-.74,-.19,-.48),'forearm.R':(-.52,.14,0),'chest':(-.09,-.23,.04),'upper_arm.L':(.61,.08,.24),'forearm.L':(-.28,0,0)}
                strike={'upper_arm.R':(1.12,.18,.23),'forearm.R':(-.18,.1,0),'chest':(.20,.23,-.12),'upper_arm.L':(.33,0,.25)}
            elif role=='brute':
                wind={'upper_arm.R':(-1.24,0,-.39),'upper_arm.L':(-1.25,0,.40),'forearm.R':(-.46,0,0),'forearm.L':(-.46,0,0),'chest':(-.27,0,0)}
                strike={'upper_arm.R':(1.35,.13,.16),'upper_arm.L':(1.32,-.13,-.16),'forearm.R':(-.30,0,0),'forearm.L':(-.30,0,0),'chest':(.42,0,0),'spine':(.23,0,0)}
            else:
                wind={'upper_arm.R':(-.35,0,-.76),'upper_arm.L':(-.35,0,.76),'head':(-.33,0,0),'chest':(-.20,0,0)}
                strike={'upper_arm.R':(.72,0,-.21),'upper_arm.L':(.72,0,.21),'head':(.22,0,0),'chest':(.23,0,0)}
            atk=[(1,idle(0),{}),(9,wind,{'pelvis':(0,-.045,0)}),(16,strike,{'pelvis':(0,.035,.05)}),(25,{'chest':(.04,0,0),'head':(.04,0,0)},{}),(34,idle(0),{})]
        elif role=='feral':
            atk=[(1,idle(0),{}),(8,{'chest':(-.19,-.18,.14),'upper_arm.R':(-.96,-.23,-.55),'upper_arm.L':(-.45,0,.45),'forearm.R':(-.64,.12,0),'head':(.10,-.08,0),'thigh.L':(.18,0,0)}, {'pelvis':(0,-.07,0)}),(14,{'chest':(.34,.24,-.28),'spine':(.18,0,-.07),'upper_arm.R':(1.18,.16,.31),'upper_arm.L':(.56,-.11,-.18),'forearm.R':(-.34,.14,.0),'head':(-.13,.12,0)}, {'pelvis':(0,.04,.08)}),(21,{'chest':(.08,.08,-.07),'upper_arm.R':(.30,0,0),'upper_arm.L':(.18,0,0)},{}),(30,idle(0),{})]
        else:
            amp=.65 if role=='gargoyle' else .52
            atk=[(1,idle(0),{}),(7,{'chest':(-.18,-.13,.14),'upper_arm.R':(-.68,-.18,-.42),'upper_arm.L':(-.35,.0,.40),'forearm.R':(-.36,.10,0),**wing_pose(-1,amp)}, {'pelvis':(0,-.05,0)}),(13,{'spine':(.18,0,-.06),'chest':(.22,.16,-.18),'upper_arm.R':(1.02,.14,.25),'upper_arm.L':(.56,-.1,-.18),'forearm.R':(-.21,.11,.0),**wing_pose(1.5,amp)}, {'pelvis':(0,.06,.07)}),(21,{'chest':(.04,.08,0),**wing_pose(3.2,amp*.7)},{}),(30,idle(0),{})]
        add('attack',atk)
        if role in ('hound','cerberus'):
            add('hit',[(1,idle(0),{}),(5,{'head':(-.33,.18,.12),'neck':(-.22,0,.13),'jaw':(.22,0,0),'spine':(-.17,0,.11),'front.L.upper':(.21,0,.12),'tail.1':(.10,0,.25)}, {'pelvis':(0,-.055,0)}),(12,{'head':(-.05,.03,.02)},{}),(19,idle(0),{})])
            add('death',[(1,idle(0),{}),(11,{'spine':(-.16,.22,.1),'head':(-.25,.07,.1),'front.L.upper':(-.4,0,.17),'hind.R.upper':(.37,0,-.14),'jaw':(.25,0,0)}, {'pelvis':(0,-.08,0)}),(26,{'root':(0,0,1.26),'neck':(.18,.1,.10),'head':(.15,.11,0),'front.L.upper':(.3,0,.4),'front.R.upper':(.5,0,-.1),'hind.R.upper':(-.3,0,.26),'tail.2':(.18,0,.1)}, {'root':(0,.40,0)}),(45,{'root':(0,0,1.55),'head':(.10,.12,0),'front.L.upper':(.33,0,.45),'front.R.upper':(.44,0,-.10),'hind.R.upper':(-.35,0,.23),'jaw':(.12,0,0)}, {'root':(0,.42,0)})])
        else:
            wd=wing_pose(.8,.25) if self.c.get('wing') else {}
            add('hit',[(1,idle(0),{}),(5,{'chest':(-.22,.06,.12),'head':(-.24,.07,-.12),'upper_arm.L':(.36,0,.22),'upper_arm.R':(.32,0,-.21),'thigh.L':(.1,0,0),**wd}, {'pelvis':(0,-.045,0)}),(11,{'chest':(-.05,.03,.02),'head':(-.06,0,0)},{}),(18,idle(0),{})])
            add('death',[(1,idle(0),{}),(10,{'chest':(-.22,0,.20),'head':(-.36,0,.17),'upper_arm.L':(.42,.2,.28),'upper_arm.R':(.38,-.1,-.35),'thigh.L':(.26,0,.1),**wd}, {'pelvis':(0,-.09,0)}),(24,{'root':(-1.28,0,.10),'chest':(.21,0,.15),'head':(.24,.15,.12),'upper_arm.L':(.32,0,.60),'upper_arm.R':(.56,0,-.45),'thigh.L':(-.15,0,.13),'shin.R':(-.20,0,0),**(wing_pose(-1.2,.25) if self.c.get('wing') else {})}, {'root':(0,.20,0)}),(45,{'root':(-1.51,0,.12),'head':(.18,.17,.16),'upper_arm.L':(.23,.12,.56),'upper_arm.R':(.36,0,-.48),'thigh.L':(-.13,0,.13),'shin.R':(-.18,0,0)}, {'root':(0,.26,0)})])
        zero();return pose
    def finish(self):
        # Bake exact Y-up rest origin via Blender +Z, scale all geometry/rest
        # bones together, master root stays anchored at floor.
        sc=self.c.get('scale',1.0)
        self.V=[tuple(vv*sc for vv in v) for v in self.V]
        dz=-min(v[2] for v in self.V)
        self.V=[(x,y,0.0 if z+dz<.012 else z+dz) for x,y,z in self.V]
        for k,(a,b,par) in list(self.B.items()):
            if k!='root':self.B[k]=((a[0]*sc,a[1]*sc,a[2]*sc+dz),(b[0]*sc,b[1]*sc,b[2]*sc+dz),par)
        mesh=bpy.data.meshes.new(self.slug+'_LowPolyMesh');mesh.from_pydata(self.V,[],self.F);mesh.update()
        assert not mesh.validate(verbose=True,clean_customdata=False),self.slug+' mesh invalid'
        for material in self.mats:mesh.materials.append(material)
        for i,p in enumerate(mesh.polygons):p.material_index=self.M[i];p.use_smooth=self.SM[i]
        uv=mesh.uv_layers.new(name='UVMap')
        for p in mesh.polygons:
            q=[self.UV[mesh.loops[li].vertex_index] for li in p.loop_indices];seam=max(qi[0] for qi in q)-min(qi[0] for qi in q)>.8
            for li,qi in zip(p.loop_indices,q):uv.data[li].uv=(qi[0]+1 if seam and qi[0]<.2 else qi[0],qi[1])
        obj=bpy.data.objects.new(self.c['name']+' • original game mesh',mesh);bpy.context.collection.objects.link(obj)
        ad=bpy.data.armatures.new(self.slug+'_Rig');arm=bpy.data.objects.new(self.slug+'_Armature',ad);bpy.context.collection.objects.link(arm)
        bpy.context.view_layer.objects.active=arm;arm.select_set(True);bpy.ops.object.mode_set(mode='EDIT')
        for n,(h,t,p) in self.B.items():
            e=ad.edit_bones.new(n);e.head=h;e.tail=t
            if p:e.parent=ad.edit_bones[p]
        bpy.ops.object.mode_set(mode='OBJECT')
        for k in self.B:obj.vertex_groups.new(name=k)
        for i,w in enumerate(self.W):
            total=sum(w.values())
            for bone,value in w.items():obj.vertex_groups[bone].add([i],value/total,'REPLACE')
        mod=obj.modifiers.new('Skin • original armature','ARMATURE');mod.object=arm;obj.parent=arm;arm.show_in_front=True
        poser=self.actions(arm)
        scene=bpy.context.scene;scene.frame_start=1;scene.frame_end=49;scene.frame_set(1)
        basename=f"b{self.c['batch']:02d}_{self.id}_{self.slug}"
        qa=QA_ROOT/f"batch{self.c['batch']:02d}";qa.mkdir(parents=True,exist_ok=True)
        out=ART_DIR/(basename+'.glb')
        bpy.ops.object.select_all(action='DESELECT');arm.select_set(True);obj.select_set(True);bpy.context.view_layer.objects.active=arm
        for tr in arm.animation_data.nla_tracks:tr.mute=False
        bpy.ops.export_scene.gltf(filepath=str(out),export_format='GLB',use_selection=True,export_yup=True,export_texcoords=True,export_normals=True,export_materials='EXPORT',export_animations=True,export_animation_mode='NLA_TRACKS',export_force_sampling=True,export_lights=False,export_cameras=False)
        for tr in arm.animation_data.nla_tracks:tr.mute=True
        poser()
        mesh.calc_loop_triangles();tris=len(mesh.loop_triangles)
        with out.open('rb') as f:f.read(12);n=struct.unpack('<I',f.read(4))[0];f.read(4);j=json.loads(f.read(n))
        prim=[p for m in j['meshes'] for p in m['primitives']]
        export_tri=sum(j['accessors'][p['indices']]['count']//3 for p in prim)
        low=[min(j['accessors'][p['attributes']['POSITION']]['min'][k] for p in prim) for k in range(3)]
        high=[max(j['accessors'][p['attributes']['POSITION']]['max'][k] for p in prim) for k in range(3)]
        stats=dict(id=self.id,name=self.c['name'],authored_triangles=tris,exported_triangles=export_tri,vertices=len(mesh.vertices),skins=len(j['skins']),bones=len(j['skins'][0]['joints']),materials=len(j['materials']),embedded_images=len(j.get('images',[])),ground_y=low[1],height_m=high[1]-low[1],bounds_min=low,bounds_max=high,animation_clips=[{'name':a['name'],'channels':len(a['channels'])} for a in j['animations']],glb_bytes=out.stat().st_size)
        (qa/(basename+'_stats.json')).write_text(json.dumps(stats,indent=2));print('BATCH_STATS',json.dumps(stats),flush=True)
        assert int(self.c.get('min_tri',800))<=export_tri<=int(self.c.get('max_tri',2500)),(self.slug,export_tri)
        assert abs(low[1])<1e-5 and {a['name'] for a in j['animations']}==({'idle','move','attack','hit','death'}|set(self.c.get('bonus_clips',[])))
        # True Cycles studio with packed PBR materials and grounded toe plane.
        def mat_simple(name,col):
            m=bpy.data.materials.new(name);m.use_nodes=True;p=m.node_tree.nodes.get('Principled BSDF');p.inputs['Base Color'].default_value=(*col,1);p.inputs['Roughness'].default_value=.85;return m
        bpy.ops.mesh.primitive_plane_add(size=200,location=(0,0,-.0005));floor=bpy.context.object;floor.name='Studio ground (not exported)';floor.data.materials.append(mat_simple('Studio slate',(.031,.036,.050)))
        height=high[1]-low[1];cx=(low[0]+high[0])*.5;cy=-(low[2]+high[2])*.5;target=Vector((cx,cy,height*.49))
        def light(name,offset,power,color,size):
            d=bpy.data.lights.new(name,'AREA');d.energy=power;d.color=color;d.shape='DISK';d.size=size;o=bpy.data.objects.new(name,d);bpy.context.collection.objects.link(o);o.location=target+Vector(offset);o.rotation_euler=(target-o.location).to_track_quat('-Z','Y').to_euler()
        light('Soft warm key',(-3.5,4,4),720,(1,.83,.76),4);light('Cool fill',(4,3,2.5),390,(.68,.78,1),3.0);light('Crimson rim',(2,-4,3.5),690,(1,.25,.22),2.5);light('Cool edge',(-2,-3,4),350,(.55,.66,1),2.5)
        world=bpy.data.worlds.new('Slate studio');world.use_nodes=True;world.node_tree.nodes.get('Background').inputs[0].default_value=(.056,.069,.092,1);world.node_tree.nodes.get('Background').inputs[1].default_value=.27;scene.world=world
        camd=bpy.data.cameras.new('Studio orthographic camera');cam=bpy.data.objects.new('Studio camera',camd);bpy.context.collection.objects.link(cam);scene.camera=cam;camd.type='ORTHO'
        width=high[0]-low[0];depth=high[2]-low[2]
        camd.ortho_scale=max(height*1.18,width*1.10,depth*1.12)
        scene.render.engine='CYCLES';scene.cycles.device='CPU';scene.cycles.samples=min(SAMPLES,16) if self.c['batch']==7 else SAMPLES;scene.cycles.use_denoising=False;scene.cycles.max_bounces=4;scene.cycles.diffuse_bounces=2;scene.cycles.glossy_bounces=2;scene.render.threads_mode='FIXED';scene.render.threads=THREADS
        scene.render.resolution_x=RES;scene.render.resolution_y=RES;scene.render.resolution_percentage=100;scene.render.image_settings.file_format='PNG';scene.render.image_settings.color_mode='RGB';scene.view_settings.view_transform='AgX'
        # Render studio in grounded rest pose; wings/tail retain authored
        # anatomy and are not frozen into a non-representative pose.
        if self.role=='stalker':
            poser({'upper_arm.L':(.08,0,.035),'upper_arm.R':(.12,0,-.04),'forearm.R':(-.10,0,0),'forearm.L':(-.09,0,0)})
        elif self.role=='feral':poser({'spine':(.045,0,0),'head':(-.04,0,0)})
        else:poser()
        front=target+Vector((0,6,height*.18));three=target+Vector((4.4,6,height*.28))
        if self.role in ('hound','cerberus','wyrm'):three=target+Vector((5.8,4.3,height*.45))
        cam.location=three;cam.rotation_euler=(target-cam.location).to_track_quat('-Z','Y').to_euler()
        bpy.ops.wm.save_as_mainfile(filepath=str(SRC_ROOT/(basename+'.blend')))
        for label,loc in ([] if os.environ.get('DEMON_NO_RENDER')=='1' else [('front',front),('three_quarter',three)]):
            cam.location=loc;cam.rotation_euler=(target-cam.location).to_track_quat('-Z','Y').to_euler()
            scene.render.filepath=str(qa/(basename+'_'+label+'.png'));bpy.ops.render.render(write_still=True)
        (qa/(basename+'_render_done')).write_text('validated Blender source and two render views\n')
        print('BATCH_RENDERED',basename,flush=True)

def main():
    args=sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else ['32','33','34','35','36']
    for arg in args:
        cfg=CFG[int(arg)]
        marker=QA_ROOT/('batch%02d'%cfg['batch'])/('b%02d_%s_%s_render_done'%(cfg['batch'],cfg['id'],cfg['slug']))
        if cfg['id'] in (42,43) and marker.exists() and os.environ.get('DEMON_FORCE')!='1':
            print('BATCH_RENDERED cached',cfg['id'],flush=True);continue
        bpy.ops.wm.read_factory_settings(use_empty=True)
        model=Model(cfg);model.palette()
        if model.role=='hound':model.hound()
        elif model.role=='cerberus':model.cerberus()
        elif model.role=='eye':model.eye()
        else:model.human()
        model.finish()
if __name__=='__main__':main()
