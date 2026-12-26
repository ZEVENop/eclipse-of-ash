"""Additional original gothic architecture assets for Eclipse of Ash.
Run from the project root: blender -b -t 4 -P art/architecture_blender.py.
Reuses original generated materials, without overwriting existing world geometry.
After a cathedral rebuild, run art/quality_v40/cathedral_facade_v40.py on the
project to restore the exact corrected front glazing/trim depth against masonry."""
from pathlib import Path
P=Path(__file__).resolve().parent/'world_blender.py'
exec(compile(P.read_text().split('\nsetup()\n')[0],str(P),'exec'))
setup()
# Stone textures designed to read under blue moonlight.
texmat('AshMasonry',brick(7,5,(.29,.32,.40),712))
texmat('CutLimestone',brick(5,4,(.38,.41,.47),218))
texmat('BlackSlate',brick(9,7,(.17,.20,.28),322,True))
solid('SapphireGlass',(.045,.16,.36),.5,.6)
solid('VioletGlass',(.20,.05,.37),.5,.8)
solid('RubyGlass',(.35,.032,.073),.5,.5)
solid('AmberGlass',(.39,.15,.023),.5,.65)
solid('Void',(0.009,.011,.026),.97)
def lancet_points(w,h,spring,steps=10):
    # two circular arcs crossing at apex, correctly vertical at spring.
    r=w/2; rise=h-spring; c=(rise*rise-r*r)/(2*r); R=c+r
    pts=[(-r,0),(-r,spring)]
    ang=math.atan2(rise,c)
    for i in range(1,steps+1):
        t=i*ang/steps
        pts.append((c-R*math.cos(t),spring+R*math.sin(t)))
    for i in range(steps-1,-1,-1):
        t=i*ang/steps
        pts.append((-c+R*math.cos(t),spring+R*math.sin(t)))
    pts.append((r,0))
    return pts
def extrude_outline(name,outline,y1,y2,mat,repeat=2):
    v=[(x,y,z) for y in (y1,y2) for x,z in outline];n=len(outline)
    f=[tuple(range(n)),tuple(reversed(range(n,n*2)))]+[(i,(i+1)%n,(i+1)%n+n,i+n) for i in range(n)]
    return mesh(name,v,f,mat,repeat)
def arch_ring(name,x,z,w,h,spring,depth,y,thick,mat='CutLimestone'):
    inner=lancet_points(w,h,spring,12)
    outer=lancet_points(w+2*thick,h+thick,spring,12)
    for i in range(len(inner)-1):
        a,b=inner[i],inner[i+1];c,d=outer[i+1],outer[i]
        # Slightly inset joints produce individual voussoirs
        coords=[(px+x,pz+z) for px,pz in (a,b,c,d)]
        mid=Vector((sum(xx for xx,_ in coords)/4,sum(zz for _,zz in coords)/4))
        coords=[tuple(mid+(Vector(p)-mid)*.98) for p in coords]
        extrude_outline(name,coords,y-depth/2,y+depth/2,mat,1.12)
def wall_with_portal(name,w,h,depth,ow,oh,spring):
    # Passage is truly open through depth, covered only above arch.
    ap=lancet_points(ow,oh,spring,16)
    for a,b in zip(ap[1:-2],ap[2:-1]):
        extrude_outline(name,[a,b,(b[0],h),(a[0],h)],-depth/2,depth/2,'AshMasonry',2.2)
    box('LeftCurtainWall',(-(w+ow)/4,0,h/2),((w-ow)/2,depth,h),'AshMasonry',.06,repeat=2.2)
    box('RightCurtainWall',((w+ow)/4,0,h/2),((w-ow)/2,depth,h),'AshMasonry',.06,repeat=2.2)
def pier(x,y,h=8.6,w=.96):
    box('SteppedPlinth',(x,y,.19),(w*1.38,1.08,.38),'CutLimestone',.035,repeat=1.25)
    box('PierShaft',(x,y,h/2+.23),(w,.83,h),'AshMasonry',.07,repeat=2)
    for z in (.52,h*.36,h*.75,h+.18):
        box('PierStringcourse',(x,y,z),(w*1.18,1.10,.19),'CutLimestone',.03,repeat=.8)
    box('GothicPinnacleBase',(x,y,h+.4),(w*1.1,1.0,.28),'CutLimestone',.04)
    lathe('Pinnacle',(x,y,h+.54),[(0,.55),(.28,.48),(1,.32),(1.7,.20),(2.3,.05)],'AshMasonry',8,1.45)
    lathe('PinnacleFinial',(x,y,h+2.83),[(0,.10),(.16,.14),(.30,.04),(.52,0)],'Gold',8)
def gatehouse():
    # large open court portal 5.4m wide x 8.0m tall; tall flank walls and portal ribs.
    ow,oh,s,w,h,d=5.4,8.1,4.70,11.8,9.25,2.30
    wall_with_portal('GothicGateCurtain',w,h,d,ow,oh,s)
    for sign in (-1,1):
        y=sign*(d/2+.045)
        for j in range(4):
            arch_ring('RecessedGothicRib',0,0,ow+j*.42,oh+j*.27,s,.15,y+sign*j*.105,.23,'CutLimestone' if j!=1 else 'AshMasonry')
        for x in (-3.63,3.63):
            pier(x,sign*1.65,8.5,.65)
        for x in (-5.1,5.1):
            pier(x,sign*1.25,8.7,1.16)
        # narrow traceried side windows, no glass in portal itself
        for x in (-4.52,4.52):
            z=3.4
            pts=[(x+px,pz+z) for px,pz in lancet_points(.52,2.27,1.21,6)]
            extrude_outline('GateWindowRecess',pts, y+sign*.04,y+sign*.055,'Void')
            arch_ring('GateTracery',x,z,.52,2.27,1.21,.1,y+sign*.10,.11)
    for x in (-4.8,4.8):
        box('FlankButtress',(x,0,4.30),(1.78,3.12,8.6),'AshMasonry',.055,repeat=2)
        box('FlankCornice',(x,0,8.76),(2.02,3.32,.27),'CutLimestone',.03)
    box('UpperStringCourse',(0,0,9.21),(12.0,2.57,.24),'CutLimestone',.035,repeat=1.5)
    box('CrenelParapet',(0,0,9.55),(12,2.42,.50),'AshMasonry',.035)
    for x in [i*.92 for i in range(-6,7)]:
        for y in (-1.01,1.01):
            box('Merlon',(x,y,9.99),(.56,.51,.69),'AshMasonry',.035)
            box('MerlonCap',(x,y,10.37),(.66,.60,.12),'CutLimestone',.035)
    # front decorative heraldic shields above arch side shoulders (original motif)
    for sign in (-1,1):
        for x in (-1.08,1.08):
            y=sign*(d/2+.13)
            shield=[(x-.36,8.77),(x+.36,8.77),(x+.32,8.20),(x,7.96),(x-.32,8.2)]
            extrude_outline('CarvedShield',shield,y-sign*.03,y+sign*.05,'CutLimestone')
def facade_lancet(x,y,z,w,h,glass='SapphireGlass'):
    pts=[(x+px,pz+z) for px,pz in lancet_points(w,h,h*.52,8)]
    extrude_outline('InsetLancetDark',pts,y-.09,y-.04,'Void',1)
    pts=[(x+px*.84,pz*.94+z+.03) for px,pz in lancet_points(w,h,h*.52,8)]
    extrude_outline('InsetStainedGlass',pts,y-.12,y-.08,glass,1)
    arch_ring('CarvedLancetFrame',x,z,w,h,h*.52,.15,y-.21,.15)
    beam('LancetMullion',(x,y-.26,z+.04),(x,y-.26,z+h*.91),.08,'CutLimestone')
    for p in (-1,1):
        beam('LancetTracery',(x,y-.25,z+h*.58),(x+p*w*.37,y-.25,z+h*.45),.065,'CutLimestone')
def spire(x,y,z,r,hh):
    lathe('RibbedGothicSpire',(x,y,z),[(0,r),(hh*.06,r*.98),(hh*.32,r*.69),(hh*.68,r*.32),(hh*.9,r*.09),(hh,0)],'BlackSlate',16,2.0)
    for j in range(8):
        a=j*math.tau/8
        ps=[(x+rr*math.cos(a),y+rr*math.sin(a),z+zz) for zz,rr in [(0,r),(hh*.32,r*.69),(hh*.68,r*.32),(hh*.9,r*.09),(hh,0)]]
        for aa,bb in zip(ps,ps[1:]):beam('SpireRib',aa,bb,.10,'CutLimestone')
    lathe('SpireFinial',(x,y,z+hh),[(0,.12),(.22,.17),(.39,.08),(.69,.03)],'Gold',8)
def tower_keep(x,y,w=4,h=15,spireh=8,clear=0):
    # Compressed castle shell: tower bases are open on the playable side.
    # Central crossing tower starts above hall vault, never obstructs nave.
    if clear<=0:
        box('TowerFooting',(x,y,.3),(w+.7,w+.8,.6),'AshMasonry',.06,repeat=2)
        box('TowerMasonry',(x,y,h/2),(w,w,h),'AshMasonry',.08,repeat=2.4)
    else:
        low=min(clear,h-.5)
        if abs(x)>1:
            sx=1 if x>0 else -1
            outer=x+sx*(w*.5-.32)
            box('HollowTowerOuterWall',(outer,y,low*.5),(.64,w,low),'AshMasonry',.05,repeat=2)
            # retain front/back masonry at exterior ends only, not interior footprint.
            for sy in (-1,1):
                box('HollowTowerReturn',(outer,y+sy*w*.44,low*.5),(1.1,.50,low),'AshMasonry',.05,repeat=2)
        box('TowerMasonryAboveHall',(x,y,(low+h)*.5),(w,w,h-low),'AshMasonry',.08,repeat=2.4)
    for z in (.65,5.1,9.15,h-.45,h+.04):
        if z>=clear:box('TowerCornice',(x,y,z),(w+.25,w+.25,.22),'CutLimestone',.035,repeat=1.6)
    for a in (-1,1):
        for b in (-1,1):
            if clear<=0 or abs(x)>1 and a==(1 if x>0 else -1):box('TowerButtress',(x+a*(w*.44),y+b*(w*.44),h*.47),(.65,.65,h*.89),'CutLimestone',.05,repeat=1.4)
            # corner finials give dense gothic silhouette
            lathe('TowerCornerPinnacle',(x+a*w*.43,y+b*w*.43,h+.03),[(0,.45),(.9,.32),(1.66,.05)],'AshMasonry',8,1.15)
    for z,l in [(2.1,2.7),(6.2,2.3),(10.25,3.0)]:
        if z>=clear or abs(x)>1:facade_lancet(x,y-w*.5-.033,z,w*.36,l,'SapphireGlass' if z!=6.2 else 'AmberGlass')
    box('TowerBellRoofDeck',(x,y,h+.20),(w+.4,w+.4,.30),'CutLimestone',.05)
    spire(x,y,h+.35,w*.56,spireh)
def cathedral():
    # Original western silhouette, rebuilt as a real extensible hollow shell.
    # Front at y=-6.66 (Godot z=+6.66), rear at y=29.88.
    w=17.8; h=12.4; front=-6.66; rear=29.88; curtain=.63
    # Open arched front and rear: only side masonry and vault fill over lancet.
    # No solid nave, no PortalDoor, no solid crossing tower below vault.
    def face_at(y,base,roof_h,ow=4.6,oh=6.2,spring=3.75):
        ap=lancet_points(ow,oh,spring,18)
        for a,b in zip(ap[1:-2],ap[2:-1]):
            extrude_outline('OpenPortalOverhead',[(a[0],a[1]+base),(b[0],b[1]+base),(b[0],roof_h),(a[0],roof_h)],y-curtain/2,y+curtain/2,'AshMasonry',2.2)
        for sign in (-1,1):
            box('PortalFlankingMasonry',(sign*(w+ow)/4,y,(roof_h+base)/2),((w-ow)/2,curtain,roof_h-base),'AshMasonry',.05,repeat=2.4)
        for i in range(3):
            arch_ring('WestPortalRecess',0,base,ow+i*.36,oh+i*.26,spring,.24,y-.15-i*.10,.25)
    face_at(front,0.70,h,4.6,6.6,3.8)
    face_at(rear,5.70,h+5.1,4.6,6.6,3.8)
    # Side walls and pitched lead roofs separated from the walkable interior.
    # Interior hall scales to width 16 m; only these outer strips carry masonry.
    for za,zb,base,top0,top1 in [(front,8.46,0,12.7,12.7),(8.46,16.02,0,12.7,17.8),(16.02,rear,5.0,17.8,17.8)]:
        ln=zb-za;cy=(za+zb)/2
        for sign in (-1,1):
            xx=sign*(w/2-.27)
            box('HollowNaveSidewall',(xx,cy,(top0+top1)*.25),(0.54,ln,(top0+top1)*.5),'AshMasonry',.05,repeat=2.4)
            for zz in (1.0+base,4.9+base,9.32+base,12.25+base):
                if zz<max(top0,top1):
                    box('NaveSideCarvedCourse',(xx,cy,zz),(.85,ln+.12,.25),'CutLimestone',.03,repeat=1.75)
        v=[(-w*.51,za,top0),(-w*.51,zb,top1),(0,zb,top1+4.9),(0,za,top0+4.9),(w*.51,zb,top1),(w*.51,za,top0)]
        mesh('NaveLeadRoof',v,[(0,1,2,3),(3,2,4,5)],'BlackSlate',2.7)
    for yy,hh in [(front,12.7),(rear,17.8)]:
        extrude_outline('NaveGable',[(-w/2,hh),(w/2,hh),(0,hh+4.9)],yy-.12,yy+.12,'AshMasonry',2.15)
        for sign in (-1,1):
            beam('CarvedGableRib',(sign*w*.5,yy,hh),(0,yy,hh+4.9),.25,'CutLimestone')
            for i in range(11):
                t=(i+1)/12;xx=sign*w*.5*(1-t);zz=hh+4.9*t
                lathe('GableCrocket',(xx,yy,zz),[(0,.18),(.18,.21),(.38,.03)],'CutLimestone',7)
    y=front-.04
    for x in (-5.4,-3.4,3.4,5.4):
        facade_lancet(x,y,5.2,1.25,4.4,'VioletGlass' if abs(x)>4 else 'SapphireGlass')
        box('FaçadeButtress',(x,y-.21,2.5),(.42,.45,5),'CutLimestone',.045)
    # octagonal and circular glass rose with stained segments and lead network
    cx,cz,r=0,10.3,2.11
    for i in range(16):
        a=i*math.tau/16;b=(i+1)*math.tau/16
        outline=[(cx,cz),(cx+r*math.cos(a),cz+r*math.sin(a)),(cx+r*math.cos(b),cz+r*math.sin(b))]
        extrude_outline('RoseGlassSegment',outline,y-.19,y-.08,['RubyGlass','SapphireGlass','VioletGlass','AmberGlass'][i%4])
        beam('RoseStoneSpoke',(cx,y-.25,cz),(cx+r*math.cos(a),y-.25,cz+r*math.sin(a)),.10,'CutLimestone')
        for rad in (r,r*.61):
            beam('RoseTraceryRing',(cx+rad*math.cos(a),y-.28,cz+rad*math.sin(a)),(cx+rad*math.cos(b),y-.28,cz+rad*math.sin(b)),.17,'CutLimestone')
    # front two high western towers, rear corner towers, central crossing spire.
    tower_keep(-8.7,-4.5,3.9,14.2,8.1,12.5)
    tower_keep(8.7,-4.5,3.9,15.1,7.5,12.5)
    for x in (-8.5,8.5):
        tower_keep(x,25.8,3.4,18.4,6.5,17.0)
    tower_keep(0,1.75,3.4,17.2,5.7,13.4)
    # flying buttress arches repeated along sides
    for sign in (-1,1):
        for yy in (-1.9,1.6):
            px=sign*8.75
            box('FlyingButtressOuter',(px,yy,3.3),(1.08,1.05,6.6),'AshMasonry',.07)
            lathe('FlyingButtressFinial',(px,yy,6.6),[(0,.62),(.7,.43),(1.5,.1)],'CutLimestone',8)
            ps=[(px,yy,6.2),(px-sign*.28,yy,7.28),(px-sign*.71,yy,8.32),(px-sign*1.30,yy,9.35),(px-sign*1.64,yy,9.84)]
            for a,b in zip(ps,ps[1:]):beam('FlyingArchOuter',a,b,.58,'CutLimestone',.61)
            for i in range(4):
                z=3.2+i*1.4
                box('SteppedButtressBand',(px,yy,z),(1.18,1.11,.18),'CutLimestone',.025)
    # imposing stair plinth
    # Entry courtyard uses original physical terrain, no blocking stair plinth.

# Fast direct-mesh assembly: avoid one Blender operator execution for each stone.
import bmesh

def box(name,loc,dim,mat,bevel=0,rot=None,repeat=1.5):
    bm=bmesh.new()
    bmesh.ops.create_cube(bm,size=1)
    for v in bm.verts:
        v.co.x*=dim[0];v.co.y*=dim[1];v.co.z*=dim[2]
    if bevel:
        bmesh.ops.bevel(bm,geom=list(bm.edges),offset=min(bevel,min(dim)*.4),segments=1,affect='EDGES')
    me=bpy.data.meshes.new(name);bm.to_mesh(me);bm.free();me.update()
    o=bpy.data.objects.new(name,me);bpy.context.collection.objects.link(o);o.location=loc;assign(o,mat);world_uv(o,repeat)
    if rot:o.rotation_euler=rot
    return o

def export_fast(name,fn):
    clear();fn();bpy.context.view_layer.update();buckets={}
    obs=[o for o in bpy.context.scene.objects if o.type=='MESH']
    for o in obs:
        a=buckets.setdefault(o.data.materials[0].name, [[],[],[],[]]);v,f,uv,smooth=a
        vi=len(v);v.extend([tuple(o.matrix_world@x.co) for x in o.data.vertices])
        for p in o.data.polygons:
            f.append(tuple(vi+i for i in p.vertices));smooth.append(p.use_smooth)
            uv.extend([tuple(o.data.uv_layers.active.data[i].uv) for i in p.loop_indices])
    bpy.data.batch_remove(ids=obs)
    for mat,(v,f,uv,smooth) in buckets.items():
        o=mesh(name+'__'+mat,v,f,mat,1)
        u=o.data.uv_layers.active
        for i,p in enumerate(o.data.polygons):p.use_smooth=smooth[i]
        u.data.foreach_set('uv',np.array(uv,dtype=np.float32).ravel())
    bpy.context.view_layer.update()
    bpy.ops.object.select_all(action='SELECT')
    bpy.ops.export_scene.gltf(filepath=str(OUT/(name+'.glb')),export_format='GLB',export_yup=True,export_apply=True,export_texcoords=True,export_normals=True,export_materials='EXPORT')
    vs=[o.matrix_world@Vector(c) for o in bpy.context.scene.objects if o.type=='MESH' for c in o.bound_box]
    print('ASSET',name,'GODOT_BOUNDS',tuple(round(max(v[i] for v in vs)-min(v[i] for v in vs),2) for i in (0,2,1)),'FACES',sum(len(o.data.polygons) for o in bpy.context.scene.objects if o.type=='MESH'),flush=True)

for name,fn in [('cathedral',cathedral)]:export_fast(name,fn)
