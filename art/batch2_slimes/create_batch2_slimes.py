"""Batch 2 original Blizzard/venom/magma slime family. Blender 4.3 headless.
The reusable 3-bone rig is inherited from the owner-approved pilot authoring
script. All body vertices, textured lava fissures and accessory meshes are
new authored assets. No runtime primitive stand-ins.
"""
import bpy,math,os,sys,random,importlib.util,json
import numpy as np
from math import sin,cos,pi,tau
from mathutils import Vector
HERE=os.path.dirname(__file__)
ROOT=os.path.abspath(os.path.join(HERE,'../..'))
spec=importlib.util.spec_from_file_location('pilot',os.path.join(ROOT,'art/pilot_models/create_slime_pilot.py'))
P=importlib.util.module_from_spec(spec);spec.loader.exec_module(P)
P.QA=os.path.join(ROOT,'QA','batch2_slimes');QA=P.QA
random.seed(19)

def set_colors(ob,kind,mat):
    attr=ob.data.color_attributes.get('GelTint')
    for i,v in enumerate(ob.data.vertices):
        x,y,z=v.co; a=math.atan2(y,x);t=min(1.,z)
        n=.89+.06*sin(4*a+z*9)+.045*cos(7*a+z*7)
        if kind=='forest':
            rgb=(.025+.035*t,.13+.17*t,.055+.08*t)
        elif kind=='poison':
            rgb=(.17+.13*t,.028+.035*t,.30+.21*t)
        else:rgb=(.15,.055,.016)
        attr.data[i].color=(*(min(1.,max(.004,c*n)) for c in rgb),1.)

def leaf(n,center,length,width,angle,tilt,mt):
    # single custom boat-like leaf shaped as a tapered curved midrib,
    # 12 triangles, with two folded longitudinal surfaces.
    direction=Vector((cos(angle),sin(angle),tilt)).normalized()
    side=direction.cross(Vector((0,0,1))).normalized()
    up=side.cross(direction).normalized()
    origin=Vector(center)
    v=[origin,origin+direction*length]
    for i in [0.23,.47,.72]:
        mid=origin+direction*length*i+up*(sin(i*pi)*length*.13)
        w=width*sin(pi*i)
        v.extend([mid+side*w,mid+up*width*.12,mid-side*w])
    f=[(0,2,3),(0,3,4)]
    for a,b in [(2,5),(5,8)]:
        f.extend([(a,b,b+1,a+1),(a+1,b+1,b+2,a+2)])
    f.extend([(8,1,9),(9,1,10)])
    return P.mesh(n,[tuple(x) for x in v],f,mt,True)

def stem(n,pts,width,mt,sides=5):
    v=[];f=[]
    for i,p in enumerate(pts):
        vec=Vector(pts[min(i+1,len(pts)-1)])-Vector(pts[max(i-1,0)])
        vec.normalize();x=vec.cross(Vector((0,0,1)))
        if x.length<.03:x=vec.cross(Vector((1,0,0)))
        x.normalize();y=x.cross(vec).normalized()
        for j in range(sides):
            a=tau*j/sides;v.append(tuple(Vector(p)+(x*cos(a)+y*sin(a))*width*(1-.4*i/max(1,len(pts)-1))))
    for i in range(len(pts)-1):
        for j in range(sides):
            a=i*sides+j;b=i*sides+(j+1)%sides
            f.append((a,b,b+sides,a+sides))
    return P.mesh(n,v,f,mt,True)

def magma_texture(ob,base):
    # UV seam-safe spherical projection with 512x256 periodic mineral fissures.
    me=ob.data;uv=me.uv_layers.new(name='Magma UV')
    for p in me.polygons:
        coords=[]
        for li in p.loop_indices:
            v=me.vertices[me.loops[li].vertex_index].co
            coords.append((math.atan2(v.y,v.x)/tau+.5,v.z/1.12))
        if max(u for u,_ in coords)-min(u for u,_ in coords)>.5:
            coords=[(u+1 if u<.5 else u,v) for u,v in coords]
        for li,pair in zip(p.loop_indices,coords):uv.data[li].uv=pair
    w,h=512,256;Y,X=np.mgrid[0:h,0:w];x=X/w*13; y=Y/h*6
    d1=np.ones((h,w),dtype=np.float32)*100;d2=d1.copy()
    rng=np.random.default_rng(241)
    for ix in range(-1,15):
        for iy in range(-1,8):
            ax,ay=rng.random(2)
            px=ix+ax;py=iy+ay
            d=(x+0.10*np.sin(y*5.2+np.sin(x*3.2))-px)**2+(y+0.085*np.sin(x*5.8)-py)**2
            d2=np.minimum(d2,np.maximum(d,d1));d1=np.minimum(d1,d)
    edge=np.sqrt(d2)-np.sqrt(d1)
    lava=np.clip((.060-edge)/.060,0,1)**.6
    leak=np.clip((.105-edge)/.105,0,1)**1.8
    grain=(np.sin(x*40+np.cos(y*30))*np.cos(y*33)+1)/2
    base_r=.035+.035*grain+.78*lava+.10*leak
    base_g=.022+.020*grain+.24*lava+.035*leak
    base_b=.018+.013*grain+.012*lava
    def image(n,channels):
        im=bpy.data.images.new(n,width=w,height=h,alpha=True,float_buffer=False)
        a=np.stack([np.clip(c,0,1) for c in channels]+[np.ones((h,w))],axis=-1).astype(np.float32)
        im.pixels.foreach_set(a.reshape(-1));im.pack();return im
    albedo=image('Obsidian magma fissures - albedo',(base_r,base_g,base_b))
    emitted=image('Molten heat - emissive',(.94*lava,.22*lava,.014*lava))
    nodes=base.node_tree.nodes;links=base.node_tree.links;bs=nodes.get('Principled BSDF')
    for link in list(bs.inputs['Base Color'].links):links.remove(link)
    t=nodes.new('ShaderNodeTexImage');t.image=albedo;links.new(t.outputs['Color'],bs.inputs['Base Color'])
    e=nodes.new('ShaderNodeTexImage');e.image=emitted;links.new(e.outputs['Color'],bs.inputs['Emission Color']);bs.inputs['Emission Strength'].default_value=2.2

def build(kind):
    P.clear();names={'forest':'b02_07_forest_slime','poison':'b02_08_poison_slime','fire':'b02_09_fire_slime'}
    slug=names[kind];r,h={'forest':(.76,1.06),'poison':(.78,1.12),'fire':(.77,1.09)}[kind]
    objects=[];crest=[]
    if kind=='forest':
        base=P.mat('Emerald moss gel PBR',(.06,.40,.125),.07,.29,1.,coat=.25)
    elif kind=='poison':
        base=P.mat('Violet toxic gel PBR',(.20,.045,.35),.08,.23,.78,coat=.35)
    else:
        base=P.mat('Cracked obsidian magma gel PBR',(.07,.035,.012),.12,.38,1.,coat=.18)
    body=P.body('Single sculpted gel body',kind,r,h,base,40,14);objects.append(body)
    set_colors(body,kind,base)
    if kind=='forest':
        leafs=[P.mat('Moss leaf jade',(0.04,.17,.035),.0,.86),P.mat('Moss leaf olive tips',(.12,.27,.045),0,.82)]
        vines=P.mat('Dark crooked vine',(.08,.115,.035),.0,.76)
        moss=P.mat('Rough moss over stone',(.10,.20,.035),.0,.94)
        # Leaves grow from the crown and flank in clusters, custom geometry.
        for i in range(8):
            a=tau*i/8+.21
            center=(.19*cos(a),.18*sin(a),.99+.035*sin(a*2))
            objects.append(leaf('Leaf_%02d'%i,center,.44+.065*sin(a),.095,a,.25+(.35 if i%2 else 0),leafs[i%2]))
        for i in range(3):
            a=tau*i/3+.50
            points=[(.26*cos(a),.24*sin(a),.99),(.63*cos(a+.22),.57*sin(a+.22),.75),(.78*cos(a+.31),.69*sin(a+.31),.55),(.71*cos(a+.40),.63*sin(a+.40),.30)]
            objects.append(stem('Vine_%d'%i,points,.029,vines))
            for k in [1,2]:objects.append(leaf('Vine leaf_%d_%d'%(i,k),points[k],.26,.073,a+(.6 if k==1 else -.5),-.18,leafs[k%2]))
        for i in range(6):
            a=tau*i/6+.12;z=.20+.12*(i%2)
            objects.append(P.sphere('Ground moss lobe_%d'%i,(.68*cos(a),.60*sin(a),z),(.14,.105,.11),moss,8,4))
    elif kind=='poison':
        toxin=P.mat('Toxic violet suspended bubbles',(.42,.08,.67),.20,.21,.68,(.26,.04,.55),.47)
        aura=P.mat('Corrosive sickly neon core',(.21,.65,.05),.10,.25,.84,(.26,.86,.07),1.0)
        for i,(x,y,z,s) in enumerate([(-.19,.22,.49,.12),(.25,.19,.58,.105),(.05,.23,.29,.08),(.10,-.15,.74,.065),(-.23,-.15,.37,.08),(.32,.06,.37,.06)]):
            objects.append(P.sphere('Violet venom bubble_%d'%i,(x,y,z),(s,s,s),toxin,10,6))
        objects.append(P.sphere('Corrosive core',(0,.02,.46),(.18,.16,.18),aura,12,7))
        for i,(x,y,z,s) in enumerate([(-.31,.11,.86,.073),(.13,.19,1.04,.11),(.40,.24,.86,.07),(-.40,-.20,.80,.08)]):
            objects.append(P.sphere('Surface poison bubble_%d'%i,(x,y,z),(s,s,s),toxin,8,5))
    else:
        magma_texture(body,base)
        ember=P.mat('Incandescent heat cores',(.95,.28,.025),.22,.27,1,(1,.22,.012),2.1)
        rock=P.mat('Dark lava crust',(.045,.035,.030),.22,.59)
        # Angular dark protrusions and embedded small molten facets emphasize
        # magma shell without turning it into toy eyes or loose bubbles.
        for i in range(8):
            a=tau*i/8+.1;z=.49+.19*sin(a*2)
            c=(.65*cos(a),.54*sin(a),z)
            objects.append(P.crystal('Obsidian slag_%d'%i,c,(.09,.075,.10),rock,a))
        for i in range(5):
            a=tau*i/5+.38;z=.77+.13*sin(a*2)
            c=(.39*cos(a),.33*sin(a),z)
            objects.append(P.crystal('Molten amber glint_%d'%i,c,(.044,.042,.07),ember,a))
    bpy.ops.object.select_all(action='DESELECT');rig,clips=P.rig_all(objects,crest,h,kind)
    move=rig.animation_data.nla_tracks.get('walk').strips[0].action.copy();move.name='move';move.use_fake_user=True
    track=rig.animation_data.nla_tracks.new();track.name='move';track.strips.new('move',1,move);track.mute=True;clips['move']=clips['walk']
    tris=0
    for o in objects:o.data.calc_loop_triangles();tris+=len(o.data.loop_triangles)
    bpy.ops.object.select_all(action='DESELECT');rig.select_set(True)
    for o in objects:o.select_set(True)
    bpy.context.view_layer.objects.active=rig
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(HERE,slug+'.blend'))
    bpy.ops.export_scene.gltf(filepath=os.path.join(ROOT,'assets','actors',slug+'.glb'),export_format='GLB',use_selection=True,
        export_yup=True,export_skins=True,export_animations=True,export_animation_mode='NLA_TRACKS',export_force_sampling=True,export_frame_range=False,export_materials='EXPORT',export_apply=True)
    print('BATCH2_METRICS',slug,tris,'bones',len(rig.data.bones),'clips',','.join(clips),flush=True)
    if os.environ.get('BATCH_NO_RENDER')!='1':P.render_studio(slug,rig,objects,h,r)
    return {'id':slug,'triangles':tris,'bones':[b.name for b in rig.data.bones],'actions':list(clips)}

if __name__=='__main__':
    args=sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else ['forest','poison','fire']
    metadata=[build(k) for k in args]
    with open(os.path.join(QA,'batch2_slime_metrics'+('_'+args[0] if len(args)==1 else '')+'.json'),'w') as f:json.dump(metadata,f,indent=2)
