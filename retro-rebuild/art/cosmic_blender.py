"""Original celestial and living landscape art built for Eclipse of Ash.
Run with: blender -b -t 2 --python art/cosmic_blender.py
Blender +Z up; front -Y, exported Godot +Z front.
All texture fields and sculpted meshes generated locally; CC0 original source.
"""
import bpy, math, random, os
from mathutils import Vector
import numpy as np
from math import sin,cos,pi,sqrt,exp
ROOT=os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT=os.path.join(ROOT,"assets","cosmic")
os.makedirs(OUT,exist_ok=True)
M={}
N=256
RNG=np.random.default_rng(72)
xg,yg=np.meshgrid(np.linspace(0,1,N,endpoint=False),np.linspace(0,1,N,endpoint=False))
def noise(k,seed=3):
    # tileable multi-frequency interpolated random lattice
    rng=np.random.default_rng(seed)
    a=rng.random((k,k)); X=xg*k; Y=yg*k
    ix=np.floor(X).astype(int); iy=np.floor(Y).astype(int)
    fx=X-ix; fy=Y-iy
    fx=fx*fx*(3-2*fx); fy=fy*fy*(3-2*fy)
    return (a[iy%k,ix%k]*(1-fx)*(1-fy)+a[iy%k,(ix+1)%k]*fx*(1-fy)+a[(iy+1)%k,ix%k]*(1-fx)*fy+a[(iy+1)%k,(ix+1)%k]*fx*fy)
def fbm(seed=13):
    return sum(w*noise(k,seed+k) for k,w in [(4,.32),(11,.28),(25,.19),(52,.13),(108,.08)])
def cracks(seed=20,k=10):
    rng=np.random.default_rng(seed); d0=np.ones((N,N))*5; d1=d0.copy()
    for sy in range(k):
        for sx in range(k):
            px=(sx+rng.uniform(.2,.8))/k; py=(sy+rng.uniform(.2,.8))/k
            dx=np.minimum(abs(xg-px),1-abs(xg-px)); dy=np.minimum(abs(yg-py),1-abs(yg-py))
            d=dx*dx+dy*dy
            new=np.minimum(d0,d)
            d1=np.where(d<d0,d0,np.minimum(d1,d));d0=new
    return np.exp(-((np.sqrt(d1)-np.sqrt(d0))*k*23)**2)
def teximg(name, rgb):
    rgb=np.clip(rgb,0,1).astype(np.float32)
    arr=np.concatenate([rgb,np.ones((N,N,1),np.float32)],axis=2)
    im=bpy.data.images.new(name,width=N,height=N,alpha=True)
    im.pixels.foreach_set(arr.reshape(-1)); im.update(); im.pack()
    return im
def textured(name,base,seed=3,typ="stone",emit=0.0):
    if name in M:return M[name]
    b=np.array(base)
    f=fbm(seed)
    grain=noise(120,seed+30)
    c=cracks(seed+4,11)*.72+cracks(seed+43,23)*.22
    c*=.65+.55*noise(19,seed+24)
    if typ=="stone":
        val=(.47+1.05*f+.20*grain-.52*c)
        rgb=b[None,None,:]*val[...,None]+.05*(noise(18,seed)-.5)[...,None]
    elif typ=="lava":
        val=.42+.95*f+.20*grain-.20*c
        rgb=b[None,None,:]*val[...,None]+c[...,None]*np.array([.47,.12,.036])+np.maximum(0,grain-.64)[...,None]*np.array([.14,.09,.03])
    elif typ=="bark":
        wav=.55*np.sin(2*pi*(xg*24+noise(7,seed)*.85))+.22*np.sin(2*pi*(xg*53+noise(12,seed+1)*1.2))
        ridge=(wav+1)*.5
        val=.37+f*.95+ridge*.68-.48*(ridge<.2)-.1*c
        moss=np.maximum(noise(9,seed+9)-.48,0)*.18
        rgb=b[None,None,:]*val[...,None]+moss[...,None]*np.array([.1,.6,.3])
    elif typ=="fire":
        turbulence=noise(8,seed)+.5*noise(22,seed+13)
        wav=.5+.5*np.sin(2*pi*(xg*2.8+yg*1.7+turbulence*.8))
        rgb=np.stack([.80+.20*wav,.16+.52*wav,.018+.10*wav],axis=-1)*(.64+.5*f)[...,None]
    elif typ=="moon":
        val=.55+1.06*f+.18*grain-.33*c
        rgb=b[None,None,:]*val[...,None]+.09*(noise(18,seed)-.5)[...,None]
    elif typ=="iris":
        cx=xg-.5; cy=yg-.5; rad=np.sqrt(cx*cx+cy*cy); ang=np.arctan2(cy,cx)
        ray=.5+.36*np.sin(ang*26+rad*69+noise(10,seed)*2)+.16*np.sin(ang*67)
        val=np.clip(ray,.15,1.0)*(.78+.4*f)
        rgb=b[None,None,:]*val[...,None]+np.array([.14,.10,.04])*np.maximum(0,.8-rad[...,None]*3)
    else:rgb=b[None,None,:]*(.45+f*1.0)[...,None]
    im=teximg(name+"_albedo",rgb)
    mat=bpy.data.materials.new(name);mat.use_nodes=True
    nt=mat.node_tree; bs=nt.nodes.get("Principled BSDF")
    tx=nt.nodes.new("ShaderNodeTexImage");tx.image=im;tx.interpolation='Linear'
    nt.links.new(tx.outputs['Color'],bs.inputs['Base Color'])
    bs.inputs['Roughness'].default_value=.89 if typ not in ('iris','fire') else .48
    if emit:
        nt.links.new(tx.outputs['Color'],bs.inputs['Emission Color'])
        bs.inputs['Emission Strength'].default_value=emit
    mat.diffuse_color=tuple(b)+(1,)
    M[name]=mat;return mat
def solid(name,color,em=0.):
    if name in M:return M[name]
    mat=bpy.data.materials.new(name);mat.use_nodes=True;bs=mat.node_tree.nodes.get("Principled BSDF");bs.inputs['Base Color'].default_value=(*color,1);bs.inputs['Roughness'].default_value=.8
    if em:bs.inputs['Emission Color'].default_value=(*color,1);bs.inputs['Emission Strength'].default_value=em
    mat.diffuse_color=(*color,1);M[name]=mat;return mat
def palette():
    global obs,moonmat,volcanic,fire,hot,eyeGold,eyeBlue,dark,teeth,bark,moss,stone,irisRed,irisBlue,irisGreen,irisGold,eyewhite,ringmat
    obs=textured("Basalt_Violet",(.12,.19,.33),51,"lava")
    volcanic=textured("Volcanic_Carmine",(.30,.065,.036),19,"lava")
    moonmat=textured("Lunar_Silver",(.27,.40,.68),64,"moon")
    fire=textured("Solar_Flame",(.94,.3,.06),14,"fire",1.35)
    hot=textured("Ember_Fringe",(.88,.23,.04),31,"fire",.60)
    dark=solid("Socket_Obsidian",(.017,.009,.025))
    teeth=textured("Old_Chipped_Ivory",(.43,.34,.22),12)
    bark=textured("Ancient_Furrowed_Bark",(.15,.18,.18),57,"bark")
    moss=textured("Twilit_Moss",(.09,.23,.16),43,"bark")
    stone=textured("Watchstone_Shale",(.20,.23,.35),72,"stone")
    eyeGold=solid("Eye_Glint_Amber",(.95,.52,.12),2.7)
    eyeBlue=solid("Eye_Glint_Cyan",(.09,.55,1.),2.7)
    eyewhite=textured("Sclera_Dusky",(.35,.27,.20),18,"stone",.1)
    irisRed=textured("Iris_Ember",(.90,.12,.025),13,"iris",2.3)
    irisBlue=textured("Iris_Frost",(.18,.70,.99),34,"iris",2.0)
    irisGreen=textured("Iris_Malachite",(.20,.93,.64),32,"iris",1.25)
    irisGold=textured("Iris_Aurum",(.98,.59,.16),28,"iris",2.0)
    ringmat=textured("Lunar_Ring_Char",(.35,.40,.52),81,"stone",.10)
def reset():
    bpy.ops.object.select_all(action="SELECT"); bpy.ops.object.delete(use_global=False)
    # Keep textures and materials so all repeated exports use consistent palette
def empty(name,loc=(0,0,0)):
    o=bpy.data.objects.new(name,None);o.empty_display_type='PLAIN_AXES'; bpy.context.collection.objects.link(o);o.location=loc;return o
def mesh(name,verts,faces,material,uvs=None,smooth=True,parent=None,loc=(0,0,0)):
    me=bpy.data.meshes.new(name+"_Mesh");me.from_pydata(verts,[],faces);me.update(); ob=bpy.data.objects.new(name,me);bpy.context.collection.objects.link(ob);ob.location=loc
    if parent:ob.parent=parent
    for mat in material if isinstance(material,(list,tuple)) else [material]:me.materials.append(mat)
    if uvs is not None:
        lay=me.uv_layers.new(name='UVMap')
        for p in me.polygons:
            for i in p.loop_indices:
                lay.data[i].uv=uvs[me.loops[i].vertex_index]
    for p in me.polygons:p.use_smooth=smooth
    return ob
def ellipsoid(name,parent,loc,scale,mat,seg=22,rings=14,distort=0):
    # UV ellipsoid, deliberate small low-frequency imperfections
    verts=[];uv=[];faces=[]
    for i in range(rings+1):
      phi=pi*i/rings
      for j in range(seg+1):
        theta=2*pi*j/seg; s=1+distort*sin(phi*5+theta*3)*sin(theta*7-phi)
        verts.append((scale[0]*sin(phi)*cos(theta)*s,scale[1]*sin(phi)*sin(theta)*s,scale[2]*cos(phi)*s));uv.append((j/seg,i/rings))
    for i in range(rings):
      for j in range(seg):
        a=i*(seg+1)+j;b=a+seg+1
        faces.append((a,b,b+1,a+1))
    return mesh(name,verts,faces,mat,uv,parent=parent,loc=loc)
def tube(name,parent,points,radii,mat,sides=10,ridge=.1,uvscale=1.):
    # Continuous transported tube frame avoids sudden cross-section flips at
    # near-vertical bends. Add sparse spline support at authored long branch curves.
    if 3 <= len(points)<=7 and sides>=8:
        src=[Vector(p) for p in points];r0=list(radii); refined=[];rr=[]
        for k in range(len(src)-1):
            a,b,c,d=src[max(0,k-1)],src[k],src[k+1],src[min(len(src)-1,k+2)]
            for i2 in range(3):
                t=i2/3.0
                q=.5*((2*b)+(-a+c)*t+(2*a-5*b+4*c-d)*t*t+(-a+3*b-3*c+d)*t*t*t)
                refined.append(tuple(q)); rr.append(r0[k]*(1-t)+r0[k+1]*t)
        refined.append(tuple(src[-1]));rr.append(r0[-1]);points=refined;radii=rr
    verts=[];uv=[];faces=[];previous_frame=None
    for i,p in enumerate(points):
        P=Vector(p)
        prev=Vector(points[max(0,i-1)])
        nxt=Vector(points[min(len(points)-1,i+1)])
        tangent=(nxt-prev).normalized()
        if previous_frame is None:
            base=Vector((0,0,1))
            if abs(tangent.dot(base))>.95:base=Vector((1,0,0))
            b1=tangent.cross(base).normalized()
        else:
            b1=previous_frame-tangent*tangent.dot(previous_frame)
            if b1.length<.005:b1=tangent.cross(Vector((1,0,0)))
            b1.normalize()
        previous_frame=b1.copy()
        b2=tangent.cross(b1).normalized()
        for j in range(sides+1):
            a=2*pi*j/sides
            mod=1+ridge*(.6*sin(a*5+i*.7)+.4*sin(a*3-i))
            Pk=P+(cos(a)*b1+sin(a)*b2)*radii[i]*mod
            verts.append(tuple(Pk));uv.append((j/sides,i/max(1,len(points)-1)*uvscale))
    for i in range(len(points)-1):
        for j in range(sides):
            a=i*(sides+1)+j;b=a+sides+1;faces.append((a,a+1,b+1,b))
    return mesh(name,verts,faces,mat,uv,parent=parent)
def disk(name,parent,loc,r,mat,n=36,depth=.04,scale=(1,1)):
    # circle faces Blender -Y; UV image is radial, avoid mirrored motifs
    verts=[(0,-depth,0)];uv=[(.5,.5)]
    for j in range(n+1):
        a=2*pi*j/n
        verts.append((r*cos(a)*scale[0],0,r*sin(a)*scale[1]));uv.append((.5+.5*cos(a),.5+.5*sin(a)))
    faces=[(0,j+1,j+2) for j in range(n)]
    return mesh(name,verts,faces,mat,uv,parent=parent,loc=loc)
def gauss(x,z,cx,cz,wx,wz):
    return exp(-((x-cx)/wx)**2-((z-cz)/wz)**2)
def sculpture(name,p,r,material,style="sun",seg=72,rings=48):
    # One continuous facial sculpture; crater sockets, cheekbone/nasolabial ridges and irregular nose.
    verts=[];uv=[];faces=[]
    for i in range(rings+1):
        phi=pi*i/rings
        for j in range(seg+1):
            t=2*pi*j/seg; x=sin(phi)*cos(t);y=sin(phi)*sin(t);z=cos(phi)
            d=.012*sin(7*t+phi*4)*sin(9*phi-3*t)+.010*sin(15*t+phi*9)
            vx=x*(1+d);vy=y*(1+d);vz=z*(1+d)
            if y<0:
                front=min(1.,-y*2.0)
                # Deep inset eyes and curved forehead
                g=-.14*(gauss(x,z,-.33,.18,.27,.15)+gauss(x,z,.33,.18,.27,.15))
                g+=.145*(gauss(x,z,-.33,.35,.35,.075)+gauss(x,z,.33,.35,.35,.075))
                g+=.115*(gauss(x,z,-.49,-.03,.25,.21)+gauss(x,z,.49,-.03,.25,.21))
                g+=.32*gauss(x,z,0,.04,.115,.31)+.26*gauss(x,z,0,-.10,.16,.12)
                g+=.07*(gauss(x,z,.18,-.11,.09,.10)+gauss(x,z,-.18,-.11,.09,.10))
                g-=.10*(gauss(x,z,.16,-.20,.08,.052)+gauss(x,z,-.16,-.20,.08,.052))
                g-=.035*(gauss(x,z,.44,-.24,.12,.29)+gauss(x,z,-.44,-.24,.12,.29))
                zm=-.36+.26*x*x
                g-=.07*gauss(x,z,0,zm,.50,.10)
                g+=.105*gauss(x,z,0,-.58,.38,.14)
                g+=.05*sin(z*28+x*4)*gauss(x,z,0,.62,.53,.24)
                # chiseled scars leading to temples / chin 
                g+=.022*sin(31*x+z*11)*gauss(x,z,.49,-.22,.19,.42)
                g+=.026*sin(28*x-z*13)*gauss(x,z,-.49,-.22,.19,.42)
                vy-=front*g
            verts.append((vx*r,vy*r*(.91 if style=="moon" else 1),vz*r*.98));uv.append((j/seg,i/rings))
    for i in range(rings):
        for j in range(seg):
            a=i*(seg+1)+j;b=a+seg+1;faces.append((a,b,b+1,a+1))
    o=mesh(name,verts,faces,material,uv,parent=p)
    if isinstance(material,list):
        for p0 in o.data.polygons:
            p0.material_index=0 if sum(o.data.vertices[idx].co.x for idx in p0.vertices)<0 else 1
    return o
def eyelid_arc(name,p,cx,cy,cz,sx,sz,mat,upper=True):
    pts=[]; rr=[]
    for j in range(17):
        a=pi*j/16
        pts.append((cx-sx*cos(a),cy-.030*sin(a),cz+sz*sin(a)*(1 if upper else -1)))
        rr.append((.014+.045*sin(a))*sx/.25)
    return tube(name,p,pts,rr,mat,sides=8,ridge=.14)
def eye(name,p,loc,scale,iris,material,lid=True,color="gold"):
    # independent pivot, uniform UV: scale vertical in Godot to close without texture sliding.
    cx,cy,cz=loc; sx,sz=scale
    pivot=empty(name,loc);pivot.parent=p
    # Dark almond socket static on face
    ellipsoid(name+"_Recess",p,loc,(sx*1.16,sx*.16,sz*1.38),dark,24,12,.04)
    ellipsoid(name+"_Sclera",pivot,(0,-sx*.10,0),(sx,sx*.27,sz),eyewhite,28,16,.01)
    r=sz*.92
    disk(name+"_Iris",pivot,(0,-sx*.37,0),r,iris,44,depth=r*.19)
    disk(name+"_Pupil",pivot,(0,-sx*.38-r*.2,0),r*.32,dark,32,depth=.018,scale=(.76,1.0))
    ellipsoid(name+"_Catchlight",pivot,(-r*.28,-sx*.39-r*.25,r*.32),(r*.13,r*.055,r*.13),eyeBlue if color=="blue" else eyeGold,12,8)
    if lid:
        eyelid_arc(name+"_UpperLid",p,cx,cy-sx*.30,cz,sx*1.04,sz*1.14,material,True)
        eyelid_arc(name+"_LowerLid",p,cx,cy-sx*.30,cz,sx*1.04,sz*.95,material,False)
    return pivot
def smile(p,r,material,scary=True):
    # Mouth is placed on its own pivot, allowing a breathing smile animation.
    before=set(p.children)
    # inset curved mouth line made of surface sculpt; old, unequal teeth seated into it.
    verts=[];uv=[];n=32
    for i in range(n+1):
        q=-1+2*i/n; X=q*.53*r
        zc=(-.37+.16*q*q)*r; opening=(.115 if scary else .075)*r*max(0.0,1-q*q)**.64
        depth=-r*sqrt(max(.12,1-(X/r)**2-(zc/r)**2))-.018*r
        verts.extend([(X,depth,zc-opening),(X,depth,zc+opening)]);uv.extend([(i/n,0),(i/n,1)])
    faces=[(2*i,2*i+2,2*i+3,2*i+1) for i in range(n)]
    mesh("Smile_Recess",verts,faces,dark,uv,parent=p)
    for top in [True,False]:
        pts=[];radii=[]
        for i in range(23):
            q=-1+2*i/22;X=q*.53*r;zc=(-.37+.16*q*q)*r
            op=(.115 if scary else .075)*r*max(0.0,1-q*q)**.64
            depth=-r*sqrt(max(.12,1-(X/r)**2-(zc/r)**2))-.035*r
            pts.append((X,depth,zc+op*(1 if top else -1)));radii.append((.017+.024*(1-q*q))*r)
        tube("Carved_"+("UpperLip" if top else "LowerLip"),p,pts,radii,material,10,.18)
    if scary:
        rr=random.Random(21)
        for j in range(11):
            q=-.83+j*.166;X=q*.53*r;zc=(-.37+.16*q*q)*r
            op=.115*r*(1-q*q)**.64
            depth=-r*sqrt(max(.12,1-(X/r)**2-(zc/r)**2))-.039*r
            h=(.048+rr.random()*.04)*r
            # long old angular teeth tapered in a sculpted curve 
            pts=[(X,depth,zc+op*.73),(X+.006*r,depth-.017*r,zc+op*.73-h*.62),(X+.009*r,depth+.005*r,zc+op*.73-h)]
            tube("UpperFang_%02d"%j,p,pts,[.035*r,.025*r,.002*r],teeth,7,.05)
            if j%2==0:
                tube("LowerFang_%02d"%j,p,[(X,depth,zc-op*.78),(X-.008*r,depth-.014*r,zc-op*.30),(X,depth,zc-op*.12)],[.033*r,.021*r,.004*r],teeth,6,.02)
    children=[ch for ch in p.children if ch not in before]
    mouth=empty("MouthPivot",(0,0,-.37*r)); mouth.parent=p
    for ch in children:
        ch.parent=mouth
        ch.location.z+=.37*r
def flame_ray(parent,name,angle,r,length,material,phase=0):
    # tapered, sinuous solid flame with twisted ridged cross section, not flat cone
    pts=[];rads=[]
    for i in range(14):
      t=i/13; rad=r*.90+length*t
      a=angle+.20*t*sin(phase+t*4)+.10*t*t
      pts.append((rad*cos(a),.12*r*sin(t*2*pi+phase)-.10*r*t,rad*sin(a)))
      rads.append(max(.008*r,.16*r*(1-t)**.73*(.75+.25*sin(pi*t))))
    tube(name,parent,pts,rads,material,10,.21,2)
def celestial(kind):
    reset()
    R=1.55 if kind=="hybrid" else 2.05
    root=empty(kind.capitalize()+"Root")
    ismoon=kind=="moon"
    material=moonmat if ismoon else obs if kind=="sun" else [volcanic,moonmat]
    sculpture("Sculpted_Visage",root,R,material, "moon" if ismoon else "sun")
    for j,s in enumerate([-1,1]):
        cx=s*.33*R;cz=.18*R;cy=-.845*R if not ismoon else -.765*R
        # eye pivot named for easy scripted blinks
        eye("EyeLeft" if j==0 else "EyeRight",root,(cx,cy,cz),(.237*R,.117*R),irisBlue if ismoon or kind=="hybrid" and s>0 else irisGold,moonmat if ismoon or kind=="hybrid" and s>0 else obs,color="blue" if ismoon or kind=="hybrid" and s>0 else "gold")
    smile(root,R,moonmat if ismoon else obs,True)
    rr=random.Random(303)
    if not ismoon:
        rays=empty("Corona");rays.parent=root
        for i in range(24):
            angle=i*2*pi/24+rr.uniform(-.035,.035)
            if kind=="hybrid" and cos(angle)>0:
                flame_ray(rays,"Icy_Spike_%02d"%i,angle,R,R*(.42+rr.random()*.44),moonmat,rr.random()*6)
            else:
                flame_ray(rays,"Flame_Ray_%02d"%i,angle,R,R*(.55+rr.random()*.47),fire if i%3 else hot,rr.random()*6)
    else:
        # old lunar saturn ring, obliquely encircling the face
        ring=empty("Lunar_Rings");ring.parent=root
        for k in range(3):
            verts=[];uv=[];faces=[];n=96
            inn=R*(1.15+k*.16);out=inn+R*.11
            for i in range(n+1):
                a=2*pi*i/n
                for rr0 in [inn,out]:
                    X=rr0*cos(a);Y=rr0*sin(a);Z=.16*X+.22*Y-.75*R
                    verts.append((X,Y,Z));uv.append((i/n,0 if rr0==inn else 1))
            for i in range(n):faces.append((2*i,2*i+1,2*i+3,2*i+2))
            ringmat.use_backface_culling=False
            mesh("Ring_%d"%k,verts,faces,ringmat,uv,parent=ring)
    save(kind)
def crag(name,p,cx,cy,base_z,w,d,height,mat,seed=5):
    # irregular rock strata with stacked ridges, an angular jagged asymmetrical peak.
    rng=random.Random(seed);n=38;l=17;verts=[];uv=[];faces=[]
    rs=[rng.uniform(.87,1.18) for _ in range(n)]
    for i in range(l+1):
      t=i/l; radial=(1-t)**.82*.96+.035
      step=(.9+.1*sin(i*1.73))
      ox=.16*w*t*sin(seed+t*2.5); oy=.12*d*t*cos(seed+t*3)
      for j in range(n+1):
        a=j/n*2*pi;s=rs[j%n]*(1+.11*sin(a*7+i*.12)+.06*sin(a*13-i*.8))
        x=cx+ox+w*cos(a)*radial*s*step;y=cy+oy+d*sin(a)*radial*s*step;z=base_z+height*t+(0 if i==0 else .12*sin(a*7+i)*sin(pi*t))
        verts.append((x,y,z));uv.append((j/n*2,i/l*2.5))
    for i in range(l):
      for j in range(n):
        a=i*(n+1)+j;b=a+n+1;faces.append((a,a+1,b+1,b))
    return mesh(name,verts,faces,mat,uv,smooth=False,parent=p)
def mountain():
    reset();p=empty("WatchstoneRoot")
    crag("Main_Mass",p,0,0,0,5.0,3.65,11.0,stone,7)
    crag("West_Fracture",p,-3,0,-.12,2.3,2.5,7.6,stone,32)
    crag("East_Fracture",p,2.9,.3,0,2.2,2.3,8.5,stone,18)
    # horns organically swept through harsh rocklike surfaces
    for s in [-1,1]:
        pts=[(s*2.7,.1,7.5),(s*3.1,.05,8.9),(s*3.7,.2,10.5),(s*3.9,.16,12.0),(s*3.4,-.2,13.3),(s*2.8,-.3,13.95)]
        tube("Stone_Horn_"+str(s),p,pts,[1.03,.91,.7,.49,.23,.009],stone,17,.24,2.5)
    # face integrated in rock with surrounding ridges framing giant living gemstone eye.
    z=5.4;y=-2.75
    ellipsoid("Watchstone_Brow_Recess",p,(0,y+.1,z),(2.3,.53,1.27),stone,32,18,.11)
    eye("MountainEye",p,(0,y-.39,z), (1.95,.83),irisGreen,stone,True,"blue")
    for s in [-1,1]:
        pts=[(s*.1,y-.74,z+1.07),(s*.88,y-.62,z+1.35),(s*1.6,y-.40,z+1.42),(s*2.5,y+.04,z+1.09),(s*3.2,y+.44,z+.66)]
        tube("Rock_Brow_"+str(s),p,pts,[.30,.40,.36,.26,.05],stone,12,.3,2)
        pts2=[(s*1.9,y-.18,z-.5),(s*2.1,y+.1,z-1.25),(s*1.8,y-.4,z-2.0),(s*1.05,y-.8,z-2.58),(s*.35,y-1.02,z-2.7)]
        tube("Jaw_Erosion_"+str(s),p,pts2,[.35,.41,.53,.37,.11],stone,11,.32,2)
    ellipsoid("Maw_Cavern",p,(0,-3.36,2.8),(1.25,.48,.64),dark,26,14,.12)
    for i in range(7):
        x=-.96+i*.32
        tube("Maw_Stone_Fang_%02d"%i,p,[(x,-3.77,3.12),(x-.05,-3.85,2.83),(x-.08,-3.76,2.61)],[.23,.16,.015],stone,7,.17)
    for i in range(12):
      rr=random.Random(100+i);a=i*2*pi/12
      crag("Scree_%02d"%i,p,cos(a)*4.1,sin(a)*3.05,0,rr.uniform(.75,1.6),rr.uniform(.7,1.4),rr.uniform(.65,2.8),stone,100+i)
    save("eye_mountain")
def tree():
    reset();p=empty("AncestorTreeRoot")
    # trunk, crooked, wrinkled cross-section with strong spiral bark ridges.
    pts=[(0,0,0),(.05,.04,.8),(-.16,.12,1.6),(-.24,.16,2.5),(-.10,.08,3.45),(.16,.10,4.25),(.35,.02,5.2),(.25,.1,6.2),(-.12,.3,7.1),(-.45,.36,8.1),(-.75,.25,9.4)]
    tube("Wound_Trunk",p,pts,[1.56,1.35,1.09,.97,.91,.80,.68,.57,.45,.29,.05],bark,30,.20,3)
    rr=random.Random(182)
    for i in range(10):
        a=i*2*pi/10+rr.uniform(-.18,.18)
        points=[(.55*cos(a),.55*sin(a),1.0),(1.4*cos(a),1.4*sin(a),.50),(2.2*cos(a+.12),2.2*sin(a+.12),.28),(3.1*cos(a+.19),3.1*sin(a+.19),.16),(3.6*cos(a+.26),3.6*sin(a+.26),.03)]
        tube("Gripping_Root_%02d"%i,p,points,[.5,.42,.31,.21,.012],bark,15,.23,2)
        for j in range(2):
            a2=a+(j*2-1)*.43; b=points[2+j]
            tube("Root_Fork_%02d_%d"%(i,j),p,[b,(b[0]+cos(a2)*.85,b[1]+sin(a2)*.85,.11),(b[0]+cos(a2)*1.48,b[1]+sin(a2)*1.48,.015)],[.21,.12,.006],bark,9,.16,1)
    # angular curving branching silhouette, old wood, moss on a subset.
    for i in range(11):
        a=i*2.399+rr.uniform(-.2,.2);h=3.3+i*.41;len0=rr.uniform(2.3,4.0)
        q=[(.0,.05,h),(.85*cos(a),.85*sin(a),h+.41),(len0*.62*cos(a+.12),len0*.62*sin(a+.12),h+.78),(len0*.85*cos(a+.28),len0*.85*sin(a+.28),h+1.55),(len0*cos(a+.28),len0*sin(a+.28),h+2.3)]
        tube("Crooked_Bough_%02d"%i,p,q,[.44,.36,.27,.13,.015],bark,14,.23,2.0)
        for k in range(3):
            b=q[2 if k<2 else 3]; ak=a+(.7 if k%2==0 else -.8);L=rr.uniform(.85,1.75)
            ss=[b,(b[0]+L*.5*cos(ak),b[1]+L*.5*sin(ak),b[2]+.5),(b[0]+L*cos(ak+.13),b[1]+L*sin(ak+.13),b[2]+rr.uniform(1.0,1.75))]
            tube("Twig_%02d_%d"%(i,k),p,ss,[.18,.09,.008],moss if k==2 else bark,8,.18,1.3)
    # gnarled human-like face is integrated into the trunk grain; aperture of eyes hollow.
    y=-.88;z=4.15
    for s,j in [(-1,"Left"),(1,"Right")]:
        eye("TreeEye"+j,p,(s*.43,y-.09,z),(.29,.14),irisRed,bark,True)
        brow=[(s*.04,y-.24,z+.3),(s*.28,y-.28,z+.4),(s*.64,y-.13,z+.48),(s*.90,y+.08,z+.72)]
        tube("Gnarled_Brow_"+j,p,brow,[.17,.18,.17,.08],bark,12,.28,1.5)
        cheek=[(s*.72,y+.02,z-.07),(s*.67,y-.20,z-.64),(s*.47,y-.24,z-1.0),(s*.24,y-.28,z-1.39)]
        tube("Contorted_Cheek_"+j,p,cheek,[.22,.23,.20,.08],bark,13,.26,1.3)
    tube("Hooked_Wooden_Nose",p,[(0,y-.05,z+.38),(.04,y-.31,z+.14),(.06,y-.57,z-.24),(.01,y-.47,z-.44)], [.15,.21,.29,.07],bark,15,.24,1)
    ellipsoid("Hollow_Shriek",p,(0,y+.095,z-.99),(.42,.36,.53),dark,24,15,.14)
    for s in [-1,1]:
        pts=[(s*.03,y-.13,z-.49),(s*.34,y-.19,z-.66),(s*.46,y-.24,z-1.01),(s*.30,y-.20,z-1.43),(s*.03,y-.17,z-1.55)]
        tube("Maw_Bark_"+str(s),p,pts,[.10,.14,.13,.14,.08],bark,11,.27,1.5)
    # small bark fangs and root splinters within mouth
    for i in range(5):
        x=-.28+.14*i;z0=z-.61-abs(x)*.25
        tube("Splinter_%02d"%i,p,[(x,y-.28,z0),(x+.02,y-.34,z0-.14),(x-.03,y-.27,z0-.27)],[.07,.045,.005],bark,7,.2)
    save("face_tree")
def optimize_static_meshes():
    # Merge static meshes of each parent and material; leave animated eyeball
    # pivots and lid groups individually addressable. Greatly lowers mobile calls.
    groups={}
    for o in list(bpy.context.scene.objects):
        if o.type!='MESH' or len(o.data.materials)!=1 or 'Lid' in o.name:
            continue
        parent=o.parent
        key=(parent, o.data.materials[0])
        groups.setdefault(key,[]).append(o)
    for (par,mat), objs in groups.items():
        if len(objs)<2: continue
        bpy.ops.object.select_all(action='DESELECT')
        for o in objs: o.select_set(True)
        bpy.context.view_layer.objects.active=objs[0]
        bpy.ops.object.join()
        o=bpy.context.view_layer.objects.active
        o.name=(par.name if par else 'Root')+'_'+mat.name+'_Combined'
def save(name):
    optimize_static_meshes()
    for o in bpy.context.scene.objects:
        o.select_set(False)
    # all objects exported including pivot hierarchy, glTF +Y up. Original Blender source remains procedural script.
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT,name+".glb"),export_format='GLB',export_yup=True, export_texcoords=True,export_normals=True,export_materials='EXPORT',export_cameras=False,export_lights=False)
    tris=sum(len(o.data.polygons)*2 for o in bpy.context.scene.objects if o.type=='MESH')
    print("COSMIC_EXPORT_OK",name,"estimated_triangles",tris)
palette()
import sys
args=sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else []
todo=args or ["sun","moon","eye_mountain","face_tree","hybrid"]
for k in todo:
    if k in ("sun","moon","hybrid"):celestial(k)
    elif k=="eye_mountain":mountain()
    elif k=="face_tree":tree()
