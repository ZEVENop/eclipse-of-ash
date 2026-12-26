"""Portable GLB export of the same authored lunar sculpture functions.
Used only if Blender's executable is unavailable/stalled; no third-party
assets. The canonical geometry lives in cosmic_blender.py."""
import ast, math, random, os, sys, json, struct, zlib, array
from pathlib import Path
from math import sin,cos,pi,sqrt,exp
SOURCE=Path(__file__).with_name("cosmic_blender.py")
OUT=Path(os.environ.get("LUNAR_OUTPUT", str(SOURCE.parent.parent/"assets/cosmic")));OUT.mkdir(parents=True,exist_ok=True)
class Vector:
    def __init__(self,v):self.v=tuple(v.v if isinstance(v,Vector) else v)
    def __iter__(self):return iter(self.v)
    def __add__(self,o):return Vector(a+b for a,b in zip(self,o))
    def __sub__(self,o):return Vector(a-b for a,b in zip(self,o))
    def __neg__(self):return Vector(-a for a in self)
    def __mul__(self,s):return Vector(a*s for a in self)
    __rmul__=__mul__
    def __truediv__(self,s):return self*(1/s)
    def dot(self,o):return sum(a*b for a,b in zip(self,o))
    def cross(self,o):
        a,b,c=self;d,e,f=o;return Vector((b*f-c*e,c*d-a*f,a*e-b*d))
    @property
    def length(self):return sqrt(self.dot(self))
    def normalized(self):return self/(self.length or 1)
    def normalize(self):self.v=self.normalized().v
    def copy(self):return Vector(self)
class Coord:
    def __init__(self,v):self.x,self.y,self.z=v
class Vertex:
    def __init__(self,v):self.co=Coord(v)
class Face:
    def __init__(self,idx,vs):self.index=idx;self.vertices=vs;self.material_index=0
class Data:
    def __init__(self,v,f):self.vertices=[Vertex(a) for a in v];self.polygons=[Face(i,x) for i,x in enumerate(f)]
class Obj:
    def __init__(self,name,loc,p=None,v=None,f=None,mat=None,uv=None):
        self.name=name;self.location=Coord(loc);self.parent=p;self.v=v;self.f=f;self.mat=mat;self.uv=uv
        self.data=Data(v,f) if v is not None else None
    @property
    def children(self):return [n for n in objects if n.parent==self]
objects=[]; materials={}
class Socket:
    default_value=0
class Sockets(dict):
    def __missing__(self,k):
        q=Socket();self[k]=q;return q
class FakeBS:
    inputs=Sockets()
class FakeNodes:
    def get(self,n):return FakeBS()
class FakeTree: nodes=FakeNodes()
class MaterialName(str):
    node_tree=FakeTree()
def reset():objects.clear()
def empty(name,loc=(0,0,0)):
    o=Obj(name,loc);objects.append(o);return o
def mesh(name,v,f,material,uvs=None,smooth=True,parent=None,loc=(0,0,0)):
    o=Obj(name,loc,parent,v,f,material if isinstance(material,list) else [material],uvs);objects.append(o);return o
def solid(name,color,em=0):
    if name not in materials:materials[name]=(color,0,"solid",em)
    return MaterialName(name)
def textured(name,base,seed=3,typ="stone",emit=0):
    if name not in materials:materials[name]=(base,seed,typ,emit)
    return MaterialName(name)
def png(w,h,c,data):
    def chunk(t,x):return struct.pack(">I",len(x))+t+x+struct.pack(">I",zlib.crc32(t+x)&0xffffffff)
    raw=b"".join(b"\0"+data[i*w*c:(i+1)*w*c] for i in range(h))
    return b"\x89PNG\r\n\x1a\n"+chunk(b"IHDR",struct.pack(">IIBBBBB",w,h,8,2 if c==3 else 6,0,0,0))+chunk(b"IDAT",zlib.compress(raw,6))+chunk(b"IEND",b"")
def gen_texture(name):
    base,seed,typ,emit=materials[name]
    N=112
    rng=random.Random(seed);grid=[(k,[rng.random() for i in range(k*k)]) for k in [4,13,37,91]]
    def noise(x,y,k,a):
        px=x*k;py=y*k;i=int(px);j=int(py);u=px-i;v=py-j;u=u*u*(3-2*u);v=v*v*(3-2*v)
        def pt(a0,b0):return a[(b0%k)*k+a0%k]
        return (pt(i,j)*(1-u)+pt(i+1,j)*u)*(1-v)+(pt(i,j+1)*(1-u)+pt(i+1,j+1)*u)*v
    craters=[(rng.random(),rng.random(),rng.uniform(.018,.075)) for i in range(16)]
    pix=bytearray();height=[]
    for j in range(N):
        y=j/N
        for i in range(N):
            x=i/N
            a,b,c,d=[noise(x,y,k,g) for k,g in grid]
            f=.40*a+.27*b+.19*c+.14*d
            if typ=="iris":
                xx=x-.5;yy=y-.5;rad=sqrt(xx*xx+yy*yy);ang=math.atan2(yy,xx)
                m=.55+.23*sin(ang*29+rad*66+b*4)+.13*sin(ang*67);rgb=[v*(.62+.78*m) for v in base];h=f
            elif typ=="fire":
                w=.5+.5*sin(2*pi*(x*2.8+y*1.7+b*1.1))
                rgb=[.83+.17*w,.20+.65*w,.015+.15*w];h=f
            else:
                h=f
                if typ=="weathered_moon":
                    for cx,cy,rr in craters:
                        dx=min(abs(x-cx),1-abs(x-cx));dy=min(abs(y-cy),1-abs(y-cy))
                        if dx>rr*1.25 or dy>rr*1.25:continue
                        q=sqrt(dx*dx+dy*dy)/rr
                        h+=-.12*exp(-(q/.66)**2)+.078*exp(-((q-1)/.17)**2)
                if typ=="lava":
                    crack=(1-abs(sin(x*72.0+y*31+7*a+6*b)))**10
                    rgb=[base[0]*(.42+1.2*f)+crack*.6,base[1]*(.45+1.18*f)+crack*.22,base[2]*(.4+1.3*f)+crack*.013];h-=.15*crack
                else:
                    val=.34+1.16*h+.28*d
                    rgb=[u*val for u in base]
                    if typ=="weathered_moon":rgb[1]+=max(0,a-.49)*.12
            height.append(h)
            pix.extend(int(max(0,min(1,v))*255) for v in rgb)
    norm=bytearray()
    for j in range(N):
        for i in range(N):
            dx=(height[j*N+(i+1)%N]-height[j*N+(i-1)%N])*5
            dy=(height[((j+1)%N)*N+i]-height[((j-1)%N)*N+i])*5
            q=sqrt(dx*dx+dy*dy+1)
            norm.extend(int(max(0,min(1,.5+.5*v/q))*255) for v in (-dx,-dy,1))
    return png(N,N,3,pix),png(N,N,3,norm)
def save(name):
    buf=bytearray();views=[];access=[];ims=[];texts=[];mats=[];meshes=[];nodes=[]
    def block(b,target=None):
        while len(buf)%4:buf.append(0)
        off=len(buf);buf.extend(b);d={"buffer":0,"byteOffset":off,"byteLength":len(b)}
        if target:d["target"]=target
        views.append(d);return len(views)-1
    def ac(data,ty,arity,component,target,limits=False):
        fmt="f" if component==5126 else "I"
        flat=[v for row in data for v in row] if arity>1 else data
        raw=array.array(fmt,flat)
        q={"bufferView":block(raw.tobytes(),target),"componentType":component,"count":len(data),"type":ty}
        if limits:q.update({"min":[min(x[k] for x in data) for k in range(arity)],"max":[max(x[k] for x in data) for k in range(arity)]})
        access.append(q);return len(access)-1
    def texture(data,label):
        ims.append({"name":label,"bufferView":block(data),"mimeType":"image/png"});texts.append({"source":len(ims)-1});return len(texts)-1
    mindex={}
    def mid(mat):
        if mat in mindex:return mindex[mat]
        color,seed,typ,em=materials[mat]
        d={"name":mat,"pbrMetallicRoughness":{"baseColorFactor":[*color,1],"roughnessFactor":.29 if "Teeth" in mat else .83,"metallicFactor":.58 if "Teeth" in mat else 0},"doubleSided":True}
        if typ!="solid":
            tx,nm=gen_texture(mat)
            idx=texture(tx,mat+"_albedo")
            d["pbrMetallicRoughness"]["baseColorFactor"]=[1,1,1,1]
            d["pbrMetallicRoughness"]["baseColorTexture"]={"index":idx}
            if typ in ["weathered_moon","lava"]:d["normalTexture"]={"index":texture(nm,mat+"_normal"),"scale":.75}
            if em:d["emissiveTexture"]={"index":idx}
        if em:
            d["emissiveFactor"]=[min(1,em*.8)]*3 if typ!="solid" else [min(1,x*em) for x in color]
        mats.append(d);mindex[mat]=len(mats)-1;return len(mats)-1
    def conv(v):return (v[0],v[2],-v[1])
    for o in objects:
        n={"name":o.name,"translation":list(conv((o.location.x,o.location.y,o.location.z)))}
        if o.v is not None:
            verts=[conv(v) for v in o.v];uv=[(u,1-v) for u,v in o.uv] if o.uv else [(0,0)]*len(verts)
            norms=[[0.,0.,0.] for _ in verts];groups={}
            for face in o.data.polygons:
                f=face.vertices;a=Vector(verts[f[0]])
                for j in range(1,len(f)-1):
                    tri=[f[0],f[j],f[j+1]];groups.setdefault(face.material_index,[]).extend(tri)
                    b=Vector(verts[tri[1]]);c=Vector(verts[tri[2]])
                    normal=(b-a).cross(c-a)
                    for v in tri:
                        for k,x in enumerate(normal):norms[v][k]+=x
            norms=[tuple(Vector(v).normalized()) or (0.,1.,0.) for v in norms]
            attrs={"POSITION":ac(verts,"VEC3",3,5126,34962,True),"NORMAL":ac(norms,"VEC3",3,5126,34962),"TEXCOORD_0":ac(uv,"VEC2",2,5126,34962)}
            prim=[{"attributes":attrs,"indices":ac(idx,"SCALAR",1,5125,34963),"material":mid(o.mat[k]),"mode":4} for k,idx in groups.items()]
            meshes.append({"name":o.name,"primitives":prim});n["mesh"]=len(meshes)-1
        nodes.append(n)
    for i,o in enumerate(objects):
        if o.parent is not None:nodes[objects.index(o.parent)].setdefault("children",[]).append(i)
    j={"asset":{"version":"2.0","generator":"Eclipse Blade original Blender-equivalent mesh source"},"scene":0,"scenes":[{"nodes":[i for i,o in enumerate(objects) if o.parent is None]}],"nodes":nodes,"meshes":meshes,"buffers":[{"byteLength":len(buf)}],"bufferViews":views,"accessors":access,"materials":mats,"images":ims,"textures":texts}
    st=json.dumps(j,separators=(",",":")).encode();st+=b" "*((-len(st))%4)
    while len(buf)%4:buf.append(0)
    raw=struct.pack("<4sII",b"glTF",2,12+8+len(st)+8+len(buf))+struct.pack("<II",len(st),0x4e4f534a)+st+struct.pack("<II",len(buf),0x004e4942)+buf
    (OUT/(name+".glb")).write_bytes(raw)
    print("PORTABLE_GLTF_OK",name,len(raw),len(meshes),flush=True)
# Load the original mesh geometry functions, but not Blender-dependent authoring functions.
wanted={"gauss","ellipsoid","tube","disk","eyelid_arc","eye","flame_ray","lunar_relief","lunar_front","lunar_body","sculpted_mouth","full_lunar_demon","crescent_moon"}
src=SOURCE.read_text();tree=ast.parse(src)
for node in tree.body:
    if isinstance(node,ast.FunctionDef) and node.name in wanted:
        exec(compile(ast.Module(body=[node],type_ignores=[]),str(SOURCE),"exec"),globals())
dark=solid("Socket_Obsidian",(.008,.005,.016))
teeth=textured("Old_Chipped_Ivory",(.58,.51,.42),12)
eyewhite=textured("Sclera_Dusky",(.35,.27,.20),18,"stone",.1)
eyeGold=solid("Eye_Glint_Amber",(.95,.52,.12),2.7);eyeBlue=solid("Eye_Glint_Cyan",(.09,.55,1),2.7);eyePale=solid("Lunar_Pale_Glint",(.76,.82,.68),.55)
irisGold=textured("Iris_Aurum",(.98,.59,.16),28,"iris",2.0);irisBlue=textured("Iris_Frost",(.18,.70,.99),34,"iris",2.0)
fire=textured("Solar_Flame",(.94,.3,.06),14,"fire",1.35);hot=textured("Ember_Fringe",(.88,.23,.04),31,"fire",.60)
for item in sys.argv[1:] or ["moon","moon_crescent","moon_laughing"]:
    print("BUILD",item,flush=True)
    if item=="moon_crescent":crescent_moon()
    else:full_lunar_demon(item)
