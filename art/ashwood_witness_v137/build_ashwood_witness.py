"""Original Ashwood Witness: articulated elder woodland giant for Eclipse Blade.
Blender 4.3 geometry authoring, no borrowed model, art inspired only by woodland giant concept.
Run:
  blender -b -t 1 --python build_ashwood_witness.py -- ../Eclipse-Blade/assets/world output
Builds independent high/mid/far GLBs (same armature/actions) and editable near BLEND.
Coordinates m, Blender +Z up / +Y forward -> Godot +Y up / -Z forward.
"""
import bpy, math, random, sys, json, pathlib, copy
from mathutils import Vector, Quaternion, Matrix
from math import sin, cos, pi
args=sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else []
source=pathlib.Path(args[0] if args else '../Eclipse-Blade/assets/world').resolve()
out=pathlib.Path(args[1] if len(args)>1 else '.').resolve();out.mkdir(parents=True,exist_ok=True)
SEED=284126
# Original geometry. Front is +Y.
BONES={
 'Root':((0,0,0),(0,0,1),None),
 'Hips':((0,.03,9.70),(0,0,11.15),'Root'),
 'Waist':((0,0,11.15),(-.08,-.05,13.0),'Hips'),
 'Chest':((-.08,-.05,13.0),(.10,.05,16.18),'Waist'),
 'Neck':((.10,.05,16.18),(.20,.33,17.26),'Chest'),
 'Head':((.20,.33,17.26),(.24,.50,20.50),'Neck'),
 'Clavicle.L':((-.55,.02,15.82),(-3.47,.02,15.68),'Chest'),
 'UpperArm.L':((-3.47,.02,15.68),(-5.08,.13,11.41),'Clavicle.L'),
 'LowerArm.L':((-5.08,.13,11.41),(-5.64,.36,7.42),'UpperArm.L'),
 'Hand.L':((-5.64,.36,7.42),(-5.49,.72,5.84),'LowerArm.L'),
 'Clavicle.R':((.64,.08,15.96),(3.37,-.12,15.95),'Chest'),
 'UpperArm.R':((3.37,-.12,15.95),(5.09,.36,12.05),'Clavicle.R'),
 'LowerArm.R':((5.09,.36,12.05),(5.48,.93,8.17),'UpperArm.R'),
 'Hand.R':((5.48,.93,8.17),(5.19,1.35,6.88),'LowerArm.R'),
 'Thigh.L':((-1.17,.06,9.63),(-1.58,.85,5.23),'Hips'),
 'Shin.L':((-1.58,.85,5.23),(-1.47,-.10,1.12),'Thigh.L'),
 'Foot.L':((-1.47,-.10,1.12),(-1.47,1.69,.43),'Shin.L'),
 'Thigh.R':((1.17,.06,9.63),(1.57,.88,5.23),'Hips'),
 'Shin.R':((1.57,.88,5.23),(1.47,-.1,1.12),'Thigh.R'),
 'Foot.R':((1.47,-.10,1.12),(1.47,1.69,.43),'Shin.R')
}
# Color in linear; bark scan carries fine detail, tint adds organic hue.
BARK=(.86,.75,.63,1)
GRAY=(.76,.73,.65,1)
BURNT=(.47,.31,.22,1)
HEART=(.9,.63,.31,1)
MOSS=(.055,.14,.027,1)
LEAF=(.10,.23,.052,1)
LOD_SPECS={0:(12,1.0,1.0),1:(8,.50,.44),2:(5,.19,.17)}

def vec(v):return Vector(v)
def mix(a,b,t):return tuple((1-t)*x+t*y for x,y in zip(a,b))
def weighted(*pairs):
 p=dict(pairs);ss=sum(p.values());return {k:v/ss for k,v in p.items() if v>0}
def mat(name,base,rough=.9,metal=0.,em=None,tex=None,normal=None,scale=.1):
 m=bpy.data.materials.new(name);m.use_nodes=True;bs=m.node_tree.nodes.get('Principled BSDF')
 bs.inputs['Base Color'].default_value=base;bs.inputs['Roughness'].default_value=rough;bs.inputs['Metallic'].default_value=metal
 m.diffuse_color=base
 if em:
  bs.inputs['Emission Color'].default_value=em[0];bs.inputs['Emission Strength'].default_value=em[1]
 if tex:
  img=bpy.data.images.load(str(tex),check_existing=True);img.pack()
  n=m.node_tree.nodes.new('ShaderNodeTexImage');n.image=img
  v=m.node_tree.nodes.new('ShaderNodeVertexColor');v.layer_name='Col'
  mult=m.node_tree.nodes.new('ShaderNodeMixRGB');mult.blend_type='MULTIPLY';mult.inputs[0].default_value=1.0
  m.node_tree.links.new(n.outputs['Color'],mult.inputs[1]);m.node_tree.links.new(v.outputs['Color'],mult.inputs[2]);m.node_tree.links.new(mult.outputs[0],bs.inputs['Base Color'])
 if normal:
  img=bpy.data.images.load(str(normal),check_existing=True);img.colorspace_settings.name='Non-Color';img.pack()
  n=m.node_tree.nodes.new('ShaderNodeTexImage');n.image=img
  nm=m.node_tree.nodes.new('ShaderNodeNormalMap');nm.inputs['Strength'].default_value=scale
  m.node_tree.links.new(n.outputs['Color'],nm.inputs['Color']);m.node_tree.links.new(nm.outputs['Normal'],bs.inputs['Normal'])
 if not tex and name=='Canopy moss and leaf':
  v=m.node_tree.nodes.new('ShaderNodeVertexColor');v.layer_name='Col';m.node_tree.links.new(v.outputs['Color'],bs.inputs['Base Color'])
 return m

class Builder:
 def __init__(self,lod):
  self.lod=lod;self.sides, self.detail, self.plants=LOD_SPECS[lod]
  self.v=[];self.w=[];self.col=[];self.faces=[];self.uv=[];self.mi=[];self.smooth=[]
  self.r=random.Random(SEED)
 def add(self,p,w,col):
  n=len(self.v);self.v.append(tuple(p));self.w.append(w if isinstance(w,dict) else {w:1.});self.col.append(col);return n
 def face(self,ids,uv,mi,smooth=True):
  self.faces.append(ids);self.uv.append(uv);self.mi.append(mi);self.smooth.append(smooth)
 def tube(self,pts,radii,bones,sides=None,tint=BARK,phase=None,mi=0,smooth=True,ridge=.18,ellip=1.0,cap=True):
  pts=list(map(vec,pts));N=len(pts);sides=sides or self.sides
  phase=self.r.uniform(0,6.283) if phase is None else phase
  if isinstance(bones,str) or isinstance(bones,dict):bones=[bones]*N
  rings=[];uvv=[];dist=0.;oldr=None
  for i,(p,r,w) in enumerate(zip(pts,radii,bones)):
   if i:dist+=(p-pts[i-1]).length
   axis=(pts[min(i+1,N-1)]-pts[max(0,i-1)]).normalized()
   # stable parallel-transport-like orientation
   if oldr is not None:
    right=(oldr-axis*axis.dot(oldr))
   else:right=vec((1,0,0))-axis*axis.x
   if right.length<.1:right=vec((0,1,0))-axis*axis.y
   right.normalize();forward=axis.cross(right).normalized();oldr=right
   ring=[];uvv.append(dist*.36)
   for k in range(sides):
    a=k/sides*2*pi+phase*.09
    irregular=1+ridge*(.68*sin(a*3+phase+i*.46)+.34*cos(a*5-phase-i*.31)+.12*sin(a*7+i*1.1))
    radial=right*cos(a)+forward*sin(a)*ellip
    shade=.86+.12*sin(a*3+phase+i*.4)+.045*cos(a*7+phase)
    c=tuple(min(1.,max(0,x*shade)) for x in tint[:3])+(1,)
    ring.append(self.add(p+radial*r*irregular,w,c))
   rings.append(ring)
  # CCW viewed looking -axis (right,forward,axis RH); outer quads
  for i in range(N-1):
   for k in range(sides):
    j=(k+1)%sides
    u0=k/sides;u1=(k+1)/sides
    self.face([rings[i][k],rings[i][j],rings[i+1][j],rings[i+1][k]],[(u0*max(1,radii[0]*2),uvv[i]),(u1*max(1,radii[0]*2),uvv[i]),(u1*max(1,radii[0]*2),uvv[i+1]),(u0*max(1,radii[0]*2),uvv[i+1])],mi,smooth)
  if cap:
   for j in (0,N-1):
    center=self.add(pts[j],bones[j],tint)
    for k in range(sides):
     p=(k+1)%sides
     ids=[center,rings[j][k],rings[j][p]] if j==N-1 else [center,rings[j][p],rings[j][k]]
     self.face(ids,[(.5,uvv[j]),(k/sides,uvv[j]),((k+1)/sides,uvv[j])],mi,False)
 def shell(self,loc,rs,bone,mi=0,tint=GRAY,segments=12,levels=8,rid=.09):
  cx,cy,cz=loc;rx,ry,rz=rs;pts=[];rr=[]
  # truncated ring polar ellipsoids, ellip controlled by axis
  for i in range(levels+1):
   t=pi*i/levels;pts.append((cx+sin(t*1.7)*rx*.11,cy+sin(t)*ry*.12,cz-rz*cos(t)));rr.append(max(.025,rx*sin(t)))
  self.tube(pts,rr,bone,segments,tint,mi=mi,ellip=ry/rx,ridge=rid)
 def twig(self,p,end,bone,thick=.19,twigged=True,plant=True):
  r=self.r;p=vec(p);end=vec(end);d=end-p
  bend=p+d*.51+vec((r.uniform(-.32,.32),r.uniform(-.44,.44),r.uniform(-.28,.45)))
  self.tube([p,bend,end],[thick,thick*.56,.012],bone,max(4,self.sides//2),GRAY,ridge=.21)
  if twigged and self.lod<2:
   start=bend.lerp(end,.2)
   end2=start+d*.35+vec((r.uniform(-.7,.7),r.uniform(-.8,.8),.4))
   self.tube([start,start.lerp(end2,.58),end2],[thick*.5,thick*.25,.009],bone,max(4,self.sides//2),BARK,ridge=.15)
   if plant:self.cluster(end2,bone,.52,5)
  if plant:self.cluster(end,bone,.64,7)
 def leaf(self,p,d,len_,w_,bone,col):
  p=vec(p);d=vec(d).normalized();axis=d.cross(vec((0,0,1)))
  if axis.length<.1:axis=d.cross(vec((1,0,0)))
  axis.normalize();up=axis.cross(d)
  theta=self.r.uniform(-1.2,1.2);axis=axis*cos(theta)+up*sin(theta);up=axis.cross(d).normalized()
  # folded broad irregular fern leaf, pointed tip with real midrib
  v0=self.add(p,bone,col);m=p+d*len_*.43
  vl=self.add(m-axis*w_*.52,bone,mix(col,(.025,.067,.014,1),.12))
  vr=self.add(m+axis*w_*.48,bone,mix(col,(.10,.19,.025,1),.08))
  vm=self.add(m+up*w_*.17,bone,col);v2=self.add(p+d*len_,bone,col)
  for ids in [[v0,vl,vm],[v0,vm,vr],[vl,v2,vm],[vm,v2,vr]]:
   self.face(ids,[(0,0),(.5,.5),(1,1)],1,False)
 def cluster(self,p,bone,s=1,n=10):
  p=vec(p);r=self.r
  n=max(1,round(n*self.plants))
  for j in range(max(1,round(n/5))):
   direction=vec((r.uniform(-1,1),r.uniform(-1,1),r.uniform(.35,1.0))).normalized()
   tip=p+direction*s*r.uniform(.4,.93)
   mid=p.lerp(tip,.52)
   if self.lod==0:self.tube([p,mid,tip],[.037*s,.025*s,.004*s],bone,4,GRAY,ridge=.19)
   for k in range(4 if self.lod==0 else (3 if self.lod==1 else 1)):
    q=p.lerp(tip,(k+1)/5.)
    side=direction.cross(vec((0,0,1)))
    if side.length<.05:side=vec((1,0,0))
    side.normalize()
    d=(direction*.56+side*(-1 if k%2 else 1)*r.uniform(.7,1.3)+vec((0,0,r.uniform(-.05,.35))))
    self.leaf(q,d,s*r.uniform(.47,.81),s*r.uniform(.20,.32),bone,mix(MOSS,LEAF,r.random()))
 def eye(self,x,y,z,rx,rz,bone,tilt=0):
  # Inset flared socket around an ember slit; deep black, visible bark brows.
  # Disc lies in XZ around front boundary; negative-y inward recess.
  rings=[];segments=12 if self.lod==0 else 8
  for ro,depth in [(1.10,-.025),(.79,.008),(.60,.017),(.36,.046)]:
   ring=[]
   for k in range(segments):
    a=k/segments*2*pi;dx=cos(a)*rx*ro;dz=sin(a)*rz*ro
    dx,dz=dx*cos(tilt)-dz*sin(tilt),dx*sin(tilt)+dz*cos(tilt)
    ring.append(self.add((x+dx,y+depth,z+dz),bone,(1,1,1,1)))
   rings.append(ring)
  for i in range(len(rings)-1):
   for k in range(segments):
    j=(k+1)%segments
    self.face([rings[i][k],rings[i+1][k],rings[i+1][j],rings[i][j]],[(0,0),(1,0),(1,1),(0,1)],2,True)
  c=self.add((x,y+.057,z),bone,(1,1,1,1))
  for k in range(segments):
   self.face([c,rings[-1][k],rings[-1][(k+1)%segments]],[(.5,.5),(0,0),(1,1)],3,True)
 def construct(self):
  r=self.r;D=self.detail
  # Trunk center: irregular flared hip and bent trunk, root ribs and spine.
  self.tube([(0,-.02,8.91),(0,.02,9.65),(-.05,-.04,10.55),(-.12,-.18,11.9),(-.05,-.14,13.15),(.11,-.11,14.45),(.1,-.15,15.83),(.1,-.13,16.44)],[1.85,2.12,1.72,1.36,1.97,2.86,2.74,1.47],['Hips','Hips','Hips','Waist','Chest','Chest','Chest',weighted(('Chest',.5),('Neck',.5))],self.sides+4,BARK,ellip=.72,ridge=.22)
  # Split twisted breastplate sides, opening with dark old heartwood seam.
  for s in [-1,1]:
   self.tube([(s*.63,.62,10.08),(s*1.09,1.19,11.6),(s*1.58,1.34,13.27),(s*1.53,1.62,14.68),(s*1.72,.95,15.79)], [.48,.49,.53,.62,.47],['Hips','Waist','Chest','Chest','Chest'],self.sides,BURNT,ellip=.88,ridge=.2)
   self.tube([(s*.75,.98,11.2),(s*1.38,1.63,12.8),(s*1.98,1.94,14.21),(s*3.10,.93,15.58)],[.29,.34,.41,.26],['Waist','Chest','Chest','Clavicle.L' if s<0 else 'Clavicle.R'],max(6,self.sides-2),GRAY,ridge=.19)
   # Three curved woody collar rings, jagged bark grain.
   for j in range(max(1,round(4*D))):
    z=12.68+j*.65
    self.tube([(s*.24,1.62,z-.34),(s*.64,1.89,z+.08),(s*(1.24+j*.08),1.65,z+.42),(s*(1.82+j*.09),.98,z+.44)],[.14,.22,.19,.04],['Chest']*4,max(5,self.sides-4),BARK,ridge=.18)
   self.cluster((s*2.10,.22,15.88),'Chest',1.05,24)
   self.cluster((s*1.48,.97,12.8),'Chest',.71,16)
  # Dark diamond knot in chest, smaller elder ember's mark, not a neon body.
  self.shell((.03,1.57,13.3),(.37,.13,.64),'Chest',2,(.2,.15,.095,1),8,4,.16)
  self.eye(.03,1.75,13.34,.23,.39,'Chest')
  # Broad curved knot-growth spine and rear branch riblets.
  self.tube([(-.32,-1.28,10.2),(-.64,-1.28,11.95),(.1,-1.75,13.88),(.18,-1.98,15.02),(-.12,-1.41,16.32)],[.37,.44,.52,.57,.30],['Hips','Waist','Chest','Chest','Chest'],self.sides,BURNT,ridge=.20)
  for j in range(max(2,round(6*D))):
   s=(-1)**j;z=14.1+j*.32
   p=vec((s*(.5+j%3*.17),-1.15,z));e=p+vec((s*(.6+r.random()*.65),-1.1-.65*r.random(),.75+r.random()*1.25))
   self.twig(p,e,'Chest',.26,True,True)
  # Head: low brow, inward temples and flared asymmetric cheeks.
  self.tube([(.1,.14,16.25),(.20,.42,16.9),(.23,.50,17.36)],[.67,.77,.76],['Neck','Neck','Head'],self.sides,BURNT,ellip=.66)
  self.tube([(.19,.63,17.12),(.22,.76,17.65),(.17,.66,18.27),(.21,.58,18.97),(.15,.36,19.54),(.03,.22,20.05),(-.17,.07,20.37)],[.54,.94,1.29,1.23,1.12,.87,.37],'Head',self.sides+4,GRAY,ellip=.83,ridge=.23)
  # brow/face ridges. Separate cheeks curve inward as natural layered bark.
  self.tube([(.23,1.40,17.51),(.23,1.79,18.12),(.19,1.83,18.77),(.20,1.61,19.31)],[.10,.21,.31,.23],'Head',max(6,self.sides-2),BARK,ellip=.69,ridge=.20)
  for s in [-1,1]:
   x=.19+s*.57
   self.eye(x,1.66 if s<0 else 1.65,18.63,.43,.22,'Head',.17*s)
   self.tube([(x-s*.52,1.58,18.81),(x-s*.08,1.88,18.96),(x+s*.37,1.68,19.00),(x+s*.61,1.14,18.82)],[.09,.17,.19,.06],'Head',self.sides,GRAY,ellip=.64)
   self.tube([(x+s*.60,1.06,19.13),(x+s*.42,1.62,18.42),(x+s*.14,1.48,17.96),(.22+s*.25,1.30,17.48)],[.19,.28,.24,.12],'Head',self.sides,BARK,ridge=.25)
   self.tube([(.22+s*.37,1.45,17.90),(.22+s*.28,1.67,17.61),(.19+s*.14,1.24,17.30),(.13+s*.27,1.30,16.90)],[.15,.24,.14,.025],'Head',max(6,self.sides-2),BURNT)
   # Natural beard roots trail asymmetrically below lower jaw.
   for k in range(max(1,round(4*D))):
    z=17.55+r.uniform(-.12,.14);x=.20+s*(.12+k*.14)
    self.tube([(x,1.41,z),(x+s*.18,1.53,z-.47),(x+s*.19,.97,z-.90-r.random()*.4)],[.10+r.uniform(0,.05),.07,.01],'Head',max(4,self.sides-4),GRAY,ridge=.23)
  # Old fissured wood plates rise around temple and scalp. The dark
  # eye cavities stay unobstructed when viewed from front.
  for jj in range(max(2,round(11*D)) if self.lod<2 else 0):
   a=jj*2*pi/max(2,round(11*D));z=18.2+r.uniform(-.09,.22)
   if sin(a)>.55:continue
   points=[(.20+cos(a)*1.06,.66+sin(a)*.84,z),
           (.18+cos(a+.27)*1.11,.40+sin(a+.27)*.93,19.10),
           (.16+cos(a+.56)*.92,.26+sin(a+.56)*.72,19.72),
           (.03+cos(a+.74)*.61,.12+sin(a+.74)*.45,20.23)]
   self.tube(points,[.10,.16,.14,.02],'Head',max(5,self.sides-4),GRAY,ridge=.25)
  # Asymmetric wind-torn crown, not a standard antler face. Left towering
  # fork, right flatter branch reaches out; each bends differently.
  self.tube([(-.48,.01,19.60),(-1.15,-.06,20.53),(-1.51,-.18,21.49),(-1.76,-.41,22.74),(-2.22,-.62,23.68)],[.48,.42,.29,.15,.025],'Head',self.sides,GRAY,ridge=.24)
  self.twig((-1.58,-.24,21.83),(-2.85,.08,22.95),'Head',.22,True,True)
  self.twig((-1.61,-.35,22.49),(-.90,-1.05,24.11),'Head',.17,True,False)
  self.tube([(.67,.20,19.50),(1.24,.15,20.27),(2.07,.04,21.02),(2.83,-.37,21.47),(3.47,-.84,22.06)],[.43,.37,.25,.14,.021],'Head',self.sides,BARK,ridge=.22)
  self.twig((2.02,.16,20.98),(2.22,.62,22.59),'Head',.22,True,True)
  self.twig((1.21,.05,20.37),(1.09,-.91,22.11),'Head',.24,True,True)
  self.twig((-.07,-.6,19.94),(.22,-1.54,21.78),'Head',.22,True,True)
  for p in [(-1.22,.13,20.44),(.71,-.25,19.88),(1.98,-.10,21.15)]:
   self.cluster(p,'Head',.75,16)
  # Shoulders, segmented long arm branches, tapered joint-overlap rings.
  for s,side in [(-1,'L'),(1,'R')]:
   cl='Clavicle.'+side;up='UpperArm.'+side;low='LowerArm.'+side;hand='Hand.'+side
   shoulder=vec(BONES[up][0]);elbow=vec(BONES[low][0]);wrist=vec(BONES[hand][0]);palm=vec(BONES[hand][1])
   self.tube([vec((s*1.61,-.07,15.17)),shoulder+vec((-s*.51,0,.02)),shoulder+vec((s*.28,-.04,-.33)),shoulder.lerp(elbow,.2)], [1.13,1.22,1.08,.77],['Chest',cl,weighted((cl,.4),(up,.6)),up],self.sides,GRAY,ridge=.22)
   # Upper and lower continuous tendon with woody overlapping scars
   self.tube([shoulder.lerp(elbow,-.075),shoulder.lerp(elbow,.18)+vec((s*.08,-.11,0)),shoulder.lerp(elbow,.54)+vec((s*.24,-.23,0)),elbow+vec((0,.06,.22)),elbow.lerp(wrist,.2),elbow.lerp(wrist,.52)+vec((s*.18,-.06,0)),wrist.lerp(elbow,.05),wrist.lerp(palm,.10)], [1.07,1.04,.74,.68,.65,.61,.43,.37],[up,up,up,weighted((up,.55),(low,.45)),low,low,weighted((low,.8),(hand,.2)),hand],self.sides,BARK,ridge=.23)
   for sign in [-1,1]:
    self.tube([shoulder+vec((s*.45,sign*.49,.12)),shoulder.lerp(elbow,.43)+vec((s*.55,sign*.37,.01)),elbow+vec((s*.24,sign*.23,.03)),elbow.lerp(wrist,.4)+vec((s*.34,sign*.24,-.03)),wrist+vec((s*.22,sign*.12,.04))],[.22,.25,.17,.16,.045],[up,up,weighted((up,.55),(low,.45)),low,hand],max(5,self.sides-4),GRAY,ridge=.2)
   # Braided root-wood growth sprouting along all visible arm facets. Thin
   # tapered ridges overlap the main bark surface, never detached spikes.
   for jj in range(max(0,round(4*D)) if self.lod<2 else 0):
    a=jj*2.399+s*.41;rdir=vec((cos(a),sin(a),0))
    pts=[shoulder.lerp(elbow,.13)+rdir*.97,
         shoulder.lerp(elbow,.37)+vec((cos(a+.32),sin(a+.32),0))*.87,
         shoulder.lerp(elbow,.66)+vec((cos(a+.55),sin(a+.55),0))*.72,
         elbow+vec((cos(a+.82),sin(a+.82),0))*.65,
         elbow.lerp(wrist,.33)+vec((cos(a+1.02),sin(a+1.02),0))*.57,
         elbow.lerp(wrist,.7)+vec((cos(a+1.3),sin(a+1.3),0))*.47]
    self.tube(pts,[.14,.22,.18,.19,.15,.025],[up,up,up,weighted((up,.52),(low,.48)),low,low],max(5,self.sides-5),mix(BARK,GRAY,.65),ridge=.29)
   self.tube([wrist,wrist.lerp(palm,.49)+vec((s*.12,.10,0)),palm],[.43,.59,.43],hand,self.sides,BURNT,ellip=.76,ridge=.22)
   # Four expressive root fingers, distinct length and slight natural curl.
   for j in range(4):
    xoff=(j-1.5)*.235;start=palm+vec((xoff,-.07,.17))
    end=start+vec((.16*xoff,.43+r.random()*.21,-.75-.22*(1-abs(j-1.5)/1.5)))
    self.tube([start,start.lerp(end,.48)+vec((s*.12,.02,.03)),end+vec((0,.14,.02)),end+vec((-s*.13,.33,.11))],[.18,.15,.105,.012],hand,max(5,self.sides-3),GRAY,ridge=.2)
   self.tube([wrist.lerp(palm,.32)+vec((-s*.36,.06,0)),palm+vec((-s*.49,.22,.26)),palm+vec((-s*.57,.56,-.13)),palm+vec((-s*.28,.70,-.27))],[.23,.21,.14,.02],hand,max(5,self.sides-3),GRAY,ridge=.19)
   # Shoulder and forearm branch moss, visible sparse sprays.
   for j in range(max(2,round(5*D))):
    start=shoulder+vec((s*(r.random()*.7-.18),r.uniform(-.65,.15),r.uniform(.35,.8)))
    end=start+vec((s*r.uniform(.5,1.45),r.uniform(-.55,.45),r.uniform(.62,1.83)))
    self.twig(start,end,up,.26,True,True)
   self.cluster(shoulder+vec((s*.75,-.22,.72)),up,1.,23)
   self.cluster(elbow.lerp(wrist,.31)+vec((s*.58,.02,.12)),low,.64,10)
  # Leg roots: double tendons, stout toe fans, flared knee and ankle bark.
  for s,side in [(-1,'L'),(1,'R')]:
   th='Thigh.'+side;sh='Shin.'+side;ft='Foot.'+side
   hip=vec(BONES[th][0]);knee=vec(BONES[sh][0]);ank=vec(BONES[ft][0])
   self.tube([hip+vec((0,0,.45)),hip.lerp(knee,.24)+vec((s*.06,-.13,0)),hip.lerp(knee,.65)+vec((s*.16,-.05,0)),knee+vec((0,.02,.15)),knee.lerp(ank,.22),knee.lerp(ank,.6)+vec((s*.09,-.05,0)),ank+vec((0,0,.05)),ank+vec((s*.08,0,-.48))],[.87,.99,.71,.75,.61,.61,.79,.92],[th,th,th,weighted((th,.53),(sh,.47)),sh,sh,weighted((sh,.35),(ft,.65)),ft],self.sides,BARK,ridge=.24)
   for sign in [-1,1]:
    self.tube([hip+vec((s*.35,sign*.48,0)),hip.lerp(knee,.45)+vec((s*.51,sign*.39,0)),knee+vec((s*.29,sign*.24,.02)),knee.lerp(ank,.63)+vec((s*.38,sign*.35,0)),ank+vec((s*.57,sign*.31,-.4))],[.28,.38,.22,.24,.18],[th,th,weighted((th,.55),(sh,.45)),sh,ft],max(5,self.sides-3),GRAY,ridge=.19)
   # Leg buttress ridges bend outwards and merge into the ground roots.
   for jj in range(max(0,round(4*D)) if self.lod<2 else 0):
    a=jj*2.38+s*.75
    pts=[hip.lerp(knee,.10)+vec((cos(a),sin(a),0))*.83,
         hip.lerp(knee,.4)+vec((cos(a+.3),sin(a+.3),0))*.83,
         hip.lerp(knee,.73)+vec((cos(a+.55),sin(a+.55),0))*.72,
         knee+vec((cos(a+.76),sin(a+.76),0))*.69,
         knee.lerp(ank,.38)+vec((cos(a+1.0),sin(a+1.0),0))*.61,
         knee.lerp(ank,.85)+vec((cos(a+1.3),sin(a+1.3),0))*.69,
         ank+vec((cos(a+1.35)*.87,sin(a+1.35)*.87,-.62))]
    self.tube(pts,[.17,.23,.18,.24,.20,.25,.12],[th,th,th,weighted((th,.52),(sh,.48)),sh,sh,ft],max(5,self.sides-4),GRAY,ridge=.27)
   # Root toes start at around original heel, curve and flatten near ground.
   self.tube([ank+vec((0,-.28,-.1)),ank+vec((0,.38,-.65)),ank+vec((0,1.24,-.81))],[.73,.67,.50],ft,self.sides,BURNT,ellip=.54,ridge=.26)
   for j in range(5):
    dx=(j-2)*.60
    e=ank+vec((dx,1.46+.39*(1-abs(j-2)/2)+r.uniform(-.13,.16),-.95))
    self.tube([ank+vec((dx*.24,.17,-.19)),ank+vec((dx*.51,.67,-.70)),e+vec((-s*.10,-.35,.13)),e],[.42,.39,.185,.022],ft,max(6,self.sides-3),GRAY,ellip=.56,ridge=.24)
   for j in range(2):
    self.twig(ank+vec((s*.27,-.17,-.45)),ank+vec((s*(.91+j*.35),-.73-j*.46,-.92)),ft,.25,False,False)
   self.cluster(knee+vec((s*.58,-.12,.26)),sh,.72,14)
   self.cluster(ank+vec((s*.57,.03,.06)),ft,.61,10)
  # Extra long irregular bark grain ribs over selected main surfaces.
  for j in range(max(0,round(14*D))):
   a=r.uniform(0,2*pi);z=r.uniform(12.5,15.4);side=1 if cos(a)>0 else -1
   p=vec((cos(a)*(1.72+.24*(z-12.5)),sin(a)*(1.12+.14*(z-12.5)),z))
   self.tube([p,p+vec((.13*side,.07,.28)),p+vec((.16*side,.11,.75))],[.085,.13,.014],'Chest',max(4,self.sides//2),GRAY,ridge=.22)
 def bake(self):
  mesh=bpy.data.meshes.new('AshwoodWitness.Geometry');mesh.from_pydata(self.v,[],self.faces);mesh.update()
  obj=bpy.data.objects.new('AshwoodWitness',mesh);bpy.context.collection.objects.link(obj)
  uv=mesh.uv_layers.new(name='UVMap');colors=mesh.color_attributes.new(name='Col',type='FLOAT_COLOR',domain='POINT')
  for i,c in enumerate(self.col):colors.data[i].color=c
  for i,p in enumerate(mesh.polygons):
   p.material_index=self.mi[i];p.use_smooth=self.smooth[i]
   for loop,val in zip(p.loop_indices,self.uv[i]):uv.data[loop].uv=val
  materials=[mat('Deep furrow elder bark - CC0 derivative',(.60,.45,.29,1),.93,tex=out/'witness_bark_color.jpg',normal=(out/'witness_bark_normal.jpg') if self.lod<2 else None,scale=.89),
             mat('Canopy moss and leaf',(.27,.44,.10,1),.96),
             mat('Ancient hollows',(.022,.019,.012,1),.98),
             mat('Witness ember',(.68,.24,.035,1),.58,em=((1,.34,.045,1),1.65))]
  materials[1].use_backface_culling=False
  for m in materials:mesh.materials.append(m)
  return obj

def armature(obj):
 data=bpy.data.armatures.new('AshwoodWitnessRig');arm=bpy.data.objects.new('AshwoodWitnessRig',data);bpy.context.collection.objects.link(arm)
 bpy.context.view_layer.objects.active=arm;arm.select_set(True);bpy.ops.object.mode_set(mode='EDIT')
 for n,(h,t,p) in BONES.items():
  b=data.edit_bones.new(n);b.head=h;b.tail=t
  if p:b.parent=data.edit_bones[p]
 bpy.ops.object.mode_set(mode='OBJECT')
 for name in BONES:
  obj.vertex_groups.new(name=name)
 for i,w in enumerate(builder.w):
  for name,weight in w.items():obj.vertex_groups[name].add([i],weight,'REPLACE')
 mod=obj.modifiers.new('Skin','ARMATURE');mod.object=arm
 obj.parent=arm
 arm.show_in_front=True
 for b in arm.pose.bones:b.rotation_mode='QUATERNION'
 return arm

def animate(arm):
 """Three loops/actions, original skeletal poses. Walk solves two-bone target
 endpoints per sample, keeps feet planted in stride phase and exports all
 motion with zero root translation (outside actor moves at stated speed)."""
 def reset():
  for b in arm.pose.bones:
   b.location=(0,0,0);b.rotation_quaternion=(1,0,0,0);b.scale=(1,1,1)
 def rot(n,axis,deg):
  b=arm.pose.bones[n];rest=b.bone.matrix_local.to_3x3()
  q=Quaternion(rest.inverted()@vec(axis),math.radians(deg))
  b.rotation_quaternion=q@b.rotation_quaternion
 def key(frame):
  for b in arm.pose.bones:
   b.keyframe_insert('location',frame=frame,group=b.name);b.keyframe_insert('rotation_quaternion',frame=frame,group=b.name)
 def solve_leg(side,hip,ankle,foot_angle):
  th=arm.pose.bones['Thigh.'+side];sh=arm.pose.bones['Shin.'+side];ft=arm.pose.bones['Foot.'+side]
  hip=vec(hip);ankle=vec(ankle);d=ankle-hip;length=d.length;u=d.normalized();a=th.bone.length;b=sh.bone.length
  # Clamp reachable target; motion designed to remain in full range.
  dist=min(max(length,abs(a-b)+.001),a+b-.002)
  ankle=hip+u*dist
  pole=vec((0,1,0))-u*u.y
  pole.normalize()
  along=(a*a-b*b+dist*dist)/(2*dist);height=math.sqrt(max(0,a*a-along*along))
  knee=hip+u*along+pole*height
  for pb,start,end in [(th,hip,knee),(sh,knee,ankle)]:
   rest=pb.bone.matrix_local
   old=(rest.to_3x3()@vec((0,1,0))).normalized();new=(end-start).normalized()
   rb=old.rotation_difference(new).to_matrix()@rest.to_3x3()
   pb.matrix=Matrix.Translation(start)@rb.to_4x4();bpy.context.view_layer.update()
  rest=ft.bone.matrix_local
  rb=Quaternion(vec((1,0,0)),math.radians(foot_angle)).to_matrix()@rest.to_3x3()
  ft.matrix=Matrix.Translation(ankle)@rb.to_4x4();bpy.context.view_layer.update()
 def act(name,length,kind,step=6):
  a=bpy.data.actions.new(name)
  arm.animation_data_create();arm.animation_data.action=a
  for frame in range(0,length+1,step):
   reset();t=frame/length;ph=2*pi*t
   if kind=='idle':
    rot('Waist',(0,1,0),1.5*sin(ph));rot('Chest',(1,0,0),1.8*sin(ph-.23))
    rot('Neck',(0,0,1),2.1*sin(ph));rot('Head',(0,0,1),7*sin(ph))
    rot('Head',(1,0,0),3.1*sin(ph+.2))
    rot('UpperArm.L',(1,0,0),2.0*sin(ph+.4));rot('UpperArm.R',(1,0,0),2.5*sin(ph+.7))
    rot('LowerArm.L',(0,1,0),3.2*sin(ph+.2));rot('LowerArm.R',(0,1,0),2.7*sin(ph-.5))
   elif kind=='walk':
    sway=.21*sin(ph);bob=-.18+.19*cos(2*ph);pelvis=arm.pose.bones['Hips']
    pelvis.location=pelvis.bone.matrix_local.to_3x3().inverted()@vec((sway,0,bob))
    rot('Waist',(0,1,0),3.7*sin(ph));rot('Chest',(0,0,1),2.4*sin(ph))
    rot('Head',(0,1,0),-1.5*sin(ph));rot('Head',(0,0,1),-2.2*sin(ph))
    rot('UpperArm.L',(1,0,0),8*sin(ph));rot('UpperArm.R',(1,0,0),-9*sin(ph))
    rot('LowerArm.L',(1,0,0),4+3*sin(ph+.4));rot('LowerArm.R',(1,0,0),2-3*sin(ph+.4))
    bpy.context.view_layer.update()
    for side,offset,s in [('L',0,-1),('R',.5,1)]:
     q=(t+offset)%1.0;stance=.62;span=4.8
     if q<stance:
      y=span*.5-span*q/stance;z=1.12;angle=0
     else:
      u=(q-stance)/(1-stance);ease=u*u*(3-2*u)
      y=-span*.5+span*ease;z=1.12+1.05*sin(pi*u)**1.3;angle=8*sin(pi*u*2)
     hip=arm.pose.bones['Thigh.'+side].head.copy()
     solve_leg(side,hip,(1.47*s,y-.1,z),angle)
   else:
    p=sin(pi*t)**2
    rot('Chest',(1,0,0),-4*p);rot('Neck',(1,0,0),-6*p);rot('Head',(0,0,1),8*p)
    rot('UpperArm.R',(1,0,0),-24*p);rot('LowerArm.R',(1,0,0),-32*p);rot('Hand.R',(0,1,0),11*p)
    rot('UpperArm.L',(0,1,0),-4*p)
   bpy.context.view_layer.update();key(frame)
  # Blender glTF NLA actions; exact names lowercase easy to resolve.
  # Curves Blender 4.3 legacy action fcurves.
  for curve in a.fcurves:
   for k in curve.keyframe_points:k.interpolation='LINEAR'
  a.use_fake_user=True
  return a
 actions=[act('Witness_Idle',240,'idle',8),act('Witness_Walk',180,'walk',6),act('Witness_Awaken',144,'awaken',6)]
 arm.animation_data.action=None;reset()
 for a in actions:
  tr=arm.animation_data.nla_tracks.new();tr.name=a.name;strip=tr.strips.new(a.name,0,a);strip.name=a.name
  tr.mute=True
 return actions

reports=[]
for lod in (0,1,2):
 bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
 # Clear material and arm data to avoid names with .001 on each LOD.
 for coll in (bpy.data.meshes,bpy.data.armatures,bpy.data.materials,bpy.data.actions):
  for x in list(coll):
   if x.users==0 or coll==bpy.data.actions:coll.remove(x,do_unlink=True)
 bpy.context.scene.render.fps=30; bpy.context.scene.frame_start=0;bpy.context.scene.frame_end=240
 builder=Builder(lod);builder.construct();obj=builder.bake();arm=armature(obj);actions=animate(arm)
 # Export one skin mesh, four materials, three NLA tracks; no cameras or light.
 bpy.ops.object.select_all(action='DESELECT');obj.select_set(True);arm.select_set(True);bpy.context.view_layer.objects.active=arm
 # GLTF ACTIONS mode exports all armature actions without requiring visible NLA track.
 bpy.ops.export_scene.gltf(filepath=str(out/f'ashwood_witness_lod{lod}.glb'),export_format='GLB',use_selection=True,export_yup=True,export_animations=True,export_animation_mode='ACTIONS',export_force_sampling=True,export_frame_range=False,export_skins=True,export_texcoords=True,export_normals=True,export_tangents=True,export_materials='EXPORT',export_all_vertex_colors=True,export_image_format='AUTO')
 # Editable near art only (packed original texture maps).
 if lod==0:
  # Idle clip assigned and NLA muted for friendly editing without changing exported clips.
  arm.animation_data.action=actions[0];bpy.context.scene.frame_set(0)
  bpy.ops.wm.save_as_mainfile(filepath=str(out/'ashwood_witness_editable.blend'))
 mesh=obj.data;tri=sum(len(p.vertices)-2 for p in mesh.polygons)
 reports.append(dict(lod=lod,vertices=len(mesh.vertices),triangles=tri,bones=len(BONES),actions=[a.name for a in actions],bounds=[[min(v.co[i] for v in mesh.vertices),max(v.co[i] for v in mesh.vertices)] for i in range(3)]))
print('ASHWOOD_WITNESS_STATS',json.dumps(reports))
(out/'mesh_stats.json').write_text(json.dumps(reports,indent=2))
