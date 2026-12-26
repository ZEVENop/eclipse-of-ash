"""Original, game-budget 3D major bosses. Blender 4.3 generation / PBR studio proof."""
import bpy,sys,math,os
from pathlib import Path
from mathutils import Vector, Quaternion, Euler
from math import pi,sin,cos
ROOT=Path(__file__).resolve().parents[2];sys.path.insert(0,str(ROOT/'art/batch06_07'))
import build_demon_batches as base
base.SRC_ROOT=Path(__file__).resolve().parent
cfgs={
45:dict(id=45,name="Magma Colossus",slug="magma_colossus",batch=8,role="colossus",scale=1.95,skin="#4b3631",armor="#2d2627",horn="#52423c",cloth="#39221a",glow="#ff3c0b",hot="#ffce58",shoulder=.73,pelvis=.94,waist=.40,chest=1.59,head=1.90,hunch=.16,arm=1.32,leg=.84,min_tri=6000,max_tri=12000),
47:dict(id=47,name="Fallen Archangel",slug="fallen_archangel",batch=8,role="angel",scale=1.43,skin="#6e6878",armor="#302e3a",horn="#766a67",cloth="#352d43",glow="#a93365",hot="#ffc997",shoulder=.39,pelvis=1.10,waist=.23,chest=1.69,head=2.03,hunch=.035,arm=1.04,leg=1.08,wing=1.8,min_tri=6000,max_tri=12000),
48:dict(id=48,name="Abyssal Wyrm",slug="abyssal_wyrm",batch=8,role="wyrm",scale=1.26,skin="#413449",armor="#262330",horn="#544759",cloth="#3d203b",glow="#c53c9c",hot="#ffd2ea",min_tri=6000,max_tri=12000),
50:dict(id=50,name="The Demon King",slug="demon_king",batch=8,role="king",scale=1.70,skin="#49353e",armor="#26252f",horn="#665157",cloth="#4c1627",glow="#f12c35",hot="#ffc46e",shoulder=.53,pelvis=1.09,waist=.28,chest=1.77,head=2.14,hunch=.04,arm=1.07,leg=1.06,wing=1.9,min_tri=6000,max_tri=12000,bonus_clips=['phase2','phase2_idle','phase2_move','phase2_attack','phase2_hit']),
}
class Major(base.Model):
    def palette(self):
        super().palette()
        self.gold=self.material('Ancient gold gilded edges','#967448',.35,.72)
        self.ash=self.material('Weathered charcoal stone','#51464a',.65,.18)
        self.cinder=self.material('Deeper ember red','#bd171f',.49,.11,('#ff321b',1.6))
        self.feather=self.material('Black feather velvet','#2c2939',.72,.08)
        self.secondary=self.material('Oxidized midnight purple','#494052',.52,.22)
    def build(self):
        if self.role=='wyrm':self.wyrm();return
        if self.role=='colossus':
            self.role='brute';self.human();self.role='colossus';self.colossus();return
        self.human()
        self.royal_armor()
        if self.role=='angel':self.feather_wings()
        else:self.king_wings()
    def human_head(self):
        if self.role=='brute':
            # Colossus volcanic face, molten open jaw and etched basalt skull.
            z=self.c['head'];y=self.c['hunch']
            self.special_head('brute',z,y)
            self.plate((0,y+.018,z+.23),.27,.16,.22,self.armor,'head',.1,n=7)
            for side in (-1,1):
                self.plate((side*.18,y+.18,z-.06),.14,.10,.14,self.ash,'head',side*.26,n=6)
                self.crack([(side*.07,y+.30,z+.035),(side*.18,y+.30,z-.01),(side*.245,y+.24,z-.09)],.014,'head',self.cinder)
            return
        z=self.c['head'];y=self.c['hunch'];kn=self.role=='king';b='head';w=.20 if kn else .155
        self.loft([((0,y+.047,z-.16),w*.48,.085,b),((0,y+.067,z-.08),w*.75,.105,b),((0,y+.028,z+.018),w,.145,b),((0,y+.015,z+.115),w,.147,b),((0,y-.033,z+.21),w*.83,.125,b),((0,y-.038,z+.27),w*.45,.095,b)],14,self.skin,True,.027)
        # Sculpted brow, cheekbones, nose and lips rather than a closed visor.
        self.tube([(0,y+.153,z-.015),(0,y+.192,z+.045),(0,y+.154,z+.13)],[.045,.048,.025],8,self.skin,b,True,.80)
        for side in (-1,1):
            self.tube([(side*.039,y+.147,z+.125),(side*w*.65,y+.15,z+.143),(side*w*.96,y+.083,z+.13)],[.025,.04,.011],8,self.skin,b,True,.70)
            self.sheet([(side*.032,y+.159,z+.072),(side*w*.90,y+.12,z+.109),(side*w*.77,y+.145,z+.062),(side*.048,y+.168,z+.054)],self.dark,b)
            self.sheet([(side*.056,y+.171,z+.080),(side*w*.82,y+.132,z+.100),(side*w*.68,y+.152,z+.072),(side*.06,y+.173,z+.065)],self.hot,b)
            self.tube([(side*w*.69,y+.12,z+.018),(side*w*.78,y+.105,z-.055),(side*w*.35,y+.120,z-.122)],[.037,.029,.006],7,self.skin,b,True,.75)
            if kn:
                self.tube([(side*w*.83,y-.034,z+.18),(side*.29,y-.105,z+.35),(side*.32,y-.18,z+.60),(side*.24,y-.24,z+.80)],[.11,.093,.052,.004],10,self.horn,b,True,.86,.06)
                self.tube([(side*.19,y-.001,z+.07),(side*.28,y-.07,z+.16),(side*.36,y-.14,z+.21)],[.067,.049,.004],8,self.horn,b,True,.73)
                self.spike((side*.116,y+.19,z-.068),(side*.13,y+.215,z-.022),.027,b,self.bone_mat)
            else:
                # Layered dark hair strands frame the face, not a helmet.
                for j in range(5):
                    x=side*(.07+j*.027);self.tube([(x,y-.02,z+.21),(x*1.30,y-.10,z+.13),(x*1.38,y-.09,z-.10),(x*1.45,y-.18,z-.35-j*.026)],[.047,.054,.035,.003],7,self.feather,b,True,.62)
        self.sheet([(-.082,y+.157,z-.066),(.082,y+.157,z-.066),(.057,y+.157,z-.079),(-.057,y+.157,z-.079)],self.dark,b)
        if kn:
            # Forged octagonal royal crown with separate ruby prongs and dark gilding.
            self.loft([((0,y-.015,z+.205),.205,.155,b),((0,y-.015,z+.265),.218,.163,b),((0,y-.015,z+.30),.21,.155,b)],12,self.gold,False)
            for j in range(7):
                a=2*pi*j/7;r=.206
                x=r*cos(a);yy=y-.015+.16*sin(a);top=z+.46+(.10 if j==2 else .0)
                self.tube([(x,yy,z+.26),(x*1.09,yy,z+.37),(x*1.14,yy,top)],[.049,.039,.004],6,self.armor,b,True)
                self.orb((x*1.04,yy,z+.31),(.035,.029,.048),self.glow,b,6)
        else:
            # Broken gold ring in back of the skull, gaps are physical.
            for start,end in [(.18,2.62),(3.03,5.44)]:
                pts=[(.43*cos(start+(end-start)*i/12),y-.18,z+.15+.43*sin(start+(end-start)*i/12)) for i in range(13)]
                self.tube(pts,[.043]*len(pts),8,self.gold,b,True,.74)
                for k in [0,4,8,12]:
                    pp=pts[k];self.plate(pp,.064,.037,.06,self.cinder,b,.2,n=5)
    def colossus(self):
        c=self.c;w=c['shoulder'];cz=c['chest'];pz=c['pelvis'];y=c['hunch']
        # Large molten heart embedded in chest, basalt rib cage erupts outward.
        self.orb((0,y+.34,cz-.13),(.32,.135,.35),self.cinder,'chest',16)
        self.orb((0,y+.455,cz-.13),(.225,.055,.245),self.hot,'chest',16)
        for j in range(12):
            a=2*pi*j/12;v=Vector((.36*cos(a),y+.34,cz-.13+.38*sin(a)));v2=Vector((.44*cos(a+.12),y+.29,cz-.13+.47*sin(a+.12)))
            self.plate(v,.138,.118,.15,self.armor,'chest',a,n=7)
            self.tube([v2,v,v.lerp(Vector((0,y+.40,cz-.13)),.23)],[.089,.101,.018],7,self.ash,'chest',True,.77,.10)
        for side,sid in [(-1,'R'),(1,'L')]:
            # Irregular layered boulders, each facet is actual extra stone geometry.
            ell=(side*(w+.12*c['arm']),y+.06,cz-.32*c['arm']);wr=(side*(w+.23*c['arm']),y+.14,cz-.70*c['arm'])
            for j in range(7):
                a=j*2.399;x=side*(w+.04+.13*cos(a));z=cz+.05+.21*sin(a)
                self.plate((x,y-.04+.09*cos(a*.6),z),.17+.04*(j%2),.18,.20,self.ash if j%3==0 else self.armor,'chest',a,n=7)
                self.spike((x,y-.04,z+.09),(x+side*.11,y-.14,z+.28),.085,'chest',self.armor)
            for j in range(7):
                t=(j+.4)/7;v=Vector(ell).lerp(Vector(wr),t);a=j*2.4
                self.plate((v.x+side*.12*cos(a),v.y+.10*sin(a),v.z),.18,.17,.22,self.ash if j%2 else self.armor,'forearm.'+sid,a,n=7)
            hand=(side*(w+.25*c['arm']),y+.19,cz-.85*c['arm'])
            for j in range(8):
                a=2*pi*j/8;v=(hand[0]+.16*cos(a),hand[1]+.14*sin(a),hand[2]-.035)
                self.plate(v,.105,.117,.16,self.armor,'hand.'+sid,a,n=7)
                self.crack([(v[0]-.04,v[1]+.12,v[2]+.05),(v[0]+.02,v[1]+.13,v[2]-.05)],.010,'hand.'+sid)
            for j in range(5):
                a=j*2.4;z=pz-.15-j*.11
                self.plate((side*.40+.08*cos(a),-.03+.12*sin(a),z),.19,.16,.19,self.ash,'thigh.'+sid,a,n=7)
        # Molten dorsal ridge and vent apertures.
        for j in range(6):
            z=cz+.12-j*.15
            self.plate((0,y-.22,z),.255,.18,.17,self.armor,'chest' if j<3 else 'spine',j*.37,n=7)
            self.spike((0,y-.34,z),(0,y-.59,z+.09),.13,'chest' if j<3 else 'spine',self.cinder)
    def royal_armor(self):
        c=self.c;w=c['shoulder'];pz=c['pelvis'];cz=c['chest'];y=c['hunch'];k=self.role=='king'
        self.elite_detail('knight',w,pz,cz,c['head'],y,c['waist'],c['arm'],c['leg'])
        # Separate collar segments, bracers, armored breastplate and torn finery.
        for side,sid in [(-1,'R'),(1,'L')]:
            h=(side*(w+.25*c['arm']),y+.19,cz-.85*c['arm'])
            for j in range(4):
                x=side*(w*.59+j*.065);z=cz+.11+j*.065
                self.plate((x,y-.018,z),.18,.19,.15,self.armor,'chest',side*j*.25,n=7)
                self.tube([(x-.09,y+.15,z+.035),(x,y+.18,z+.09),(x+.09,y+.15,z+.035)],[.018,.024,.018],6,self.gold,'chest',True)
            self.spike((side*w,y,cz+.27),(side*(w+.26),y-.14,cz+.48),.13,'chest',self.horn if k else self.gold)
            self.spike((side*w*.78,y-.035,cz+.31),(side*(w+.10),y-.14,cz+.62),.11,'chest',self.armor)
            self.plate((side*c['waist']*.91,.09,pz+.05),.19,.16,.22,self.armor,'pelvis',side*.15,n=7)
            self.plate((side*c['waist']*.91,.225,pz+.06),.095,.043,.108,self.gold,'pelvis',0,n=6)
            if not k:self.cursed_blade(h,sid,side,False)
            elif sid=='R':self.cursed_blade(h,sid,side,True)
        for j in range(10):
            a=2*pi*j/10;b=2*pi*(j+1)/10
            r=c['waist'];top=[(r*1.40*cos(a),.22*sin(a),pz+.14),(r*1.40*cos(b),.22*sin(b),pz+.14)]
            z=.19+(j%3)*.12;bn='skirt.'+str(j)
            end=(r*1.80*cos((a+b)/2),.43*sin((a+b)/2),z)
            self.bone(bn,tuple(Vector(top[0]).lerp(Vector(top[1]),.5)),end,'pelvis')
            self.sheet(top+[(r*1.62*cos(b),.37*sin(b),z+.12),end,(r*1.62*cos(a),.37*sin(a),z+.10)],self.cloth,['pelvis','pelvis',bn,bn,bn])
            for q in [a,(a+b)/2,b]:
                self.tube([(r*1.40*cos(q),.22*sin(q),pz+.14),(r*1.55*cos(q),.32*sin(q),pz*.56),(r*1.75*cos(q),.42*sin(q),z+.05)],[.033,.041,.005],6,self.cloth,['pelvis',bn,bn],True,.57)
        self.orb((0,y+.33,cz-.08),(.10,.04,.12),self.glow,'chest',10)
        self.plate((0,y+.23,cz+.03),.19,.10,.29,self.gold,'chest',.0,n=6)
        self.orb((0,y+.31,cz+.05),(.075,.04,.09),self.glow,'chest',9)
    def cursed_blade(self,h,sid,side,big):
        x,y,z=h;b='hand.'+sid
        # Sword blade points outward when at rest, so neither point grounds model.
        scale=1.45 if big else .9
        self.tube([(x,y,z+.14),(x,y,z-.12)],[.052,.052],8,self.horn,b,True)
        self.plate((x,y,z-.09),.25 if big else .17,.072,.10,self.gold,b,side*.20,n=7)
        for sgn in (-1,1):self.spike((x+sgn*.12,y,z-.08),(x+sgn*.25,y,z+.07),.052,b,self.gold)
        points=[Vector((x,y,z-.115)),Vector((x+side*.25*scale,y+.02,z-.25)),Vector((x+side*.67*scale,y+.03,z-.34)),Vector((x+side*1.04*scale,y+.04,z-.40)),Vector((x+side*1.22*scale,y+.055,z-.34))]
        rows=[]
        for i,v in enumerate(points):
            width=(.13 if big else .082)*(1-i*.13) if i<4 else .004
            rows.append([self.vert(v+Vector((0,.04,width)),b),self.vert(v+Vector((0,0,-width)),b),self.vert(v+Vector((0,-.04,width)),b),self.vert(v+Vector((0,.075,0)),b)])
        for i in range(4):
            for j in range(4):self.face((rows[i][j],rows[i][(j+1)%4],rows[i+1][(j+1)%4],rows[i+1][j]),self.blade if j!=1 else self.armor,False)
            self.tube([points[i]+Vector((0,.078,0)),points[i+1]+Vector((0,.076,0))],[.017,.014],5,self.glow,b,True)
        self.face(rows[0],self.blade,False);self.face(list(reversed(rows[-1])),self.armor,False)
        for i in range(3):
            v=points[i].lerp(points[i+1],.55);self.plate(v+Vector((0,.06,0)),.05,.025,.06,self.gold,b,.15,n=5)
    def feather_wings(self):
        c=self.c;w=c['shoulder'];z=c['chest'];y=c['hunch']
        for side,sid in [(-1,'R'),(1,'L')]:
            r=Vector((side*w*.63,y-.17,z+.01));e=r+Vector((side*.72,-.22,.62));t=e+Vector((side*.74,-.26,.24))
            wb='wing.'+sid;tb='wingtip.'+sid
            self.bone(wb,r,e,'chest');self.bone(tb,e,t,wb)
            self.tube([r,r.lerp(e,.5),e,t],[.14,.11,.085,.014],9,self.feather,[wb,wb,{'%s'%wb:.4,tb:.6},tb],True,.77)
            # Three staggered overlapping layers of long sculpted feather vanes.
            # Each feather has central shaft, raised vane ridge, narrow tapered tip,
            # not flat cards or a sheet of bat membrane.
            for group,count in [(0,13),(1,11),(2,9)]:
                for i in range(count):
                    f=i/(count-1);a=r.lerp(t,f*.96);a.y-=.045*group;a.z-=group*.10
                    length=(.85+.56*sin(pi*f))*(1-.20*group)
                    end=a+Vector((side*(.33+.53*f)*length,-.16-.13*f,-length*(.82-.27*f)))
                    mid=a.lerp(end,.51)+Vector((0,.06,-.018))
                    width=(.107+.04*sin(pi*f))*(1-.20*group)
                    # Veins run from root to mid to fine tapered apex.
                    bone=wb if f<.43 else tb
                    if f<.52 and f>.35:bone={wb:.55,tb:.45}
                    self.tube([a,mid,end],[.018,.013,.0025],5,self.horn,bone,True,.68)
                    orient=Vector((side*.85,0,.45)).normalized()
                    pts=[a,a.lerp(mid,.55)+orient*width*.63,mid+orient*width,end-orient*width*.06,end,mid-orient*width,a.lerp(mid,.55)-orient*width*.63,mid+Vector((0,.035,0))]
                    fs=[(0,1,7),(1,2,7),(2,3,7),(3,4,7),(4,5,7),(5,6,7),(6,0,7)]
                    self.poly(pts,fs,self.feather if group!=2 else self.secondary,bone,True)
                    if group==0 and i%3==0:self.tube([a,mid],[.009,.004],4,self.cinder,bone,True)
            # Upper golden armor and torn raven-like coverts.
            for i in range(7):
                v=r.lerp(e,i/7);self.plate(v,.13,.08,.11,self.armor,wb,i*.17,n=6,soft=True)
    def membrane_panel(self,origin,prev,q,b,prev_b,bn,mat):
        # Bowed, tensioned membrane spans the articulated fingers. The
        # scalloped trailing edge is curved, not a triangular origami card.
        origin=Vector(origin);prev=Vector(prev);q=Vector(q)
        root=self.vert(origin,b,(.5,0));grid=[];n=7
        for ii in range(1,6):
            t=ii/5;row=[]
            for jj in range(n):
                u=jj/(n-1);edge=prev.lerp(q,u);edge=edge.lerp(origin,.22*sin(pi*u))
                p=origin.lerp(edge,t)+Vector((0,.16*sin(pi*t)*sin(pi*u),.045*sin(pi*t)*sin(pi*u)))
                wg={}
                for k,w in [(b,1-t),(prev_b,t*(1-u)),(bn,t*u)]:
                    wg[k]=wg.get(k,0)+w
                row.append(self.vert(p,{k:w for k,w in wg.items() if w>.0001},(u,t)))
            grid.append(row)
        for j in range(n-1):self.face((root,grid[0][j],grid[0][j+1]),mat,True)
        for i in range(len(grid)-1):
            for j in range(n-1):self.face((grid[i][j],grid[i+1][j],grid[i+1][j+1],grid[i][j+1]),mat,True)
    def king_wings(self):
        c=self.c;w=c['shoulder'];cz=c['chest'];hy=c['hunch']
        for side,sid in [(-1,'R'),(1,'L')]:
            r=Vector((side*w*.68,hy-.19,cz+.03));e=r+Vector((side*.70,-.22,.70));t=e+Vector((side*.69,-.21,.47));p=t+Vector((side*.55,-.10,-.30))
            wb='wing.'+sid;tb='wingtip.'+sid
            self.bone(wb,r,e,'chest');self.bone(tb,e,t,wb)
            self.tube([r,r.lerp(e,.50),e,t,p],[.14,.13,.10,.075,.005],9,self.horn,[wb,wb,wb,tb,tb],True,.81)
            # Four scythe-shaped articulated spars with layered membrane surfaces.
            targets=[p+Vector((side*.04,-.03,-.85)),t+Vector((-side*.20,-.08,-1.39)),e+Vector((side*.08,-.11,-1.22)),r+Vector((side*.25,-.08,-.89))]
            for j,q in enumerate(targets):
                origin=t if j<2 else e;bb=tb if j<2 else wb;bn='wingfinger.'+sid+'.'+str(j)
                self.bone(bn,origin,q,bb)
                mid=origin.lerp(q,.54)+Vector((side*.11,-.035,.035))
                self.tube([origin,mid,q],[.049,.037,.005],7,self.horn,[bb,bn,bn],True,.78)
                # Flaming fissures run along membrane spars, bright core is thin.
                self.tube([origin.lerp(mid,.28)+Vector((0,.04,0)),mid+Vector((0,.039,0)),q.lerp(mid,.12)+Vector((0,.021,0))],[.016,.018,.004],5,self.glow,[bb,bn,bn],True)
                self.spike(tuple(q),tuple(q+Vector((side*.13,-.025,-.12))),.032,bn,self.cinder)
                for n in range(2):
                    flame=q.lerp(mid,.18+.23*n);end=flame+Vector((side*(.04+.045*n),-.07,-.24-.06*n))
                    self.tube([flame,flame.lerp(end,.44)+Vector((side*.06,.02,.02)),end],[.052,.038,.003],6,self.cinder,bn,True,.64)
                    self.tube([flame+Vector((0,.025,0)),flame.lerp(end,.62)+Vector((0,.025,0))],[.026,.002],5,self.glow,bn,True,.7)
                prev=p if j==0 else targets[j-1];pbn=tb if j==0 else 'wingfinger.'+sid+'.'+str(j-1)
                edge=q.lerp(prev,.5)+Vector((-side*.09,.065,.20))
                ridge=origin.lerp(edge,.55)+Vector((0,.035,-.02))
                self.membrane_panel(origin,prev,q,bb,pbn,bn,self.wing)
                if j==2:self.membrane_panel(prev,e,t,pbn,wb,tb,self.wing)
                if j==3:self.membrane_panel(e,q,r,wb,bn,wb,self.secondary)
            for i in range(7):
                v=r.lerp(e,i/7);self.plate(v,.13,.09,.14,self.armor,wb,i*.22,n=6)
                self.spike(v,v+Vector((side*.04,-.09,.20)),.055,wb,self.cinder)
    def wyrm(self):
        # Anatomical dragon serpent, one continuous tapered body with smooth
        # skin deformation spanning a chain of 13 independently animated joints.
        self.bone('root',(0,0,0),(0,0,.20))
        P=[(0,1.05,2.2),(0,.62,2.0),(.06,.12,1.84),(.22,-.40,1.67),(.43,-.86,1.30),(.57,-1.25,.91),(.68,-1.68,.52),(.52,-2.04,.27),(.12,-2.32,.14),(-.33,-2.53,.17),(-.74,-2.67,.35),(-1.06,-2.83,.61),(-1.28,-3.04,.96),(-1.48,-3.23,1.22)]
        R=[.22,.32,.44,.48,.43,.36,.28,.23,.17,.14,.11,.08,.05,.006]
        names=['neck.0','neck.1','chest']+['body.'+str(i) for i in range(3,len(P)-1)]
        for i,b in enumerate(names):self.bone(b,P[i],P[i+1],'root' if i==0 else names[i-1])
        self.bone('head',P[0],(0,1.77,2.23),'neck.0');self.bone('jaw',(0,1.26,2.10),(0,1.89,1.98),'head')
        pts=[];rads=[];weights=[]
        for i in range(len(P)-1):
            a=Vector(P[i]);b=Vector(P[i+1]);pts.extend([a,a.lerp(b,.5)]);rads.extend([R[i],(R[i]+R[i+1])*.5]);cur=names[i];nxt=names[min(i+1,len(names)-1)];weights.extend([cur,{cur:.6,nxt:.4} if cur!=nxt else cur])
        pts.append(P[-1]);rads.append(R[-1]);weights.append(names[-1]);self.tube(pts,rads,16,self.skin,weights,True,.88,.022,(0,0,1))
        # Layered dorsal scales and overlapping ventral ridges, following each
        # body segment; staggered topology prevents an origami sheet appearance.
        for i in range(len(P)-1):
            a=Vector(P[i]);b=Vector(P[i+1]);r=R[i];bn=names[i];t=(b-a).normalized()
            u=t.cross(Vector((0,0,1))).normalized();v=t.cross(u).normalized()
            if v.z<0:v=-v
            for j in range(7):
                ang=2*pi*j/7;rad=u*cos(ang)+v*sin(ang)
                for k in range(2):
                    center=a.lerp(b,.12+.45*k)+rad*r*.91;rr=r*(.35-.065*k)
                    # Low-profile sculpted oval scales, arranged around a curved trunk.
                    self.plate(center,rr,rr*.73,rr*.53,self.armor if (j+k)%2 else self.secondary,bn,ang+.2*k,n=6,soft=True)
            ridge=a.lerp(b,.49)+v*r*.96
            self.tube([ridge,ridge+v*r*.33-t*r*.12,ridge+v*r*.65-t*r*.36],[r*.23,r*.16,.004],7,self.horn,bn,True,.84)
            if i<9:self.tube([a.lerp(b,.20)+u*r*.93,a.lerp(b,.47)+u*r*.98+v*.06,a.lerp(b,.81)+u*r*.89],[.017,.020,.005],5,self.glow,bn,True,.8)
        # Sculpted elongated dragon snout / cheek / brow and genuinely mobile jaw.
        self.tube([(0,.89,2.19),(0,1.14,2.25),(0,1.39,2.26),(0,1.62,2.21),(0,1.91,2.17),(0,2.10,2.15)],[(.235,.27),(.37,.35),(.32,.28),(.27,.20),(.195,.155),(.16,.12)],16,self.skin,'head',True,1,.035,(0,0,1))
        self.tube([(0,1.20,2.05),(0,1.47,1.99),(0,1.80,1.96),(0,2.08,2.01)],[(.28,.13),(.255,.14),(.215,.11),(.16,.095)],13,self.skin,'jaw',True,1,.035,(0,0,1))
        self.sheet([(-.25,1.37,2.08),(.25,1.37,2.08),(.18,2.04,2.07),(-.18,2.04,2.07)],self.dark,'head')
        for side in (-1,1):
            self.tube([(side*.10,1.49,2.50),(side*.27,1.39,2.50),(side*.36,1.16,2.49)],[.065,.078,.021],9,self.horn,'head',True,.65)
            self.sheet([(side*.132,1.55,2.41),(side*.337,1.36,2.46),(side*.303,1.43,2.39),(side*.154,1.56,2.38)],self.hot,'head')
            self.tube([(side*.28,1.13,2.45),(side*.44,.87,2.72),(side*.55,.51,2.79),(side*.67,.24,2.72)],[.14,.12,.074,.004],11,self.horn,'head',True,.78,.035)
            for j in range(4):
                y=1.25-j*.17;self.spike((side*.26,y,2.18+j*.015),(side*(.41+j*.025),y-.20,2.22+j*.035),.076,'head')
            for j in range(5):
                y=1.50+j*.115;x=side*(.235-j*.014)
                self.tube([(x,y,2.095),(x,y+.016,2.045),(x,y+.025,1.985-j*.003)],[.033,.025,.003],6,self.bone_mat,'head',True,.76)
                self.tube([(x,y,1.99),(x,y+.02,2.045),(x,y+.024,2.085)],[.026,.020,.003],5,self.bone_mat,'jaw',True,.78)
            self.plate((side*.12,2.07,2.22),.064,.045,.036,self.dark,'head',.22,n=6)
            self.crack([(side*.20,1.66,2.33),(side*.26,1.49,2.36),(side*.31,1.22,2.34)],.013,'head')
        # Anatomical wings with bendable leading edge and segmented fingers.
        for side,sid in [(-1,'R'),(1,'L')]:
            r=Vector((side*.30,.08,1.85));e=r+Vector((side*.78,-.31,.62));t=e+Vector((side*.83,-.42,.42));p=t+Vector((side*.78,-.28,-.26))
            wb='wing.'+sid;tb='wingtip.'+sid;self.bone(wb,r,e,'chest');self.bone(tb,e,t,wb)
            self.tube([r,e,t,p],[.18,.125,.085,.006],10,self.skin,[wb,wb,tb,tb],True,.83)
            for j,q in enumerate([p+Vector((side*.08,-.10,-.98)),t+Vector((side*.10,-.35,-1.60)),e+Vector((side*.27,-.46,-1.47)),r+Vector((side*.38,-.42,-1.04))]):
                origin=t if j<2 else e;b=tb if j<2 else wb;bn='wingfinger.'+sid+'.'+str(j);self.bone(bn,origin,q,b)
                mid=origin.lerp(q,.5)+Vector((side*.11,.03,-.02));self.tube([origin,mid,q],[.072,.047,.006],8,self.horn,[b,bn,bn],True,.81)
                prev=p if j==0 else last;prev_b=tb if j==0 else 'wingfinger.'+sid+'.'+str(j-1)
                edge=prev.lerp(q,.5)+Vector((-side*.09,.10,.22));ridge=origin.lerp(edge,.5)+Vector((0,.06,0))
                self.membrane_panel(origin,prev,q,b,prev_b,bn,self.wing)
                if j==2:self.membrane_panel(prev,e,t,prev_b,wb,tb,self.wing)
                if j==3:self.membrane_panel(e,q,r,wb,bn,wb,self.secondary)
                self.tube([origin+Vector((0,.035,0)),mid+Vector((0,.038,0)),q+Vector((0,.025,0))],[.017,.019,.004],5,self.glow,[b,bn,bn],True)
                last=q
            for j in range(5):
                v=r.lerp(e,(j+.5)/5);self.plate(v,.13,.1,.14,self.armor,wb,j*.22,n=6,soft=True)
        tip=Vector(P[-1]);self.plate(tip,.13,.09,.17,self.glow,names[-1],.35,n=6)
    def actions(self,arm):
        role=self.role
        for pb in arm.pose.bones:pb.rotation_mode='XYZ'
        scene=bpy.context.scene;scene.render.fps=30
        def zero():
            for p in arm.pose.bones:p.rotation_euler=(0,0,0);p.location=(0,0,0);p.scale=(1,1,1)
        def pose(r={},l={}):
            zero()
            for k,v in r.items():
                if k in arm.pose.bones:arm.pose.bones[k].rotation_euler=v
            for k,v in l.items():
                if k in arm.pose.bones:arm.pose.bones[k].location=Vector(v)*self.c['scale']
        def add(name,frames):
            arm.animation_data_create();ac=bpy.data.actions.new(name);arm.animation_data.action=ac
            for f,r,l in frames:
                scene.frame_set(f);pose(r,l)
                for p in arm.pose.bones:
                    for path in ['rotation_euler','location','scale']:p.keyframe_insert(data_path=path,frame=f,group=p.name)
            arm.animation_data.action=None;t=arm.animation_data.nla_tracks.new();t.name=name;st=t.strips.new(name,frames[0][0],ac);st.name=name;t.mute=True
        def wings(ph,amp=.2,fold=0):
            out={}
            for side,sid in [(-1,'R'),(1,'L')]:
                out['wing.'+sid]=(side*(amp*sin(ph)+.76*fold),side*.40*fold,side*(.11+.08*cos(ph)-.72*fold))
                out['wingtip.'+sid]=(side*(.23*sin(ph+.3)*amp+.55*fold),side*.55*fold,side*(.13*sin(ph)-.39*fold))
                if role=='king' and fold>0:
                    # Fold the elbow along the back and the tip downward in
                    # real local bone coordinates; not simple rotation of a
                    # flat wing plane. Blend from open to tucked transform.
                    wb=arm.data.bones['wing.'+sid].matrix_local.to_quaternion()
                    tb=arm.data.bones['wingtip.'+sid].matrix_local.to_quaternion()
                    target=Vector((side*.13,-.82,.12)).normalized()
                    local_target=wb.inverted() @ target
                    full=Vector((0,1,0)).rotation_difference(local_target)
                    open_q=Euler(out['wing.'+sid],'XYZ').to_quaternion()
                    delta=open_q.slerp(full,fold)
                    out['wing.'+sid]=tuple(delta.to_euler('XYZ'))
                    rel=wb.inverted() @ tb
                    rest_after=wb @ delta @ rel
                    target_tip=rest_after.inverted() @ Vector((side*.11,-.10,-.73)).normalized()
                    tip_delta=Vector((0,1,0)).rotation_difference(target_tip)
                    open_tip=Euler(out['wingtip.'+sid],'XYZ').to_quaternion()
                    out['wingtip.'+sid]=tuple(open_tip.slerp(tip_delta,fold).to_euler('XYZ'))
                for j in range(4):out['wingfinger.'+sid+'.'+str(j)]=(side*.11*cos(ph+j*.4),0,side*.05*sin(ph+j*.4))
            return out
        if role=='wyrm':
            def serpent(ph,amp,wingamp=.4,rear=0):
                r={'neck.0':(.12*sin(ph)+rear,.08*cos(ph),.10*sin(ph)),'neck.1':(.08*sin(ph+.6),0,.15*cos(ph)), 'chest':(.06*sin(ph+.6),0,.12*cos(ph)), 'head':(.10*sin(ph)-rear*.5,.08*cos(ph),.055*sin(ph)),'jaw':(.10+.09*abs(sin(ph)),0,0),**wings(ph,wingamp)}
                for j in range(3,13):r['body.'+str(j)]=(.05*sin(ph+j*.55),.06*sin(ph+j*.67),amp*sin(ph+j*.52))
                return r
            add('idle',[(f,serpent(2*pi*(f-1)/60,.10,.23),{'root':(0,.06*sin(2*pi*(f-1)/60),0)}) for f in [1,16,31,46,61]])
            add('move',[(f,serpent(2*pi*(f-1)/40,.26,.65),{'root':(0,.16*abs(sin(2*pi*(f-1)/40)),0)}) for f in [1,9,17,25,33,41]])
            add('attack',[(1,serpent(0,.12,.22),{}),(10,{**serpent(1,.26,.58,-.24),'jaw':(.55,0,0)},{'root':(0,.10,0)}),(19,{**serpent(2.5,.32,.75,.28),'jaw':(.86,0,0),'head':(.22,0,.1)},{'root':(0,.20,.08)}),(30,serpent(4,.17,.35),{}),(43,serpent(0,.12,.22),{})])
            add('hit',[(1,serpent(0,.12),{}),(7,{**serpent(2,.36,.7,-.32),'jaw':(.36,0,0)},{'root':(0,-.12,0)}),(20,serpent(0,.12),{})])
            add('death',[(1,serpent(0,.12),{}),(17,serpent(2,.38,.75,.42),{'root':(0,-.24,0)}),(40,{**serpent(4,.42,.3,.44),'root':(-.5,0,.49)}, {'root':(0,-.55,0)}),(60,{**serpent(4,.42,.1,.55),'root':(-.78,0,.64)}, {'root':(0,-.72,0)})])
            zero();return pose
        haswing=role in ('angel','king')
        def idle(ph,amp=.14):
            r={'spine':(.018*sin(ph),0,.024*cos(ph)),'chest':(.022*sin(ph),0,.025*sin(ph)),'head':(.018*sin(ph),.035*cos(ph),.012*sin(ph)),'upper_arm.L':(.04,0,.06),'upper_arm.R':(.04,0,-.06)}
            if haswing:r.update(wings(ph,amp,.96 if role=='king' else .0))
            for j in range(10):r['skirt.'+str(j)]=(.07*sin(ph+j*.4),0,.04*cos(ph+j*.4))
            return r
        add('idle',[(f,idle(2*pi*(f-1)/60),{'pelvis':(0,.012*sin(2*pi*(f-1)/60),0)}) for f in [1,16,31,46,61]])
        move=[]
        for f in [1,8,15,22,29,36,43]:
            ph=2*pi*(f-1)/42;a=sin(ph);r=idle(ph,.52)
            r.update({'thigh.L':(.41*a,0,.055),'thigh.R':(-.41*a,0,-.055),'shin.L':(-.42*max(0,-a),0,0),'shin.R':(-.42*max(0,a),0,0),'upper_arm.L':(-.37*a,0,.08),'upper_arm.R':(.37*a,0,-.08),'forearm.L':(-.18,0,0),'forearm.R':(-.18,0,0),'chest':(.06,0,.04*a)})
            move.append((f,r,{'pelvis':(0,.05*abs(a),0)}))
        add('move',move)
        if role=='colossus':
            wind={'upper_arm.R':(-1.31,0,-.46),'upper_arm.L':(-1.31,0,.46),'forearm.R':(-.47,0,0),'forearm.L':(-.47,0,0),'chest':(-.27,0,0),'head':(-.11,0,0)}
            strike={'upper_arm.R':(1.39,0,.17),'upper_arm.L':(1.40,0,-.17),'forearm.R':(-.35,0,0),'forearm.L':(-.35,0,0),'chest':(.47,0,0),'spine':(.25,0,0)}
        elif role=='angel':
            wind={'upper_arm.R':(-.73,-.27,-.60),'upper_arm.L':(-.65,.23,.55),'forearm.R':(-.52,0,0),'forearm.L':(-.53,0,0),'chest':(-.08,-.27,.16),**wings(-1,.55)}
            strike={'upper_arm.R':(1.21,.26,.31),'upper_arm.L':(1.11,-.24,-.28),'forearm.R':(-.29,0,0),'forearm.L':(-.27,0,0),'chest':(.25,.29,-.17),**wings(1.4,.78)}
        else:
            wind={'upper_arm.R':(-1.08,-.28,-.55),'forearm.R':(-.73,.21,0),'upper_arm.L':(-.31,0,.48),'chest':(-.17,-.43,.14),**wings(-1,.29,.92)}
            strike={'upper_arm.R':(1.20,.37,.35),'forearm.R':(-.16,0,0),'upper_arm.L':(.52,0,-.21),'chest':(.27,.51,-.19),'spine':(.16,.17,0),**wings(1.6,.39,.88)}
        add('attack',[(1,idle(0),{}),(13,wind,{'pelvis':(0,-.07,0)}),(23,strike,{'pelvis':(0,.08,.05)}),(36,idle(1),{}),(47,idle(0),{})])
        add('hit',[(1,idle(0),{}),(7,{**idle(1,.4),'head':(-.31,.09,.18),'chest':(-.27,.08,.16),'upper_arm.L':(.37,0,.22),'upper_arm.R':(.37,0,-.22)}, {'pelvis':(0,-.06,0)}),(22,idle(0),{})])
        add('death',[(1,idle(0),{}),(16,{**idle(2,.41),'head':(-.35,0,.17),'chest':(-.31,0,.19),'thigh.L':(.34,0,.13)}, {'pelvis':(0,-.17,0)}),(36,{**idle(4,.20),'root':(-1.25,0,.12),'upper_arm.L':(.44,0,.56),'upper_arm.R':(.44,0,-.51),'head':(.16,.15,.13)}, {'root':(0,.30,0)}),(60,{**idle(4,.1),'root':(-1.50,0,.13),'head':(.19,.09,.1)}, {'root':(0,.35,0)})])
        if role=='king':
            # Opening a physically articulated articulated wing assembly from
            # near folded to fully spread, followed by an actual power pose.
            def open_pose(r,ph,amp=.25):
                rr=dict(r);rr.update(wings(ph,amp,0));return rr
            def open_frames(frames,amp):
                return [(f,open_pose(r,2*pi*(f-1)/max(1,frames[-1][0]-1),amp),l) for f,r,l in frames]
            add('phase2',[(1,idle(0),{}),(19,{**idle(1),**wings(1,.42,.48),'head':(-.18,0,0)},{}),(37,{**wings(1.6,.75,0),'chest':(-.19,0,0),'head':(-.21,0,0),'upper_arm.L':(.45,0,.48),'upper_arm.R':(.39,0,-.42)}, {'pelvis':(0,.13,0)}),(55,open_pose(idle(0),0,.14),{})])
            add('phase2_idle',open_frames([(f,idle(2*pi*(f-1)/60),{'pelvis':(0,.016*sin(2*pi*(f-1)/60),0)}) for f in [1,16,31,46,61]],.19))
            add('phase2_move',open_frames(move,.58))
            add('phase2_attack',[(1,open_pose(idle(0),0),{}),(13,open_pose(wind,-1,.48),{'pelvis':(0,-.07,0)}),(23,open_pose(strike,1.6,.84),{'pelvis':(0,.08,.05)}),(36,open_pose(idle(1),3,.35),{}),(47,open_pose(idle(0),0),{})])
            add('phase2_hit',[(1,open_pose(idle(0),0),{}),(7,open_pose({**idle(1),'head':(-.31,.09,.18),'chest':(-.27,.08,.16),'upper_arm.L':(.37,0,.22),'upper_arm.R':(.37,0,-.22)},2,.60),{'pelvis':(0,-.06,0)}),(22,open_pose(idle(0),0),{})])

        zero();return pose
def main():
    ids=sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else ['45','47','48','50']
    for n in ids:
        bpy.ops.wm.read_factory_settings(use_empty=True)
        m=Major(cfgs[int(n)]);m.palette();m.build();m.finish()
if __name__=='__main__':main()
