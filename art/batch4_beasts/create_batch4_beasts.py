"""Eclipse Blade Batch 4: original anatomical Blender creatures with real skin,
PBR materials, reusable limb rigs, authored idle/gait/attack/hit/death clips.
Six independent exportable creatures; no runtime procedural stand-ins.
"""
import bpy, math, random, os, sys, json, importlib.util
import numpy as np
from math import sin,cos,pi,tau
from mathutils import Vector
HERE=os.path.dirname(__file__);ROOT=os.path.abspath(os.path.join(HERE,'../..'));QA=os.path.join(ROOT,'QA','batch4_beasts')
spec=importlib.util.spec_from_file_location('pilot',os.path.join(ROOT,'art/pilot_models/create_slime_pilot.py'))
P=importlib.util.module_from_spec(spec);spec.loader.exec_module(P);P.QA=QA
random.seed(124)

class Creature:
    def __init__(self,slug):
        self.slug=slug;self.parts=[];self.bones={};self.groups={};self.height=1.;self.radius=1.
    def bone(self,name,a,b,parent=None,role='',sign=1):
        self.bones[name]=(a,b,parent,role,sign);return name
    def add(self,o,b='Body'):
        self.parts.append(o);self.groups[o.name]=b;return o
    def sphere(self,n,c,r,m,b='Body',seg=12,rings=7,smooth=True):
        return self.add(P.sphere(n,c,r,m,seg,rings,smooth),b)
    def crystal(self,n,c,s,m,b='Body',angle=0):
        return self.add(P.crystal(n,c,s,m,angle),b)
    def loft(self,n,sections,m,b='Body',sides=12,smooth=True,irregular=0.0,phase=0):
        """Continuous loft along curved anatomical cross sections, tapered
        elliptical rings with stable local frame and proper UV seams."""
        v=[];f=[]
        centers=[Vector(x[:3]) for x in sections]
        for i,sec in enumerate(sections):
            tangent=centers[min(i+1,len(centers)-1)]-centers[max(i-1,0)]
            if tangent.length<.001:tangent=Vector((0,0,1))
            tangent.normalize()
            # Global X cross axis for longitudinal Y/Z anatomical chains.
            right=Vector((1,0,0))-tangent*tangent.x
            if right.length<.02:right=Vector((0,1,0))-tangent*tangent.y
            right.normalize();up=right.cross(tangent).normalized()
            for j in range(sides):
                a=tau*j/sides
                wob=1+irregular*(.55*sin(3*a+i*1.9+phase)+.40*cos(5*a-i*.7))
                c=centers[i]+right*cos(a)*sec[3]*wob+up*sin(a)*sec[4]*wob
                v.append(tuple(c))
        for i in range(len(sections)-1):
            for j in range(sides):
                k=i*sides+j;k2=i*sides+(j+1)%sides
                f.append((k,k2,k2+sides,k+sides))
        v.extend([tuple(centers[0]),tuple(centers[-1])]);low=len(v)-2;hi=len(v)-1
        for j in range(sides):
            f.extend([(low,(j+1)%sides,j),(hi,(len(sections)-1)*sides+j,(len(sections)-1)*sides+(j+1)%sides)])
        o=P.mesh(n,v,f,m,smooth)
        # Correct orientation via signed mesh volume and consistent outward normals.
        import bmesh
        bm=bmesh.new();bm.from_mesh(o.data);bmesh.ops.recalc_face_normals(bm,faces=bm.faces);bm.to_mesh(o.data);bm.free()
        uv=o.data.uv_layers.new(name='Anatomical UV')
        for poly in o.data.polygons:
            ids=[o.data.loops[li].vertex_index for li in poly.loop_indices]
            uu=[(k%sides)/sides if k<low else .5 for k in ids]
            if max(uu)-min(uu)>.5:uu=[u+1 if u<.5 else u for u in uu]
            for li,k,u in zip(poly.loop_indices,ids,uu):
                uv.data[li].uv=(u,(k//sides)/(len(sections)-1) if k<low else (0 if k==low else 1))
        return self.add(o,b)
    def limb(self,n,a,z,r0,r1,m,b,sides=10,smooth=True,bend=None,irreg=.04):
        a=Vector(a);z=Vector(z);mid=(a+z)*.5+(Vector(bend) if bend else Vector((0,0,0)))
        sections=[(*a,r0*.69,r0*.72),(*(a.lerp(mid,.36)),r0,r0*.85),(*mid,(r0+r1)*.56,(r0+r1)*.48),(*(mid.lerp(z,.73)),r1*.91,r1*.88),(*z,r1*.64,r1*.69)]
        return self.loft(n,sections,m,b,sides,smooth,irreg)
    def horn(self,n,pts,radii,m,b='Head',sides=8):
        return self.loft(n,[(*p,r,r*.84) for p,r in zip(pts,radii)],m,b,sides,True,.035)
    def foot(self,n,pos,w,l,m,b,clawmat=None,claws=3):
        x,y,z=pos
        o=self.loft(n,[(x,y-l*.28,z+w*.32,w*.40,w*.23),(x,y,z+w*.27,w*.52,w*.33),(x,y+l*.34,z+w*.24,w*.47,w*.25),(x,y+l*.55,z+w*.22,w*.37,w*.19)],m,b,10,True,.05)
        if clawmat:
            for j in range(claws):
                xx=x+(j-(claws-1)/2)*w*.30
                self.horn(n+'_claw%d'%j,[(xx,y+l*.38,z+w*.12),(xx,y+l*.60,z+w*.09),(xx,y+l*.74,z+w*.05)],[w*.09,w*.065,.003],clawmat,b,6)
        return o

def textured(n,c,style,rough=.86,metal=0):
    """Small packed procedural diffuse maps exported as actual PBR textures."""
    m=P.mat(n,c,metal,rough,1,coat=.02);N=128;Y,X=np.mgrid[0:N,0:N];rng=np.random.default_rng(sum(map(ord,n)))
    # Tileable multiscale random field, no repeating sine stripes. Fur has
    # finely elongated texture cells, stone mottling spans several scales.
    def field(gx,gy):
        small=rng.random((gy,gx));u=X/N*gx;v=Y/N*gy
        ix=np.floor(u).astype(int)%gx;iy=np.floor(v).astype(int)%gy;dx=u%1;dy=v%1
        dx=dx*dx*(3-2*dx);dy=dy*dy*(3-2*dy)
        return (small[iy,ix]*(1-dx)+small[iy,(ix+1)%gx]*dx)*(1-dy)+(small[(iy+1)%gy,ix]*(1-dx)+small[(iy+1)%gy,(ix+1)%gx]*dx)*dy
    fleck=rng.random((N,N))
    if style=='fur':pattern=.46+.29*field(48,14)+.18*field(13,6)+.07*fleck
    elif style=='bark':pattern=.43+.28*field(30,7)+.20*field(9,4)+.09*fleck
    elif style=='stone':pattern=.44+.27*field(11,12)+.19*field(34,33)+.10*fleck
    else:pattern=.48+.23*field(13,11)+.18*field(38,37)+.11*fleck
    image=bpy.data.images.new(n+' grain',width=N,height=N);data=np.stack([np.clip(pattern,0,1)]*3+[np.ones_like(pattern)],axis=-1).astype(np.float32);image.pixels.foreach_set(data.reshape(-1));image.pack()
    # Use tint multiplied into actual texture pixels, preserving glTF exporter
    # material simplicity and real embedded baseColor map.
    data[:,:,:3]*=np.array(c)[None,None,:]*.74;image.pixels.foreach_set(data.reshape(-1));image.pack()
    bs=m.node_tree.nodes.get('Principled BSDF');bs.inputs['Base Color'].default_value=(1,1,1,1)
    tex=m.node_tree.nodes.new('ShaderNodeTexImage');tex.image=image;m.node_tree.links.new(tex.outputs['Color'],bs.inputs['Base Color'])
    return m

def make_quad(kind):
    wolf=kind=='wolf';slug='b04_19_shadow_dire_wolf' if wolf else 'b04_20_forest_boar';C=Creature(slug)
    # Silhouettes: large wolf has sloping back, lifted neck and tall hocks;
    # boar has low wedge skull, barrel shoulders, short dense legs and tusks.
    if wolf:r=.94;h=1.40;front=-.58;rear=.55;legz=.89;head=(0,-.94,1.25)
    else:r=.85;h=1.20;front=-.58;rear=.47;legz=.67;head=(0,-.88,.88)
    C.height=h;C.radius=1.30
    if wolf:
        fur=textured('Midnight fur',(.25,.29,.34),'fur',.90);mane=textured('Dire charcoal mane',(.13,.16,.22),'fur',.94);detail=textured('Grey muzzle',(.35,.38,.40),'fur',.88)
        horn=P.mat('Old ivory claws',(.16,.14,.11),.0,.86);eye=P.mat('Crimson eyes',(.62,.08,.045),.0,.45,1,(.9,.035,.012),.8)
    else:
        fur=textured('Forest boar coarse brown bristles',(.36,.23,.13),'fur',.92);mane=textured('Black boar mane',(.17,.105,.06),'fur',.96);detail=textured('Weathered boar face',(.41,.30,.21),'hide',.84)
        horn=P.mat('Aged tusk ivory',(.52,.39,.24),.03,.72);eye=P.mat('Amber bronze eyes',(.55,.16,.03),0,.40,1,(.62,.14,.02),.35)
    C.bone('Root',(0,0,0),(0,0,.22))
    C.bone('Body',(0,rear*.35,legz+.14),(0,front*.65,legz+.16),'Root','body')
    C.bone('Neck',(0,front,legz+.23),head,'Body','neck')
    C.bone('Head',head,(0,head[1]-.48,head[2]-.05),'Neck','head')
    C.bone('Jaw',(0,head[1]-.16,head[2]-.11),(0,head[1]-.55,head[2]-.14),'Head','jaw')
    C.bone('Tail',(0,rear+.19,legz+.10),(0,rear+.80,legz+.09),'Body','tail')
    if wolf:
        C.loft('Continuous muscular chest flank and haunch',[(0,-.75,1.02,.24,.23),(0,-.55,1.01,.39,.39),(0,-.20,.99,.32,.31),(0,.18,.93,.26,.28),(0,.51,.93,.31,.30),(0,.77,.89,.20,.20)],fur,'Body',14,True,.06)
        C.loft('Powerful mane and neck',[(0,-.53,.99,.33,.32),(0,-.76,1.11,.34,.33),(0,-.94,1.27,.25,.25)],mane,'Neck',12,True,.055)
        C.loft('Wolf angular elongated skull and muzzle',[(0,-.87,1.29,.23,.24),(0,-1.02,1.28,.24,.22),(0,-1.19,1.22,.18,.17),(0,-1.38,1.16,.11,.105),(0,-1.49,1.15,.09,.07)],detail,'Head',12,True,.02)
        C.loft('Wolf lower jaw',[(0,-1.01,1.11,.18,.08),(0,-1.22,1.05,.12,.047),(0,-1.44,1.083,.08,.037)],mane,'Jaw',10,True,.02)
        C.sphere('Wet black nose',(0,-1.49,1.16),(.115,.075,.075),mane,'Head',10,5)
        for s in (-1,1):
            C.loft('Pointed flattened auditory ear',[(s*.16,-.98,1.40,.105,.057),(s*.24,-.94,1.57,.075,.034),(s*.29,-.90,1.70,.004,.003)],mane,'Head',8,True,.03)
            C.horn('Cheek wolf ruff',[(s*.18,-1.04,1.21),(s*.28,-.95,1.29),(s*.34,-.83,1.33)],[.105,.070,.005],mane,'Head',7)
            C.sphere('Recessed ember eye',(s*.196,-1.16,1.29),(.043,.035,.033),eye,'Head',8,4)
            C.horn('Angled dark brow',[(s*.15,-1.19,1.33),(s*.23,-1.13,1.36),(s*.25,-1.04,1.35)],[.048,.045,.008],mane,'Head',6)
            C.horn('Upper saber fang',[(s*.11,-1.36,1.11),(s*.115,-1.39,1.055),(s*.09,-1.39,1.006)],[.034,.028,.004],horn,'Head',7)
        for i in range(5):
            y=-.62+i*.19
            C.horn('Raised hackle %d'%i,[(0,y,1.28-.028*i),(0,y+.12,1.45-.034*i),(0,y+.21,1.43-.037*i)],[.10,.055,.004],mane,'Body',5)
        C.horn('Long dire wolf tail',[(0,.68,.96),(0,.99,1.00),(0,1.29,.91),(0,1.56,.73)],[.115,.15,.10,.004],mane,'Tail',10)
    else:
        C.loft('Boar barrel muscular with raised shoulder',[(0,-.74,.77,.28,.27),(0,-.49,.80,.43,.43),(0,-.13,.75,.41,.39),(0,.20,.72,.36,.36),(0,.55,.69,.29,.29),(0,.70,.69,.16,.18)],fur,'Body',14,True,.075)
        C.loft('Boar thick low neck',[(0,-.51,.78,.35,.28),(0,-.70,.80,.37,.30),(0,-.89,.84,.31,.23)],mane,'Neck',12,True,.05)
        C.loft('Long tapered boar head and snout',[(0,-.73,.90,.31,.24),(0,-.93,.88,.30,.25),(0,-1.13,.79,.24,.17),(0,-1.35,.72,.18,.135),(0,-1.42,.71,.17,.12)],detail,'Head',12,True,.05)
        C.loft('Snout plate',[(0,-1.40,.71,.18,.12),(0,-1.45,.71,.19,.13),(0,-1.49,.71,.15,.10)],mane,'Head',12,True,.035)
        C.loft('Heavy lower jaw',[(0,-.88,.70,.23,.12),(0,-1.09,.60,.19,.095),(0,-1.36,.605,.14,.06)],fur,'Jaw',10,True,.03)
        for s in (-1,1):
            C.horn('Boar pointed ear',[(s*.20,-.81,.99),(s*.29,-.76,1.15),(s*.35,-.75,1.24)],[.13,.09,.005],mane,'Head',8)
            C.sphere('Boar dark nostril',(s*.075,-1.484,.73),(.040,.011,.027),mane,'Head',8,4)
            C.sphere('Boar amber eye',(s*.275,-1.00,.91),(.034,.037,.034),eye,'Head',8,4)
            C.horn('Curved boar tusk',[(s*.19,-1.12,.63),(s*.33,-1.25,.66),(s*.40,-1.25,.78),(s*.40,-1.21,.94)],[.080,.065,.046,.003],horn,'Jaw',10)
        for i in range(8):
            y=-.56+i*.136;z=1.19-.036*i
            for s in [0]:
                C.horn('Long tapered boar mane %d'%i,[(s,y,z-.055),(s,y+.08,z+.11),(s,y+.17,z+.06)],[.075,.049,.003],mane,'Body',6)
        C.horn('Curled bristled tail',[(0,.66,.77),(0,.83,.81),(.08,.94,.88),(.19,.94,.83)],[.06,.038,.028,.004],mane,'Tail',8)
    for i in range(4):
        s=-1 if i%2==0 else 1;frontleg=i<2;yy=front if frontleg else rear
        x=s*(.28 if wolf else .30)
        if wolf:
            a=(x,yy,.93);k=(x+s*.012,yy+(.10 if frontleg else -.16),.52);l=(x,yy+(.02 if frontleg else .18),.11)
            wr=.145 if frontleg else .19;wr2=.084;footw=.19
        else:
            a=(x,yy,.67);k=(x,yy+(.065 if frontleg else -.09),.32);l=(x,yy+.025,.08);wr=.19;wr2=.103;footw=.22
        upper=C.bone('UpperLeg%d'%i,a,k,'Body','leg',(-1 if i in [0,3] else 1));lower=C.bone('LowerLeg%d'%i,k,l,upper,'shin',(-1 if i in [0,3] else 1))
        C.limb('Muscular upper leg %d'%i,a,k,wr,wr*.60,fur,upper,8 if wolf else 10,True,irreg=.045)
        C.limb('Tapered lower leg %d'%i,k,l,wr2,wr2*.73,detail,lower,7 if wolf else 9,True,irreg=.025)
        # Coordinates forward negative Blender Y. Unique wolf paw / cloven hoof.
        if wolf:
            xx,yy0,zz=l;C.loft('Wolf padded paw %d'%i,[(xx,yy0+.07,.072,.10,.055),(xx,yy0-.02,.058,.12,.058),(xx,yy0-.12,.050,.11,.048),(xx,yy0-.19,.045,.08,.045)],mane,lower,10,True)
            for j in range(3):
                xx2=xx+(j-1)*.064
                C.horn('Dire paw claw',[(xx2,yy0-.12,.039),(xx2,yy0-.20,.022),(xx2,yy0-.25,.007)],[.020,.018,.002],horn,lower,5)
        else:
            for j in (-1,1):
                xx,yy0,zz=l;xx+=j*.052
                C.loft('Split boar hoof %d'%i,[(xx,yy0+.03,.10,.067,.065),(xx,yy0-.06,.052,.072,.052),(xx,yy0-.145,.050,.067,.050)],mane,lower,8,False,.045)
    return C

def make_spider():
    C=Creature('b04_21_giant_cave_spider');C.height=1.20;C.radius=1.75
    chitin=textured('Cave spider charcoal violet chitin',(.20,.15,.22),'stone',.49,.12)
    armor=textured('Segmented burgundy carapace',(.34,.15,.22),'hide',.57,.12)
    joint=textured('Spider tendon dark cuirass',(.095,.07,.085),'hide',.70)
    fang=P.mat('Stained venom fangs',(.23,.17,.10),.03,.78);eye=P.mat('Venomous red multifaceted eye',(.6,.025,.043),.12,.3,1,(1,.025,.033),1.)
    C.bone('Root',(0,0,0),(0,0,.2));C.bone('Body',(0,.18,.63),(0,-.34,.72),'Root','body')
    C.bone('Head',(0,-.40,.63),(0,-.84,.62),'Body','head')
    C.loft('Organic armored abdomen',[(0,-.10,.72,.25,.24),(0,.17,.77,.49,.39),(0,.50,.80,.58,.46),(0,.88,.79,.52,.40),(0,1.16,.74,.29,.25),(0,1.32,.70,.08,.10)],chitin,'Body',16,True,.075)
    C.loft('Segmented cephalothorax',[(0,.02,.62,.25,.21),(0,-.19,.66,.41,.32),(0,-.48,.65,.39,.26),(0,-.71,.64,.26,.20),(0,-.81,.62,.16,.13)],armor,'Head',14,True,.045)
    for i in range(5):
        y=.11+i*.21;z=1.13+.035*sin(i*pi/4)
        C.loft('Dorsal chitin scute %d'%i,[(0,y-.078,z-.035,.16,.055),(0,y,z,.205,.068),(0,y+.088,z-.025,.14,.043)],armor,'Body',10,True,.05)
    for s in (-1,1):
        for i in range(4):
            row=i//2;xx=s*(.075+.10*(i%2));z=.715-row*.095;y=-.787+(i%2)*.04
            C.sphere('Spider eye', (xx,y,z),(.043+.013*(i%2),.030,.040),eye,'Head',8,4)
        a=(s*.17,-.74,.49);k=(s*.22,-.87,.37);end=(s*.10,-.99,.33)
        b=C.bone('Fang'+str(s),a,end,'Head','fang',s)
        C.horn('Chelicera venom fang',[a,k,end],[.073,.056,.003],fang,b,10)
    for j in range(4):
        for i,s in enumerate((-1,1)):
            idx=j*2+i;yy=-.61+j*.35
            a=(s*.31,yy,.63);k=(s*(.97+.17*sin(j*pi/3)),yy+(j-1.5)*.26,1.06+(j%2)*.12)
            end=(s*(1.51+.22*sin(j*pi/3)),yy+(j-1.5)*.48,.015)
            b=C.bone('SpiderUpper%d'%idx,a,k,'Body','spiderupper',(-1 if (i+j)%2 else 1))
            low=C.bone('SpiderLower%d'%idx,k,end,b,'spiderlower',(-1 if (i+j)%2 else 1))
            C.limb('Spider thick upper segment %d'%idx,a,k,.105,.085,armor,b,9,True,irreg=.06)
            C.sphere('Dark articulated carapace knee %d'%idx,k,(.104,.096,.105),joint,low,9,5)
            C.horn('Spider tapered lower leg %d'%idx,[k,tuple(Vector(k).lerp(Vector(end),.24)),tuple(Vector(k).lerp(Vector(end),.62)),end],[.10,.09,.059,.004],chitin,low,9)
    return C

def rock_part(C,n,center,size,mat,b,detail=9):
    x,y,z=center;a,b1,c=size
    return C.loft(n,[(x-.08*a,y,z-c*.50,a*.26,b1*.28),(x-.04*a,y+.02,z-c*.31,a*.43,b1*.46),(x+.02*a,y,z+.05*c,a*.52,b1*.49),(x+.05*a,y+.02,z+c*.33,a*.39,b1*.42),(x+.11*a,y,z+c*.50,a*.19,b1*.23)],mat,b,detail,False,.17)

def make_biped(kind):
    golem=kind=='golem';troll=kind=='troll';garg=kind=='gargoyle'
    slug={'golem':'b04_22_rock_golem','troll':'b04_23_swamp_troll','gargoyle':'b04_24_eclipse_gargoyle'}[kind];C=Creature(slug)
    if golem:
        C.height=2.70;C.radius=1.08
        skin=textured('Obsidian boulder surface',(.31,.34,.39),'stone',.94);plate=textured('Slate fractured plates',(.43,.45,.49),'stone',.94);dark=textured('Deep granite joints',(.15,.17,.19),'stone',.95)
        claw=P.mat('Edge of chipped stone',(.34,.37,.39),0,.85);glow=P.mat('Emerald fissure light',(.025,.52,.22),.1,.38,1,(.035,1,.19),2.0)
    elif troll:
        C.height=2.75;C.radius=1.10
        skin=textured('Swamp troll mottled aged hide',(.28,.35,.18),'hide',.88);plate=textured('Moss and bark scabs',(.22,.29,.10),'bark',.94);dark=textured('Scarred dark leathery folds',(.16,.20,.10),'hide',.89)
        claw=P.mat('Troll ivory horn and claw',(.39,.30,.19),0,.82);glow=P.mat('Troll amber eyes',(.69,.21,.032),0,.43,1,(.81,.22,.015),.62)
    else:
        C.height=2.80;C.radius=1.90
        skin=textured('Eclipse stone ash-indigo patina',(.25,.29,.38),'stone',.93);plate=textured('Weathered gargoyle ridges',(.37,.40,.49),'stone',.92);dark=textured('Deep basalt recess',(.12,.15,.20),'stone',.94)
        claw=P.mat('Stone talon and horns',(.17,.19,.24),.02,.94);glow=P.mat('Eclipse rune eye',(.28,.32,.75),.08,.38,1,(.22,.36,1),.85)
    C.bone('Root',(0,0,0),(0,0,.25));C.bone('Hips',(0,0,.90),(0,0,1.36),'Root','hips')
    C.bone('Body',(0,0,1.34),(0,-.04,1.95),'Hips','body')
    C.bone('Head',(0,-.10,2.02),(0,-.16,2.44),'Body','head')
    if golem:
        rock_part(C,'Massive stone pelvis',(0,0,1.01),(.95,.71,.64),skin,'Hips')
        rock_part(C,'Single massive rock torso',(0,-.02,1.60),(1.28,.88,1.11),skin,'Body')
        rock_part(C,'Obsidian gorget crown',(0,-.06,2.02),(.75,.65,.43),plate,'Body')
        rock_part(C,'Weathered monolith skull',(0,-.12,2.34),(.60,.53,.61),plate,'Head')
        # Recess and embedded broken crystal core in chest, not decorative blob.
        C.crystal('Heart socket multi-faceted',(0,-.47,1.60),(.24,.125,.33),dark,'Body',.18)
        C.crystal('Living emerald heart',(0,-.55,1.59),(.145,.082,.24),glow,'Body',.18)
        for s in (-1,1):
            C.crystal('Deep carved eye socket',(s*.15,-.36,2.39),(.115,.06,.072),dark,'Head')
            C.crystal('Emerald rune eye',(s*.15,-.411,2.39),(.061,.037,.040),glow,'Head')
            for j in range(3):
                C.crystal('Chest lava-rune shard',(s*(.20+.17*j),-.43,1.47+.12*j),(.034,.035,.09),glow,'Body',j*.4)
    elif troll:
        C.loft('Hungry trolls elongated pelvis and lower torso',[(0,0,.78,.35,.29),(0,0,1.02,.43,.34),(0,-.08,1.24,.33,.27),(0,-.08,1.38,.31,.26)],skin,'Hips',14,True,.08)
        C.loft('Broad hunched bony chest',[(0,-.08,1.24,.34,.26),(0,-.06,1.48,.43,.33),(0,-.05,1.72,.56,.38),(0,-.16,1.94,.54,.37),(0,-.26,2.07,.34,.28)],skin,'Body',14,True,.10)
        C.loft('Grotesque recessed low forehead head',[(0,-.22,2.02,.27,.26),(0,-.27,2.21,.34,.30),(0,-.28,2.44,.30,.27),(0,-.22,2.55,.20,.19)],skin,'Head',14,True,.06)
        C.loft('Troll broad angular muzzle',[(0,-.44,2.28,.25,.20),(0,-.55,2.21,.26,.15),(0,-.67,2.18,.19,.10)],dark,'Head',12,True,.05)
        C.loft('Long troll hooked nose',[(0,-.45,2.40,.10,.10),(0,-.57,2.35,.12,.14),(0,-.70,2.25,.085,.12)],skin,'Head',10,True,.08)
        for s in (-1,1):
            C.horn('Swamp pointed troll ear',[(s*.24,-.25,2.40),(s*.42,-.22,2.47),(s*.50,-.18,2.39)],[.11,.081,.004],skin,'Head')
            C.sphere('Troll recess pupil',(s*.155,-.495,2.40),(.048,.035,.036),glow,'Head',8,4)
            C.horn('Heavy scowling troll brow',[(s*.06,-.48,2.47),(s*.20,-.48,2.47),(s*.27,-.44,2.43)],[.065,.074,.015],dark,'Head')
            C.horn('Tusk lower protruding fang',[(s*.145,-.57,2.14),(s*.205,-.64,2.19),(s*.20,-.65,2.31)],[.057,.041,.004],claw,'Head',8)
        # Ragged belt/skin wrap and moss texture patches following shoulders.
        C.loft('Weathered tattered hip wrap',[(0,.02,.81,.43,.36),(0,.00,1.01,.48,.38),(0,-.01,1.12,.48,.38)],plate,'Hips',12,False,.09)
        for i in range(5):
            a=tau*i/5
            rock_part(C,'Moss on knotted shoulder',(cos(a)*.49,-.09+sin(a)*.22,1.86+.06*sin(a)),(.25,.19,.18),plate,'Body',7)
    else:
        C.loft('Carved stone angular pelvis',[(0,0,.83,.36,.27),(0,0,1.04,.44,.32),(0,-.04,1.29,.30,.24)],skin,'Hips',11,False,.07)
        C.loft('Gargoyle muscular weathered torso',[(0,-.05,1.23,.31,.25),(0,-.06,1.49,.43,.31),(0,-.04,1.78,.53,.36),(0,-.07,2.03,.40,.29)],skin,'Body',12,False,.08)
        C.loft('Gothic beast skull',[(0,-.04,2.04,.24,.22),(0,-.13,2.24,.29,.26),(0,-.14,2.47,.25,.21),(0,-.11,2.57,.17,.17)],plate,'Head',12,False,.09)
        C.loft('Sharp gargoyle angular muzzle',[(0,-.31,2.33,.20,.14),(0,-.45,2.24,.18,.12),(0,-.58,2.19,.105,.065)],skin,'Head',10,False,.07)
        for s in (-1,1):
            C.horn('Carved gargoyle arch horn',[(s*.18,-.10,2.48),(s*.31,-.07,2.66),(s*.27,.02,2.89)],[.11,.083,.003],claw,'Head',8)
            C.horn('Heavy stone scowl',[(s*.05,-.34,2.43),(s*.17,-.39,2.45),(s*.25,-.30,2.42)],[.05,.078,.01],dark,'Head',7)
            C.sphere('Eclipse illuminated eye',(s*.154,-.405,2.37),(.039,.032,.032),glow,'Head',8,4)
            C.horn('Carved fang',[(s*.12,-.40,2.18),(s*.13,-.51,2.12),(s*.10,-.53,2.05)],[.046,.032,.003],claw,'Head',7)
        C.bone('Tail',(0,.27,1.03),(0,.98,.68),'Hips','tail')
        C.horn('Eclipse gargoyle heavy stone tail',[(0,.26,1.02),(0,.57,.86),(0,.93,.72),(0,1.26,.61)],[.14,.13,.079,.004],skin,'Tail',9)
    for i,s in enumerate((-1,1)):
        if golem:shoulder=(s*.62,-.015,1.88);elbow=(s*.82,-.12,1.30);wrist=(s*.92,-.30,.86);armw=.27;forew=.24
        elif troll:shoulder=(s*.48,-.10,1.82);elbow=(s*.70,-.14,1.25);wrist=(s*.77,-.33,.66);armw=.22;forew=.19
        else:shoulder=(s*.48,-.06,1.82);elbow=(s*.66,-.10,1.24);wrist=(s*.70,-.28,.87);armw=.19;forew=.16
        arm=C.bone('UpperArm%d'%i,shoulder,elbow,'Body','arm',s);fore=C.bone('ForeArm%d'%i,elbow,wrist,arm,'forearm',s)
        if golem:
            rock_part(C,'Shoulder massive chipped rock',shoulder,(.63,.58,.60),plate,arm)
            C.limb('Upper monolith arm',shoulder,elbow,armw,armw*.84,skin,arm,9,False,irreg=.13)
            C.limb('Lower monolith arm',elbow,wrist,forew,forew*.86,plate,fore,9,False,irreg=.15)
            rock_part(C,'Massive stone fist',(wrist[0],wrist[1],wrist[2]-.10),(.48,.44,.44),skin,fore)
            for k in range(3):C.crystal('Chipped fist knuckle',(wrist[0]-.13+k*.13,wrist[1]-.16,wrist[2]-.09),(.079,.07,.11),plate,fore)
        else:
            C.limb('Strong anatomical upper arm',shoulder,elbow,armw,armw*.65,skin,arm,11,not garg,irreg=.06)
            C.limb('Tapered heavy forearm',elbow,wrist,forew,forew*.72,skin,fore,10,not garg,irreg=.08)
            C.sphere('Knotted shoulder mass',shoulder,(armw*1.10,armw*.95,armw*1.15),plate,arm,11,7,not garg)
            C.loft('Hand knuckle mass',[(wrist[0],wrist[1],wrist[2]+.07,.13,.12),(wrist[0],wrist[1]-.025,wrist[2]-.06,.15,.10),(wrist[0],wrist[1]-.07,wrist[2]-.13,.12,.085)],dark,fore,10,not garg)
            for k in range(3):
                x=wrist[0]-.095+k*.095;y=wrist[1]-.06;z=wrist[2]-.08
                C.horn('Elongated claw hand finger',[(x,y,z),(x,y-.05,z-.15),(x,y-.15,z-.22)],[.047,.031,.004],claw,fore,7)
        # Leg and foot, with knee/hock anatomical bend and no below-floor vertices.
        if golem:a=(s*.30,0,1.0);k=(s*.38,-.11,.49);l=(s*.39,.01,.095);legw=.26
        else:a=(s*.25,.01,.95);k=(s*.31,-.15,.49);l=(s*.34,0,.095);legw=.20 if troll else .18
        leg=C.bone('UpperLeg%d'%i,a,k,'Hips','leg',s);shin=C.bone('LowerLeg%d'%i,k,l,leg,'shin',s)
        C.limb('Thigh articulated',a,k,legw,legw*.73,skin,leg,10,not(golem or garg),irreg=.11)
        C.limb('Lower leg articulated',k,l,legw*.78,legw*.67,plate,shin,9,not(golem or garg),irreg=.10)
        if golem:rock_part(C,'Stone foot broad planted',(l[0],-.11,.14),(.40,.58,.28),plate,shin)
        else:
            C.loft('Grounded rugged foot',[(l[0],.05,.09,.14,.08),(l[0],-.06,.075,.16,.075),(l[0],-.22,.06,.17,.06),(l[0],-.31,.05,.135,.05)],dark,shin,10,not garg)
            for j in range(3):
                x=l[0]-.10+j*.10;C.horn('Foot talon',[(x,-.25,.05),(x,-.34,.027),(x,-.41,.003)],[.036,.024,.002],claw,shin,7)
        if garg:
            wingbase=(s*.34,.27,1.91);wingtip=(s*1.15,.40,2.25)
            wing=C.bone('Wing%d'%i,wingbase,wingtip,'Body','wing',s)
            # Hand-built bat wing fan with scalloped lower profile and bony ribs.
            # Distal webs stay articulated by their own WingTip bone.
            wt=C.bone('WingTip%d'%i,wingtip,(s*1.80,.47,2.02),wing,'wingtip',s)
            a=Vector(wingbase);b=Vector((s*.78,.32,2.45));c=Vector(wingtip);d=Vector((s*1.89,.52,2.10))
            e=Vector((s*1.60,.71,1.78));f=Vector((s*1.45,.57,1.26));g=Vector((s*1.14,.64,1.53));hh=Vector((s*.91,.55,1.07));ii=Vector((s*.68,.49,1.40));j=Vector((s*.35,.35,1.13))
            membrane=P.mat('Thin carved dark basalt wing membrane',(.040,.048,.075),.02,.92,coat=.01)
            def web(n,verts,faces,bone):
                oo=P.mesh(n,[tuple(x) for x in verts],faces,membrane,False);C.add(oo,bone)
            web('Scalloped inner wing panel',[a,b,c,ii,j,hh],[(0,1,2),(0,2,3),(0,3,4),(2,5,3)],wing)
            web('Scalloped outer wing panel',[c,d,e,f,g,hh],[(0,1,2),(0,2,3),(0,3,4),(0,4,5)],wt)
            for q,k in [(a,b),(b,c),(a,j),(a,ii),(a,hh)]:C.horn('Load bearing wing rib',[tuple(q),tuple(q.lerp(k,.5)),tuple(k)],[.07,.052,.010],plate,wing,7)
            for q,k in [(c,d),(c,f),(c,hh)]:C.horn('Distal curved wing rib',[tuple(q),tuple(q.lerp(k,.5)+Vector((0,.035,0))),tuple(k)],[.065,.040,.006],plate,wt,7)
        if troll and s>0:
            # Actual wood club with chipped metal bands in right hand.
            wood=textured('Troll uprooted deadwood club',(.35,.23,.12),'bark',.96)
            a0=(wrist[0],wrist[1]-.07,wrist[2]+.14);a1=(wrist[0]+.08,wrist[1]-.32,wrist[2]-.23);a2=(wrist[0]+.15,wrist[1]-.52,wrist[2]-.44)
            C.horn('Troll mighty gnarled club',[a0,a1,a2],[.082,.15,.12],wood,fore,10)
            for j in range(3):C.crystal('Troll club jagged wood splinter',(a2[0]-.10+j*.10,a2[1]-.07,a2[2]+.08),(.055,.07,.10),wood,fore,j*.4)
    return C

def animate(C,rig):
    # Explicit anatomy-driven action curves; NLA tracks export named clips.
    scene=bpy.context.scene;scene.render.fps=24;rig.animation_data_create()
    specs=[('idle',48),('walk',32),('move',32),('run',22),('attack',38),('hit',22),('death',44)]
    for name,length in specs:
        action=bpy.data.actions.new(name);action.use_fake_user=True;rig.animation_data.action=action
        times=[1,1+int((length-1)*.25),1+int((length-1)*.50),1+int((length-1)*.75),length]
        for frame in times:
            t=(frame-1)/(length-1);wave=sin(t*tau)
            for bn,meta in C.bones.items():
                pb=rig.pose.bones[bn];pb.rotation_mode='XYZ';pb.rotation_euler=(0,0,0);pb.location=(0,0,0);pb.scale=(1,1,1)
                role=meta[3];s=meta[4]
                if name=='idle':
                    if role in ('body','head','neck'):pb.rotation_euler.x=.025*wave
                    if role in ('tail','wing','wingtip'):pb.rotation_euler.z=.055*wave*s
                    if bn=='Root':pb.location.y=.013*(1-cos(t*tau))
                elif name in ('walk','move','run'):
                    amp=.48 if name=='run' else .28
                    if role=='leg':pb.rotation_euler.x=amp*wave*s
                    if role=='shin':pb.rotation_euler.x=-amp*.64*wave*s
                    if role=='arm':pb.rotation_euler.x=-amp*.80*wave*s
                    if role=='forearm':pb.rotation_euler.x=.14*wave*s
                    if role=='spiderupper':pb.rotation_euler.z=amp*.8*wave*s;pb.rotation_euler.x=.12*wave*s
                    if role=='spiderlower':pb.rotation_euler.x=.19*wave*s
                    if role=='tail':pb.rotation_euler.z=.15*wave
                    if role in ('body','head','neck'):pb.rotation_euler.x=.020*wave
                    if role=='wing':pb.rotation_euler.z=.23*wave*s
                    if role=='wingtip':pb.rotation_euler.z=.13*wave*s
                    if bn=='Root':pb.location.y=.028*(1-cos(t*tau))
                elif name=='attack':
                    env=sin(pi*t);strike=sin(t*tau)
                    if role in ('head','neck'):pb.rotation_euler.x=.25*env-.20*strike
                    if role=='jaw':pb.rotation_euler.x=.35*env
                    if role=='fang':pb.rotation_euler.x=.36*env*s
                    if role=='arm':pb.rotation_euler.x=-1.08*env*(1 if s>0 else .58);pb.rotation_euler.z=.22*strike*s
                    if role=='forearm':pb.rotation_euler.x=.55*env
                    if role=='spiderupper':pb.rotation_euler.x=.32*env
                    if role=='spiderlower':pb.rotation_euler.x=-.42*env
                    if role=='wing':pb.rotation_euler.z=.38*env*s
                    if role=='wingtip':pb.rotation_euler.z=.28*env*s
                    if bn=='Root':pb.location.y=.08*env
                elif name=='hit':
                    recoil=sin(pi*t)
                    if role in ('body','head','neck'):pb.rotation_euler.x=-.21*recoil
                    if role in ('arm','wing','tail'):pb.rotation_euler.z=.20*recoil*s
                    if role in ('leg','shin','spiderupper'):pb.rotation_euler.x=.08*recoil
                else:
                    f=t*t*(3-2*t)
                    if bn=='Root':pb.rotation_euler.x=-1.26*f;pb.location.y=-.12*f
                    if role in ('leg','shin','spiderupper','spiderlower'):pb.rotation_euler.x=.48*f*s
                    if role in ('arm','forearm','wing','wingtip'):pb.rotation_euler.z=.65*f*s
                    if role in ('head','neck'):pb.rotation_euler.x=-.35*f
                for path in ('location','rotation_euler','scale'):pb.keyframe_insert(path,frame=frame,group=bn)
        rig.animation_data.action=None;track=rig.animation_data.nla_tracks.new();track.name=name;strip=track.strips.new(name,1,action);strip.name=name;track.mute=True
    scene.frame_set(1)
    for pb in rig.pose.bones:pb.location=(0,0,0);pb.rotation_euler=(0,0,0);pb.scale=(1,1,1)
    bpy.context.view_layer.update()
    return [x[0] for x in specs]

def finish(C):
    ar=bpy.data.armatures.new(C.slug+' reusable anatomical rig');rig=bpy.data.objects.new('CreatureArmature',ar);bpy.context.collection.objects.link(rig)
    bpy.ops.object.select_all(action='DESELECT');rig.select_set(True);bpy.context.view_layer.objects.active=rig;bpy.ops.object.mode_set(mode='EDIT')
    for n,(a,b,parent,role,s) in C.bones.items():
        bone=ar.edit_bones.new(n);bone.head=a;bone.tail=b
        if parent:bone.parent=ar.edit_bones[parent]
    bpy.ops.object.mode_set(mode='OBJECT')
    for o in C.parts:
        o.parent=rig;vg=o.vertex_groups.new(name=C.groups[o.name]);vg.add(range(len(o.data.vertices)),1,'REPLACE')
        mod=o.modifiers.new('Anatomical reusable deformation','ARMATURE');mod.object=rig
    # Exact grounded rest pose. Correct any 1–3mm primitive overshoots with
    # one common armature origin shift, preserving skin and animation coordinates.
    minz=min((o.matrix_world@v.co).z for o in C.parts for v in o.data.vertices)
    rig.location.z=-minz;rig.rotation_euler.z=pi
    bpy.context.view_layer.update()
    clips=animate(C,rig)
    # Consolidate rigid geometry at same bone/material to reduce actual GLB draw calls.
    groups={}
    for o in C.parts:
        key=(C.groups[o.name],o.data.materials[0].name);groups.setdefault(key,[]).append(o)
    final=[]
    for key,objs in groups.items():
        if len(objs)==1:final+=objs;continue
        bpy.ops.object.select_all(action='DESELECT')
        for o in objs:o.select_set(True)
        bpy.context.view_layer.objects.active=objs[0];bpy.ops.object.join();final.append(bpy.context.object)
    bpy.context.view_layer.update()
    tris=0
    for o in final:o.data.calc_loop_triangles();tris+=len(o.data.loop_triangles)
    bpy.ops.object.select_all(action='DESELECT');rig.select_set(True)
    for o in final:o.select_set(True)
    bpy.context.view_layer.objects.active=rig
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(HERE,C.slug+'.blend'))
    bpy.ops.export_scene.gltf(filepath=os.path.join(ROOT,'assets','actors',C.slug+'.glb'),export_format='GLB',use_selection=True,
        export_yup=True,export_skins=True,export_animations=True,export_animation_mode='NLA_TRACKS',export_force_sampling=True,export_frame_range=False,export_materials='EXPORT',export_apply=True)
    print('BATCH4_METRICS',C.slug,'tris',tris,'bones',len(ar.bones),'clips',','.join(clips),'groundY',minz,flush=True)
    if os.environ.get('BATCH_NO_RENDER')!='1':
        P.render_studio(C.slug,rig,final,C.height,C.radius)
    return {'model':C.slug,'triangles':tris,'bones':list(C.bones),'actions':clips,'ground_origin_adjustment':-float(minz)}

if __name__=='__main__':
    ks=sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else ['wolf','boar','spider','golem','troll','gargoyle']
    out=[]
    for k in ks:
        P.clear();C=make_quad(k) if k in ('wolf','boar') else make_spider() if k=='spider' else make_biped(k)
        out.append(finish(C))
    with open(os.path.join(QA,'batch4_metrics'+('_'+ks[0] if len(ks)==1 else '')+'.json'),'w') as f:json.dump(out,f,indent=2)
