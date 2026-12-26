"""Original Eclipse of Ash character authoring in Blender 4.x.
All geometry and UV texture colors are generated from scratch. Blender +Y
is converted to glTF/Godot -Z. Every model is metre-scale with a foot origin.
Run blender --background --python art/actors_blender.py -- assets/actors.
"""
import bpy, math, random, sys, os
from mathutils import Vector, Quaternion
from math import pi, sin, cos
import numpy as np
random.seed(53)
OUT=os.path.abspath(sys.argv[sys.argv.index('--')+1]) if '--' in sys.argv else os.path.abspath('assets/actors')
os.makedirs(OUT, exist_ok=True)

def reset():
    bpy.ops.object.select_all(action='SELECT')
    bpy.ops.object.delete(use_global=False)
    for d in tuple(bpy.data.meshes):
        if d.users==0: bpy.data.meshes.remove(d)

def mat(name,base,pattern='metal',metallic=0,rough=.84,emit=0):
    """Real image texture (128px) with pixel-grain, grain lines, weathering and chipped marks."""
    seed=sum(ord(ch)*(i+1) for i,ch in enumerate(name))+136; r=np.random.default_rng(seed)
    N=128; X,Y=np.meshgrid(np.arange(N),np.arange(N))
    noise=r.normal(0,.09,(N,N)); broad=np.zeros((N,N))
    for q in [6,12,24,36]:
        layer=r.random((q,q))
        broad+=(layer[(Y*q//N)%q,(X*q//N)%q]-.5)*(.16 if q<14 else .08)
    p=.94+noise*.50+broad
    if pattern=='metal':
        p+=.095*np.sin(X*.28+Y*.06)+.045*np.sin(Y*1.2)
        for _ in range(30):
            x=int(r.integers(0,N)); y=int(r.integers(0,N)); l=int(r.integers(2,17))
            xx=(x+np.arange(l))%N; yy=(y+np.arange(l)//3)%N
            p[yy,xx]+=r.uniform(.15,.37)
    elif pattern in ('cloth','leather','horse'):
        p+=.06*np.sin(X*pi)+.08*np.sin(Y*.38)*np.sin(X*1.3)+.09*np.cos(X*.51)
        p-=.19*(np.sin((X+.3*np.sin(Y*.13))*.25)>.94)
    elif pattern=='skin':
        p+=.08*np.sin(X*.3+Y*.21)+.09*np.sin(X*.19-Y*.4)
    elif pattern=='bone':
        p+=.06*np.sin(Y*.27)+.12*np.sin(Y*.15+X*.62)
    img=bpy.data.images.new(name+'_Painted', width=N, height=N, alpha=False)
    arr=np.ones((N,N,4),dtype=np.float32)
    for i,v in enumerate(base): arr[:,:,i]=np.clip(v*p+noise*.017,0,1)
    img.pixels.foreach_set(arr.reshape(-1)); img.pack()
    ma=bpy.data.materials.new(name); ma.diffuse_color=(*base,1); ma.use_nodes=True
    nd=ma.node_tree.nodes; pbs=nd.get('Principled BSDF')
    pbs.inputs['Roughness'].default_value=rough; pbs.inputs['Metallic'].default_value=metallic
    tex=nd.new('ShaderNodeTexImage'); tex.image=img; tex.interpolation='Closest'; tex.extension='REPEAT'
    ma.node_tree.links.new(tex.outputs['Color'],pbs.inputs['Base Color'])
    if emit:
        pbs.inputs['Emission Color'].default_value=(*base,1); pbs.inputs['Emission Strength'].default_value=emit
    return ma

M={
 'steel':mat('Weathered iron',(0.25,.29,.35),'metal',.54,.66),
 'steel_dark':mat('Blackened steel',(.11,.135,.18),'metal',.55,.75),
 'steel_edge':mat('Tempered edges',(.53,.56,.60),'metal',.65,.48),
 'bronze':mat('Ancient ochre brass',(.42,.25,.095),'metal',.52,.74),
 'leather':mat('Burnished sable leather',(.16,.102,.07),'leather',.07,.9),
 'black':mat('Ash velvet',(.07,.06,.08),'cloth',0,.95),
 'cape':mat('Faded midnight carmine',(.22,.065,.09),'cloth',0,.98),
 'blue':mat('Astral indigo wool',(.10,.125,.39),'cloth',0,.93),
 'purple':mat('Amethyst velvet',(.235,.125,.39),'cloth',0,.93),
 'trim':mat('Antique gold thread',(.52,.34,.125),'cloth',.18,.77),
 'wood':mat('Dark wood',(.19,.10,.05),'leather',0,.98),
 'bone':mat('Old ivory',(.45,.40,.29),'bone',0,.86),
 'skin':mat('Slate fiend skin',(.20,.22,.245),'skin',0,.86),
 'hide':mat('Dappled charcoal hide',(.115,.126,.15),'horse',0,.86),
 'mane':mat('Storm horse mane',(.047,.05,.068),'cloth',0,.94),
 'amber':mat('Eclipse ember',(.91,.32,.055),'metal',.02,.39,1.5),
 'cyan':mat('Alchemical emerald',(.08,.59,.33),'metal',.18,.35,1.6),
 'fiend_eye':mat('Fiend red eye',(.90,.055,.015),'metal',.03,.4,2.4),
}

def group(name, p=(0,0,0),parent=None):
    ob=bpy.data.objects.new(name,None); bpy.context.collection.objects.link(ob); ob.location=p
    if parent:
        bpy.context.view_layer.update(); ob.parent=parent; ob.matrix_parent_inverse=parent.matrix_world.inverted()
    return ob
def attach(ob,parent):
    if parent:
        bpy.context.view_layer.update()
        ob.parent=parent; ob.matrix_parent_inverse=parent.matrix_world.inverted()
    return ob

def mesh(name,verts,faces,material,parent=None,uvs=None,smooth=False):
    me=bpy.data.meshes.new(name); me.from_pydata(verts,[],faces); me.update()
    ob=bpy.data.objects.new(name,me); bpy.context.collection.objects.link(ob); ob.data.materials.append(M[material] if isinstance(material,str) else material)
    uv=me.uv_layers.new(name='UVMap')
    if uvs:
        for i,p in enumerate(me.polygons):
            for j,idx in enumerate(p.loop_indices): uv.data[idx].uv=uvs[i][j]
    else:
        for p in me.polygons:
            for idx in p.loop_indices:
                v=me.vertices[me.loops[idx].vertex_index].co
                uv.data[idx].uv=((v.x*1.5+v.y*.35)%1,(v.z*1.7+v.y*.18)%1)
    for poly in me.polygons: poly.use_smooth=smooth
    return attach(ob,parent)

def loft(name,rings,mat,parent,n=12,phase=0,fold=0,smooth=True):
    """Elliptical body section rings: cx, cy, z, x-radius, y-radius; draped fold mode."""
    verts=[]; faces=[]; uvs=[]
    for j,(cx,cy,z,rx,ry) in enumerate(rings):
        for i in range(n):
            a=i*2*pi/n+phase
            ripple=1+fold*(.5*sin(5*a+j*.2)+.5*cos(7*a-j*.21))
            dz=fold*.035*sin(i*2.1+j*.8) if j==0 else 0
            verts.append((cx+cos(a)*rx*ripple,cy+sin(a)*ry*ripple,z+dz))
    for j in range(len(rings)-1):
        for i in range(n):
            k=(i+1)%n
            faces.append((j*n+i,j*n+k,(j+1)*n+k,(j+1)*n+i))
            uvs.append(((i/n,j/(len(rings)-1)),((i+1)/n,j/(len(rings)-1)),((i+1)/n,(j+1)/(len(rings)-1)),(i/n,(j+1)/(len(rings)-1))))
    faces.append(tuple(reversed(range(n)))); uvs.append(tuple((.5+.48*cos(i*2*pi/n),.5+.48*sin(i*2*pi/n)) for i in reversed(range(n))))
    faces.append(tuple(range((len(rings)-1)*n,len(rings)*n))); uvs.append(tuple((.5+.48*cos(i*2*pi/n),.5+.48*sin(i*2*pi/n)) for i in range(n)))
    return mesh(name,verts,faces,mat,parent,uvs,smooth)

def segment(name,points,radii,ma,parent,n=10,smooth=True):
    """Smooth tapered organic limb along arbitrary points, with explicit radial UVs."""
    vs=[]; fs=[]; us=[]
    for i,p in enumerate(points):
        p=Vector(p); tang=Vector(points[min(i+1,len(points)-1)])-Vector(points[max(i-1,0)])
        tang.normalize(); ref=Vector((0,0,1)) if abs(tang.z)<.93 else Vector((1,0,0))
        a=tang.cross(ref).normalized(); b=tang.cross(a).normalized()
        r=radii[i]; ra,rb=(r,r) if isinstance(r,(int,float)) else r
        for j in range(n): vs.append(tuple(p+a*(ra*cos(j*2*pi/n))+b*(rb*sin(j*2*pi/n))))
    for i in range(len(points)-1):
        for j in range(n):
            q=(j+1)%n;fs.append((i*n+j,i*n+q,(i+1)*n+q,(i+1)*n+j));us.append(((j/n,i/(len(points)-1)),((j+1)/n,i/(len(points)-1)),((j+1)/n,(i+1)/(len(points)-1)),(j/n,(i+1)/(len(points)-1))))
    fs.append(tuple(reversed(range(n))));us.append(tuple((.5+.48*cos(j*2*pi/n),.5+.48*sin(j*2*pi/n)) for j in reversed(range(n))))
    fs.append(tuple(range((len(points)-1)*n,len(points)*n)));us.append(tuple((.5+.48*cos(j*2*pi/n),.5+.48*sin(j*2*pi/n)) for j in range(n)))
    return mesh(name,vs,fs,ma,parent,us,smooth)

def ellipsoid(name,p,s,ma,parent,detail=2):
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=detail,radius=1,location=p)
    o=bpy.context.object; o.name=name; o.scale=s; bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
    o.data.materials.append(M[ma])
    for poly in o.data.polygons: poly.use_smooth=True
    return attach(o,parent)
def ring(name,p,major,minor,ma,parent,rot=(0,0,0),n=16):
    bpy.ops.mesh.primitive_torus_add(major_segments=n,minor_segments=5,location=p,major_radius=major,minor_radius=minor,rotation=rot)
    o=bpy.context.object;o.name=name;o.data.materials.append(M[ma])
    for poly in o.data.polygons: poly.use_smooth=True
    return attach(o,parent)
def poly_plate(name,outline,yin,yout,ma,parent):
    # Front/back extruded silhouette, contour chamfer through scaled inner front surface
    n=len(outline); cx=sum(v[0] for v in outline)/n; cz=sum(v[1] for v in outline)/n
    vs=[(x,yin,z) for x,z in outline]+[(x,yout-.012,z) for x,z in outline]+[(cx+(x-cx)*.94,yout,cz+(z-cz)*.94) for x,z in outline]
    fs=[tuple(reversed(range(n))),tuple(range(2*n,3*n))]
    for i in range(n):
        j=(i+1)%n;fs += [(i,j,n+j,n+i),(n+i,n+j,2*n+j,2*n+i)]
    return mesh(name,vs,fs,ma,parent,smooth=False)
def cloth_panel(name,rows,ma,parent):
    # Rows list (z,width,back-y). Jagged free edge and individual fabric folds.
    n=14; vs=[];fs=[];uv=[]
    for j,(z,w,y) in enumerate(rows):
        for i in range(n+1):
            u=i/n*2-1
            dz=(.05*sin(i*3.8)+.035*cos(i*1.7)) if j==len(rows)-1 else .012*sin(i*1.33+j)
            vs.append((u*w,y+.055*cos(u*9.3+j*.33)+.04*u*u,z+dz))
    for j in range(len(rows)-1):
        for i in range(n):
            a=j*(n+1)+i;b=a+n+1
            fs.append((a,a+1,b+1,b));uv.append(((i/n,j/(len(rows)-1)),((i+1)/n,j/(len(rows)-1)),((i+1)/n,(j+1)/(len(rows)-1)),(i/n,(j+1)/(len(rows)-1))))
    return mesh(name,vs,fs,ma,parent,uv,True)
def rivets(name,ps,ma,parent,r=.014):
    for j,p in enumerate(ps):ellipsoid(name+f'_{j}',p,(r,r*.75,r),ma,parent,1)
def bladesword(parent,x,y,z):
    # A slab graven greatsword, pointed taper tip, separately named root for sheathing.
    s=group('Sword',(x,y,z),parent)
    # sword is downward in idle grip, fore of right hand. Blade spine bevel and symmetrical cutting edge.
    outline=[(x-.105,z-.12),(x-.13,z-.34),(x-.105,z-1.03),(x,z-1.19),(x+.105,z-1.03),(x+.13,z-.34),(x+.105,z-.12)]
    poly_plate('Graven slab blade',outline,y-.044,y+.043,'steel_edge',s)
    poly_plate('Blackened fuller',[(x-.055,z-.22),(x-.06,z-.37),(x-.05,z-.97),(x,z-1.09),(x+.05,z-.97),(x+.06,z-.37),(x+.055,z-.22)],y+.04,y+.052,'steel',s)
    segment('Crossguard',[(x-.17,y,z-.11),(x-.10,y,z-.07),(x,y,z-.045),(x+.10,y,z-.07),(x+.17,y,z-.11)],[.019,.028,.035,.028,.019],'bronze',s,8)
    segment('Wrapped hilt',[(x,y,z-.04),(x,y,z+.17)],[.032,.031],'leather',s,10)
    for i in range(6):ring('Hilt binding', (x,y,z-.015+i*.03),.031,.006,'steel_dark',s)
    ellipsoid('Pommel',(x,y,z+.18),(.047,.043,.055),'bronze',s,1)
    return s

def hero():
    reset(); root=group('Ironbound')
    torso=group('Torso',(0,0,.97),root)
    loft('Under tunic',[(0,0,.88,.18,.125),(0,0,1.05,.20,.14),(0,0,1.28,.255,.148),(0,0,1.51,.22,.135)],'black',torso)
    loft('Forged cuirass',[(0,0,1.04,.19,.135),(0,0,1.16,.21,.145),(0,.014,1.37,.25,.155),(0,.002,1.53,.23,.13)],'steel_dark',torso,14)
    poly_plate('Faceted central breast',[(0,1.5),(-.17,1.49),(-.23,1.35),(-.17,1.14),(0,1.07),(.17,1.14),(.23,1.35),(.17,1.49)],.136,.191,'steel',torso)
    poly_plate('Chest heraldry',[(0,1.42),(-.07,1.32),(0,1.19),(.07,1.32)],.19,.21,'bronze',torso)
    poly_plate('Ash heraldry inset',[(0,1.385),(-.034,1.32),(0,1.23),(.034,1.32)],.209,.216,'steel_dark',torso)
    for i in range(3): loft('Overlapping abdominal lame '+str(i),[(0,0,1.04+i*.065,.19+i*.009,.147),(0,0,1.08+i*.065,.205+i*.008,.16)],'steel',torso,12)
    loft('Leather sword belt',[(0,0,.965,.219,.158),(0,0,1.03,.218,.159)],'leather',torso,14)
    ring('Brass belt buckle',(0,.169,.998),.051,.012,'bronze',torso,(pi/2,0,0),12)
    for k in [-1,1]:
        poly_plate('Hip tasset',[(k*.035,.96),(k*.205,.99),(k*.235,.82),(k*.165,.71),(k*.045,.79)],.12,.162,'steel',torso)
        rivets('Tasset rivet',[(k*.07,.167,.924),(k*.18,.167,.929)],'bronze',torso)
    # Cloak tied under shoulder armor; torn ragged outline and folds.
    cape=group('Cape',(0,-.13,1.49),torso)
    cloth_panel('Ragged oxblood cape',[(1.5,.25,-.13),(1.32,.28,-.2),(1.04,.29,-.25),(.66,.32,-.27),(.35,.35,-.3),(.14,.33,-.32)],'cape',cape)
    segment('Cape gold clasp',[(-.22,.02,1.495),(-.12,.14,1.49),(0,.17,1.45),(.12,.14,1.49),(.22,.02,1.495)],[.01,.012,.012,.012,.01],'bronze',torso,6)
    head=group('Head',(0,0,1.57),root)
    loft('Gorget',[(0,0,1.49,.135,.108),(0,0,1.59,.115,.10)],'steel_dark',head,12)
    loft('Visored helm',[(0,.012,1.565,.10,.102),(0,.004,1.65,.135,.13),(0,-.004,1.78,.137,.136),(0,-.015,1.90,.103,.106),(0,-.012,1.945,.044,.063),(0,-.012,1.95,.009,.015)],'steel',head,14)
    poly_plate('Armored jaw guard',[(-.114,1.59),(-.137,1.675),(-.13,1.76),(0,1.72),(.13,1.76),(.137,1.675),(.114,1.59),(0,1.57)],.083,.14,'steel_dark',head)
    poly_plate('Black visor slit',[(-.126,1.727),(-.116,1.761),(0,1.747),(.116,1.761),(.126,1.727),(0,1.708)],.137,.157,'black',head)
    for k in [-1,1]:
        poly_plate('Burning eye',[(k*.019,1.73),(k*.112,1.743),(k*.10,1.727),(k*.025,1.716)],.157,.161,'amber',head)
        for j in range(3):segment('Visor breath vent',[(k*(.032+j*.026),.145,1.649),(k*(.034+j*.025),.15,1.621)],[.006,.005],'black',head,5)
    segment('Helm crest ridge',[(0,.147,1.76),(0,.11,1.867),(0,.027,1.945),(0,-.08,1.89),(0,-.12,1.80)],[.013,.018,.021,.016,.01],'steel_edge',head,6)
    for k in [-1,1]:
        side='R' if k>0 else 'L'
        arm=group('Arm_'+side,(k*.27,0,1.43),root)
        segment('Upper arm '+side,[(k*.25,.0,1.43),(k*.32,-.006,1.33),(k*.345,.018,1.19)],[.096,.085,.074],'steel_dark',arm,10)
        # Scalloped shoulders layered plates
        for j in range(3):
            ellipsoid('Shoulder plate '+side+str(j),(k*(.265+j*.041),-.005,1.47-j*.047),(.13-j*.016,.13-j*.012,.103-j*.012),'steel' if j!=2 else 'steel_dark',arm,2)
        rivets('Shoulder studs '+side,[(k*.33,.118,1.47),(k*.39,.09,1.39)],'bronze',arm)
        fore=group('Forearm_'+side,(k*.345,.018,1.19),arm)
        ellipsoid('Elbow coupler '+side,(k*.345,.016,1.18),(.075,.073,.072),'bronze',fore,2)
        if k<0:
            # articulated, clearly distinct prosthetic iron arm
            segment('Prosthetic forged shell',[(k*.35,.022,1.17),(k*.36,.06,1.09),(k*.36,.075,.965)],[.075,.089,.063],'steel_edge',fore,10)
            for i in range(3):ring('Hydraulic ring', (k*.36,.06,1.14-i*.059),.077-i*.006,.012,'bronze',fore)
            for i in [-1,1]:segment('Hydraulic piston',[(k*.36+i*.068,.045,1.13),(k*.36+i*.056,.08,.973)],[.014,.012],'steel_dark',fore,6)
            # engraved vents and a small red core.
            ellipsoid('Mechanical core',(k*.36,.138,1.065),(.037,.016,.04),'amber',fore,2)
        else:
            segment('Leather vambrace',[(k*.344,.028,1.17),(k*.365,.065,1.08),(k*.36,.09,.965)],[.075,.088,.06],'leather',fore,10)
            poly_plate('Etched vambrace',[(k*.31,1.145),(k*.421,1.13),(k*.42,1.02),(k*.36,.976),(k*.305,1.02)],.11,.145,'steel',fore)
        hand=group('Hand_'+side,(k*.36,.10,.965),fore)
        ellipsoid('Gauntlet palm '+side,(k*.36,.112,.932),(.053,.047,.077),'steel' if k>0 else 'steel_edge',hand,2)
        for j in range(4):
            ellipsoid('Gauntlet fingers', (k*.36+(j-1.5)*.023,.138,.904),(.014,.032,.037),'steel_edge',hand,1)
        if k>0: 
            sw=bladesword(hand,k*.36,.17,.928)
            # tilt the sword in neutral pose, keeps tip just above ground and extends to side.
            sw.rotation_mode='XYZ';sw.rotation_euler[1]=math.radians(-40)
    for k in [-1,1]:
        side='R' if k>0 else 'L';leg=group('Leg_'+side,(k*.116,.0,.88),root)
        segment('Dense cloth thigh '+side,[(k*.115,0,.91),(k*.12,.0,.77),(k*.126,.015,.51)],[.108,.104,.081],'black',leg,11)
        poly_plate('Thigh plates '+side,[(k*.025,.86),(k*.209,.87),(k*.211,.63),(k*.13,.54),(k*.035,.65)],.068,.115,'steel_dark',leg)
        shin=group('Shin_'+side,(k*.125,.015,.51),leg)
        ellipsoid('Knee poleyn '+side,(k*.125,.079,.50),(.101,.078,.102),'steel',shin,2)
        segment('Greave shell '+side,[(k*.127,.006,.47),(k*.13,-.009,.34),(k*.13,.00,.16)],[.086,.085,.065],'steel_dark',shin,11)
        poly_plate('Greave shield '+side,[(k*.07,.44),(k*.20,.44),(k*.194,.23),(k*.13,.145),(k*.068,.23)],.05,.10,'steel',shin)
        ellipsoid('Boot '+side,(k*.13,.065,.075),(.09,.16,.077),'leather',shin,2)
        loft('Sabatons '+side,[(k*.13,.098,.04,.088,.145),(k*.13,.092,.105,.088,.133),(k*.13,.035,.157,.062,.078)],'steel',shin,10)
        for j in range(3):
            segment('Sabatons articulated band',[(k*.055,.105+j*.034,.079),(k*.13,.13+j*.034,.108),(k*.205,.105+j*.034,.079)],[.009,.009,.009],'steel_edge',shin,6)
    return root

def wizard():
    reset(); root=group('PotionWizard')
    torso=group('Torso',(0,0,.96),root)
    loft('Worn folded robe',[(0,0,.025,.31,.24),(0,-.012,.25,.29,.22),(0,-.018,.68,.235,.167),(0,-.02,.99,.17,.135),(0,-.008,1.27,.198,.14),(0,0,1.48,.25,.115)],'blue',torso,20,fold=.15)
    loft('Layered robe shoulders',[(0,0,1.32,.19,.145),(0,-.02,1.46,.31,.18),(0,.0,1.54,.14,.115)],'purple',torso,16,fold=.08)
    for k in [-1,1]:
        segment('Robe embroidered hem',[(k*.035,.175,1.45),(k*.11,.167,1.2),(k*.16,.154,.99),(k*.21,.196,.58),(k*.275,.244,.10)],[.016,.013,.015,.017,.016],'trim',torso,6)
    loft('Thread motifs',[(0,0,.055,.321,.247),(0,0,.104,.314,.242)],'trim',torso,20,fold=.15)
    loft('Rope waist sash',[(0,0,.95,.192,.146),(0,0,1.025,.19,.144)],'leather',torso,14)
    ring('Waist ring',(0,.157,.986),.048,.011,'bronze',torso,(pi/2,0,0),12)
    for i in range(3):
        x=-.13+i*.12
        ellipsoid('Potion bottle', (x,.176,.84),(.049,.049,.076),'cyan' if i==1 else 'purple',torso,2)
        segment('Vial neck',[(x,.173,.91),(x,.173,.94)],[.023,.019],'steel',torso,8)
        loft('Cork',[(x,.173,.937,.023,.023),(x,.173,.961,.019,.019)],'wood',torso,8)
    cape=group('Cape',(0,-.15,1.45),torso)
    cloth_panel('Wizard mantle',[(1.49,.27,-.095),(1.3,.30,-.18),(1.02,.29,-.19),(.68,.30,-.22),(.31,.33,-.21),(.08,.29,-.22)],'purple',cape)
    head=group('Head',(0,0,1.53),root)
    # Sculpted hood, empty central front dark pocket with face nestled in.
    ellipsoid('Mantle hood',(0,-.036,1.68),(.176,.158,.244),'blue',head,3)
    ellipsoid('Hood opening',(0,.105,1.65),(.122,.054,.15),'black',head,2)
    ellipsoid('Old mystic face',(0,.139,1.659),(.078,.043,.107),'skin',head,2)
    for k in [-1,1]:
        ellipsoid('Celestial eyes',(k*.034,.181,1.686),(.013,.006,.009),'amber',head,1)
        segment('Hood brocade seam',[(k*.11,.11,1.54),(k*.14,.105,1.69),(k*.105,.095,1.81),(0,.075,1.885)],[.013,.014,.012,.009],'trim',head,6)
    # Pointed hood apex swept behind, a separate folded mesh.
    loft('Swept hood cap',[(0,-.036,1.76,.145,.139),(0,-.061,1.845,.105,.099),(.016,-.092,1.94,.058,.058),(.043,-.135,2.02,.013,.023)],'blue',head,14,fold=.1)
    # beard strands
    for i in range(5):
        x=(i-2)*.022; segment('Silver beard lock',[(x,.163,1.61),(x,.196,1.545),(x*.4,.183,1.485+abs(i-2)*.01)],[.022,.019,.002],'bone',head,6)
    for k in [-1,1]:
        side='R' if k>0 else 'L'; a=group('Arm_'+side,(k*.24,0,1.44),root)
        end=(k*.35,.13,.93) if k>0 else (k*.34,.16,.98)
        segment('Hanging sleeve '+side,[(k*.23,0,1.43),(k*.30,.018,1.29),(k*.33,.09,1.095),end],[.12,.107,.134,.14],'blue',a,16)
        ring('Sleeve cuff',(end[0],end[1],end[2]+.023),.135,.013,'trim',a)
        ellipsoid('Hand '+side,(end[0],end[1]+.033,end[2]-.032),(.043,.047,.061),'skin',a,2)
    s=group('Staff',(.36,.2,.94),root)
    segment('Gnarled alchemy staff',[(.4,.20,.03),(.38,.22,.55),(.36,.20,.93),(.4,.19,1.28),(.35,.20,1.65),(.40,.21,1.92)],[.026,.032,.027,.025,.034,.042],'wood',s,9)
    for i in range(5):ring('Staff band',(.37,.2,1.28+i*.052),.038,.009,'bronze',s)
    for k in [-1,1]:segment('Staff ornamental forks',[(.40,.21,1.67),(.40+k*.14,.20,1.83),(.40+k*.125,.21,2.02),(.40+k*.06,.21,2.05)],[.02,.024,.018,.008],'bronze',s,7)
    ellipsoid('Translucent spellstone',(.40,.21,1.95),(.083,.083,.12),'cyan',s,2)
    return root

def horse():
    reset();root=group('Warhorse')
    body=group('Body',(0,0,1.04),root)
    # body as horizontal segmented ellipsoid from rear to forward
    segment('Heavy horse barrel',[(0,-.94,1.10),(0,-.71,1.1),(0,-.28,1.04),(0,.12,1.10),(0,.49,1.16),(0,.70,1.18)],[(.05,.09),(.30,.32),(.35,.37),(.32,.33),(.27,.28),(.08,.115)],'hide',body,20)
    ellipsoid('Haunches',(0,-.63,1.11),(.35,.39,.36),'hide',body,3)
    # neck, chest, head, ears
    neck=group('Neck',(0,.43,1.16),body)
    segment('Raised muscled neck',[(0,.47,1.15),(0,.57,1.37),(0,.67,1.56),(0,.73,1.82)],[(.25,.285),(.23,.22),(.17,.18),(.12,.12)],'hide',neck,16)
    head=group('Head',(0,.73,1.81),neck)
    segment('Long equine face',[(0,.73,1.86),(0,.81,1.83),(0,.94,1.70),(0,1.08,1.57),(0,1.22,1.52)],[(.09,.08),(.17,.16),(.151,.14),(.117,.12),(.10,.105)],'hide',head,16)
    ellipsoid('Soft muzzle',(0,1.21,1.50),(.132,.16,.11),'mane',head,2)
    for k in [-1,1]:
        segment('Pricked ear',[(k*.102,.72,1.90),(k*.15,.72,2.035),(k*.16,.755,2.126)],[.075,.039,.005],'hide',head,9)
        ellipsoid('Equine eye',(k*.15,.85,1.82),(.018,.025,.025),'amber',head,1)
        ellipsoid('Nostril',(k*.09,1.31,1.53),(.035,.023,.024),'black',head,2)
        segment('Cheek bridle',[(k*.12,.76,1.94),(k*.165,.84,1.805),(k*.12,1.04,1.56),(k*.12,1.25,1.56)],[.022,.023,.018,.018],'leather',head,8)
        ring('Bridle buckle',(k*.156,.89,1.77),.037,.009,'bronze',head,(0,pi/2,0),10)
    poly_plate('Armored chamfron',[(-.103,1.903),(-.13,1.81),(-.07,1.69),(0,1.58),(.07,1.69),(.13,1.81),(.103,1.903)],.89,.97,'steel',head)
    # flowing mane - tapered ribbons/locks
    for j in range(8):
        z=1.86-j*.085; y=.635-j*.019
        segment('Mane tress '+str(j),[(0,y,z),(-.075,y-.06,z-.04),(-.16,y-.1,z-.16),(-.19,y-.13,z-.23)],[.073,.064,.035,.006],'mane',neck,8)
    # saddle and saddle cloth, body barding shaped panels
    ellipsoid('Saddle cloth',(0,-.11,1.36),(.345,.435,.09),'cape',body,2)
    ellipsoid('Deep leather saddle',(0,-.13,1.44),(.27,.35,.09),'leather',body,2)
    for yz in [(-.43,1.49),(.19,1.49)]:ellipsoid('Saddle valance',(0,yz[0],yz[1]),(.24,.07,.10),'leather',body,2)
    for side in [-1,1]:
        for i in range(4):
            p=[(side*.29,-.66+i*.23,1.38),(side*.37,-.62+i*.23,1.18),(side*.30,-.59+i*.23,.89)]
            segment('Layered horse flank barding',p,[.105,.115,.052],'steel_dark' if i%2 else 'steel',body,10)
        segment('Stirrup strap',[(side*.26,-.09,1.43),(side*.36,-.07,1.21),(side*.39,-.06,1.05)],[.021,.02,.02],'leather',body,6)
        ring('Iron stirrup',(side*.39,-.06,1.03),.066,.013,'steel_edge',body,(0,pi/2,0),12)
    # four distinct articulated leg groups left/right and front/rear
    for front, y in [(True,.43),(False,-.65)]:
        for k in [-1,1]:
            side='R' if k>0 else 'L'; name=('Front' if front else 'Hind')+'_'+side
            x=k*.205; leg=group('Leg_'+name,(x,y,1.07),root)
            if front:
                pts=[(x,y,1.08),(x,y+.04,.78),(x,y-.045,.46),(x,y+.035,.17)]
                rr=[.132,.105,.07,.05]
            else:
                pts=[(x,y,1.09),(x,y+.14,.75),(x,y-.13,.47),(x,y-.02,.17)]
                rr=[.155,.118,.067,.049]
            segment('Equine limb '+name,pts,rr,'hide',leg,12)
            ellipsoid('Knee coupler '+name,pts[2],(.073,.071,.079),'steel_dark',leg,2)
            hp=pts[-1]
            loft('Ironshod hoof '+name,[(hp[0],hp[1]+.018,.022,.076,.102),(hp[0],hp[1]+.012,.086,.077,.1),(hp[0],hp[1],.165,.055,.057)],'black',leg,10)
            loft('Iron hoof rim',[(hp[0],hp[1]+.018,.02,.078,.104),(hp[0],hp[1]+.018,.045,.078,.104)],'steel_edge',leg,10)
    tail=group('Tail',(0,-.88,1.24),body)
    for j in range(5):
        x=(j-2)*.037
        segment('Tail tress',[(0,-.9,1.26),(x,-1.08,1.15),(x*1.1,-1.13,.83),(x*.65,-1.11,.54+abs(j-2)*.028)],[.065,.057,.042,.006],'mane',tail,8)
    return root

def enemy():
    reset();root=group('ShadowFiend')
    torso=group('Torso',(0,-.035,.96),root)
    # muscular hunched body in torn leather
    loft('Ribbed hide',[(0,-.025,.86,.177,.133),(0,-.025,1.04,.205,.15),(0,-.012,1.28,.27,.18),(0,.03,1.45,.30,.155),(0,.054,1.53,.125,.105)],'skin',torso,14)
    ellipsoid('Curved spine',(0,-.13,1.24),(.13,.09,.26),'steel_dark',torso,2)
    for k in [-1,1]:
        ellipsoid('Pectoral ridge',(k*.12,.139,1.37),(.153,.076,.12),'skin',torso,2)
        for j in range(3):
            segment('Rib bone armor',[(k*.035,.164,1.24-j*.071),(k*.12,.19,1.24-j*.074),(k*.21,.13,1.27-j*.07)],[.027,.027,.012],'bone' if j==0 else 'steel_dark',torso,8)
    loft('Ragged skirt',[(0,0,.64,.24,.165),(0,-.018,.87,.235,.161),(0,-.023,1.02,.20,.152)],'leather',torso,13,fold=.19)
    loft('Rusted belly belt',[(0,-.02,.96,.225,.173),(0,-.02,1.03,.222,.169)],'steel_dark',torso,12)
    ring('Stolen talisman',(0,.162,1.0),.055,.012,'bronze',torso,(pi/2,0,0),10)
    head=group('Head',(0,.065,1.48),root)
    # craggy horned skull
    loft('Fiend skull',[(0,.076,1.477,.108,.106),(0,.1,1.57,.147,.137),(0,.063,1.714,.161,.151),(0,.02,1.803,.139,.118),(0,.0,1.84,.062,.065)],'skin',head,13)
    poly_plate('Dark snarl opening',[(-.112,1.565),(-.09,1.595),(0,1.584),(.09,1.595),(.112,1.565),(.065,1.514),(0,1.504),(-.065,1.514)],.19,.236,'black',head)
    for j in range(7):
        x=(j-3)*.026
        segment('Jagged teeth',[(x,.235,1.584),(x,.246,1.552-abs(j-3)*.004)],[.011,.0015],'bone',head,6)
    for k in [-1,1]:
        ellipsoid('Eye socket',(k*.066,.191,1.695),(.051,.027,.044),'black',head,2)
        ellipsoid('Fiend eye',(k*.066,.222,1.699),(.023,.011,.013),'fiend_eye',head,2)
        segment('Bony brow',[(k*.008,.19,1.738),(k*.07,.219,1.749),(k*.136,.159,1.744)],[.022,.032,.017],'bone',head,8)
        segment('Rising curved horn',[(k*.11,-.005,1.766),(k*.195,-.027,1.83),(k*.236,-.054,1.945),(k*.20,-.02,2.085)],[.072,.062,.042,.003],'bone',head,10)
        segment('Cheek fang',[(k*.106,.15,1.617),(k*.145,.158,1.55),(k*.145,.195,1.49)],[.033,.024,.0015],'bone',head,7)
        side='R' if k>0 else 'L';arm=group('Arm_'+side,(k*.27,.04,1.43),root)
        segment('Heavy upper arm',[(k*.25,.024,1.44),(k*.35,.01,1.31),(k*.405,.04,1.14)],[.137,.132,.103],'skin',arm,12)
        ellipsoid('Shoulder carapace',(k*.30,-.01,1.46),(.18,.13,.144),'steel_dark',arm,2)
        for j in range(3):segment('Shoulder thorn',[(k*(.26+j*.055),-.025,1.50-j*.025),(k*(.29+j*.065),-.034,1.65-j*.065)],[.043,.002],'bone',arm,7)
        f=group('Forearm_'+side,(k*.405,.04,1.14),arm)
        segment('Tapered claw forearm',[(k*.40,.02,1.15),(k*.445,.11,.98),(k*.43,.18,.77)],[.104,.127,.082],'skin',f,12)
        ellipsoid('Long claw palm',(k*.43,.19,.69),(.084,.065,.12),'skin',f,2)
        for j in range(4):
            x=k*.43+(j-1.5)*.044
            segment('Curved talon',[(x,.208,.66),(x,.23,.56),(x,.278,.512+abs(j-1.5)*.02)],[.024,.019,.002],'bone',f,7)
        leg=group('Leg_'+side,(k*.13,-.01,.87),root)
        segment('Fiend thigh',[(k*.135,-.01,.89),(k*.17,.017,.70),(k*.20,.07,.52)],[.123,.13,.106],'skin',leg,12)
        shin=group('Shin_'+side,(k*.20,.07,.52),leg)
        poly_plate('Bone kneecap',[(k*.085,.55),(k*.20,.63),(k*.293,.53),(k*.22,.43),(k*.093,.45)],.115,.165,'bone',shin)
        segment('Bent shin',[(k*.20,.065,.53),(k*.22,-.01,.31),(k*.21,.028,.12)],[.096,.102,.072],'skin',shin,12)
        ellipsoid('Fiend foot',(k*.21,.108,.065),(.116,.16,.068),'skin',shin,2)
        for j in range(3):
            x=k*.21+(j-1)*.065
            segment('Toe nail',[(x,.195,.08),(x,.278,.054)],[.036,.004],'bone',shin,7)
    return root

def export(name, fun):
    fun()
    bpy.context.view_layer.update()
    bpy.ops.object.select_all(action='SELECT')
    # Object coordinates preserve the native pivot groups; all artwork textures embedded.
    path=os.path.join(OUT,name+'.glb')
    bpy.ops.export_scene.gltf(filepath=path,export_format='GLB',use_selection=True,export_yup=True,export_apply=True,export_materials='EXPORT',export_animations=False,export_normals=True,export_texcoords=True)
    print('EXPORTED',path,os.path.getsize(path),'bytes','mesh objects',sum(o.type=='MESH' for o in bpy.context.scene.objects))
for name,fn in [('hero',hero),('wizard',wizard),('horse',horse),('enemy',enemy)]:
    export(name,fn)
