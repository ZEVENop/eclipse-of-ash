"""Targeted original anatomy/face refinement of the weak creature families.
Uses each asset's exact existing bones and bind matrices. Candidate assets only.
"""
from pathlib import Path
import sys,math,json,re
import numpy as np
import hero_wanderer_polish_v22 as u
from hero_classes_rebuild_v22 import Builder,rings,vertical,cord,beam,plate,unit,mix,ease
from monster_material_rework_v22 import roster,DRAGONS,compact,classify
def world_points(B,node):
    n=B.j['nodes'][B.names[node]];s=B.j['skins'][n['skin']];ib=u.read_accessor(B.j,B.b,s['inverseBindMatrices']);res=[]
    for pr in B.j['meshes'][n['mesh']]['primitives']:
        a=pr['attributes'];p=u.read_accessor(B.j,B.b,a['POSITION']);ix=u.read_accessor(B.j,B.b,a['JOINTS_0']);w=u.read_accessor(B.j,B.b,a['WEIGHTS_0']);q=np.zeros_like(p,dtype=float)
        for k in np.unique(ix):
            m=B.G[s['joints'][int(k)]]@ib[int(k)].reshape(4,4).T
            val=(m@np.c_[p,np.ones(len(p))].T).T[:,:3]
            q+=np.sum(np.where(ix==k,w,0),axis=1)[:,None]*val
        res.append(q)
    return np.concatenate(res)
def findmat(j,pat):
    for i,m in enumerate(j['materials']):
        if re.search(pat,m.get('name',''),re.I):return i
    raise ValueError(pat)
def ellipsoid(B,c,r,ma,w,n=20,m=11,crease=0.,phase=.0):
    v=[];f=[];uv=[]
    for k in range(m+1):
        theta=math.pi*k/m
        for i in range(n+1):
            a=math.tau*i/n
            q=np.array([math.sin(theta)*math.cos(a),math.cos(theta),math.sin(theta)*math.sin(a)])
            wr=1+crease*(math.sin(a*9+theta*5+phase)*.5+math.sin(a*5-theta*9)*.5)
            v.append(np.array(c)+q*np.array(r)*wr);uv.append((i/n,k/m))
    for k in range(m):
        for i in range(n):
            q=k*(n+1)+i;f.append((q,q+1,q+n+2,q+n+1))
    B.add(v,f,uv,ma,w)
def raised_patch(B,c,rx,ry,depth,ma,w,n=14):
    # Sculpted tapered relief in XY front plane (toward -Z).
    v=[];f=[];uv=[]
    for k,t in enumerate([1.0,.77,.33,.03]):
        for i in range(n+1):
            a=math.tau*i/n
            v.append(np.array(c)+[rx*t*math.cos(a),ry*t*math.sin(a),-depth*k/3])
            uv.append((.5+.5*t*math.cos(a),.5+.5*t*math.sin(a)))
    for k in range(3):
        for i in range(n):
            q=k*(n+1)+i;f.append((q,q+1,q+n+2,q+n+1))
    B.add(v,f,uv,ma,w)
def goblin_face(B,chief=False):
    name=next(n for n in B.names if 'SculptedFace' in n)
    p=world_points(B,name);h=B.pos('Head');d=p-h
    width=max(np.ptp(d[:,0]),.10);s=width/.34
    skin=findmat(B.j,'Weathered olive skin');dark=findmat(B.j,'Dark dried mouth');eye=findmat(B.j,'Amber ochre eye');iris=findmat(B.j,'Black iris');bone=findmat(B.j,'Old ivory')
    # Source face planes have hidden base anatomy under added bulbous cheeks.
    # New low brow, narrow eyes, angular cheek muscles, closed crooked snarl.
    for sign in [-1,1]:
        c=h+np.array([sign*.086,.093,-.196])*s
        raised_patch(B,c,.061*s,.034*s,.014*s,dark,'Head',16)
        c=h+np.array([sign*.085,.096,-.211])*s
        raised_patch(B,c,.028*s,.011*s,.006*s,eye,'Head',14)
        ellipsoid(B,c+[0,0,-.007*s],(.008*s,.009*s,.004*s),iris,'Head',10,5)
        # Weighted anatomical brow taper: outer side broad, inner low.
        a=h+np.array([sign*.145,.130,-.178])*s
        b=h+np.array([sign*.035,.101,-.211])*s
        rings(B,[a,mix(a,b,.24),mix(a,b,.72),b],[(.020*s,.017*s),(.033*s,.026*s),(.031*s,.025*s),(.014*s,.015*s)],skin,'Head',14,fold=.03)
        cheek=h+np.array([sign*.116,.025,-.185])*s
        ellipsoid(B,cheek,(.047*s,.050*s,.025*s),skin,'Head',18,8,crease=.035)
    # Slim crooked bridge and hook; not round cartoon pig nose.
    c=h+np.array([0,.075,-.190])*s
    pts=[c+[0,.05*s,.011*s],c+[0,.020*s,-.012*s],c+[0,-.019*s,-.035*s],c+[0,-.036*s,-.028*s]]
    rings(B,pts,[(.030*s,.021*s),(.031*s,.023*s),(.026*s,.025*s),(.018*s,.015*s)],skin,'Head',16,fold=.025)
    for sign in [-1,1]:
        c=h+np.array([sign*.026,.020,-.231])*s
        ellipsoid(B,c,(.011*s,.008*s,.005*s),dark,'Head',10,5)
    # Tight mouthline, crooked lower lip and narrow pointed lower canines.
    c=h+np.array([0,-.055,-.205])*s
    raised_patch(B,c,.087*s,.022*s,.012*s,dark,'Head',20)
    points=[c+np.array([-0.084,.005,-.001])*s,c+np.array([-.039,-.006,-.009])*s,c+np.array([0,-.011,-.011])*s,c+np.array([.039,-.004,-.008])*s,c+np.array([.084,.004,0])*s]
    cord(B,points,.005*s,skin,'Head',8)
    for sign in [-1,1]:
        a=c+np.array([sign*.065,-.016,-.010])*s
        z=a+np.array([sign*.006,.046 if chief else .035,-.008])*s
        rings(B,[a,mix(a,z,.62),z],[(.012*s,.009*s),(.009*s,.007*s),(.0015*s,.0015*s)],bone,'Head',12)
    B.flush(name,True)
def skull_eyes(B):
    name=next((n for n in B.names if 'socket glow'in n.lower()),None)
    if not name:return
    p=world_points(B,name);h=B.pos('Head');q=p-h;s=max(np.ptp(q[:,0])/.18,.6)
    # Existing skeletal face is retained. Original giant round cartoon glow
    # replaced by deep hollow almond sockets and a pinprick cold gaze.
    dark=findmat(B.j,'socket shadow');eye=findmat(B.j,'ghostly cold eyes');bone=findmat(B.j,'weathered ivory bone')
    for sign in [-1,1]:
        c=h+np.array([sign*.068,.123,-.160])*s
        raised_patch(B,c,.064*s,.034*s,.013*s,dark,'Head',16)
        c+=np.array([sign*.006,-.003,-.014])*s
        ellipsoid(B,c,(.012*s,.009*s,.006*s),eye,'Head',12,6)
        pts=[h+np.array([sign*.115,.166,-.150])*s,h+np.array([sign*.064,.169,-.167])*s,h+np.array([sign*.027,.145,-.175])*s]
        cord(B,pts,.014*s,bone,'Head',10)
    B.flush(name,True)
def remove_mesh(B,pattern):
    names=[]
    for n in B.j['nodes']:
        if 'mesh'in n and re.search(pattern,n.get('name',''),re.I):
            n.pop('mesh');n.pop('skin',None);names.append(n['name'])
    return names
def beast_legs(B,kind):
    fur=findmat(B.j,'Midnight fur' if kind=='wolf' else 'coarse brown bristles')
    for i in range(4):
        upper='UpperLeg'+str(i);lower='LowerLeg'+str(i)
        a=B.pos(upper);e=B.pos(lower)
        paw_name=next(n for n in B.names if re.search((r'Wolf padded paw '+str(i)+r'$') if kind=='wolf' else (r'Split boar hoof '+str(i)+r'$'),n,re.I))
        paw=world_points(B,paw_name);lo=paw.min(0);hi=paw.max(0)
        foot=(lo+hi)*.5;foot[1]=hi[1]*.94
        # Blend shoulder / knee mass into actual linked bone motion. Same
        # existing foot/claw endpoints, no detached round ball joints.
        begin=mix(a,B.pos('Body'),.15)
        centers=[begin,a,mix(a,e,.13),mix(a,e,.36),mix(a,e,.64),mix(a,e,.82),e,mix(e,foot,.19),mix(e,foot,.43),mix(e,foot,.68),mix(e,foot,.87),foot]
        if kind=='wolf':
            rs=[.152,.186,.190,.173,.139,.110,.100,.084,.080,.074,.072,.066]
        else:rs=[.148,.177,.179,.162,.134,.109,.102,.090,.086,.081,.080,.074]
        rad=[(r,r*(.88 if kind=='wolf' else .93)) for r in rs]
        def w(p,upper=upper,lower=lower,a=a,e=e):
            rootw=.46*ease((p[1]-a[1]+.045)/.155)
            knee=ease((e[1]+.11-p[1])/.23)
            return {'Body':rootw,upper:(1-rootw)*(1-knee),lower:(1-rootw)*knee}
        rings(B,centers,rad,fur,w,22,fold=.035)
    remove_mesh(B,r'^(Muscular upper leg|Tapered lower leg)')
    B.flush('V22ContinuousFurLegs')
def biped_limbs(B,stone=False):
    mat=findmat(B.j,'Eclipse stone ash' if stone else 'Swamp troll mottled')
    for i in range(2):
        up='UpperArm'+str(i);lo='ForeArm'+str(i)
        a=B.pos(up);e=B.pos(lo)
        candidates=[n for n in B.names if n.lower().startswith('hand knuckle mass')]
        # choose wrist mesh whose centroid x is closest to this arm.
        hand=min(candidates,key=lambda n:abs(np.mean(world_points(B,n),axis=0)[0]-e[0]))
        p=world_points(B,hand);w=(p.min(0)+p.max(0))*.5;w[1]=p.max(0)[1]
        centers=[mix(a,B.pos('Body'),.19),a,mix(a,e,.12),mix(a,e,.34),mix(a,e,.62),mix(a,e,.86),e,mix(e,w,.16),mix(e,w,.38),mix(e,w,.60),mix(e,w,.83),w]
        rs=[.194,.227,.238,.225,.188,.147,.134,.166,.186,.163,.133,.119]
        if stone:rs=[r*.91 for r in rs]
        def weights(p,up=up,lo=lo,a=a,e=e):
            rootw=.38*ease((p[1]-a[1]+.03)/.20);k=ease((e[1]+.14-p[1])/.29)
            return {'Body':rootw,up:(1-rootw)*(1-k),lo:(1-rootw)*k}
        rings(B,centers,[(r,r*.89) for r in rs],mat,weights,18 if stone else 26,fold=.08 if stone else .035)
    for i in range(2):
        up='UpperLeg'+str(i);lo='LowerLeg'+str(i);a=B.pos(up);e=B.pos(lo)
        candidates=[n for n in B.names if n.lower().startswith('grounded rugged foot')]
        name=min(candidates,key=lambda n:abs(np.mean(world_points(B,n),axis=0)[0]-e[0]))
        points=world_points(B,name);foot=(points.min(0)+points.max(0))*.5;foot[1]=points.max(0)[1]
        centers=[mix(a,B.pos('Hips'),.18),a,mix(a,e,.16),mix(a,e,.40),mix(a,e,.65),mix(a,e,.85),e,mix(e,foot,.20),mix(e,foot,.45),mix(e,foot,.68),mix(e,foot,.88),foot]
        rs=[.158,.188,.190,.172,.148,.129,.126,.147,.153,.131,.109,.098]
        if stone:rs=[r*.98 for r in rs]
        def weights(p,up=up,lo=lo,a=a,e=e):
            rootw=.28*ease((p[1]-a[1]+.028)/.18);k=ease((e[1]+.13-p[1])/.27)
            return {'Hips':rootw,up:(1-rootw)*(1-k),lo:(1-rootw)*k}
        rings(B,centers,[(r,r*.93) for r in rs],mat,weights,18 if stone else 24,fold=.055 if stone else .033)
    remove_mesh(B,r'^(Strong anatomical upper arm|Tapered heavy forearm|Thigh articulated|Lower leg articulated)')
    B.flush('V22ContinuousStoneAnatomy' if stone else 'V22ContinuousTrollAnatomy')
def spider_spines(B):
    shell=findmat(B.j,'Segmented burgundy carapace')
    for i in range(8):
        a=B.pos('SpiderUpper'+str(i));z=B.pos('SpiderLower'+str(i));d=unit(z-a)
        # Sparse chitin bristles silhouetted against light, no extra draw mats.
        side=unit(np.cross(d,[0,0,1]))
        for k,t in enumerate([.20,.39,.57,.75]):
            p=mix(a,z,t)+side*.034
            tip=p+side*(.085+.012*math.sin(k*3))+d*.018
            rings(B,[p,mix(p,tip,.5),tip],[(.012,.012),(.007,.007),(.001,.001)],shell,'SpiderUpper'+str(i),7)
    body=B.pos('Body')
    # Raised segmented dorsal bands across the abdomen, low contrast dark
    # chitin ribs rather than neon decoration.
    mat=findmat(B.j,'charcoal violet chitin')
    for k,z in enumerate([.34,.46,.57,.69]):
        p=[]
        for i in range(18):
            t=-.75+1.5*i/17;p.append(body+np.array([t*.42,.40-.15*t*t,z]))
        cord(B,p,.012,mat,'Body',8)
    B.flush('V22DorsalChitinSpines')
def rock_fractures(B):
    stone=findmat(B.j,'Obsidian boulder surface')
    plate=findmat(B.j,'Slate fractured plates')
    body=B.pos('Body')
    # Irregular chipped chunks seated into shoulder boulders and dorsal ridge.
    for side in [0,1]:
        a=B.pos('UpperArm'+str(side));sgn=1 if side==0 else -1
        for k in range(4):
            c=a+np.array([sgn*(.10+.045*k),.13-.08*k,.05+.07*(k%2)])
            ellipsoid(B,c,(.14+.02*(k%2),.13,.17),stone if k%2 else plate,'UpperArm'+str(side),8,5,crease=.18,phase=k)
        e=B.pos('ForeArm'+str(side))
        for k in range(3):
            c=e+np.array([sgn*.12,.08-.11*k,.03])
            ellipsoid(B,c,(.11,.096,.14),stone,'ForeArm'+str(side),7,4,crease=.22,phase=k)
    for k,y in enumerate([.06,.20,.34,.47]):
        c=body+np.array([0,y,.30]);ellipsoid(B,c,(.19-.018*k,.12,.15),stone,'Body',7,5,crease=.22,phase=k)
    B.flush('V22WeatheredFracturedRockRidges')
def run(src,dest):
    targets={4,5,10,11,12,13,14,15,18,19,20,21,22,23,24}
    for i,id,rel in roster():
        p=src/rel
        if not p.exists():continue
        out=dest/rel;out.parent.mkdir(parents=True,exist_ok=True)
        if i not in targets:
            import shutil;shutil.copy2(p,out);continue
        j,b=u.glb_read(p);B=Builder(j,b)
        if i in {4,5,10,11,12,13}:goblin_face(B,i==5)
        elif i in {14,15,18}:skull_eyes(B)
        elif i in {19,20}:beast_legs(B,'wolf' if i==19 else 'boar')
        elif i==21:spider_spines(B)
        elif i==22:rock_fractures(B)
        elif i==23:biped_limbs(B)
        elif i==24:biped_limbs(B,True)
        b=compact(j,b);u.glb_write(out,j,b)
        print('CREATURE_REFINEMENT',i,id,out.stat().st_size,flush=True)
if __name__=='__main__':run(Path(sys.argv[1]),Path(sys.argv[2]))
