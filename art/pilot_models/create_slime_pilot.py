"""Eclipse Blade pilot: original, mesh-authored Blender assets, rig and PBR.
Run Blender 4.3: blender -b -t 6 -P art/pilot_models/create_slime_pilot.py
Outputs GLBs, editable Blender sources, and two studio renders per creature.
"""
import bpy, math, os, json, random, sys
from mathutils import Vector, Quaternion
from math import sin, cos, pi, tau
ROOT=os.path.abspath(os.path.join(os.path.dirname(__file__),'../..'))
ACTORS=os.path.join(ROOT,'assets','actors')
ART=os.path.join(ROOT,'art','pilot_models')
QA=os.path.join(ROOT,'QA','pilot_slimes')
os.makedirs(QA,exist_ok=True)
random.seed(41)

def clear():
    bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
    for pool in [bpy.data.meshes,bpy.data.armatures,bpy.data.materials,bpy.data.actions,bpy.data.cameras,bpy.data.lights]:
        for x in list(pool):
            if not x.users:pool.remove(x)

def mat(n,c,metal=0.,rough=.4,alpha=1.,emit=None,energy=0.,coat=.2):
    m=bpy.data.materials.new(n);m.diffuse_color=(*c,alpha);m.use_nodes=True
    bs=m.node_tree.nodes.get('Principled BSDF')
    bs.inputs['Base Color'].default_value=(*c,1)
    bs.inputs['Metallic'].default_value=metal;bs.inputs['Roughness'].default_value=rough
    bs.inputs['Alpha'].default_value=alpha;bs.inputs['Coat Weight'].default_value=coat
    bs.inputs['Coat Roughness'].default_value=.22
    if alpha<1:
        m.surface_render_method='DITHERED';m.use_backface_culling=True
        # Alpha exported as a real BLEND material; no unsupported refraction.
        bs.inputs['IOR'].default_value=1.34
    if emit:
        bs.inputs['Emission Color'].default_value=(*emit,1);bs.inputs['Emission Strength'].default_value=energy
    return m

def mesh(n,v,f,m, smooth=True):
    me=bpy.data.meshes.new(n+'Mesh');me.from_pydata(v,[],f);me.update()
    ob=bpy.data.objects.new(n,me);bpy.context.collection.objects.link(ob)
    ob.data.materials.append(m)
    for p in me.polygons:p.use_smooth=smooth
    return ob

def color_body(ob,base,variant):
    attr=ob.data.color_attributes.new(name='GelTint',type='FLOAT_COLOR',domain='POINT')
    for i,v in enumerate(ob.data.vertices):
        x,y,z=v.co; ang=math.atan2(y,x)
        # Restrained mineral colour grading plus an iridescent blue-to-teal base.
        a=.85+.1*sin(ang*3+z*5)+.05*sin(ang*7-z*9)
        if variant=='water':
            t=min(1.,z/1.16);rgb=(.035+.06*t,.30+.29*t,.50+.24*t)
        elif variant=='gold':
            t=min(1.,z/1.03);rgb=(.83+.11*t,.32+.19*t,.030+.075*t)
        else:
            t=min(1.,z/1.50);hue=.35+.26*sin(ang*2+z*3)
            rgb=(.035+.025*t,.065+.14*hue,.20+.17*t)
        attr.data[i].color=(*(min(1.,max(.004,c*a)) for c in rgb),1)
    ob.data.color_attributes.active_color=attr
    node=base.node_tree.nodes.new('ShaderNodeVertexColor');node.layer_name='GelTint'
    base.node_tree.links.new(node.outputs['Color'],base.node_tree.nodes.get('Principled BSDF').inputs['Base Color'])

def body(n,kind,r,h,matl,nseg=44,nrings=16):
    # Single manifold custom quivering body: broad floor contact, pinched peak,
    # sculpted irregular waves and continuous profile. No stacked spheres.
    v=[(0,0,0)]
    for j in range(1,nrings):
        u=j/nrings
        # parametric ellipse with flattened lower body and taper at crown
        z=max(.005,h*(1-cos(pi*u))/2-.055*h*(1-u)**2)
        rr=r*(sin(pi*u)**.84)*(1.15-.40*u)
        for i in range(nseg):
            a=tau*i/nseg
            wav=1+.036*sin(5*a+u*8)+.021*sin(9*a-u*7)+.032*cos(2*a+u*4)
            pulse=.020*h*sin(a*4+u*5)*sin(pi*u)**2
            if kind=='gold':wav+=.023*sin(3*a+u*4)
            if kind=='king':wav+=.050*sin(6*a+u*3)
            # Lower lobe deformation makes gel look spread, not a rigid ball.
            rr2=rr+ r*(.075 if kind=='water' else .15)*math.exp(-((u-.20)/.13)**2)
            x=cos(a)*rr2*wav
            y=sin(a)*rr2*wav*(.83 if kind=='king' else .88)
            v.append((x+.065*r*sin(u*pi*1.5),y+.070*r*sin(u*pi*2),max(.006,z+pulse)))
    top=len(v);v.append((.065*r,0,h))
    f=[]
    for i in range(nseg): f.append((0,1+(i+1)%nseg,1+i))
    for j in range(nrings-2):
        a0=1+j*nseg;b0=a0+nseg
        for i in range(nseg):
            ni=(i+1)%nseg;f.append((a0+i,a0+ni,b0+ni,b0+i))
    for i in range(nseg):f.append((1+(nrings-2)*nseg+i,1+(nrings-2)*nseg+(i+1)%nseg,top))
    ob=mesh(n,v,f,matl,True);color_body(ob,matl,kind)
    return ob

def sphere(n,center,radii,mt,seg=10,rings=6,smooth=True):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=seg,ring_count=rings,radius=1,location=center)
    o=bpy.context.object;o.name=n;o.scale=radii;o.data.materials.append(mt)
    bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
    for p in o.data.polygons:p.use_smooth=smooth
    return o

def crystal(n,c,s,mt,angle=0):
    # Small faceted mineral with tapered upper/lower points; eight planes.
    x,y,z=c;rx,ry,rz=s
    v=[(x,y,z+rz),(x,y,z-rz)]
    for k in range(6):
        a=tau*k/6+angle;v.append((x+cos(a)*rx,y+sin(a)*ry,z))
    f=[]
    for k in range(6): f.extend([(0,2+k,2+(k+1)%6),(1,2+(k+1)%6,2+k)])
    return mesh(n,v,f,mt,False)

def ribbon_torus(n,center,R,tube,mt,segments=36,sides=6,flatten=1.,wave=.0):
    v=[];f=[]
    for i in range(segments):
        a=tau*i/segments;rad=R*(1+wave*sin(6*a))
        for j in range(sides):
            b=tau*j/sides
            v.append((center[0]+(rad+tube*cos(b))*cos(a),center[1]+(rad+tube*cos(b))*sin(a)*flatten,center[2]+tube*sin(b)+wave*.04*sin(5*a)))
    for i in range(segments):
        for j in range(sides):
            k=i*sides+j;l=((i+1)%segments)*sides+j;k2=i*sides+(j+1)%sides;l2=((i+1)%segments)*sides+(j+1)%sides
            f.append((k,l,l2,k2))
    return mesh(n,v,f,mt,True)

def crown(center,metal,edge,gem,gemdark):
    cx,cy,cz=center;N=40
    # Hammered asymmetrical crown wall with eight pointed crenellations.
    # Four rings describe outer / inner wall, bevel and a wide embossed rim.
    v=[]
    peak=[]
    for i in range(N):
        a=tau*i/N; t=(i%5)/5.;tri=1-abs(t-.40)/.60
        peak.append(.18+.27*max(0,tri)+.035*sin(a*3)+.035*cos(a))
    for ring in range(4):
        for i in range(N):
            a=tau*i/N;R=[.59,.70,.65,.54][ring];z=[0,peak[i],peak[i]-.035,.035][ring]
            zz=z+.055*cos(a)+.025*sin(a*2)
            rr=R*(1+.035*sin(a*3))
            v.append((cx+rr*cos(a),cy+rr*sin(a)*.88,cz+zz))
    f=[]
    for ring in range(4):
        for i in range(N):
            j=(i+1)%N;b=ring*N;c=((ring+1)%4)*N;f.append((b+i,b+j,c+j,c+i))
    band=mesh('ForgedRoyalCrown',v,f,metal,False)
    # Modest bevel produces readable metal highlights, not razor thin planes.
    bevel=band.modifiers.new('Hammered bevel','BEVEL');bevel.width=.016;bevel.segments=1
    bpy.context.view_layer.objects.active=band;band.select_set(True);bpy.ops.object.modifier_apply(modifier=bevel.name);band.select_set(False)
    obs=[band]
    obs.append(ribbon_torus('RaisedCrownBaseRim',(cx,cy,cz+.045),.60,.032,edge,40,5,.88,.023))
    obs.append(ribbon_torus('EtchedBandLine',(cx,cy,cz+.102),.62,.018,edge,40,5,.88,.023))
    for i in range(8):
        a=tau*i/8;R=.638;z=cz+.135+.035*cos(a)
        loc=(cx+R*cos(a),cy+R*sin(a)*.88,z)
        obs.append(crystal('CrownGemMount_%s'%i,loc,(.091,.083,.10),gemdark,a))
        C=(cx+(R+.047)*cos(a),cy+(R+.047)*sin(a)*.88,z+.026)
        obs.append(crystal('CrownEmerald_%s'%i,C,(.064,.057,.076),gem,a))
    # One larger central royal stone, on the facing (+Y) panel.
    obs.append(crystal('CentralRoyalEmerald',(cx,cy+.63,cz+.30),(.135,.10,.15),gem,pi/2))
    return obs

def eye_shape(n,side,black,glow,r,h):
    # Deep, narrow eye inset, sharp inner corner toward centre and raised
    # outer brow. Geometry follows the curved gel front.
    def make(scale,offset,mt,name):
        cx=side*.31*r;z0=h*.56;dy=.78*r
        # local 2D outline, angry slant: inner corner lower than outer.
        pts=[(-.24,-.06),(-.17,.085),(.03,.12),(.23,.19),(.27,.045),(.12,-.06),(-.07,-.10)]
        v=[]
        for a,b in pts:
            X=cx+side*a*r*scale;Z=z0+b*r*scale;Y=dy-.13*abs(X)/r+offset+.025*sin(a*9)
            v.append((X,Y,Z))
        center=(cx,dy+offset+.014,z0+.025)
        v.append(center);f=[(len(pts),i,(i+1)%len(pts)) for i in range(len(pts))]
        if side==1:f=[tuple(reversed(q)) for q in f]
        o=mesh(name,v,f,mt,False)
        return o
    return [make(1.14,.02,black,n+'Socket'),make(.74,.04,glow,n+'Ember')]

def rig_all(objects,crest_objects,h,variant):
    # Named deform bones, real vertex groups, skinned GLB; root moves vertically
    # on bounce while body squashes around the ground contact.
    ar=bpy.data.armatures.new('GelReusableRig')
    rig=bpy.data.objects.new('GelArmature',ar);bpy.context.collection.objects.link(rig)
    bpy.context.view_layer.objects.active=rig;rig.select_set(True)
    bpy.ops.object.mode_set(mode='EDIT')
    root=ar.edit_bones.new('Root');root.head=(0,0,0);root.tail=(0,0,.25)
    deform=ar.edit_bones.new('Body');deform.head=(0,0,0);deform.tail=(0,0,h*.82);deform.parent=root
    crest=ar.edit_bones.new('Crest');crest.head=(0,0,h*.84);crest.tail=(0,0,h*1.03);crest.parent=deform
    bpy.ops.object.mode_set(mode='OBJECT')
    rig.data.display_type='OCTAHEDRAL'
    for ob in objects:
        ob.parent=rig
        vg=ob.vertex_groups.new(name='Crest' if ob in crest_objects else 'Body')
        vg.add(range(len(ob.data.vertices)),1.,'REPLACE')
        mod=ob.modifiers.new('Gel reusable armature','ARMATURE');mod.object=rig
    clips={
        'idle':[(1,1,1,0,0),(16,1.025,.96,0,.03),(32,.985,1.035,0,-.02),(48,1,1,0,0)],
        'walk':[(1,1.10,.77,0,-.10),(8,.88,1.20,.16,.10),(14,.95,1.05,.30,.03),(20,1.06,.90,.06,-.04),(24,1.10,.77,0,-.10)],
        'run':[(1,1.13,.75,0,-.12),(6,.88,1.23,.23,.10),(11,.94,1.12,.38,.10),(16,1.08,.81,.02,-.10),(18,1.13,.75,0,-.12)],
        'attack':[(1,1,1,0,0),(9,1.17,.66,0,-.20),(15,.80,1.28,.34,.15),(22,1.24,.55,0,.28),(30,.92,1.10,0,-.15),(38,1,1,0,0)],
        'hit':[(1,1,1,0,0),(5,1.18,.75,0,.22),(12,.96,1.12,.06,-.10),(20,1,1,0,0)],
        'death':[(1,1,1,0,0),(9,.91,1.15,.08,-.12),(20,1.32,.43,0,.28),(32,1.48,.10,0,.05),(44,1.55,.025,0,0)],
    }
    scene=bpy.context.scene;scene.render.fps=24
    rig.animation_data_create()
    for name,keys in clips.items():
        action=bpy.data.actions.new(name);action.use_fake_user=True;rig.animation_data.action=action
        for t,sxz,sy,hop,lean in keys:
            pb=rig.pose.bones['Root'];pb.location=(0,hop*(.73 if variant=='king' else 1.0),0);pb.rotation_mode='XYZ';pb.rotation_euler=(0,0,0);pb.scale=(1,1,1)
            bodypb=rig.pose.bones['Body'];bodypb.rotation_mode='XYZ';bodypb.scale=(sxz,sy,sxz);bodypb.rotation_euler=(lean*.28,0,lean*.11)
            cp=rig.pose.bones['Crest'];cp.rotation_mode='XYZ';cp.rotation_euler=(lean*-0.40,lean*.35,lean*-.62)
            for b,paths in [(pb,('location','rotation_euler','scale')),(bodypb,('scale','rotation_euler')),(cp,('rotation_euler',))]:
                for path in paths:b.keyframe_insert(path,frame=t,group=b.name)
        rig.animation_data.action=None
        track=rig.animation_data.nla_tracks.new();track.name=name
        strip=track.strips.new(name,1,action);strip.name=name
        track.mute=True
    # Export NLA-tracks as separate named actions. Mute all for neutral render.
    scene.frame_set(1)
    for b in rig.pose.bones:
        b.location=(0,0,0);b.rotation_euler=(0,0,0);b.scale=(1,1,1)
    bpy.context.view_layer.update()
    return rig,clips

def render_studio(slug,rig,objects,h,r):
    scene=bpy.context.scene
    rig.data.pose_position='REST'
    for b in rig.pose.bones:
        b.location=(0,0,0);b.rotation_euler=(0,0,0);b.scale=(1,1,1)
    bpy.context.view_layer.update()
    floor=mat('Studio obsidian',(0.018,.025,.038),.12,.82)
    bpy.ops.mesh.primitive_plane_add(size=200,location=(0,0,-.02));p=bpy.context.object;p.data.materials.append(floor)
    world=bpy.data.worlds.new('Night studio');world.use_nodes=True;world.node_tree.nodes.get('Background').inputs['Color'].default_value=(.03,.047,.075,1);world.node_tree.nodes.get('Background').inputs['Strength'].default_value=.27;scene.world=world
    def area(n,loc,power,col,size,target):
        d=bpy.data.lights.new(n,'AREA');d.energy=power;d.color=col;d.shape='DISK';d.size=size
        o=bpy.data.objects.new(n,d);bpy.context.collection.objects.link(o);o.location=loc;o.rotation_euler=(Vector(target)-o.location).to_track_quat('-Z','Y').to_euler()
    target=(0,0,h*.49)
    area('Indigo cool broad key',(3.1,4.6,5.8),690,(.56,.79,1),4.0,target)
    area('Amber back rim',(-4.2,-1.7,4.4),890,(1,.56,.24),3.1,target)
    area('Emerald rim',(2.0,-3.5,3.8),560,(.95,.76,.52) if slug=='pilot_golden_slime' else (.36,.95,.70),2.3,target)
    area('Soft front fill',(-2.2,4.4,2.9),240,(.75,.87,1),3.6,target)
    ca=bpy.data.cameras.new('Inspection orthographic');camera=bpy.data.objects.new('Inspection orthographic',ca);bpy.context.collection.objects.link(camera);scene.camera=camera;ca.type='ORTHO';ca.ortho_scale=max(r*2.65,h*1.67)
    scene.render.engine='CYCLES';scene.cycles.samples=int(os.environ.get('PILOT_SAMPLES','32'));scene.cycles.use_denoising=False;scene.cycles.max_bounces=6;scene.cycles.transparent_max_bounces=8
    scene.render.resolution_x=720;scene.render.resolution_y=720;scene.render.resolution_percentage=100;scene.render.image_settings.file_format='PNG';scene.render.film_transparent=False
    scene.view_settings.view_transform='AgX';scene.view_settings.look='AgX - Medium High Contrast'
    for view,loc in [('front',(0,7.5,h*.75+1.4)),('threequarter',(5.2,7.2,h*.88+1.4))]:
        camera.location=loc;camera.rotation_euler=(Vector((0,0,h*.52))-camera.location).to_track_quat('-Z','Y').to_euler()
        scene.render.filepath=os.path.join(QA,slug+'_'+view+'.png');bpy.ops.render.render(write_still=True)

def build(kind):
    clear();slug={'water':'pilot_water_slime','gold':'pilot_golden_slime','king':'pilot_giant_slime_king'}[kind]
    r,h={'water':(.76,1.10),'gold':(.76,1.02),'king':(1.13,1.42)}[kind]
    objects=[];crest=[];base=None
    if kind=='water':
        base=mat('Cyan translucent gel PBR',(.11,.56,.80),.05,.17,.66,coat=.38)
    elif kind=='gold':
        base=mat('Warm rare forged gold living gel PBR',(.94,.48,.045),.93,.245,1.,coat=.25)
    else:
        base=mat('Royal indigo living gel PBR',(.04,.12,.31),.10,.245,1.,coat=.35)
    ob=body('Sculpted single gel membrane',kind,r,h,base,40 if kind!='king' else 48,14 if kind!='king' else 19);objects.append(ob)
    if kind=='water':
        pale=mat('Suspended bubbles',(.18,.62,.78),.13,.18,.58,coat=.4)
        glint=mat('Cyan bubble inner highlight',(.32,.92,1),.2,.21,.64,(.10,.66,.84),.20)
        # Vary depth and size; bubbles are inside, not glued to exterior.
        for i,(x,y,z,rad) in enumerate([(-.23,.19,.48,.12),(.24,.16,.60,.09),(.01,.25,.28,.071),(.14,-.19,.44,.065),(-.09,-.14,.72,.08),(.28,.08,.31,.052)]):
            objects.append(sphere('Suspended bubble %d'%i,(x,y,z),(rad,rad,rad),pale,10,6))
        # Discreet cyan internal core, pearly fluid and ripple rim.
        objects.append(sphere('Internal fluid heart',(0,-.02,.42),(.19,.16,.21),glint,16,8))
        # Owner-approved polish: retain a seamless rounded gel silhouette.
        # No independent bottom torus/flange or bowl-like rim geometry.
    elif kind=='gold':
        # Faceted suspended mineral glints, deliberately concentrated at upper
        # front crest rather than toy eyes; actual metallic body is the reward.
        amber=mat('Warm amber rare glints',(.99,.71,.18),.59,.23,1,(1,.43,.065),.45)
        bright=mat('Gold coin highlight',(.99,.78,.32),.97,.19)
        for i,(x,y,z,s) in enumerate([(-.23,.47,.78,.058),(.18,.37,.91,.052),(.47,.38,.62,.046),(-.52,-.32,.56,.048),(.08,-.47,.84,.052)]):
            objects.append(crystal('Metallic lustre %d'%i,(x,y,z),(s*.72,s*.66,s*1.16),amber, i*.8))
        objects.append(ribbon_torus('Molten gold meniscus',(0,0,.105),.56,.030,bright,40,5,.88,.065))
    else:
        crown_gold=mat('Tarnished royal hammered gold',(.68,.38,.045),.86,.33)
        crown_edge=mat('Polished golden rim',(.85,.57,.115),.94,.25)
        emerald=mat('Royal emerald gem',(.018,.32,.14),.48,.21,1,(.03,.78,.31),.52)
        darkgold=mat('Obsidian gem setting',(.20,.10,.028),.76,.38)
        crest=crown((.015,-.01,h*.88),crown_gold,crown_edge,emerald,darkgold);objects.extend(crest)
        ink=mat('Deep indigo eye sockets',(.016,.024,.054),.06,.59)
        glow=mat('King eyes molten emerald',(.055,.76,.27),.17,.28,1,(.06,1.0,.23),2.1)
        objects.extend(eye_shape('Left',-1,ink,glow,r,h));objects.extend(eye_shape('Right',1,ink,glow,r,h))
        # Emerald inclusions at flanks and subtle lower gel folds.
        for i in range(6):
            a=tau*i/6+.3
            x=.72*r*cos(a);y=.60*r*sin(a);z=.43+.13*sin(a*2)
            objects.append(crystal('Royal gel mineral %s'%i,(x,y,z),(.085,.073,.108),emerald,a))
        crown_rim=mat('Indigo meniscus band',(.04,.15,.34),.22,.32,.98)
        objects.append(ribbon_torus('Royal lower meniscus',(0,0,.12),r*.74,.045,crown_rim,42,5,.83,.050))
    bpy.ops.object.select_all(action='DESELECT')
    rig,clips=rig_all(objects,crest,h,kind)
    tris=0
    for o in objects:
        o.data.calc_loop_triangles();tris+=len(o.data.loop_triangles)
    # Export only character and rig, no studio geometry/camera/lights.
    bpy.ops.object.select_all(action='DESELECT');rig.select_set(True)
    for o in objects:o.select_set(True)
    bpy.context.view_layer.objects.active=rig
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(ART,slug+'.blend'))
    bpy.ops.export_scene.gltf(filepath=os.path.join(ACTORS,slug+'.glb'), export_format='GLB',use_selection=True,
        export_yup=True,export_skins=True,export_animations=True,export_animation_mode='NLA_TRACKS',export_force_sampling=True,
        export_frame_range=False,export_materials='EXPORT',export_apply=True)
    print('PILOT_METRICS',slug,'triangles',tris,'bones',len(rig.data.bones),'clips',','.join(clips.keys()),flush=True)
    if os.environ.get("PILOT_NO_RENDER")!="1":render_studio(slug,rig,objects,h+(0.37 if kind=="king" else 0),r)
    return {'model':slug,'triangles':tris,'bones':[b.name for b in rig.data.bones],'actions':list(clips)}

if __name__=='__main__':
    args=sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else ['water','gold','king']
    metadata=[build(k) for k in args]
    with open(os.path.join(QA,'slime_metrics'+('_'+args[0] if len(args)==1 else '')+'.json'),'w') as f:json.dump(metadata,f,indent=2)
