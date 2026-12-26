"""V50 original eroded lunar demon sculpts, procedural geometry and textures.

Rebuild with: blender -b -t 2 --python art/retro_celestials_v50.py
All source geometry/texture fields are original; no video pixels are embedded.
"""
from pathlib import Path
src=Path(__file__).with_name("cosmic_blender.py")
exec(compile(src.read_text().split("\npalette()\nimport sys")[0],str(src),"exec"))
palette()
N=384
xg,yg=np.meshgrid(np.linspace(0,1,N,endpoint=False),np.linspace(0,1,N,endpoint=False))
def gem_material(name,base,kind="galaxy",seed=2,emit=.4,rough=.37,metal=.25):
    rng=np.random.default_rng(seed)
    f=fbm(seed); veins=cracks(seed+12,9); n=noise(42,seed+4); grain=noise(170,seed+19)
    base=np.array(base)
    if kind=="galaxy":
        val=.22+f*.60+n*.35+grain*.21
        rgb=base[None,None,:]*val[...,None]+np.maximum(f-.47,0)[...,None]*np.array([.52,.24,1.5])
        # starbursts etched into the crystalline dark-blue skin.
        rgb+=veins[...,None]*np.array([.045,.045,.145])
        for _ in range(95):
            cx,cy=rng.random(2);r=rng.uniform(.0012,.0060)
            dx=np.minimum(abs(xg-cx),1-abs(xg-cx));dy=np.minimum(abs(yg-cy),1-abs(yg-cy))
            st=np.exp(-((dx/r)**2+(dy/r)**2))
            if r>.0035:st+=.65*(np.exp(-((dx/(r*3))**2+(dy/(r*.23))**2))+np.exp(-((dx/(r*.23))**2+(dy/(r*3))**2)))
            rgb+=st[...,None]*np.array([1.,1.,1.])
    elif kind=="silver":
        fac=np.abs(np.sin(xg*149+yg*155+n*15))*np.abs(np.sin(yg*177-xg*89+grain*4))
        rgb=base[None,None,:]*(.25+.9*f+.36*grain+.33*fac+.25*veins)[...,None]
        rgb+=np.maximum(0,fac-.78)[...,None]*np.array([.48,.54,.70])*4
        for _ in range(45):
            cx,cy=rng.random(2);r=rng.uniform(.011,.048);dx=np.minimum(abs(xg-cx),1-abs(xg-cx));dy=np.minimum(abs(yg-cy),1-abs(yg-cy));dd=np.sqrt(dx*dx+dy*dy)/r
            rgb+=(np.exp(-((dd-1)/.17)**2)*.18-np.exp(-(dd/.7)**2)*.23)[...,None]
    elif kind=="lava":
        vein=cracks(seed,12);v2=cracks(seed+91,18)
        heat=np.maximum(vein, .70*v2)*(.55+.75*f)
        rgb=base[None,None,:]*(.20+.70*f+.25*n)[...,None]+heat[...,None]*np.array([1.4,.40,.014])
        rgb+=np.maximum(heat-.53,0)[...,None]*np.array([.30,.7,.08])*2.
    elif kind=="teeth":
        val=.25+f*.35+grain*.27+n*.14+veins*.24
        rgb=base[None,None,:]*val[...,None]+np.maximum(0,grain-.63)[...,None]*1.15
        for _ in range(160):
            cx,cy=rng.random(2);r=rng.uniform(.001,.006);dx=np.minimum(abs(xg-cx),1-abs(xg-cx));dy=np.minimum(abs(yg-cy),1-abs(yg-cy))
            rgb+=np.exp(-((dx/r)**2+(dy/r)**2))[...,None]*np.array([1.3,1.3,1.3])
    else:
        rgb=base[None,None,:]*(.40+.85*f+.23*grain-.22*veins)[...,None]
    if name in ["V10_Deep_Cobalt_Galaxy","V10_Ice_Crystal_Silver","V10_Lunar_Ancient_Malachite","V10_Black_Sapphire"]:
        phi=yg*pi;th=xg*2*pi
        xx=np.sin(phi)*np.cos(th);yy=np.sin(phi)*np.sin(th);zz=np.cos(phi)
        def G(cx,cz,wx,wz):return np.exp(-((xx-cx)/wx)**2-((zz-cz)/wz)**2)
        front=np.clip(-yy*3,0,1)
        crease=(.45*(G(-.32,.17,.30,.14)+G(.32,.17,.30,.14))
            +.4*(G(-.14,-.18,.07,.055)+G(.14,-.18,.07,.055))
            +.24*(G(-.40,-.31,.18,.26)+G(.40,-.31,.18,.26))
            +.18*G(0,-.37,.52,.09))
        high=.25*(G(-.39,.34,.27,.074)+G(.39,.34,.27,.074))+.33*G(0,-.055,.13,.26)+.15*(G(-.48,-.02,.24,.17)+G(.48,-.02,.24,.17))
        rgb=rgb*(1+front*(high-crease))[...,None]
    mat=bpy.data.materials.new(name);mat.use_nodes=True
    nt=mat.node_tree;bs=nt.nodes.get("Principled BSDF")
    im=teximg(name+"_albedo",rgb)
    tx=nt.nodes.new("ShaderNodeTexImage");tx.image=im;nt.links.new(tx.outputs["Color"],bs.inputs["Base Color"])
    bs.inputs["Metallic"].default_value=metal;bs.inputs["Roughness"].default_value=rough
    if emit:
        nt.links.new(tx.outputs["Color"],bs.inputs["Emission Color"]);bs.inputs["Emission Strength"].default_value=emit
    height=rgb.mean(axis=2);dy,dx=np.gradient(height)
    normal=np.stack([-dx*3.0,-dy*3.0,np.ones_like(dx)],-1);normal/=np.maximum(.00001,np.linalg.norm(normal,axis=2,keepdims=True))
    ni=teximg(name+"_normal",.5+.5*normal);ni.colorspace_settings.name='Non-Color'
    nt2=nt.nodes.new("ShaderNodeTexImage");nt2.image=ni;nm=nt.nodes.new("ShaderNodeNormalMap");nm.inputs["Strength"].default_value=.45
    nt.links.new(nt2.outputs["Color"],nm.inputs["Color"]);nt.links.new(nm.outputs["Normal"],bs.inputs["Normal"])
    return mat
blue=gem_material("V10_Deep_Cobalt_Galaxy",(.06,.12,.78),"galaxy",228,.31,.44,.43)
silver=gem_material("V10_Ice_Crystal_Silver",(.52,.64,.83),"silver",289,.15,.32,.62)
green=gem_material("V10_Lunar_Ancient_Malachite",(.16,.29,.24),"skin",290,.08,.57,.16)
obsidian=gem_material("V10_Black_Sapphire",(.061,.053,.31),"galaxy",291,.21,.43,.45)
ruby=gem_material("V10_Bloodstone_Ruby",(.27,.033,.045),"silver",294,.27,.31,.47)
lava=gem_material("V10_Lava_Corona",(.42,.035,.012),"lava",200,1.8,.43,.18)
teethmat=gem_material("V10_Cut_Diamond_Facets",(.82,.91,1),"teeth",300,.10,.37,.45)
lip=gem_material("V10_Deep_Aubergine_Lips",(.14,.043,.08),"skin",310,.018,.72,.05)
dark=solid("V10_Mouth_And_Pupil.Opacity",(.004,.001,.009))
rimdark=solid("V10_Orbital_Shadow",(.013,.008,.042))
gemgold=solid("V10_Gold_Setting",(.51,.26,.043),.25)
toothshine=[solid("V10_Gem_Facet_%s"%i,c,e) for i,c,e in [(1,(.30,.43,.68),.24),(2,(.57,.80,.98),.48),(3,(.97,.95,1),.9),(4,(.69,.78,.96),.52)]]
_iris_cache={}
def slit_material(iris):
    # Sinuous pigment rays, thick black outer lash, and one dark slit
    # are baked together; no separate coplanar pupil polygons to flicker.
    nm=iris.name
    if nm in _iris_cache:return _iris_cache[nm]
    color=(1.,.36,.035) if "Aurum" in nm else (.72,.24,1.) if "Astral" in nm else (1.,.065,.018) if "Ember" in nm else (.07,.65,1.)
    xx=(xg-.50)*2;zz=(yg-.50)*2;rr=np.sqrt(xx*xx+zz*zz);ang=np.arctan2(zz,xx)
    streak=.41+.18*np.sin(ang*35+rr*48+noise(19,23)*2)+.12*np.sin(ang*69+rr*63)
    fac=np.clip(streak,.13,1)
    irisrgb=np.array(color)[None,None,:]*fac[...,None]
    irisrgb+=np.exp(-((rr-.62)/.24)**2)[...,None]*np.array(color)[None,None,:]*.26
    # Thin feline pupil, softly bevelled edge, integrated highlight.
    pupil=(abs(xx)/.105)**2+(abs(zz)/.93)**5
    mask=np.clip((pupil-.92)*2.5,0,1)
    outer=np.clip((1-np.abs(zz))/.10,0,1)*np.clip((1-np.abs(xx))/.08,0,1)
    irisrgb=irisrgb*(mask*outer)[...,None]+(1-mask[...,None])*np.array([.003,.001,.008])
    glare=np.exp(-((xx+.28)/.095)**2-((zz-.32)/.15)**2)
    irisrgb+=glare[...,None]*np.array([.23,.27,.32])
    m=bpy.data.materials.new("V10_Slit_"+nm);m.use_nodes=True
    nt=m.node_tree;bs=nt.nodes.get("Principled BSDF");tx=nt.nodes.new("ShaderNodeTexImage")
    tx.image=teximg(m.name+"_albedo",irisrgb);nt.links.new(tx.outputs["Color"],bs.inputs["Base Color"])
    nt.links.new(tx.outputs["Color"],bs.inputs["Emission Color"])
    bs.inputs["Emission Strength"].default_value=.40;bs.inputs["Roughness"].default_value=.31
    _iris_cache[nm]=m;return m
def eye_v10(name,root,cx,cy,cz,sx,sz,iris,skin,tilt=0,depth=None):
    # Narrow almond lens with black oblique pupil; no cartoon white eyeball.
    eye0=empty(name,(cx,cy,cz));eye0.parent=root
    v=[];uv=[];fa=[];n=32
    for i in range(n+1):
        u=-1+2*i/n
        w=max(0.,1-u*u)**.62
        for j in range(7):
            sign=-1+j/3
            X=u*sx;Z=sign*sz*w+tilt*u
            yy=(depth(cx+X,cz+Z)-cy-.095*sx) if depth else -.055*sx*(1-u*u)
            v.append((X,yy,Z))
            uv.append(((u+1)*.5,j/6))
    for i in range(n):
        for j in range(6):
            a=i*7+j;fa.append((a,a+7,a+8,a+1))
    mesh(name+"_Iris",v,fa,slit_material(iris),uv,parent=eye0)
    # A razor-thin lenticular vertical slit projects just forward of the lens.
    for top in [True,False]:
        ps=[];rs=[]
        for i in range(n+1):
            u=-1+2*i/n;w=max(0.,1-u*u)**.62
            X=cx+u*sx;Z=cz+(1 if top else -1)*sz*w+tilt*u
            yy=(depth(X,Z)-.110*sx) if depth else cy-.047*sx*(1-u*u)
            ps.append((X,yy,Z))
            rs.append(.009*sx+(.075 if top else .045)*sx*w)
        tube(name+("_UpperLid" if top else "_LowerLid"),root,ps,rs,skin,9,.09)
    return eye0
def relief(x,z,style):
    # Eroded skull anatomy: restrained bridge, deep sockets, irregular age scars.
    # Retains the celestial silhouette rather than an exaggerated human nose.
    g=0.46*lunar_relief(x,z,True)
    for side in [-1,1]:
        cx=side*.32; brow=.30+.26*(abs(x)-.32)
        g+=.115*gauss(x,z,cx,brow,.29,.072)
        g-=.095*gauss(x,z,cx,.19,.20,.10)
        g+=.078*gauss(x,z,side*.48,-.045,.20,.15)
        g-=.082*gauss(x,z,side*.46,-.24,.13,.18)
        g-=.068*gauss(x,z,side*.105,-.19,.052,.060)
        g+=.027*sin(x*48+z*24+side*.7)*gauss(x,z,side*.44,-.12,.22,.35)
    g+=.072*gauss(x,z,0,.04,.105,.22)
    g+=.070*gauss(x,z,0,-.11,.13,.10)
    g-=.036*gauss(x,z,0,-.24,.087,.05)
    # Ringed impact scars and asymmetry blend with natural lunar regolith.
    for cx,cz,rad,deep in [(-.68,.46,.108,.037),(.70,.50,.15,.048),(-.72,-.29,.09,.032),(.74,-.12,.112,.038),(-.46,-.67,.12,.037),(.32,.76,.085,.025),(.56,-.57,.10,.034)]:
        d=sqrt(((x-cx)/rad)**2+((z-cz)/rad)**2)
        g-=deep*exp(-(d/.72)**2);g+=deep*.36*exp(-((d-1)/.22)**2)
    if style=="shadow":g+=.029*sin(z*49+x*18)*gauss(x,z,.48,.31,.21,.44)
    elif style=="split":g+=.018*sin(x*56-z*43)*gauss(x,z,-.25,.56,.35,.20)
    return g
def body_depth(x,z,r,style):
    xx=x/r;zz=z/r;yy=-sqrt(max(.014,1-xx*xx-zz*zz))
    return r*(yy-relief(xx,zz,style)*min(1.,-yy*2))
def body(root,r,materials,style):
    verts=[];uv=[];faces=[];segments=112;rings=80
    for i in range(rings+1):
        phi=pi*i/rings
        for j in range(segments+1):
            th=2*pi*j/segments;x=sin(phi)*cos(th);y=sin(phi)*sin(th);z=cos(phi)
            jitter=.005*sin(th*19+phi*5)*sin(phi*23-th*9)+.006*sin(th*39+phi*27)
            yy=y-min(1.,-y*2)*relief(x,z,style) if y<0 else y
            verts.append((r*x*(1+jitter),r*(yy+y*jitter),r*z*(1+jitter)));uv.append((j/segments,i/rings))
    for i in range(rings):
        for j in range(segments):
            a=i*(segments+1)+j;b=a+segments+1;faces.append((a,b,b+1,a+1))
    ob=mesh("V10_Anatomical_Visage",verts,faces,materials,uv,parent=root)
    if isinstance(materials,list):
        for f in ob.data.polygons:
            xx=sum(ob.data.vertices[idx].co.x for idx in f.vertices)/len(f.vertices)/r
            zz=sum(ob.data.vertices[idx].co.z for idx in f.vertices)/len(f.vertices)/r
            f.material_index=0 if xx<.015*sin(zz*17)+.035*sin(zz*4) else 1
def gem_tooth(name,p,loc,w,h,d,diamond=False):
    # Gold backing and physically faceted cut gemstone; rectangular brilliant
    # teeth rather than tapered spikes. Facets show contrasting reflection.
    x,y,z=loc
    shape=[(0,-1),(1,0),(0,1),(-1,0)] if diamond else [(-.75,-1),(.75,-1),(1,-.63),(1,.63),(.75,1),(-.75,1),(-1,.63),(-1,-.63)]
    n=len(shape);v=[];uv=[]
    for f,yy in [(1,0),(.91,-d*.40),(.50,-d)]:
        for X,Z in shape:v.append((x+X*w*f,y+yy,z+Z*h*f));uv.append(((X+1)*.5,(Z+1)*.5))
    v.append((x,y-d*1.12,z));uv.append((.5,.5));f=[]
    for j in range(n):
        k=(j+1)%n;f.extend([(j,k,k+n,j+n),(j+n,k+n,k+2*n,j+2*n),(j+2*n,k+2*n,n*3)])
    ob=mesh(name,v,f,[gemgold,teethmat,*toothshine],uv,parent=p,smooth=False)
    for i,poly in enumerate(ob.data.polygons):
        poly.material_index=0 if i%3==0 else (1+((i//3*5+i%3)%5))
    return ob
def mouth(root,r,style,diamond=False):
    mp=empty("MouthPivot",(0,0,-.37*r));mp.parent=root
    width=.46 if style=="split" else .42 if style=="shadow" else .40
    shape=.075 if style=="split" else .035
    opening=.118 if style=="split" else .107 if style=="shadow" else .095
    verts=[];uv=[];faces=[];n=52
    def sample(q):
        x=q*width*r;z=(-.37+shape*q*q)*r
        h=opening*r*max(0,1-q*q)**.58*(1+.07*sin(q*17)+.045*cos(q*29))
        return x,z,h
    for i in range(n+1):
        q=-1+2*i/n;x,z,h=sample(q)
        for at in [z-h,z+h]:verts.append((x,body_depth(x,at,r,style)-.036*r,at+.37*r))
        uv.extend([(i/n,0),(i/n,1)])
    for i in range(n):faces.append((2*i,2*i+2,2*i+3,2*i+1))
    mesh("V10_Deep_Mouth",verts,faces,dark,uv,parent=mp)
    for top in [True,False]:
        ps=[];rs=[]
        for i in range(n+1):
            q=-1+2*i/n;x,z,h=sample(q);z+=h*(1 if top else -1)
            ps.append((x,body_depth(x,z,r,style)-.022*r,z+.37*r))
            rs.append((.006+(.019 if not top else .014)*(1-q*q))*r)
        tube("V10_Mouth_Lip",mp,ps,rs,lip,12,.12)
    # Individually chipped crystal/bone fangs, uneven lengths and leaning tips.
    # Batched by shared material on export, preserving existing mouth pivot.
    count=11 if style=="split" else 9
    rng=random.Random(518 if style=="split" else 731)
    for row in [1,-1]:
        for i in range(count):
            if row==-1 and i in [1, count-2]:continue
            q=-.86+1.72*i/(count-1)+rng.uniform(-.016,.016);x,z,h=sample(q)
            if h<.01:continue
            basez=z+row*h*.88; height=h*(rng.uniform(.54,.91) if row==1 else rng.uniform(.39,.67))
            if i in [1,count-2] and row==1:height=h*1.23
            tipz=basez-row*height; fang_width=r*rng.uniform(.027,.038)
            y=body_depth(x,basez,r,style)-.053*r
            lean=r*rng.uniform(-.015,.015)
            ob=tube("V50_Chipped_Brilliant_Tooth",mp,[(x,y,basez+.37*r),(x+lean*.35,y-.025*r,basez-row*height*.44+.37*r),(x+lean,y-.042*r,tipz+.37*r)],[fang_width,fang_width*.70,fang_width*.12],teethmat,7,.17)
def full(kind):
    reset();r=2.05;root=empty("RetroCelestialRoot")
    style="elder" if kind=="moon" else "shadow" if kind=="moon_black" else "split"
    material=green if kind=="moon" else obsidian if kind=="moon_black" else [blue,silver]
    body(root,r,material,style)
    for i,s in enumerate([-1,1]):
        x=s*.32*r;z=.19*r;y=body_depth(x,z,r,style)-.009*r
        skin=material[i] if isinstance(material,list) else material
        iris=(irisGold if i==0 else irisBlue) if kind=="moon_laughing" else (irisRed if kind=="moon_black" else textured("V10_Lunar_Astral_Iris",(.78,.40,.98),33,"iris",2.3))
        eye_v10("EyeLeft" if i==0 else "EyeRight",root,x,y,z,.217*r,.084*r,iris,skin,s*.034*r,lambda x,z:body_depth(x,z,r,style))
    mouth(root,r,style,diamond=kind=="moon_black")
    if kind!="moon":
        crown=empty("Eclipse_Corona");crown.parent=root
        for i in range(15 if kind=="moon_laughing" else 20):
            angle=pi*.40+i*pi*1.20/14 if kind=="moon_laughing" else TAU*i/20
            length=r*(.26+.25*sin(i*1.71)**2)
            flame_ray(crown,"V10_Lava_Corona_Ray_%02d"%i,angle,r,length,lava,i*.57)
    save(kind)
def crescent_v10():
    reset();r=2.15;root=empty("RetroCrescentRoot")
    mats=[blue,silver];n=110;k=56;v=[];f=[];uv=[]
    def cross(t):
        w=1.10*r*max(.001,cos(t/1.54))**.78
        cx=-r*cos(t)+.40*r*sin(t)**2+w*.5;thick=.43*r*max(.001,cos(t/1.54))**.76
        return w,cx,thick
    def face_relief(x,z):
        gx=x/r;gz=z/r
        return (.24*gauss(gx,gz,-.37,.06,.12,.24)+.13*gauss(gx,gz,-.31,-.03,.12,.10)+.17*gauss(gx,gz,-.59,.35,.27,.065)+.10*gauss(gx,gz,-.25,.30,.20,.06)-.10*gauss(gx,gz,-.58,.18,.25,.12)+.13*gauss(gx,gz,-.58,-.12,.21,.17)-.07*gauss(gx,gz,-.45,-.31,.28,.09)+.08*gauss(gx,gz,-.44,-.54,.24,.15))
    def depth(x,z):
        t=math.asin(max(-.998,min(.998,z/r)));w,cx,th=cross(t)
        vv=(x-cx)/(w*.5);s=sqrt(max(.006,1-vv*vv))
        return -th*s-r*face_relief(x,z)*s
    for i in range(n+1):
        t=(2*i/n-1)*1.53;w,cx,th=cross(t);z=r*sin(t)
        for j in range(k+1):
            a=2*pi*j/k;x=cx+w*.5*cos(a);y=th*sin(a)
            if y<0:y=depth(x,z)
            y+=.013*r*sin(t*29+4*a)*sin(a*7)
            v.append((x,y,z));uv.append((j/k,i/n))
    for i in range(n):
        for j in range(k):
            a=i*(k+1)+j;b=a+k+1;f.append((a,a+1,b+1,b))
    ob=mesh("V10_Thick_Crescent",v,f,mats,uv,parent=root)
    for face in ob.data.polygons:face.material_index=1 if cos(2*pi*(face.index%k+.5)/k)<-.91 else 0
    for i,x in enumerate([-.62*r,-.27*r]):
        z=.20*r;y=depth(x,z)-.032*r
        eye_v10("EyeLeft" if i==0 else "EyeRight",root,x,y,z,.146*r,.070*r,irisGold,blue,(-.024 if i==0 else .024)*r,depth)
    mp=empty("MouthPivot",(-.47*r,0,-.31*r));mp.parent=root
    verts=[];uv=[];faces=[];n=36
    def sample(q):
        x=(-.47+q*.34)*r;z=(-.35+.06*q*q)*r;h=.092*r*max(0.,1-q*q)**.65
        return x,z,h
    for i in range(n+1):
        q=-1+2*i/n;x,z,h=sample(q)
        for at in [z-h,z+h]:verts.append((x+.47*r,depth(x,at)-.035*r,at+.31*r))
        uv.extend([(i/n,0),(i/n,1)])
    for i in range(n):faces.append((2*i,2*i+2,2*i+3,2*i+1))
    mesh("V10_Crescent_Maw",verts,faces,dark,uv,parent=mp)
    for top in [1,-1]:
        ps=[];rs=[]
        for i in range(n+1):
            q=-1+2*i/n;x,z,h=sample(q);z+=top*h
            ps.append((x+.47*r,depth(x,z)-.022*r,z+.31*r));rs.append((.006+.013*(1-q*q))*r)
        tube("V10_Crescent_Carved_Lip",mp,ps,rs,lip,9,.10)
        rng=random.Random(325 if top==1 else 390)
        for i in range(8):
            if top==-1 and i==1:continue
            q=-.84+1.68*i/7+rng.uniform(-.014,.014);x,z,h=sample(q)
            zbase=z+top*h*.85;hfang=h*rng.uniform(.58,.86)
            if top==1 and i in [1,6]:hfang=h*1.08
            ztip=zbase-top*hfang
            xtip=x+r*rng.uniform(-.009,.009)
            ybase=depth(x,zbase)-.061*r
            ymid=min(ybase-.012*r,depth(x,zbase-top*hfang*.48)-.067*r)
            ytip=min(ymid-.008*r,depth(xtip,ztip)-.071*r)
            w=r*rng.uniform(.024,.032)
            tube("V50_Crescent_Brilliant_Tooth",mp,[(x+.47*r,ybase,zbase+.31*r),(.5*(x+xtip)+.47*r,ymid,zbase-top*hfang*.48+.31*r),(xtip+.47*r,ytip,ztip+.31*r)],[w,w*.72,w*.12],teethmat,7,.17)
    save("moon_crescent")
# Each set of jewel teeth is batched into a single 3D mesh with shared
# material slots. Independent mouth pivot remains animated.
_original_save=save
def save(name):
    objs=[o for o in bpy.context.scene.objects if "Brilliant_Tooth" in o.name]
    if len(objs)>1:
        bpy.ops.object.select_all(action="DESELECT")
        for o in objs:o.select_set(True)
        bpy.context.view_layer.objects.active=objs[0]
        bpy.ops.object.join()
        bpy.context.view_layer.objects.active.name="V10_Batched_Gemstone_Teeth"
    _original_save(name)
TAU=2*pi
# Keep base eclipse sun and intro timings unchanged.
import sys
requested=sys.argv[sys.argv.index("--")+1:] if "--" in sys.argv else ["moon_laughing","moon_black","moon_crescent"]
for name in requested:
    if name=="moon_crescent":crescent_v10()
    elif name in ["moon_laughing","moon_black"]:full(name)
