"""Original, procedural dark-fantasy prop kit. Blender 4.3: blender -b -t 4 -P art/world_blender.py.
No external images, meshes, fonts or assets. Textures are deterministically authored herein."""
import bpy, math, random, os, sys
from pathlib import Path
from mathutils import Vector
import numpy as np
ROOT=Path(__file__).resolve().parent.parent
OUT=ROOT/'assets'/'world'; OUT.mkdir(parents=True,exist_ok=True)
S=256; RNG=np.random.default_rng(9715); R=random.Random(73914)
X,Y=np.meshgrid(np.arange(S)/S,np.arange(S)/S)
M={}
def noise(scale,seed):
    r=np.random.default_rng(seed); a=r.random((scale,scale))
    x=X*scale; y=Y*scale; ix=x.astype(int); iy=y.astype(int)
    fx=x-ix; fy=y-iy; fx=fx*fx*(3-2*fx); fy=fy*fy*(3-2*fy)
    return a[iy%scale,ix%scale]*(1-fx)*(1-fy)+a[iy%scale,(ix+1)%scale]*fx*(1-fy)+a[(iy+1)%scale,ix%scale]*(1-fx)*fy+a[(iy+1)%scale,(ix+1)%scale]*fx*fy
N=sum(noise(k,121+k)*w for k,w in [(4,.32),(11,.24),(29,.18),(83,.15),(143,.11)])
def color(base,val):
    return np.clip(np.array(base)[None,None,:]*val[:,:,None],0,1)
def brick(rows,cols,base,seed,roof=False):
    y=Y*rows; row=np.floor(y); fy=y-row
    x=X*cols+(row%2)*.5; col=np.floor(x); fx=x-col
    q=np.sin((row+1)*64.13+(col+1)*19.31+seed)*43758.5453; variation=(q-np.floor(q))*.3
    d=np.minimum(np.minimum(fx,1-fx),np.minimum(fy,1-fy))
    mortar=d<.045
    edge=np.clip((d-.045)*14,0,1)
    rim=np.where((fx<.10)|(fy<.10),1.25,1.0)
    rim=np.where((fx>.9)|(fy>.9),rim*.72,rim)
    if roof:
        edge=np.clip((fy-.045)*9,0,1)
        rim=np.where(fy>.82,.62,1.13)
    v=(.57+.78*N+variation)*(.58+.42*edge)*rim
    v=np.where(mortar,.24+.28*N,v)
    return color(base,v)
def cobble():
    dist1=np.ones((S,S))*99;dist2=dist1.copy(); bestid=np.zeros_like(X)
    rr=np.random.default_rng(2012)
    points=rr.random((6,6,2))*.62+.19
    for i in range(-1,7):
        for j in range(-1,7):
            p=points[i%6,j%6]; dx=X*6-i-p[0];dy=Y*6-j-p[1]
            d=np.sqrt(dx*dx+dy*dy); better=d<dist1
            dist2=np.where(better,dist1,np.minimum(dist2,d))
            bestid=np.where(better,(i%6)*6+j%6,bestid); dist1=np.minimum(dist1,d)
    edge=dist2-dist1
    ridges=np.clip((edge-.025)*6,0,1)
    val=(.63+.75*N+.14*np.sin(bestid*4.17))*ridges+(.18+.2*N)*(1-ridges)
    v=color((.4,.43,.45),val)
    moss=(noise(17,42)*noise(5,91))>.54
    v[moss]*=np.array([.59,.94,.66]);return v
def bark():
    grain=np.sin((X+.018*np.sin(Y*39))*180+noise(21,29)*12)*.11
    rings=np.sin((X+.06*noise(4,77))*48)*.09
    return color((.31,.20,.135),.63+grain+rings+N*.72)
def plaster():
    p=.45+N*.9-.22*(noise(5,23)>.7);return color((.49,.45,.35),p)
def rock():
    veins=np.abs(np.sin(X*18+Y*11+noise(6,99)*9))
    val=.37+N*1.02+.16*(veins<.14);return color((.31,.37,.42),val)
def soil():
    moss=noise(8,71)*noise(39,22);v=color((.18,.26,.14),.5+1.1*N)
    g=moss>.4;v[g]*=np.array([1.1,1.4,.72]);return v
def metal():
    vals=.38+N*.65+.18*np.sin(Y*400);return color((.25,.29,.28),vals)
def texmat(name,arr,rough=.9,emission=0):
    img=bpy.data.images.new(name+'_Handpaint',width=S,height=S,alpha=True)
    # convert desired sRGB into Blender linear pixels, then pack PNG.
    rgba=np.concatenate((np.clip(arr,0,1),np.ones((S,S,1))),axis=2).astype('float32')
    img.colorspace_settings.name='sRGB';img.pixels.foreach_set(rgba.ravel());img.update()
    texdir=ROOT/'art'/'world_textures';texdir.mkdir(exist_ok=True)
    img.filepath_raw=str(texdir/(name+'.png'));img.file_format='PNG';img.save()
    img.pack()
    m=bpy.data.materials.new(name);m.use_nodes=True
    b=m.node_tree.nodes.get('Principled BSDF'); b.inputs['Roughness'].default_value=rough
    t=m.node_tree.nodes.new('ShaderNodeTexImage');t.image=img;t.interpolation='Closest'
    m.node_tree.links.new(t.outputs['Color'],b.inputs['Base Color'])
    if emission>0:
        m.node_tree.links.new(t.outputs['Color'],b.inputs['Emission Color']);b.inputs['Emission Strength'].default_value=emission
    # flat shade artist preview
    m.diffuse_color=(.3,.3,.35,1);M[name]=m;return m
def solid(name,col,rough=.8,em=0,metalness=0):
    m=bpy.data.materials.new(name);m.use_nodes=True;b=m.node_tree.nodes.get('Principled BSDF');b.inputs['Base Color'].default_value=(*col,1)
    b.inputs['Roughness'].default_value=rough;b.inputs['Metallic'].default_value=metalness
    b.inputs['Emission Color'].default_value=(*col,1);b.inputs['Emission Strength'].default_value=em
    m.diffuse_color=(*col,1);M[name]=m;return m
def setup():
    texmat('Masonry',brick(8,5,(.47,.48,.52),7));texmat('Slate',brick(12,8,(.25,.27,.34),19,True))
    texmat('Terracotta',brick(12,9,(.34,.14,.12),20,True));texmat('Cobble',cobble())
    texmat('Oak',bark());texmat('Plaster',plaster());texmat('CliffRock',rock())
    texmat('Moss',soil());texmat('Iron',metal(),.63)
    texmat('Copper',color((.39,.25,.15),.52+N*.87),.6)
    texmat('Cloth',color((.30,.09,.16),.55+.7*N),.95)
    texmat('MushroomCap',color((.37,.24,.58),.62+N*.75),.85,.06)
    texmat('MushroomStem',color((.51,.48,.36),.46+N*.9))
    solid('WarmGlass',(.79,.27,.044),.6,2.4)
    solid('PotionGreen',(.08,.49,.14),.38,1.8)
    solid('PotionPurple',(.25,.06,.6),.4,1.3)
    solid('PotionBlue',(.08,.26,.63),.4,1.2)
    solid('PotionRed',(.63,.055,.026),.4,.7)
    solid('DarkRecess',(.015,.012,.018),.94)
    solid('Gold',(.33,.22,.07),.55,0,.55)
    solid('Wax',(.85,.62,.26),.65)
    solid('Flame',(1,.21,.025),.8,4)
    solid('WaterGreen',(.025,.32,.21),.25,1.1)
def clear():
    bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
def assign(o,mat):o.data.materials.append(M[mat]); return o
def world_uv(o,repeat=1.5):
    # Physical-world triplanar projection baked onto each polygon UV, no custom runtime shader.
    me=o.data
    uv=me.uv_layers.active or me.uv_layers.new(name='WorldUV')
    for p in me.polygons:
        norm=p.normal; axis=max(range(3),key=lambda j:abs(norm[j]))
        a,b=[i for i in range(3) if i!=axis]
        for loop in p.loop_indices:
            co=me.vertices[me.loops[loop].vertex_index].co
            uv.data[loop].uv=(co[a]/repeat,co[b]/repeat)
def mesh(name,verts,faces,mat,repeat=1.7,smooth=False):
    me=bpy.data.meshes.new(name);me.from_pydata(verts,[],faces);me.update();o=bpy.data.objects.new(name,me);bpy.context.collection.objects.link(o);assign(o,mat);world_uv(o,repeat)
    if smooth:
        for p in me.polygons:p.use_smooth=True
    return o
def apply_scale(o):
    bpy.context.view_layer.objects.active=o;o.select_set(True)
    bpy.ops.object.transform_apply(location=False,rotation=False,scale=True);o.select_set(False)
def box(name,loc,dim,mat,bevel=0,rot=None,repeat=1.5):
    bpy.ops.mesh.primitive_cube_add(size=1,location=loc);o=bpy.context.object;o.name=name;o.dimensions=dim;apply_scale(o);assign(o,mat);world_uv(o,repeat)
    if rot:o.rotation_euler=rot
    if bevel>0:
        mod=o.modifiers.new('Worn carved edges','BEVEL');mod.width=bevel;mod.segments=1
        # flat shades, no custom normals needed
    return o
def beam(name,a,b,width,mat='Oak',depth=None):
    a,b=Vector(a),Vector(b);d=b-a;o=box(name,(a+b)*.5,(width,depth or width,d.length),mat,.012,repeat=1.6);o.rotation_euler=d.to_track_quat('Z','Y').to_euler();return o
def lathe(name,loc,prof,mat,sides=16,repeat=1.5,rough=0,smooth=False):
    verts=[]; faces=[];rng=random.Random(412)
    for z,r in prof:
        for j in range(sides):
            a=j*math.tau/sides; jitter=1+rough*rng.uniform(-1,1)
            verts.append((loc[0]+r*jitter*math.cos(a),loc[1]+r*jitter*math.sin(a),loc[2]+z))
    for i in range(len(prof)-1):
        for j in range(sides): faces.append((i*sides+j,i*sides+(j+1)%sides,(i+1)*sides+(j+1)%sides,(i+1)*sides+j))
    faces.append(tuple(reversed(range(sides))))
    faces.append(tuple((len(prof)-1)*sides+j for j in range(sides)))
    o=mesh(name,verts,faces,mat,repeat,smooth)
    # correct seamless UV wrapping across cylindrical sides
    uv=o.data.uv_layers.active
    for p in list(o.data.polygons)[:(len(prof)-1)*sides]:
        i,j=divmod(p.index,sides); circumference=math.tau*(prof[i][1]+prof[i+1][1])*.5
        for k,l in enumerate(p.loop_indices):
            uv.data[l].uv=((j+(k in (1,2)))*circumference/(sides*repeat),prof[i+(k in (2,3))][0]/repeat)
    return o
def arch_front(name,center,width,height,mat='Masonry',thick=.12,depth=.14):
    # pointed lancet arch in x-z plane, facing +Y. Center z is sill.
    x,y,z=center;rr=width/2;spring=height*.5; path=[(x-rr,z),(x-rr,z+spring)]
    for k in range(1,8):
        t=k/7;path.append((x-rr*(1-t),z+spring+(height-spring)*math.sin(t*math.pi/2)))
    for k in range(1,8):
        t=k/7;path.append((x+rr*t,z+spring+(height-spring)*math.cos(t*math.pi/2)))
    path.append((x+rr,z))
    for a,b in zip(path,path[1:]):beam(name,(a[0],y,a[1]),(b[0],y,b[1]),thick,mat,depth)
    return path
def window(x,y,z,w=.64,h=1.01,glowing=True):
    # Shaped glass mesh + frame and leadwork
    pts=[(x-w/2,y,z),(x+w/2,y,z),(x+w/2,y,z+h*.5),(x+w*.34,y,z+h*.72),(x,y,z+h),(x-w*.34,y,z+h*.72),(x-w/2,y,z+h*.5)]
    mesh('LancetGlass',pts,[tuple(range(7))],'WarmGlass' if glowing else 'DarkRecess')
    arch_front('CutStoneWindow',(x,y+.018,z),w,h,'Oak',.10,.11)
    beam('LeadVertical',(x,y+.045,z),(x,y+.045,z+h*.91),.045,'Iron')
    beam('LeadHorizontal',(x-w*.44,y+.045,z+h*.43),(x+w*.44,y+.045,z+h*.43),.045,'Iron')
    box('Windowsill',(x,y+.06,z-.045),(w+.22,.22,.09),'Masonry',.02)
def house():
    # crooked stone ground-floor and limewash timber second floor
    box('StoneFooting',(0,0,.17),(4.75,3.83,.34),'Masonry',.035)
    box('LowerMasonry',(0,0,1.08),(4.45,3.53,1.86),'Masonry',.025)
    box('UpperPlaster',(0,.035,2.73),(4.62,3.76,1.85),'Plaster',.035)
    for y in (-1.9,1.9):
        for z in (1.96,3.62): beam('WeatheredHorizontal',(-2.36,y,z),(2.36,y+.01,z+.05),.19)
        for x in (-2.28,-.79,.76,2.28):
            beam('CrookedTimber',(x-.045,y,1.94),(x+.04,y,3.65),.17)
        beam('DiagonalBrace',(-2.25,y,2.0),(-.78,y,3.65),.15)
        beam('DiagonalBrace',(2.25,y,2.0),(.78,y,3.65),.15)
    for x in (-2.34,2.34):
        for z in (1.97,3.63):beam('SideSill',(x,-1.9,z),(x,1.9,z),.17)
        for y in (-1.75,-.63,.65,1.72):beam('SideStud',(x,y,1.98),(x,y+.08,3.64),.17)
        beam('SideBrace',(x,-1.8,1.98),(x,-.63,3.64),.15);beam('SideBrace',(x,1.8,1.98),(x,.65,3.64),.15)
    # Actual sloping roof shell; ridge slightly skewed down length
    verts=[(-2.64,-2.16,3.55),(-2.55,2.2,3.57),(.12,2.13,5.78),(-.15,-2.17,5.95),(2.68,2.2,3.57),(2.63,-2.16,3.55)]
    o=mesh('CrookedSlateRoof',verts,[(0,1,2,3),(3,2,4,5)],'Slate',2.0)
    for i in range(2):
        p=o.data.polygons[i];uv=o.data.uv_layers.active
        for k,l in enumerate(p.loop_indices):uv.data[l].uv=([(0,0),(2,0),(2,1.55),(0,1.55)] if i==0 else [(0,1.55),(2,1.55),(2,0),(0,0)])[k]
    for y,ridge in [(1.925,.1),(-1.91,-.14)]:
        mesh('GablePlaster',[(-2.31,y,3.57),(2.31,y,3.57),(ridge,y,5.7)],[ (0,1,2) ],'Plaster')
        for a,b in [((-2.45,y,3.57),(ridge,y,5.8)),((ridge,y,5.8),(2.47,y,3.57)),((ridge,y,3.6),(ridge,y,5.73))]:beam('GableCarpentry',a,b,.19)
    for a,b in [(verts[0],verts[1]),(verts[1],verts[2]),(verts[2],verts[3]),(verts[3],verts[0]),(verts[2],verts[4]),(verts[4],verts[5]),(verts[5],verts[3])]:beam('RoofBargeboard',a,b,.12)
    # slate ridges and chipped gutter
    for i in range(10):
        t=i/10;z=3.58+(5.76-3.58)*t
        for sig in (-1,1):
            x=sig*(2.65*(1-t))+.05*t
            beam('RaisedSlateCourse',(x,-2.17,z+.025),(x+.07,2.13,z+.025),.055,'Slate')
    for y in (1.932,):
        window(-1.42,y,2.38,.68,.95);window(1.42,y,2.38,.68,.95);window(.05,y,3.95,.63,.91)
    # attached wooden shutters
    for x in (-1.96,-.92,.93,1.97):
        box('ClosedShutter',(x,1.97,2.88),(.22,.09,.82),'Oak',.016)
    # front oak arched door and steps
    box('DoorShadow',(0,1.797,.93),(1.20,.06,1.88),'DarkRecess')
    for i in range(5):
        x=(i-2)*.19;h=1.65-.18*(abs(i-2)/2)**2
        box('DoorPlank',(x,1.85,.30+h*.5),(.185,.10,h),'Oak',.012)
    arch_front('EntryArch',(0,1.94,.31),1.2,1.65,'Masonry',.19,.20)
    beam('DoorStrap',(-.47,1.965,.7),(.47,1.965,.7),.09,'Iron')
    beam('DoorStrap',(-.47,1.965,1.25),(.47,1.965,1.25),.09,'Iron')
    box('Handle',(.27,1.99,.95),(.10,.1,.17),'Gold',.025)
    box('Step',(0,2.14,.09),(1.4,.64,.18),'Masonry',.025)
    box('Step',(0,2.02,.23),(1.3,.36,.15),'Masonry',.018)
    # doorside lamp bracket
    beam('LampBracket',(-1.3,1.83,1.83),(-1.3,2.19,1.83),.06,'Iron')
    box('LampGlass',(-1.3,2.18,1.61),(.24,.24,.29),'WarmGlass',.022)
    for x in (-1.42,-1.18):
        for y in (2.06,2.30):beam('LampFrame',(x,y,1.46),(x,y,1.76),.035,'Iron')
    box('LampTop',(-1.3,2.18,1.8),(.32,.32,.10),'Iron',.025)
    box('Chimney',(-1.13,-.9,5.05),(.7,.65,1.6),'Masonry',.035)
    box('ChimneyCornice',(-1.13,-.9,5.83),(.83,.78,.18),'Masonry',.04)
    box('ChimneyPot',(-1.13,-.9,6.02),(.48,.44,.24),'Terracotta',.036)
def tower():
    # stepped cylindrical guard turret, flared base, Gothic conical spire and buttresses
    lathe('DrystoneTower',(0,0,0),[(0,2.2),(.35,2.24),(.52,2.06),(1.2,1.95),(6.22,1.78),(6.38,2.0),(6.7,2.02),(6.84,1.96)],'Masonry',24,2.15,.019)
    for z,r in [(1.15,2.00),(3.2,1.93),(6.23,2.05),(6.65,2.12)]:
        lathe('CarvedStringCourse',(0,0,z),[(0,r),(.11,r+.12),(.27,r+.07),(.3,r)],'Masonry',24,1.6)
    for i in range(12):
        a=i*math.tau/12;x,y=math.cos(a)*1.93,math.sin(a)*1.93
        o=box('CorniceCorbel',(x,y,5.98),(.25,.38,.43),'Masonry',.035);o.rotation_euler[2]=a+math.pi/2
    for i in range(6):
        a=i*math.tau/6;loc=(math.cos(a)*1.91,math.sin(a)*1.91,3.67)
        o=box('ArrowLoopBlack',loc,(.18,.075,.87),'DarkRecess');o.rotation_euler[2]=a-math.pi/2
    # front lancet at first-floor portal
    window(0,2.08,3.85,.8,1.2)
    box('EntryDoor',(0,2.19,.95),(1.1,.14,1.86),'Oak',.023)
    arch_front('GothicPortal',(0,2.30,.05),1.23,1.94,'Masonry',.19,.22)
    for a in (-.81,.81):
        box('Buttress',(a,2.08,.94),(.34,.43,1.9),'Masonry',.035)
    # Curved pointed roof with many uneven tile courses
    lathe('TerracottaSpire',(0,0,6.68),[(0,2.28),(.25,2.16),(.75,1.92),(1.4,1.53),(2.12,1.15),(2.9,.76),(3.65,.46),(4.28,.23),(4.74,.045)],'Terracotta',28,1.7,.025)
    for z,r in [(7.01,2.2),(7.54,1.93),(8.17,1.54),(8.84,1.20),(9.45,.84)]:
        lathe('TileRing',(0,0,z),[(0,r),(.08,r-.035)],'Terracotta',28,1.3)
    lathe('Finial',(0,0,11.37),[(0,.13),(.23,.17),(.33,.1),(.6,.045)],'Gold',10)
    mesh('TatteredCrimsonPennant',[(0,.02,11.95),(.73,.02,11.71),(.10,.04,11.52),(.57,.09,11.36),(0,.03,11.44)],[(0,1,2),(0,2,4),(2,3,4)],'Cloth')
def bridge():
    # 9m viaduct; actual cutout arch opening below road (not solid rectangular block)
    W=4.7;half=4.5;top=2.83;segments=20
    vs=[];fs=[]
    for j in range(segments+1):
        y=-half+9*j/segments
        ar=math.sqrt(max(0,1-(y/3.1)**2))*1.9 if abs(y)<3.1 else 0
        vs.extend([(-W/2,y,ar),(W/2,y,ar),(-W/2,y,top),(W/2,y,top)])
    for i in range(segments):
        a=i*4;b=a+4;fs.extend([(a,b,b+2,a+2),(a+1,a+3,b+3,b+1),(a,a+1,b+1,b),(a+2,b+2,b+3,a+3)])
    fs.extend([(0,2,3,1),(segments*4,segments*4+1,segments*4+3,segments*4+2)])
    mesh('ArchedViaduct',vs,fs,'Masonry',2.3)
    box('CobbleDeck',(0,0,2.91),(4.95,9,.20),'Cobble',.03,repeat=2.2)
    for x in (-2.35,2.35):
        box('Parapet',(x,0,3.35),(.25,9,.76),'Masonry',.032,repeat=1.75)
        box('ParapetCap',(x,0,3.76),(.37,9,.13),'Masonry',.035)
        for y in (-4.2,-2.1,0,2.1,4.2):
            box('ParapetPier',(x,y,3.50),(.54,.55,1.19),'Masonry',.04)
            box('PierCrown',(x,y,4.12),(.61,.65,.16),'Masonry',.04)
        # wedge-like voussoirs lining arch opening
        for i in range(15):
            a=math.pi*i/15;b=math.pi*(i+1)/15
            v=[(x+(.07 if x>0 else -.07),3.15*math.cos(a),1.9*math.sin(a)),(x+(.07 if x>0 else -.07),3.15*math.cos(b),1.9*math.sin(b)),(x+(.07 if x>0 else -.07),3.45*math.cos(b),2.19*math.sin(b)),(x+(.07 if x>0 else -.07),3.45*math.cos(a),2.19*math.sin(a))]
            mesh('ArchVoussoir',v,[(0,1,2,3)],'Masonry',.65)
def bottle(x,y,z,mat,scale=1):
    lathe('PotionFlask',(x,y,z),[(0,.09*scale),(.04,.12*scale),(.20*scale,.13*scale),(.29*scale,.045*scale),(.39*scale,.045*scale)],mat,10,.6)
    lathe('BottleStopper',(x,y,z+.38*scale),[(0,.06*scale),(.10*scale,.055*scale)],'Oak',9)
def potion():
    # Crooked stall, dark oak shelving, colourful potions and bronze-banded alchemy kettle
    box('ShopFooting',(0,0,.09),(4.35,3.2,.18),'Cobble',.035,repeat=2.1)
    for x in (-1.9,1.9):
        for y in (-1.3,1.22):
            beam('StallPost',(x,y,.18),(x+(.06 if y>0 else -.02),y,3.23 if y<0 else 2.78),.22)
        beam('Rafter',(x,-1.43,3.23),(x,1.48,2.78),.20)
        beam('Brace',(x,-1.27,.38),(x,1.2,1.45),.13)
    for i in range(10):
        x=-1.95+i*.43
        beam('AwningBoard',(x,-1.65,3.30),(x+.08,1.65,2.77),.48,'Slate',.16)
    # vendor counter with stonework plinths, shelving
    box('ServiceCounter',(-.3,.9,.92),(2.80,.61,.16),'Oak',.035)
    for x in (-1.55,.95):
        box('CounterTrestle',(x,.91,.49),(.29,.54,.83),'Oak',.033)
    beam('CounterCrossbar',(-1.5,.87,.44),(.96,.87,.44),.12)
    for x in (-1.55,0,1.55):
        beam('ShelfStiles',(x,-1.11,.49),(x,-1.11,2.5),.13)
    for z in (.70,1.31,1.91,2.50):
        box('PotionShelf',(0,-1.13,z),(3.36,.55,.12),'Oak',.024)
        for k in range(9):
            x=-1.45+k*.35+R.uniform(-.035,.035)
            bottle(x,-1.0,z+.064,R.choice(['PotionRed','PotionGreen','PotionPurple','PotionBlue']),R.uniform(.63,1.03))
    for j in range(6):
        bottle(-1.45+j*.32,.96,1.01,R.choice(['PotionBlue','PotionGreen','PotionPurple']),R.uniform(.75,1.1))
    # cauldron front right: leg plinth, kettle sculpted silhouette, rim, boiling liquid
    for i in range(3):
        a=i*math.tau/3;b=(1.27+.34*math.cos(a),.08+.34*math.sin(a),.24);beam('CauldronLeg',(1.27+.48*math.cos(a),.08+.48*math.sin(a),.12),b,.16,'Iron')
    lathe('AlchemyKettle',(1.27,.08,.23),[(0,.40),(.12,.54),(.29,.67),(.64,.63),(.75,.55),(.84,.58)],'Iron',20,1.2)
    lathe('BronzeKettleRim',(1.27,.08,1.01),[(0,.59),(.06,.65),(.12,.62)],'Copper',20)
    lathe('BoilingElixir',(1.27,.08,1.09),[(0,.53),(.013,.53)],'WaterGreen',20)
    # luminous bubbles, etched bands
    for i in range(12):
        a=i*math.tau/12;lathe('ElixirBubble',(1.27+math.cos(a)*.38,.08+math.sin(a)*.38,1.08),[(0,.04),(.08,.065),(.12,.008)],'PotionGreen',8)
    # candlelight
    for x in (-1.62,1.60):
        lathe('WaxCandle',(x,.9,1.01),[(0,.065),(.20,.057)],'Wax',9)
        lathe('CandleFlame',(x,.9,1.22),[(0,.025),(.10,.043),(.21,0)],'Flame',8)
    box('ShopSign',(0,1.53,2.54),(1.41,.13,.45),'Oak',.07)
    # crescent stamped symbol
    for p in range(10):
        a=math.pi*.3+(p/10)*math.pi*1.4;b=math.pi*.3+((p+1)/10)*math.pi*1.4
        beam('AlchemyMoonGlyph',(.2*math.cos(a),1.61,2.54+.16*math.sin(a)),(.2*math.cos(b),1.61,2.54+.16*math.sin(b)),.045,'Gold',.035)
def cobbles():
    box('Underlay',(0,0,.035),(4,4,.07),'Moss',.02,repeat=2)
    for i in range(11):
        for j in range(10):
            x=-1.81+j*.4+(i%2)*.1; y=-1.81+i*.35
            if x>1.85:continue
            w=R.uniform(.33,.38);l=R.uniform(.27,.33);h=R.uniform(.07,.115)
            o=box('UnevenPathStone',(x+R.uniform(-.017,.017),y+R.uniform(-.02,.02),.065+h/2),(w,l,h),'Cobble',.035,repeat=.7)
            o.rotation_euler[2]=R.uniform(-.09,.09)
def cliff():
    # Tall fractured ridged rocks, irregular layered octagonal profiles.
    for i in range(7):
        a=i*math.tau/7;r=R.uniform(1.0,2.3);x,y=r*math.cos(a),r*math.sin(a)
        h=R.uniform(4.2,8);base=R.uniform(.75,1.32)
        lathe('JaggedBasaltColumn',(x,y,0),[(0,base*1.3),(.8,base),(h*.42,base*.89),(h*.75,base*.72),(h*.93,base*.49),(h,base*.08)],'CliffRock',7,2.1,.16)
    lathe('MainCrag',(0,0,0),[(0,2.1),(1.2,1.8),(3.4,1.55),(6.1,1.32),(7.2,.76),(7.9,.15)],'CliffRock',8,2.6,.14)
    for i in range(8):
        a=i*math.tau/8;r=R.uniform(2.4,3);x,y=r*math.cos(a),r*math.sin(a)
        lathe('BrokenScree',(x,y,0),[(0,.65),(.32,.55),(.68,.42),(.96,.12)],'Moss',7,.8,.2)
def mushroom():
    for i,(x,y,s) in enumerate([(0,0,1),(.40,-.18,.69),(-.36,.19,.60)]):
        lathe('FungalStem',(x,y,0),[(0,.13*s),(.20*s,.12*s),(.5*s,.09*s),(.7*s,.17*s),(.82*s,.15*s)],'MushroomStem',12,.8,.09)
        lathe('FungalCap',(x,y,.69*s),[(0,.15*s),(.018,.49*s),(.11*s,.55*s),(.22*s,.46*s),(.35*s,.28*s),(.40*s,.045*s)],'MushroomCap',14,.8,.05,True)
        lathe('FungalGill',(x,y,.67*s),[(0,.13*s),(.055*s,.49*s),(.09*s,.49*s)],'MushroomStem',14,.6)
        # tiny pale speckles, not neon
        for j in range(7):
            a=j*math.tau/7;r=.32*s
            lathe('PaleSpore',(x+r*math.cos(a),y+r*math.sin(a),.93*s),[(0,.026*s),(.015*s,.026*s)],'MushroomStem',6)
def foliage():
    # clustered broadleaf ferns, modeled stems and paired tapered leaves
    for j in range(7):
        a=j*math.tau/7;dx,dy=math.cos(a),math.sin(a)
        for i in range(8):
            t=i/8; q=(i+1)/8; z=.15+.68*math.sin(t*math.pi*.86);z2=.15+.68*math.sin(q*math.pi*.86)
            p=(dx*t*.8,dy*t*.8,z);p2=(dx*q*.8,dy*q*.8,z2);beam('FernStem',p,p2,.017,'Moss')
            for sign in (-1,1):
                px=-dy*sign;py=dx*sign; w=.22*(1-t)+.04
                mesh('Frond',[(p[0],p[1],p[2]),(p[0]+px*w*.6,p[1]+py*w*.6,p[2]+.07),(p[0]+dx*.12+px*w,p[1]+dy*.12+py*w,p[2]-.03),(p2[0],p2[1],p2[2])],[(0,1,2,3)],'Moss',.5)
def export(name,fn):
    clear();fn()
    # apply bevels and consolidate by material, reducing draw call count.
    obs=[o for o in bpy.context.scene.objects if o.type=='MESH']
    for o in obs:
        bpy.ops.object.select_all(action='DESELECT');o.select_set(True);bpy.context.view_layer.objects.active=o
        for mod in list(o.modifiers):
            try:bpy.ops.object.modifier_apply(modifier=mod.name)
            except RuntimeError:pass
    buckets={}
    for o in obs:buckets.setdefault(o.data.materials[0].name,[]).append(o)
    for mat,objs in buckets.items():
        bpy.ops.object.select_all(action='DESELECT')
        for o in objs:o.select_set(True)
        bpy.context.view_layer.objects.active=objs[0]
        if len(objs)>1:bpy.ops.object.join()
        bpy.context.object.name=name+'__'+mat
        bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
    bpy.ops.object.select_all(action='SELECT')
    bpy.ops.export_scene.gltf(filepath=str(OUT/(name+'.glb')),export_format='GLB',export_yup=True,export_apply=True,export_texcoords=True,export_normals=True,export_materials='EXPORT')
    allverts=[o.matrix_world@Vector(c) for o in bpy.context.scene.objects if o.type=='MESH' for c in o.bound_box]
    mins=[min(v[i] for v in allverts) for i in range(3)];maxs=[max(v[i] for v in allverts) for i in range(3)]
    polygons=sum(len(o.data.polygons) for o in bpy.context.scene.objects if o.type=='MESH')
    print('ASSET',name,'GODOT_BOUNDS',tuple(round(maxs[i]-mins[i],2) for i in (0,2,1)),'FACES',polygons,flush=True)
setup()
for name,fn in [('house',house),('tower',tower),('bridge',bridge),('potion_shop',potion),('cobble',cobbles),('cliff',cliff),('mushroom',mushroom),('foliage',foliage)]:
    export(name,fn)
