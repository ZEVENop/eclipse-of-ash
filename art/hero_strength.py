"""Hero-only art pass: strengthen the original licensed Quaternius skinned meshes.

The imported skeleton, animation tracks, grip joints, and mount/rest offsets are
not modified. Geometry is bulked around its existing anatomy in bind space.
Additional original forged plates are rigidly weighted to the licensed rig.
"""
import math
import numpy as np

def strengthen(j,b,tag,h):
    G,_=h['globals_'](j['nodes'])
    names={n.get('name'):i for i,n in enumerate(j['nodes'])}
    # The source mesh is authored in T-pose with local Z up, Y depth, X width.
    # Work on just the licensed body/leg/foot surfaces (never a held weapon).
    power={'hero_rigged':1.0,'monster':1.30,'dwarf':.90,'mage':.57,'elf':.53}[tag]
    for node in j['nodes']:
        n=node.get('name','')
        if n not in ['King_Body','King_Legs','King_Feet','Medieval_Body','Medieval_Legs','Medieval_Feet'] or 'mesh' not in node:continue
        for prim in j['meshes'][node['mesh']]['primitives']:
            at=prim['attributes'];p=h['read_accessor'](j,b,at['POSITION']).astype(float)*100
            q=p.copy()
            x,y,z=p.T
            # central chest broadens above the belt, with a narrow waist;
            # feather the deformation into the elbow/wrist so grip and reins
            # retain the exact author-supplied joint positions.
            if n.endswith('_Body'):
                chest=np.exp(-((z-1.38)/.24)**2)*np.exp(-((x)/.29)**4)
                q[:,0]+=x*chest*.28*power
                q[:,1]+=(y+.075)*chest*.22*power
                arms=np.clip((np.abs(x)-.22)/.10,0,1)*np.clip((.77-np.abs(x))/.20,0,1)
                center_z=1.452-.065*np.clip((np.abs(x)-.25)/.5,0,1)
                q[:,1]+=(y+.065)*arms*.60*power
                q[:,2]+=(z-center_z)*arms*.48*power
                # A strong upper back without flattening the relief.
                q[:,1]+=(y+.045)*np.exp(-((x)/.22)**4)*np.exp(-((z-1.27)/.28)**2)*.13*power
            elif n.endswith('_Legs'):
                bulk=np.sin(np.pi*np.clip((z-.19)/.89,0,1))*.30*power
                q[:,0]+=(x-np.sign(x)*.105)*bulk
                q[:,1]+=(y+.045)*bulk
            else:
                q[:,0]+=(x-np.sign(x)*.11)*.10*power
            at['POSITION']=h['acc'](j,b,q*.01,'VEC3',target=34962)
    if tag in ('mage','elf'):
        # Stronger original body, no borrowed armor or weapon from another hero.
        return
    add=h['add_material'];mesh=h['accessory_mesh'];loft=h['loft_equipment'];prism=h['prism_outline']
    monster=tag=='monster'
    titan=tag=='dwarf'
    steel=add(j,b,'Hero tempered polished black steel' if not titan else 'Stoneforge tempered bronze steel',[.050,.065,.092] if not titan else [.145,.092,.055],.58)
    trim=add(j,b,'Hero beveled silver plate edges' if not titan else 'Stoneforge gilt plate edging',[.20,.24,.31] if not titan else [.33,.19,.052],.65)
    shadow=add(j,b,'Hero articulated armor dark chain',[.020,.025,.041],.22)
    red=add(j,b,'Hero crimson eclipse rune',[.44,.025,.025],.23,[.72,.02,.03])
    for m in j['materials']:
        n=m.get('name','').lower()
        if any(k in n for k in ['metal','steel','iron','beveled','bronze']):
            pm=m['pbrMetallicRoughness'];pm['metallicFactor']=min(.68,max(.40,pm.get('metallicFactor',.4)));pm['roughnessFactor']=.35
    if monster:
        # Former horn model included two pale front cheek fins. Remove only
        # those two overlays, keep the sweeping animated horn geometry.
        for node in j['nodes']:
            if node.get('name')=='DemonHornCrown' and 'mesh' in node:
                horn=j['meshes'][node['mesh']]
                horn['primitives']=[p for p in horn['primitives'] if 'oxidized edge' not in j['materials'][p['material']].get('name','').lower()]
    if not titan:
        # Closed pointed gothic helmet: dark breastplate steel, deep recessed
        # eye slit, metallic jaw. Distinct horn crown remains on Monster.
        hx,hy,hz=G[names['Head']][:3,3];parts=[]
        visor=add(j,b,'Hero abyss matte visor',[.010,.015,.028],.14)
        j['materials'][visor]['pbrMetallicRoughness']['roughnessFactor']=.70
        v,f=loft(hx,hy,hz,[(-.015,.075,.073),(.045,.116,.124),(.122,.136,.136),(.232,.124,.118),(.268,.093,.084),(.34,.043,.036),(.37,.006,.008)],16)
        parts.append((v,f,steel))
        v,f=prism([(-.105,.064),(.105,.064),(.126,.146),(.105,.205),(.036,.221),(0,.195),(-.036,.221),(-.105,.205),(-.126,.146)],hz+.102,hz+.146,hx,hy)
        parts.append((v,f,shadow))
        for sign in (-1,1):
            poly=[(sign*.012,.16),(sign*.115,.192),(sign*.109,.139),(sign*.048,.068),(sign*.012,.071)]
            if sign<0:poly.reverse()
            v,f=prism(poly,hz+.147,hz+.17,hx,hy);parts.append((v,f,visor))
            slit=[(sign*.019,.172),(sign*.111,.195),(sign*.106,.171),(sign*.022,.149)]
            if sign<0:slit.reverse()
            v,f=prism(slit,hz+.169,hz+.177,hx,hy);parts.append((v,f,red))
            if not monster:
                ear=[(sign*.055,.26),(sign*.11,.395),(sign*.15,.22)]
                if sign<0:ear.reverse()
                v,f=prism(ear,hz-.016,hz+.055,hx,hy);parts.append((v,f,steel))
        mesh(j,b,'HeroTemperedVisor','Head',parts)
    # Chest is rounded out in a full forged cuirass, not a bare barrel.
    # Progressive lower bands give a believable tapered waist and strong chest.
    cx,cy,cz=G[names['Chest']][:3,3]
    for node in j['nodes']:
        if node.get('name') in ('DemonGothicCuirass','BloodRedEclipseSeal','WolfBeastHelmet') and tag in ('hero_rigged','monster'):
            node.pop('mesh',None);node.pop('skin',None)
    size=1.15 if monster else (1.0 if not titan else .99)
    parts=[]
    v,f=loft(cx,cy,cz,[(-.30,.156*size,.111),(-.25,.175*size,.137),(-.12,.207*size,.154),(-.02,.248*size,.183),(.072,.224*size,.167),(.117,.135*size,.111)],18)
    parts.append((v,f,steel))
    # Low ridge of silver-steel inlaid around upper neck and waist.
    for sy,rx,rz in [(-.267,.169,.138),(.081,.211,.165)]:
        v,f=loft(cx,cy,cz,[(sy-.009,rx*size,rz),(sy+.010,rx*size,rz)],18);parts.append((v,f,trim))
    # Two curved, rounded pectoral relief plates with a central ridge.
    for s in (-1,1):
        points=[(s*.023,-.084),(s*.045,.049),(s*.112,.052),(s*.204,.020),(s*.182,-.066),(s*.097,-.112)]
        if s<0:points.reverse()
        v,f=prism(points,cz+.146,cz+.195,cx,cy+.015);parts.append((v,f,steel))
        brow=[(s*.022,-.046),(s*.112,.027),(s*.19,.008),(s*.175,-.018),(s*.10,-.002)]
        if s<0:brow.reverse()
        v,f=prism(brow,cz+.197,cz+.203,cx,cy+.015);parts.append((v,f,trim))
        for k in range(3):
            py=cy-.093-.054*k
            points=[(s*.023,.024),(s*.164-.005*s*k,.042),(s*.180-.007*s*k,-.010),(s*.09,-.036),(s*.022,-.021)]
            if s<0:points.reverse()
            v,f=prism(points,cz+.132,cz+.168-k*.006,cx,py);parts.append((v,f,steel if k!=1 else shadow))
    v,f=prism([(math.cos(i*2*math.pi/20)*.037,math.sin(i*2*math.pi/20)*.037) for i in range(20)],cz+.203,cz+.215,cx,cy-.022);parts.append((v,f,red))
    mesh(j,b,'HeroTemperedCuirass','Chest',parts)

    # Build mobile-friendly bevelled arm pieces along actual joint axes;
    # all use rigid skin weights and stay in the original animation skeleton.
    def along(a,end,rings,n=12):
        a,end=np.array(a),np.array(end);d=end-a
        d/=np.linalg.norm(d)
        ref=np.array([0.,0.,1.]) if abs(d[2])<.9 else np.array([1.,0.,0.])
        b0=np.cross(d,ref);b0/=np.linalg.norm(b0);b1=np.cross(d,b0)
        vv=[];ff=[]
        for t,r,rd in rings:
            for i in range(n):
                ang=i*2*math.pi/n;vv.append(tuple(a+t*(end-a)+b0*r*math.cos(ang)+b1*rd*math.sin(ang)))
        for k in range(len(rings)-1):
            for i in range(n):ff.append((k*n+i,k*n+(i+1)%n,(k+1)*n+(i+1)%n,(k+1)*n+i))
        ff += [tuple(reversed(range(n))),tuple(range((len(rings)-1)*n,len(rings)*n))];return vv,ff
    for side in ('L','R'):
        shoulder=G[names['UpperArm.'+side]][:3,3]
        elbow=G[names['LowerArm.'+side]][:3,3]
        wrist=G[names['Wrist.'+side]][:3,3]
        ps=[]
        # Three overlapping rounded, scalloped pauldrons with gilded edge.
        for offset,r in [(-.22,.154),(.12,.135),(.41,.108)]:
            rad=r*size;v,f=along(shoulder,elbow,[(offset,rad*.63,rad*.64),(offset+.06,rad,rad*.91),(offset+.35,rad*.80,rad*.76),(offset+.44,rad*.66,rad*.67)])
            ps.append((v,f,steel))
            v,f=along(shoulder,elbow,[(offset+.32,rad*.84,rad*.80),(offset+.39,rad*.77,rad*.73)]);ps.append((v,f,trim))
        mesh(j,b,'HeroTemperedShoulder'+side,'UpperArm.'+side,ps)
        ps=[]
        v,f=along(elbow,wrist,[(.06,.066*size,.059*size),(.25,.100*size,.088*size),(.55,.090*size,.085*size),(.82,.059*size,.055*size),(.94,.048*size,.049*size)],12)
        ps.append((v,f,steel))
        for t,r in [(.15,.075),(.77,.065)]:
            v,f=along(elbow,wrist,[(t,r*size,r*.92*size),(t+.07,r*size,r*.92*size)])
            ps.append((v,f,trim))
        mesh(j,b,'HeroTemperedVambrace'+side,'LowerArm.'+side,ps)
        # Thigh armor retains real movement and leaves knee joints free.
        thigh=G[names['UpperLeg.'+side]][:3,3];knee=G[names['LowerLeg.'+side]][:3,3]
        ps=[]
        v,f=along(thigh,knee,[(.08,.102*size,.102),(.24,.128*size,.119),(.66,.107*size,.092),(.89,.066*size,.067)])
        ps.append((v,f,steel))
        v,f=along(thigh,knee,[(.64,.098*size,.084),(.69,.092*size,.080)])
        ps.append((v,f,trim))
        mesh(j,b,'HeroTemperedTasset'+side,'UpperLeg.'+side,ps)
    # Monster gets visibly distinct horned contours and animated galaxy
    # material on every armor part at runtime, not just its cape.

    # Coalesce repeated trim/steel geometry on the same skinned accessory.
    # Same materials, normals, weights, triangles; fewer draw calls per hero.
    for node in j['nodes']:
        if not node.get('name','').startswith('HeroTempered') or 'mesh' not in node:continue
        source=j['meshes'][node['mesh']]['primitives'];groups={}
        for primitive in source:groups.setdefault(primitive['material'],[]).append(primitive)
        merged=[]
        for material,prims in groups.items():
            if len(prims)==1:merged.append(prims[0]);continue
            attrs={k:[] for k in prims[0]['attributes']};inds=[];offset=0
            for pr in prims:
                for k,a in pr['attributes'].items():attrs[k].append(h['read_accessor'](j,b,a))
                inds.append(h['read_accessor'](j,b,pr['indices']).astype('uint32')+offset)
                offset+=j['accessors'][pr['attributes']['POSITION']]['count']
            a0=prims[0]['attributes'];output={}
            for name,arrays in attrs.items():
                old=j['accessors'][a0[name]]
                output[name]=h['acc'](j,b,np.concatenate(arrays,axis=0),old['type'],old['componentType'],34962)
            indices=h['acc'](j,b,np.concatenate(inds,axis=0),'SCALAR',5123 if offset<65536 else 5125,34963)
            merged.append({'attributes':output,'indices':indices,'material':material,'mode':4})
        j['meshes'][node['mesh']]['primitives']=merged
