"""Original articulated dragon art family, authored headless in Blender 4.3.
Organic curved lofts, weighted neck/tail, real ray-boned scalloped wings,
reptilian skull/jaw/teeth, scale PBR textures and seven action clips.
No old game dragon mesh or runtime geometry is used.
"""
import bpy,os,sys,math,json,random,importlib.util
import numpy as np
from mathutils import Vector, Quaternion
from math import pi,tau,cos,sin
HERE=os.path.dirname(__file__);ROOT=os.path.abspath(os.path.join(HERE,'../..'));QA=os.path.join(ROOT,'QA','batch5_dragons')
spec=importlib.util.spec_from_file_location('beasts',os.path.join(ROOT,'art/batch4_beasts/create_batch4_beasts.py'));B=importlib.util.module_from_spec(spec);spec.loader.exec_module(B);P=B.P;P.QA=QA
random.seed(117)

def packed_image(name,arr,noncolor=False):
    # Embedded texture; no dependency on filesystem texture paths.
    ar=np.asarray(arr,dtype=np.float32);h,w=ar.shape[:2];im=bpy.data.images.new(name,width=w,height=h,alpha=True)
    if ar.shape[2]==3:ar=np.concatenate([ar,np.ones((h,w,1),dtype=np.float32)],axis=2)
    if noncolor:im.colorspace_settings.name='Non-Color'
    im.pixels.foreach_set(ar.clip(0,1).reshape(-1));im.pack();return im

def texture_noise(seed=1,N=512):
    rng=np.random.default_rng(seed);Y,X=np.mgrid[0:N,0:N]
    def field(gx,gy):
        small=rng.random((gy,gx));u=X/N*gx;v=Y/N*gy;ix=np.floor(u).astype(int)%gx;iy=np.floor(v).astype(int)%gy;dx=u%1;dy=v%1
        dx=dx*dx*(3-2*dx);dy=dy*dy*(3-2*dy)
        return (small[iy,ix]*(1-dx)+small[iy,(ix+1)%gx]*dx)*(1-dy)+(small[(iy+1)%gy,ix]*(1-dx)+small[(iy+1)%gy,(ix+1)%gx]*dx)*dy
    return X,Y,field(13,17),field(45,41),rng.random((N,N))
def scale_mat(name,base,edge,seed=1,rough=.65,metal=.10,veins=False):
    """Staggered overlapping reptilian scale texture plus true tangent normal.
    Each scale's rim is darker with rounded raised highlight and cell variation."""
    N=512;X,Y,fine,coarse,noise=texture_noise(seed,N)
    rows=30;cols=24
    u=X/N*cols;v=Y/N*rows
    yi=np.floor(v).astype(int);xshift=u+(yi%2)*.5
    xf=xshift%1;yf=v%1
    # Reptile scales have rounded lower edge and tapered sides, staggered rows.
    bow=.09*np.sin(pi*(xf-.5))**2
    center_y=yf-.48-bow
    ellipse=np.sqrt(((xf-.5)/.54)**2+(center_y/.65)**2)
    groove=np.clip((ellipse-.79)/.21,0,1)
    scale=(1-groove)*np.clip(.56+.35*coarse+.12*noise,0,1)
    ridge=(1-groove)*(.16+.24*np.clip(.8-center_y,0,1))
    rgb=np.array(base)[None,None,:]*(.52+.45*fine+.13*scale)[:,:,None]+np.array(edge)[None,None,:]*(ridge*.40)[:,:,None]
    rgb*= (1-.22*groove)[:,:,None]
    height=scale*.020+fine*.009+coarse*.004
    dy,dx=np.gradient(height);norm=np.stack([-dx*14,-dy*14,np.ones_like(dx)],axis=-1);norm/=np.linalg.norm(norm,axis=-1,keepdims=True);norm=norm*.5+.5
    m=P.mat(name,base,metal,rough,1,coat=.08)
    nodes=m.node_tree.nodes;links=m.node_tree.links;bs=nodes.get('Principled BSDF')
    a=nodes.new('ShaderNodeTexImage');a.image=packed_image(name+' albedo scales',rgb);links.new(a.outputs['Color'],bs.inputs['Base Color'])
    tex=nodes.new('ShaderNodeTexImage');tex.image=packed_image(name+' scale normal',norm,True)
    normal=nodes.new('ShaderNodeNormalMap');normal.inputs['Strength'].default_value=.38;links.new(tex.outputs['Color'],normal.inputs['Color']);links.new(normal.outputs['Normal'],bs.inputs['Normal'])
    if veins:
        # rare glowing seams on black lava scale boundaries, muted between seams.
        cracks=(groove**4)*np.clip((fine-.34)*3,0,1)
        ec=np.array((1,.12,.022) if 'Ember' in name else (.48,.025,.035))
        em=nodes.new('ShaderNodeTexImage');em.image=packed_image(name+' fire vein emission',cracks[:,:,None]*ec[None,None,:]);links.new(em.outputs['Color'],bs.inputs['Emission Color']);bs.inputs['Emission Strength'].default_value=.92
    return m

def membrane_mat(name,base,highlight,seed=7):
    # Soft curved hide variation and long capillary veins. This is leather,
    # not a faceted solid plane: double sided, rough and gently coloured.
    N=512;X,Y,f,c,n=texture_noise(seed,N);u=X/N;v=Y/N
    vein=(np.sin((u*9+v*2.75+f*.18)*tau)**20)*(.50+.50*c)
    rgb=np.array(base)[None,None,:]*(.65+.32*f+.13*c)[:,:,None]+np.array(highlight)[None,None,:]*(.20*vein+.07*n)[:,:,None]
    m=P.mat(name,base,.015,.67,1,coat=.03)
    tx=m.node_tree.nodes.new('ShaderNodeTexImage');tx.image=packed_image(name+' veined membrane',rgb)
    m.node_tree.links.new(tx.outputs['Color'],m.node_tree.nodes.get('Principled BSDF').inputs['Base Color'])
    if 'Onyx' in name:
        cracks=np.clip((vein-.26)*1.65,0,1)
        em=m.node_tree.nodes.new('ShaderNodeTexImage');em.image=packed_image(name+' crimson capillary veins',cracks[:,:,None]*np.array((.32,.014,.035))[None,None,:])
        shader=m.node_tree.nodes.get('Principled BSDF');m.node_tree.links.new(em.outputs['Color'],shader.inputs['Emission Color']);shader.inputs['Emission Strength'].default_value=.45
    return m

class Dragon(B.Creature):
    def __init__(self,slug):
        super().__init__(slug);self.soft={};self.wing_bones={};self.kind='frost'
    def part_weight(self,ob,weights):
        self.soft[ob.name]=weights;return ob
    def organic(self,name,sections,m,weights,sides=22,irregular=.035):
        # sections are natural muscle contours; weights per contour smoothly
        # cross joints for bending without seams. Cap vertices use end weights.
        ob=self.loft(name,sections,m,weights[0][0][0],sides,True,irregular)
        ww={}
        for r,ws in enumerate(weights):
            for i in range(sides):ww[r*sides+i]=dict(ws)
        ww[len(sections)*sides]=dict(weights[0]);ww[len(sections)*sides+1]=dict(weights[-1])
        return self.part_weight(ob,ww)
    def armor_spike(self,n,origin,axis,height,width,mat,bone,lean=(0,-.4,0)):
        a=Vector(origin);u=Vector(axis).normalized();lean=Vector(lean)
        v=a+u*height*.45+lean*height*.17;tip=a+u*height+lean*height*.48
        return self.horn(n,[tuple(a),tuple(v),tuple(tip)],[width,width*.67,.005],mat,bone,6)
    def tooth(self,n,base,tip,rad,mt,bone):
        a=Vector(base);d=Vector(tip);q=a.lerp(d,.55)+Vector((0,.02,0))
        return self.horn(n,[tuple(a),tuple(q),tuple(d)],[rad,rad*.68,.002],mt,bone,5)

def flexible_panel(D,name,origin,A,Bt,mat,bonehand,boneA,boneB,depth=.15,rows=7,cols=9,scallop=.20):
    """Curved triangular fan patch, scalloped between two anatomical rays.
    Every vertex is weighted between hand and adjacent finger bones, and UV
    follows the fabric/flesh tension direction. Smooth camber rather than flat."""
    O=Vector(origin);A=Vector(A);Z=Vector(Bt);v=[tuple(O)];uvs=[(.5,0.)];weights={0:{bonehand:1.0}};f=[]
    for r in range(1,rows+1):
        u=r/rows
        for i in range(cols+1):
            t=i/cols;edge=A.lerp(Z,t);sc=sin(pi*t)*scallop
            edge=edge.lerp(O,sc)
            point=O.lerp(edge,u)
            point.z-=depth*sin(pi*u)*sin(pi*t)+depth*.25*sin(pi*t)*u
            point.y-=depth*.14*sin(pi*u)*sin(pi*t)
            v.append(tuple(point));uvs.append((t,u))
            arm=min(.98,max(0,(u-.17)/.83));ws={bonehand:1-arm}
            ws[boneA]=ws.get(boneA,0)+arm*(1-t);ws[boneB]=ws.get(boneB,0)+arm*t
            weights[len(v)-1]={k:w for k,w in ws.items() if w>.0001}
    for j in range(cols):f.append((0,1+j,1+j+1))
    for r in range(rows-1):
        p=1+r*(cols+1);q=p+cols+1
        for i in range(cols):
            f.extend([(p+i,q+i,q+i+1),(p+i,q+i+1,p+i+1)])
    ob=P.mesh(name,v,f,mat,True);uv=ob.data.uv_layers.new(name='Membrane UV')
    for poly in ob.data.polygons:
        for li in poly.loop_indices:uv.data[li].uv=uvs[ob.data.loops[li].vertex_index]
    D.add(ob,bonehand);return D.part_weight(ob,weights)

def build_dragon(kind):
    frost=kind=='frost';ember=kind=='ember';onyx=kind=='onyx'
    name={'frost':'b05_29_frost_wyvern_ice_dragon','ember':'b05_30_ember_dragon_fire_dragon','onyx':'b05_31_black_onyx_dragon'}[kind]
    D=Dragon(name);D.kind=kind;D.height=4.2;D.radius=4.9
    if frost:
        skin=scale_mat('Frost glacier slate scales',(.16,.24,.31),(.22,.42,.52),31,.71,.10)
        belly=scale_mat('Frost pale plated underbelly',(.31,.40,.45),(.23,.42,.52),32,.77,.06)
        wing=membrane_mat('Frost icy blue dark leather',(.075,.12,.18),(.14,.30,.39),33)
        crest=P.mat('Glacier crystal ice spines',(.31,.59,.71),.18,.27,1,(.11,.36,.59),.12,.34)
        horn=scale_mat('Ancient glacial ivory horns',(.42,.53,.57),(.25,.51,.64),34,.50,.08)
        fang=P.mat('Ancient frost ivory teeth',(.36,.39,.35),0,.74)
        eye=P.mat('Glacial eye cold core',(.08,.44,.66),.05,.29,1,(.07,.52,.82),.75)
        dark=scale_mat('Frost deep jaw socket',(.05,.095,.14),(.15,.30,.40),35,.74,.04)
    elif ember:
        skin=scale_mat('Ember carbon red lava scales',(.20,.075,.045),(.56,.16,.045),41,.68,.12,True)
        belly=scale_mat('Ember magma throat belly',(.30,.10,.035),(.90,.29,.05),42,.68,.10,True)
        wing=membrane_mat('Ember burnt oxblood wing leather',(.18,.043,.028),(.42,.10,.045),43)
        crest=P.mat('Ember blackened amber scale spines',(.28,.08,.025),.18,.40,1,(.75,.15,.02),.20,.10)
        horn=scale_mat('Ember scorched obsidian horn',(.19,.11,.07),(.45,.23,.08),44,.58,.07)
        fang=P.mat('Ember scorched ivory teeth',(.55,.41,.22),0,.67);eye=P.mat('Ember molten eye',(.92,.21,.02),.1,.20,1,(1,.23,.015),2.0)
        dark=scale_mat('Ember black oral socket',(.06,.025,.018),(.19,.07,.02),45,.74,.02)
    else:
        skin=scale_mat('Onyx pitch black crimson scale veins',(.075,.065,.095),(.32,.055,.09),51,.54,.25,True)
        belly=scale_mat('Onyx crimson obsidian plated belly',(.11,.055,.075),(.43,.060,.10),52,.60,.20,True)
        wing=membrane_mat('Onyx deep blood-black wing leather',(.058,.021,.039),(.25,.055,.08),53)
        crest=P.mat('Onyx obsidian crimson sharp spines',(.10,.026,.047),.35,.31,1,(.40,.018,.045),.18,.12)
        horn=scale_mat('Onyx soot steel horns',(.16,.12,.16),(.31,.045,.08),54,.49,.18)
        fang=P.mat('Dark ivory onyx teeth',(.49,.42,.35),0,.63);eye=P.mat('Onyx terrible crimson eye',(.72,.012,.034),.08,.19,1,(1,.016,.045),2.35)
        dark=scale_mat('Onyx deep mouth',(.035,.016,.025),(.20,.03,.06),55,.74,.04)
    # Author facing +Y Blender -> Godot -Z; pelvis/neck/head bones match
    # gameplay targeting and jaw flame anchor naming.
    D.bone('root',(0,0,0),(0,0,.45),None,'root')
    D.bone('base',(0,-.57,1.76),(0,.48,1.98),'root','body')
    D.bone('neck1',(0,.55,2.03),(0,1.25,2.55),'base','neck1')
    D.bone('neck2',(0,1.25,2.55),(0,1.94,3.30),'neck1','neck2')
    D.bone('head',(0,1.94,3.30),(0,2.85,3.45),'neck2','head')
    D.bone('jaw_upper',(0,3.075,3.355),(0,3.44,3.355),'head','socket')
    D.bone('jaw_lower',(0,2.09,3.30),(0,3.11,3.10),'head','jaw')
    tail_points=[(0,-1.10,1.77),(0,-2.05,1.60),(.05,-3.02,1.32),(.16,-3.94,1.06),(.33,-4.77,.92),(.52,-5.45,1.02)]
    for i in range(5):D.bone('tail%d'%(i+1),tail_points[i],tail_points[i+1],'base' if i==0 else 'tail%d'%i,'tail',(-1 if i%2 else 1))
    sec=[(0,-1.26,1.73,.35,.39),(0,-.94,1.79,.57,.57),(0,-.54,1.77,.69,.65),(0,-.08,1.85,.76,.64),(0,.37,1.95,.77,.70),
         (0,.72,2.07,.64,.61),(0,1.00,2.20,.47,.47),(0,1.24,2.49,.39,.41),(0,1.48,2.78,.35,.37),(0,1.69,3.06,.32,.33),(0,1.92,3.26,.29,.31),(0,2.07,3.42,.31,.30)]
    ws=[[('base',1)] for _ in range(5)]+[[('base',.80),('neck1',.20)],[('base',.30),('neck1',.70)],[('neck1',.75),('neck2',.25)],[('neck1',.35),('neck2',.65)],[('neck2',.9),('head',.1)],[('neck2',.5),('head',.5)],[('head',.9),('neck2',.1)]]
    D.organic('Single continuous muscled torso and serpent neck',sec,skin,ws,22,.045)
    # Belly scutes follow natural stretch, from lower chest up under neck.
    for i in range(8):
        t=i/7;y=.15+t*1.68;z=1.36+t*t*1.69
        width=.43*(1-t)+.25*t;bb='base' if i<2 else 'neck1' if i<5 else 'neck2'
        D.loft('Overlapping throat armor plate %02d'%i,[(0,y-.12,z-.065,width*.84,.065),(0,y,z,width,.081),(0,y+.15,z+.07,width*.79,.055)],belly,bb,10,True,.03)
    if ember:
        magma=P.mat('Magmatic throat open fissure',(.66,.075,.011),.12,.48,1,(1,.12,.008),.72)
        for i in range(4):
            y=.73+i*.28;z=1.57+i*.20;b='neck1' if i<2 else 'neck2'
            for s in (-1,1):
                D.loft('Molten exposed glowing throat seam',[(s*.34,y-.11,z,.025,.021),(s*.31,y,z+.08,.048,.029),(s*.23,y+.14,z+.13,.024,.015)],magma,b,7,True)
    # Long taper with skin blended across five tail bones.
    ts=[];tw=[];rads=[.34,.295,.24,.19,.13,.075]
    for i in range(5):
        a=Vector(tail_points[i]);b=Vector(tail_points[i+1])
        for step in range(3):
            t=step/3.;p=a.lerp(b,t);rr=rads[i]*(1-t)+rads[i+1]*t
            ts.append((*p,rr,rr*.91));bone='tail%d'%(i+1)
            prev='base' if i==0 else 'tail%d'%i
            nxt=bone if i>=4 else 'tail%d'%(i+2)
            tw.append([(prev,.35),(bone,.65)] if step==0 else [(bone,1.)] if step==1 else [(bone,.72),(nxt,.28)])
    ts.append((*tail_points[-1],.016,.018));tw.append([('tail5',1)])
    D.organic('Long muscular segmented whip tail',ts,skin,tw,16,.04)
    # Distinct reptilian upper skull, separated flexible lower jaw with teeth.
    D.loft('Continuous reptilian cranial skull and long tapered snout',[(0,1.94,3.39,.27,.27),(0,2.12,3.50,.40,.36),(0,2.36,3.51,.43,.37),
        (0,2.59,3.47,.35,.28),(0,2.78,3.42,.28,.22),(0,3.00,3.39,.24,.17),(0,3.17,3.37,.19,.13),(0,3.27,3.36,.13,.09)],skin,'head',20,True,.055)
    D.loft('Articulated tapered lower mandible',[(0,2.03,3.29,.30,.18),(0,2.20,3.22,.35,.145),(0,2.46,3.175,.31,.12),(0,2.72,3.16,.26,.09),(0,2.96,3.17,.20,.08),(0,3.15,3.18,.15,.06),(0,3.23,3.16,.09,.04)],belly,'jaw_lower',16,True,.035)
    # Dark mouth palate and warm/cold throat, reveal during jaw opening.
    D.loft('Recessed palate and throat',[(0,2.18,3.25,.24,.07),(0,2.48,3.25,.25,.042),(0,2.83,3.25,.19,.034),(0,3.10,3.25,.15,.028)],dark,'head',10,True,.02)
    D.loft('Reptilian tongue lower mouth',[(0,2.28,3.265,.18,.035),(0,2.54,3.23,.18,.035),(0,2.81,3.22,.12,.025),(0,3.04,3.22,.065,.012)],dark,'jaw_lower',10,True)
    for s in (-1,1):
        # Sunken eye sockets with subtle lids/ridges; serious reptilian scales.
        D.sphere('Orbital cavity', (s*.363,2.39,3.60),(.095,.105,.075),dark,'head',12,6)
        D.sphere('Dragon reptilian luminous iris',(s*.426,2.414,3.606),(.052,.065,.041),eye,'head',12,7)
        D.sphere('Vertical black reptile pupil',(s*.468,2.419,3.607),(.010,.018,.029),dark,'head',8,5)
        D.loft('Armored angular brow ridge',[(s*.26,2.18,3.68,.085,.080),(s*.37,2.34,3.72,.095,.08),(s*.37,2.51,3.69,.069,.055),(s*.27,2.63,3.63,.04,.03)],horn,'head',10,True,.07)
        D.loft('Reptilian raised cheek plate',[(s*.24,2.09,3.35,.10,.09),(s*.38,2.29,3.40,.115,.08),(s*.37,2.53,3.36,.083,.06),(s*.29,2.70,3.31,.04,.03)],skin,'head',10,True,.07)
        D.sphere('Nasal slit',(s*.168,3.09,3.45),(.055,.088,.028),dark,'jaw_upper',10,5)
        if frost:
            D.horn('Sweepback layered crown horn',[(s*.29,2.17,3.69),(s*.42,1.95,3.90),(s*.50,1.57,4.09),(s*.53,1.22,4.24),(s*.52,.98,4.24)],[.145,.134,.102,.058,.008],horn,'head',10)
            D.horn('Cheek ridged backward horn',[(s*.36,2.14,3.48),(s*.49,1.94,3.57),(s*.60,1.72,3.60),(s*.66,1.56,3.65)],[.105,.083,.05,.006],crest,'head',8)
        elif ember:
            D.horn('Short heavy burnt volcanic swept horn',[(s*.30,2.16,3.68),(s*.43,2.01,3.85),(s*.52,1.74,3.92),(s*.60,1.62,3.86)],[.18,.145,.09,.008],horn,'head',10)
            D.horn('Jagged magma cheek horn',[(s*.37,2.14,3.48),(s*.51,1.94,3.58),(s*.59,1.72,3.51)],[.115,.08,.006],crest,'head',8)
            D.armor_spike('Magma temporal brow spur',(s*.29,2.33,3.76),(s*.34,-.30,.9),.23,.075,crest,'head',(0,-.2,0))
        else:
            D.horn('Massive obsidian crown hook',[(s*.31,2.17,3.69),(s*.54,1.91,3.97),(s*.67,1.47,4.25),(s*.72,.93,4.39),(s*.64,.49,4.30),(s*.54,.26,4.12)],[.19,.166,.129,.095,.05,.008],horn,'head',10)
            D.horn('Secondary branching obsidian horn',[(s*.43,1.98,3.88),(s*.72,1.65,4.01),(s*.89,1.30,4.03),(s*.98,1.04,3.94)],[.12,.104,.065,.008],crest,'head',8)
            D.horn('Jagged onyx cheek horn',[(s*.37,2.14,3.48),(s*.57,1.91,3.61),(s*.72,1.60,3.69),(s*.78,1.44,3.74)],[.12,.084,.047,.006],horn,'head',8)
        # Jagged rows of actual taper teeth; upper row attached to skull,
        # bottom row attached to the jaw hinge for attack animation.
        for i in range(7):
            y=2.47+i*.105;x=s*(.278-(i*.022));z=3.295+i*.003
            D.tooth('Upper ivory dagger tooth %d'%i,(x,y,z),(x*.96,y+.015,z-(.108 if i in [0,4] else .069)),.033 if i in [0,4] else .024,fang,'head')
            if i<6:D.tooth('Lower jaw interlocking tooth %d'%i,(x*.94,y+.052,3.205),(x*.96,y+.057,3.285+(.045 if i==2 else 0)),.023,fang,'jaw_lower')
        D.loft('Dark reptilian jaw seam',[(s*.292,2.22,3.31,.035,.04),(s*.295,2.50,3.295,.035,.035),(s*.231,2.85,3.285,.028,.025),(s*.16,3.15,3.28,.018,.02)],dark,'head',8,True,.02)
        # Prominent pair of longer fangs in front of the mouth.
        D.tooth('Major curved upper fang',(s*.177,3.073,3.31),(s*.16,3.11,3.115),.044,fang,'jaw_upper')
    # Swept crested spinal ridge, shorter armored scales along flank and tail.
    back=[(-1.07,2.12,.22,'tail1'),(-.78,2.34,.31,'base'),(-.42,2.43,.41,'base'),(-.04,2.48,.50,'base'),(.35,2.60,.51,'base'),
          (.74,2.68,.44,'base'),(1.04,2.66,.40,'neck1'),(1.23,2.91,.32,'neck1'),(1.47,3.13,.31,'neck2'),(1.67,3.38,.27,'neck2'),(1.90,3.56,.24,'head')]
    for i,(y,z,h,b) in enumerate(back):
        D.armor_spike('Central spinal crest %02d'%i,(0,y,z),(0,-.24,1),h*(1.26 if onyx else .82 if ember else 1),.12 if onyx else .105 if i<7 else .075,crest,b,(0,-.55,0))
        for s in (-1,1):
            if i in [1,2,3,4,5,7,9]:
                D.armor_spike('Paired small ridge plate %02d'%i,(s*.21,y,z-.065),(s*.45,-.22,.89),h*.62,.069,crest,b,(0,-.36,0))
    for i in range(5):
        p=Vector(tail_points[i]).lerp(Vector(tail_points[i+1]),.45)
        rr=rads[i];D.armor_spike('Tail ridge crystal %d'%i,tuple(p+Vector((0,0,rr*.85))),(0,-.30,1),.24*(1-i*.12),.065,crest,'tail%d'%(i+1),(0,-.5,0))
    # Hindquarters: muscular thigh, bent shin, true digitigrade foot and three
    # splayed grasping toes. Ember/Onyx also receive forelegs.
    for i,s in enumerate((-1,1)):
        side='L' if s>0 else 'R'
        hip=(s*.52,-.58,1.73);knee=(s*.82,-.16,.96);hock=(s*.78,-.77,.48);foot=(s*.76,-.77,.13)
        upper=D.bone('leg_back_upper.'+side,hip,knee,'base','hind_upper',s)
        lower=D.bone('leg_back_lower.'+side,knee,hock,upper,'hind_lower',s)
        fb=D.bone('leg_back_foot.'+side,hock,foot,lower,'hind_foot',s)
        D.loft('Massive reptile pelvis thigh',[(s*.47,-.56,1.76,.25,.26),(s*.64,-.45,1.54,.35,.30),(s*.79,-.28,1.19,.28,.23),(s*.83,-.16,1.00,.18,.18)],skin,upper,14,True,.045)
        D.limb('Powerful tapered dragon shin',knee,hock,.20,.12,skin,lower,12,True,irreg=.025)
        D.limb('Digitigrade ankle',hock,foot,.125,.112,skin,fb,12,True,irreg=.025)
        D.loft('Broad reptile foot and toe root',[(s*.76,-.89,.14,.16,.11),(s*.76,-.75,.13,.22,.10),(s*.76,-.59,.112,.24,.09)],skin,fb,12,True,.06)
        for j in range(3):
            x=s*.76+(j-1)*.145;a=(x,-.65,.10);b=(x+(j-1)*.04,-.37,.072);c=(x+(j-1)*.062,-.21,.048)
            D.horn('Splayed hind toe', [a,b,c],[.075,.056,.030],skin,fb,8)
            D.horn('Hooked black talon',[c,(c[0],c[1]+.13,.055),(c[0],c[1]+.205,.017)],[.052,.036,.003],horn,fb,7)
        # Knee/ankle scale armor plates.
        D.armor_spike('Hind knee crest',(s*.85,-.12,1.0),(s*.60,-.1,.8),.22,.095,crest,upper,(0,-.1,0))
        if not frost:
            a=(s*.52,.57,1.98);k=(s*.79,.87,1.08);l=(s*.78,.47,.44);f=(s*.78,.57,.13)
            up=D.bone('leg_front_upper.'+side,a,k,'base','front_upper',s)
            lo=D.bone('leg_front_lower.'+side,k,l,up,'front_lower',s)
            ft=D.bone('leg_front_foot.'+side,l,f,lo,'front_foot',s)
            D.limb('Muscular armored front foreleg',a,k,.28,.18,skin,up,12,True,irreg=.045)
            D.limb('Powerful foreleg shin',k,l,.18,.105,skin,lo,11,True,irreg=.045)
            D.limb('Foreleg ankle',l,f,.11,.10,skin,ft,9,True,irreg=.025)
            D.loft('Front reptile paw',[(s*.78,.42,.12,.14,.10),(s*.78,.62,.10,.20,.09),(s*.78,.80,.09,.20,.075)],skin,ft,11,True)
            for j in range(3):
                x=s*.78+(j-1)*.13;a=(x,.72,.09);b=(x+(j-1)*.03,.96,.06);c=(x+(j-1)*.04,1.10,.04)
                D.horn('Fore toe',[a,b,c],[.069,.048,.026],skin,ft,7)
                D.horn('Fore black talon',[c,(c[0],1.22,.052),(c[0],1.31,.013)],[.05,.032,.003],horn,ft,6)
    # Broad anatomical wings, forelimbs of Frost wyvern and back wings of
    # four-legged Ember/Onyx variants. Each wing has 7 actual bones.
    for s in (-1,1):
        side='L' if s>0 else 'R';S=(s*.59,.57,2.12);E=(s*1.44,.24,2.70);W=(s*2.48,.73,3.36)
        fingers=[(s*4.20,.62,3.68),(s*4.72,-.50,2.82),(s*4.12,-1.78,1.72),(s*2.82,-2.35,1.22)]
        trailing=(s*.57,-1.17,1.70)
        if ember:
            E=(s*1.48,.17,2.59);W=(s*2.43,.59,3.13)
            fingers=[(s*4.07,.50,3.43),(s*4.50,-.56,2.63),(s*3.93,-1.72,1.64),(s*2.67,-2.03,1.22)]
        elif onyx:
            E=(s*1.52,.18,2.76);W=(s*2.61,.71,3.42)
            fingers=[(s*4.40,.56,3.82),(s*4.92,-.49,2.91),(s*4.33,-2.05,1.72),(s*2.94,-2.58,1.19)]
        upper=D.bone('wing_upper.'+side,S,E,'base','wing_upper',s)
        lowername='leg_front_lower.'+side if frost else 'wing_lower.'+side
        lower=D.bone(lowername,E,W,upper,'wing_lower',s)
        handname='leg_front_foot.'+side if frost else 'wing_hand.'+side
        hand=D.bone(handname,W,(s*3.0,.76,3.00),lower,'wing_hand',s)
        D.limb('Main muscular wing upper arm',S,E,.145,.115,skin,upper,12,True,irreg=.04)
        D.limb('Long tapered wing forearm',E,W,.135,.094,skin,lower,12,True,irreg=.035)
        D.sphere('Articulated wrist joint',W,(.13,.13,.12),skin,hand,10,6)
        # Curved ray bones make actual span and serious bat anatomy.
        rays=[]
        for i,T in enumerate(fingers):
            bn=D.bone('wing_finger%d.%s'%(i+1,side),W,T,hand,'wing_finger',s)
            A=Vector(W);Z=Vector(T);q=A.lerp(Z,.32)+Vector((s*.04,.07,.075));r=A.lerp(Z,.69)+Vector((0,.06,.055))
            D.horn('Curved wing ray %d'%i,[W,tuple(q),tuple(r),T],[.105,.080,.053,.006],skin,bn,9)
            rays.append(bn)
        # Root/humerus inner membrane, elbow triangle, and three tensioned
        # finger fans. Foldable through arm and finger weights, smooth camber.
        flexible_panel(D,'Proximal wing membrane shoulder',E,S,W,wing,lower,upper,hand,.16,7,8,.05)
        flexible_panel(D,'Trailing wing sail root',W,E,trailing,wing,hand,lower,'base',.23,7,8,.11)
        for i in range(3):
            flexible_panel(D,'Main leathery wing sail %d'%i,W,fingers[i],fingers[i+1],wing,hand,rays[i],rays[i+1],.23+.03*i,7,9,.17+.035*i)
        flexible_panel(D,'Wing rear inner scalloped fabric',W,fingers[-1],trailing,wing,hand,rays[-1],'base',.17,7,8,.17)
        # Wrist claw thumb, and hooked wing finger tips. Subtle ice spurs at
        # wrist and forearm, without cartoon oversized sword-shaped horns.
        D.horn('Hooked free wrist claw',[W,(W[0]+s*.10,W[1]+.25,W[2]+.13),(W[0]+s*.12,W[1]+.42,W[2]+.04)],[.095,.070,.005],horn,hand,8)
        D.armor_spike('Short wrist bony spur',W,(s*.16,-.3,1),.26,.083,crest,hand,(0,-.15,0))
        for i,T in enumerate(fingers):
            end=Vector(T);origin=Vector(W).lerp(end,.91)
            D.horn('Curved small finger nail',[tuple(origin),tuple(end),tuple(end+Vector((s*.04,-.07,-.06)))],[.048,.034,.004],horn,rays[i],6)
    return D

def local_axis(pb,axis):
    return (pb.bone.matrix_local.to_3x3().inverted()@Vector(axis)).normalized()
def animate(D,rig):
    rig.animation_data_create();scene=bpy.context.scene;scene.render.fps=24
    specs=[('idle',52),('walk',44),('move',44),('run',32),('fly',32),('dragon_flying',32),('attack',48),('hit',24),('death',64)]
    for name,length in specs:
        act=bpy.data.actions.new(name);act.use_fake_user=True;rig.animation_data.action=act
        times=[1,1+(length-1)//4,1+(length-1)//2,1+3*(length-1)//4,length]
        for n in times:
            t=(n-1)/(length-1);wave=sin(t*tau);env=sin(t*pi)
            for b,meta in D.bones.items():
                pb=rig.pose.bones[b];pb.rotation_mode='QUATERNION';pb.rotation_quaternion=Quaternion();pb.location=(0,0,0);pb.scale=(1,1,1);role=meta[3];s=meta[4]
                def q(axis,a):
                    pb.rotation_quaternion=Quaternion(local_axis(pb,axis),a)
                if name in ('fly','dragon_flying'):
                    if role=='wing_upper':q((0,1,0),s*(.60*wave-.10))
                    elif role=='wing_lower':q((0,1,0),s*(.33*wave+.10))
                    elif role=='wing_hand':q((0,1,0),s*(.15*wave))
                    elif role=='wing_finger':q((0,1,0),s*.09*wave)
                    elif role.endswith('_upper'):q((1,0,0),-.50+.07*wave)
                    elif role.endswith('_lower'):q((1,0,0),.65-.07*wave)
                    elif role.endswith('_foot'):q((1,0,0),.40+.08*wave)
                    elif role in ('neck1','neck2','head'):q((1,0,0),.06*wave)
                    elif role=='tail':q((0,0,1),.10*wave*s)
                    if b=='root':pb.location=local_axis(pb,(0,0,1))*(.11*wave)
                elif name=='idle':
                    if role in ('body','neck1','neck2','head'):q((1,0,0),.025*wave)
                    if role=='tail':q((0,0,1),.045*wave*s)
                    if role in ('wing_upper','wing_lower','wing_hand'):q((0,1,0),s*.055*wave)
                elif name in ('walk','move','run'):
                    amp=.39 if name=='run' else .23
                    if role in ('hind_upper','front_upper'):q((1,0,0),amp*wave*s*(1 if role=='hind_upper' else -1))
                    if role in ('hind_lower','front_lower'):q((1,0,0),-amp*.65*wave*s*(1 if role=='hind_lower' else -1))
                    if role in ('hind_foot','front_foot'):q((1,0,0),amp*.35*wave*s)
                    if role in ('neck1','neck2','head'):q((1,0,0),.045*wave)
                    if role=='tail':q((0,0,1),.095*wave*s)
                    if role in ('wing_upper','wing_lower','wing_hand'):q((0,1,0),s*.035*wave)
                    if b=='root':pb.location=local_axis(pb,(0,0,1))*(.04*(1-cos(t*tau)))
                elif name=='attack':
                    if role=='jaw':q((1,0,0),-.62*env)
                    if role in ('neck1','neck2','head'):q((1,0,0),-.20*env+.10*wave)
                    if role=='wing_upper':q((0,1,0),s*.30*env)
                    if role=='wing_lower':q((0,1,0),s*.20*env)
                    if role=='tail':q((0,0,1),.21*env*s)
                elif name=='hit':
                    if role in ('neck1','neck2','head'):q((1,0,0),.20*env)
                    if role=='jaw':q((1,0,0),-.18*env)
                    if role.startswith('wing'):q((0,1,0),s*.16*env)
                elif name=='death':
                    f=t*t*(3-2*t)
                    if b=='root':q((0,1,0),1.25*f);pb.location=local_axis(pb,(0,0,1))*(-.65*f)
                    if role.startswith('wing'):q((0,1,0),-.30*f*s)
                    if role in ('neck1','neck2','head'):q((1,0,0),-.35*f)
                    if role=='tail':q((0,0,1),.18*f*s)
                    if role=='jaw':q((1,0,0),-.20*f)
                for prop in ('location','rotation_quaternion','scale'):pb.keyframe_insert(prop,frame=n,group=b)
        rig.animation_data.action=None;trk=rig.animation_data.nla_tracks.new();trk.name=name;st=trk.strips.new(name,1,act);st.name=name;trk.mute=True
    scene.frame_set(1)
    for pb in rig.pose.bones:pb.location=(0,0,0);pb.rotation_quaternion=Quaternion();pb.scale=(1,1,1)
    bpy.context.view_layer.update()
    return [x[0] for x in specs]

def variant_anatomy(D):
    if D.kind=='frost':return
    # Global body/pelvis/head/neck/wing proportions authored coherently in
    # anatomy space. Transform every mesh vertex and matching bone endpoint,
    # preserving each skin seam and actual jaw/foot socket placement.
    def warp(v):
        x,y,z=v;w=math.exp(-((y-.03)/1.35)**2)
        if D.kind=='ember':
            xx=x*(1.045+.11*w if abs(x)<1.2 else 1.025)
            yy=y if -1.15<=y<=1.35 else (-1.15+(y+1.15)*.87 if y< -1.15 else 1.35+(y-1.35)*.91)
            zz=z if z<1.65 else 1.65+(z-1.65)*.94
        else:
            xx=x*(1.19+.10*w if abs(x)<1.2 else 1.20)
            yy=y*1.16 if y<0 else y*1.12
            zz=z*1.12
        return Vector((xx,yy,zz))
    from mathutils import Matrix
    bpy.context.view_layer.update()
    for o in D.parts:
        world=o.matrix_world.copy()
        for v in o.data.vertices:v.co=warp(world@v.co)
        o.matrix_world=Matrix.Identity(4)
    for n,(a,b,parent,role,s) in list(D.bones.items()):
        D.bones[n]=(tuple(warp(a)),tuple(warp(b)),parent,role,s)
    D.height*=1.12 if D.kind=='onyx' else .95
    D.radius*=1.24 if D.kind=='onyx' else 1.05

def finish(D):
    variant_anatomy(D)
    ar=bpy.data.armatures.new(D.slug+' anatomical dragon rig');rig=bpy.data.objects.new('DragonArmature',ar);bpy.context.collection.objects.link(rig)
    bpy.ops.object.select_all(action='DESELECT');rig.select_set(True);bpy.context.view_layer.objects.active=rig;bpy.ops.object.mode_set(mode='EDIT')
    for n,(a,b,parent,role,s) in D.bones.items():
        eb=ar.edit_bones.new(n);eb.head=a;eb.tail=b
        if parent:eb.parent=ar.edit_bones[parent]
    bpy.ops.object.mode_set(mode='OBJECT')
    for o in D.parts:
        o.parent=rig
        if o.name in D.soft:
            weights=D.soft[o.name];groups={}
            for idx,ws in weights.items():
                total=sum(ws.values())
                for n,value in ws.items():
                    if n not in groups:groups[n]=o.vertex_groups.new(name=n)
                    if value>0:groups[n].add([idx],value/total,'REPLACE')
        else:
            vg=o.vertex_groups.new(name=D.groups[o.name]);vg.add(range(len(o.data.vertices)),1,'REPLACE')
        mod=o.modifiers.new('Anatomical skeletal skin','ARMATURE');mod.object=rig
    bpy.context.view_layer.update()
    minz=min((o.matrix_world@v.co).z for o in D.parts for v in o.data.vertices);rig.location.z=-minz;bpy.context.view_layer.update()
    clips=animate(D,rig)
    # Consolidate rigid parts by material and bone, keeping continuous
    # soft-skinned body/tail/wing sails separate. Fewer mobile draw calls.
    final=[];groups={}
    for o in D.parts:
        if o.name in D.soft:final.append(o);continue
        key=(D.groups[o.name],o.data.materials[0].name);groups.setdefault(key,[]).append(o)
    for k,obs in groups.items():
        if len(obs)==1:final+=obs;continue
        bpy.ops.object.select_all(action='DESELECT')
        for o in obs:o.select_set(True)
        bpy.context.view_layer.objects.active=obs[0];bpy.ops.object.join();final.append(bpy.context.object)
    bpy.context.view_layer.update()
    tris=0
    for o in final:o.data.calc_loop_triangles();tris+=len(o.data.loop_triangles)
    bpy.ops.object.select_all(action='DESELECT');rig.select_set(True)
    for o in final:o.select_set(True)
    bpy.context.view_layer.objects.active=rig
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(HERE,D.slug+'.blend'))
    bpy.ops.export_scene.gltf(filepath=os.path.join(ROOT,'assets','actors',D.slug+'.glb'),export_format='GLB',use_selection=True,export_yup=True,export_skins=True,export_animations=True,export_animation_mode='NLA_TRACKS',export_force_sampling=True,export_frame_range=False,export_materials='EXPORT',export_apply=True)
    print('DRAGON_METRICS',D.slug,'triangles',tris,'bones',len(ar.bones),'clips',','.join(clips),'restGroundAdjust',-minz,flush=True)
    return {'model':D.slug,'triangles':tris,'bones':list(D.bones),'actions':clips,'ground_origin_adjustment':-minz}

if __name__=='__main__':
    args=sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else ['frost']
    out=[]
    for k in args:P.clear();D=build_dragon(k);out.append(finish(D))
    with open(os.path.join(QA,'dragon_metrics_'+args[0]+'.json'),'w') as f:json.dump(out,f,indent=2)
