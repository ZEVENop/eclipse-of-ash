"""Hero-only original dark fantasy tailoring for the two under-detailed cloth classes.
Reuse proven licensed rig mesh/attachment exporter; do not alter a single
original geometry, bone, animation, weapon transform, or shared NPC source.
"""
from pathlib import Path
import ast, hashlib, io, json, math, struct
import numpy as np
from scipy.spatial.transform import Rotation as R
from PIL import Image
from hero_preview_pack import prune

ROOT=Path(__file__).resolve().parent.parent
SRC=ROOT/'assets/actors'
DEST=SRC/'player_v22'
# Load only utility definitions from source builder (no argument parsing or rebuild).
tree=ast.parse((ROOT/'art/rigged_variants.py').read_text())
defs=[n for n in tree.body if isinstance(n,ast.FunctionDef) or isinstance(n,ast.Assign) and any(isinstance(x,ast.Name) and x.id in {'SIZES','CT'} for x in n.targets)]
exec(compile(ast.Module(defs,type_ignores=[]),'rigged_variants_utilities','exec'))

def make_material(j,b,name,color,metal,rough):
    m=add_material(j,b,name,color,metal)
    j['materials'][m]['pbrMetallicRoughness']['roughnessFactor']=rough
    return m
def tune(j,tag):
    # Preserve authored colors but remove metal reflection from skin,
    # leather, felt, cloth; hard edges and buckles remain metal.
    for m in j['materials']:
        name=m['name'].lower(); p=m['pbrMetallicRoughness']
        if not name.startswith(tag+'_'):continue
        role=name.split('_',1)[1]
        if role in ('metal','metal_dark','gold'):
            p['metallicFactor']=.42 if role!='gold' else .55
            p['roughnessFactor']=.46 if role!='gold' else .52
        elif role=='skin':
            p['metallicFactor']=0.;p['roughnessFactor']=.82
            p['baseColorFactor']=[.88,.84,.79,1]
        elif role in ('white','brown'):
            p['metallicFactor']=0.;p['roughnessFactor']=.78
        else:
            p['metallicFactor']=0.;p['roughnessFactor']=.89
            if role=='black':
                p['baseColorFactor']=[.87,.84,1,1] if tag=='mage' else [.68,.90,.72,1]
            elif 'brown' in role:
                p['baseColorFactor']=[.80,.76,.87,1] if tag=='mage' else [.82,.91,.73,1]

def ring_points(cx,cy,cz,rows,n=20):
    """A continuous shell with opening for the neck. Rows give radii, height,
    and front drop. Forward is -Z; no vertices over the face or wrist."""
    vv=[];ff=[]
    for rx,rz,dy,drop in rows:
        for i in range(n):
            a=2*math.pi*i/n
            vv.append((cx+rx*math.cos(a),cy+dy-drop*max(0,-math.sin(a))**2,cz+rz*math.sin(a)))
    for k in range(len(rows)-1):
        for i in range(n):
            z=(i+1)%n
            ff.append((k*n+i,k*n+z,(k+1)*n+z,(k+1)*n+i))
    return vv,ff

def strip(points,width=.013):
    # Ribbon on front of garment, in world-space XY, preserving actual posed Chest.
    v=[];f=[]
    for i,p in enumerate(points):
        a=np.array(points[max(0,i-1)]);z=np.array(points[min(len(points)-1,i+1)])
        t=(z-a); t[2]=0;t/=max(np.linalg.norm(t),1.e-8)
        d=np.array([-t[1],t[0],0])*width*.5
        v.extend([tuple(np.array(p)+d),tuple(np.array(p)-d)])
    for i in range(len(points)-1):f.append((i*2,i*2+1,i*2+3,i*2+2))
    return v,f

def patch(poly,z,material):
    # Face normal on front (-Z). Prism makes trim substantial and avoids z-fight.
    v,f=prism_outline(list(reversed(poly)),z+.004,z)
    return v,f,material
def merge(parts):
    grouped={}
    for v,f,m in parts:
        vv,ff=grouped.setdefault(m,([],[]))
        o=len(vv);vv.extend(v);ff.extend(tuple(x+o for x in face) for face in f)
    return [(v,f,m) for m,(v,f) in grouped.items()]
def decorate(j,b,tag):
    G,_=globals_(j['nodes']); names={n.get('name'):i for i,n in enumerate(j['nodes'])}
    cx,cy,cz=G[names['Chest']][:3,3]
    if tag=='mage':
        wool=make_material(j,b,'V22 pilgrim plum wool',[.069,.048,.112],0,.91)
        braid=make_material(j,b,'V22 worn brass thread',[.34,.24,.095],.27,.63)
        linen=make_material(j,b,'V22 deep indigo collar lining',[.029,.023,.051],0,.92)
        crystal=make_material(j,b,'V22 dull moonstone clasp',[.23,.18,.36],.14,.46)
        # The shoulder capelet is short, flexible-looking, and ends above the elbow.
        # The pointed front drop and fine metal-thread rim read as a pilgrim's vestment.
        rows=[(.081,.068,.155,0),(.105,.099,.121,.014),(.161,.155,.075,.063),(.223,.184,.012,.08),(.218,.176,-.007,.08)]
        v,f=ring_points(cx,cy,cz,rows);parts=[(v,f,wool)]
        v,f=ring_points(cx,cy+0.002,cz,[(.219,.181,-.002,.080),(.225,.186,.013,.081)]);parts.append((v,f,braid))
        v,f=ring_points(cx,cy,cz,[(.082,.069,.157,0),(.091,.077,.148,.002)]);parts.append((v,f,braid))
        v,f=ring_points(cx,cy-.004,cz,[(.210,.174,-.006,.073),(.220,.182,-.011,.080)]);parts.append((v,f,linen))
        # Narrow original embroidered V, a single pointed silver-violet brooch.
        z=cz-.196
        points=[(cx-.14,cy+.025,z),(cx-.073,cy-.044,z-.003),(cx,cy-.087,z-.005),(cx+.073,cy-.044,z-.003),(cx+.14,cy+.025,z)]
        v,f=strip(points,.010);parts.append((v,f,braid))
        gem=[(cx,cy-.053),(cx+.032,cy-.093),(cx,cy-.133),(cx-.032,cy-.093)]
        parts.append(patch(gem,z-.012,braid))
        gem=[(cx,cy-.064),(cx+.020,cy-.093),(cx,cy-.121),(cx-.020,cy-.093)]
        parts.append(patch(gem,z-.019,crystal))
        for mat in [wool,braid,linen]:j['materials'][mat]['doubleSided']=True
        accessory_mesh(j,b,'V22PilgrimShoulderMantle','Chest',merge(parts))
    else:
        hide=make_material(j,b,'V22 weathered chestnut hide',[.106,.054,.025],0,.87)
        moss=make_material(j,b,'V22 forest olive woven fabric',[.086,.119,.062],0,.9)
        brass=make_material(j,b,'V22 antique verdigris brass',[.23,.24,.115],.55,.52)
        shadow=make_material(j,b,'V22 ranger charcoal underside',[.034,.025,.019],0,.94)
        # Shoulder capelet only spans upper chest/back; unlike the Mage it is
        # angular olive leather and has a matching diagonal gear harness.
        rows=[(.080,.073,.156,0),(.128,.122,.115,.011),(.180,.166,.056,.028),(.214,.183,.013,.034)]
        v,f=ring_points(cx,cy,cz,rows,n=12);parts=[(v,f,moss)]
        v,f=ring_points(cx,cy-.004,cz,[(.210,.179,.009,.032),(.215,.185,.015,.034)],n=12);parts.append((v,f,hide))
        z=cz-.201
        # Ranger cross-body carry strap with restrained brass buckle.
        points=[(cx+.15,cy+.025,z),(cx+.072,cy-.045,z-.007),(cx-.012,cy-.127,z-.005),(cx-.125,cy-.263,z+.039)]
        v,f=strip(points,.045);parts.append((v,f,hide))
        v,f=strip([(x-.016,y,z-.002) for x,y,z in points],.007);parts.append((v,f,brass))
        parts.append(patch([(cx-.033,cy-.12),(cx+.009,cy-.08),(cx+.044,cy-.119),(cx+.001,cy-.158)],z-.019,brass))
        parts.append(patch([(cx-.020,cy-.122),(cx+.009,cy-.095),(cx+.031,cy-.120),(cx+.001,cy-.146)],z-.024,hide))
        for mat in [hide,moss,brass,shadow]:j['materials'][mat]['doubleSided']=True
        accessory_mesh(j,b,'V22RangerCarryHarness','Chest',merge(parts))
    return j,b

if __name__=='__main__':
    DEST.mkdir(exist_ok=True);(DEST/'previews').mkdir(exist_ok=True)
    for tag in ['mage','elf']:
        j,b=glb_read(SRC/(tag+'.glb'))
        tune(j,tag);decorate(j,b,tag)
        glb_write(DEST/(tag+'.glb'),j,b)
        prune(DEST/(tag+'.glb'),DEST/'previews'/(tag+'.glb'))
