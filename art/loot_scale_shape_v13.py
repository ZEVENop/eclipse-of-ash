"""Shared Blender polygon recipe: organic, rounded teardrop obsidian scales."""
import bpy, math, random
from mathutils import Vector

def make_scale():
    # Materials shared by the pilot pipeline; only scale geometry changes.
    dark = bpy.data.materials["Obsidian scales"]
    sheen = bpy.data.materials["Iridescent scale ridges"]
    edge = bpy.data.materials["Blue-black polished edges"]
    # Dark obsidian highlights remain subtle. Each plate is a convex, smooth
    # tapered teardrop with a rounded root and a slightly rolled narrow tip.
    rng=random.Random(3513)
    patch=[]
    # Staggered and irregular, not a rectangular grid. The upper rows overlap
    # the broad roots of the scales directly beneath them like natural scutes.
    rows=[(-.19,[-.095,.070]),(-.075,[-.170,-.015,.148]),(.060,[-.108,.052,.207]),(.185,[-.172,-.017,.139])]
    stations=[(0,.045),(.095,.26),(.23,.52),(.40,.80),(.58,.985),(.73,1.0),(.87,.80),(.96,.48),(1,.14)]
    across=[-1,-.72,-.34,0,.34,.72,1]
    w=len(across);h=len(stations)
    for row,(y0,xs) in enumerate(rows):
        for j,x0 in enumerate(xs):
            width=.087*rng.uniform(.90,1.11)
            length=.255*rng.uniform(.92,1.1)
            verts=[];faces=[];idx=[]
            # Each longitudinal section follows the natural taper; the broad
            # dome is continuous, with a rib down the centre and curved tip.
            for t,r in stations:
                for a in across:
                    x=width*r*a + .018*(1-t)**2*(1 if (row+j)%2 else -1)
                    y=(t-.52)*length
                    dome=(1-a*a)**.78
                    z=.013 + .024*t + (.037+.010*math.sin(math.pi*t))*math.sin(math.pi*t)**.48*dome
                    # Distal tip lifts slightly from adjacent layer.
                    z+=.009*(1-t)**3
                    verts.append((x,y,z))
            for k in range(h-1):
                for a in range(w-1):
                    faces.append((k*w+a,k*w+a+1,(k+1)*w+a+1,(k+1)*w+a))
                    idx.append(1 if (row+j)%4==1 else 0)
            contour=list(range(w))+[k*w+w-1 for k in range(1,h)]+[(h-1)*w+a for a in range(w-2,-1,-1)]+[k*w for k in range(h-2,0,-1)]
            base=len(verts)
            for v in contour:
                x,y,z=verts[v];verts.append((x*.97,y,z-.011))
            for k in range(len(contour)):
                n=(k+1)%len(contour)
                faces.append((contour[k],base+k,base+n,contour[n]));idx.append(2)
            faces.append(tuple(reversed([base+k for k in range(len(contour))])));idx.append(0)
            me=bpy.data.meshes.new("Curved tapered dragon scale")
            me.from_pydata(verts,[],faces);me.update()
            for m in [dark,sheen,edge]:me.materials.append(m)
            ob=bpy.data.objects.new("Obsidian natural teardrop scale",me);bpy.context.collection.objects.link(ob)
            for k,p in enumerate(me.polygons):
                p.material_index=idx[k];p.use_smooth=(k<(h-1)*(w-1))
            ob.location=(x0+rng.uniform(-.008,.008),y0+rng.uniform(-.008,.008),.011+row*.027+rng.uniform(0,.004))
            ob.rotation_euler=(.035+rng.uniform(-.025,.025),rng.uniform(-.07,.07),rng.uniform(-.17,.17))
            patch.append(ob)
    return patch
