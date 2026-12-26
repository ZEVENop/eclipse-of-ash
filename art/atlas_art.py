"""Original authored atlas assets. Grayscale raised topography from the
game's height field, not from a reference image. Decorative relief is intentionally
exaggerated for a 1990s-style player map; coordinates and roads are live data.
Usage: python art/atlas_art.py [directory containing heights_realm.csv / heights_heart.csv]
"""
from pathlib import Path
import sys
import math
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
ROOT=Path(__file__).resolve().parents[1]
OUT=ROOT/'assets/maps'
OUT.mkdir(exist_ok=True)
N=896
rng=np.random.default_rng(4971)
def noise(w,h=None):
    h=h or w
    a=rng.random((h,w)).astype('float32')
    return np.asarray(Image.fromarray(a).resize((N,N),Image.Resampling.BICUBIC))
def actual_terrain(e,region):
    n=Path(sys.argv[1])/f'heights_{region}.csv' if len(sys.argv)>1 else Path('__missing')
    if n.exists():
        return np.asarray(Image.fromarray(np.loadtxt(n,delimiter=',',dtype='float32')).resize((N,N),Image.Resampling.BICUBIC))
    x,z=np.meshgrid(np.linspace(-e,e,N),np.linspace(-e,e,N))
    if region=='realm':
        # Match the authored expanse terrain function before road/pad grading.
        rolling=12+23*np.sin(x*.00155+z*.00112)+19*np.cos(z*.00183-x*.00109)+8.8*np.sin(x*.0041+z*.0034)+6*np.cos(z*.0062-x*.0035)
        mask=np.clip((.5+.5*np.sin(x*.00089-z*.00109)-.28)/.6,0,1)
        mask=mask**2*(3-2*mask)
        mountains=mask*(8+(1-np.abs(np.sin(x*.0028+z*.0036)))**2*67+9*np.sin(x*.011-z*.008))
        channel=1220+270*np.sin(x*.0018)+85*np.sin(x*.0054)
        return rolling+mountains-7.5*np.exp(-((z-channel)/55)**2)
    h=3.6+3.7*np.sin(x*.014+z*.013)+2.9*np.cos(z*.018-x*.011)+1.55*np.sin(x*.038+z*.027)
    h-=1.8*np.exp(-((x-147-25*np.sin(z*.011))/10.5)**2)
    return h
def terrain(region,e):
    h=actual_terrain(e,region)
    n1=noise(12); n2=noise(39); n3=noise(121); n4=noise(372)
    p=(np.percentile(h,3),np.percentile(h,96))
    norm=np.clip((h-p[0])/(p[1]-p[0]),0,1)
    # Stylized engraved bedrock adds ridges to the measured elevation.
    weathering=(n2-.5)*1.5+(n3-.5)*.5+(n4-.5)*.14
    ground=norm*9.5+weathering
    dy,dx=np.gradient(ground)
    light=(.8*dx+.73*dy+.027)/np.sqrt(dx*dx+dy*dy+.04*.04)
    light=np.clip(light*.5+.4,0,1)
    shadows=np.clip((light-.3),0,1)
    contour=np.abs(np.sin((norm*18.5+weathering*.25)*math.pi))
    gray=np.clip(15+norm*32+shadows**1.2*(37+norm*45)+(n3-.5)*11-(1-contour)**8*10,6,148)
    # Warm graphite land, light dusting of silver mountain peaks.
    haze=np.clip((norm-.71)*2.7,0,1)*(light*.55+.35)
    gray+=haze*20
    arr=np.stack((gray*.97+2,gray*.98+1,gray*1.04+2),axis=2).astype('uint8')
    im=Image.fromarray(arr,'RGB')
    d=ImageDraw.Draw(im)
    # Relief-drawn pines and rocky ridge engravings, located on the measured hills.
    forest=0.62*n1+0.38*n2
    def pine(px,py,s):
        g=int(rng.integers(43,87)); b=(g+3,g+6,g+7)
        d.ellipse((px-s*.9,py+s*1.1,px+s*1.3,py+s*1.65),fill=(8,8,11))
        d.line((px,py-s*1.9,px,py+s*1.4),fill=(22,23,25),width=max(1,int(s*.18)))
        for yy,w in [(-.7,.53),(0,.76),(.6,.93)]:
            top=(px,py+s*(yy-1.05)); l=(px-s*w,py+s*yy); r=(px+s*w,py+s*yy)
            d.polygon((top,l,r),fill=(13,15,17))
            d.polygon((top,l,(px,py+s*yy)),fill=b)
            d.line((top,l),fill=(g+16,g+18,g+20),width=1)
    for _ in range(5600 if region=='realm' else 2200):
        x=int(rng.integers(6,N-6));y=int(rng.integers(8,N-8))
        if forest[y,x]<.50 or norm[y,x]>.82 or light[y,x]<.25:continue
        if region=='heart' and abs(x-N//2)<35 and y<.75*N:continue
        pine(x,y,float(rng.uniform(1.5,4.1)))
    # Sculpted, perspective-like relief mountains at actual elevation maxima.
    for _ in range(4200):
        x=int(rng.integers(8,N-8)); y=int(rng.integers(10,N-7))
        if norm[y,x]<.72 or light[y,x]<.62 or rng.random()<.56:continue
        s=float(rng.uniform(2.7,7.2));base=py=y; top=(x-rng.uniform(-.4,.8)*s,y-s*1.4);west=(x-s,y);east=(x+s*.80,y+.1*s);front=(x+.22*s,y+.45*s)
        d.polygon((west,top,east,front),fill=(20,20,23))
        d.polygon((west,top,front),fill=(101,102,106))
        d.line((top,west),fill=(143,144,151),width=1)
        d.line((top,front),fill=(75,79,83),width=1)
    if region=='realm':
        # The blood-red engraving around the outside of the explored realm is
        # decorative. All relief stays visible: we do not invent ocean/water
        # where the actual game has traversable terrain.
        yy,xx=np.mgrid[-1:1:complex(N),-1:1:complex(N)]
        distance=np.maximum(abs(xx),abs(yy))
        edge=.72+(n1-.5)*.13+(n2-.5)*.07
        rim=np.clip((distance-edge)/.25,0,1)
        rim=rim**1.6
        current=np.asarray(im).astype('float32')
        warmlight=np.stack((60+(n2*.6+n3*.4)*69,7+n3*9,11+n3*13),axis=2)
        current=current*(1-rim[:,:,None]*.62)+warmlight*rim[:,:,None]*.62
        # Ember-stained coastward contour, not a new collision boundary.
        im=Image.fromarray(np.clip(current,0,255).astype('uint8'),'RGB')
    im.save(OUT/f'{region}_relief.jpg',quality=87,optimize=True,progressive=False)
def fire_frame():
    a=noise(11);b=noise(46);c=noise(284)
    val=np.clip(.55*a+.30*b+.15*c,0,1)
    y,x=np.mgrid[0:N,0:N]
    vign=(1-np.minimum(1,np.sqrt((x-N/2)**2+(y-N/2)**2)/(N*.70)))*.38
    r=np.clip(23+val*111+vign*30,0,255)
    g=np.clip(2+val*12+vign*8,0,255)
    blue=np.clip(4+val*14,0,255)
    Image.fromarray(np.stack((r,g,blue),axis=2).astype('uint8')).save(OUT/'red_sea.jpg',quality=86,optimize=True)
# High-contrast, hand-engraved miniature map glyphs in dark stone and luminous accents.
# Original linework rather than emoji/text symbols.
W=160
def icon(kind):
    im=Image.new('RGBA',(W,W))
    shadow=Image.new('RGBA',(W,W))
    d=ImageDraw.Draw(shadow)
    d.ellipse((17,112,147,151),fill=(0,0,0,170))
    im.alpha_composite(shadow.filter(ImageFilter.GaussianBlur(7)))
    d=ImageDraw.Draw(im)
    K=(9,8,13,255);S=(61,60,68,255);L=(139,136,145,255);H=(213,203,184,255);G=(237,174,75,255)
    def poly(points,fill,outline=K,width=2):
        d.polygon(points,fill=fill)
        if outline:d.line(list(points)+[points[0]],fill=outline,width=width,joint='curve')
    def line(points,fill,width=2):
        d.line(points,fill=fill,width=width,joint='curve')
    def tower(x,y,w,h,roof=True):
        # x,y left/bottom. Perspective shaded side.
        poly([(x,y),(x,y-h),(x+w,y-h),(x+w,y),(x+w*.55,y+5)],S)
        poly([(x,y-h),(x+w*.28,y-h),(x+w*.28,y+3),(x,y)],L)
        for i in range(3):
            yy=y-h+12+i*(h-16)/3
            line([(x+1,yy),(x+w-1,yy+1)],K,2)
        if roof:
            poly([(x-6,y-h+4),(x+w*.46,y-h-28),(x+w+6,y-h+4)],S)
            poly([(x-6,y-h+4),(x+w*.46,y-h-28),(x+w*.37,y-h+4)],L)
            line([(x+w*.46,y-h-28),(x+w*.46,y-h-35)],H,2)
        else:
            poly([(x-4,y-h+3),(x-4,y-h-7),(x+4,y-h-7),(x+4,y-h-1),(x+w*.5,y-h-1),(x+w*.5,y-h-7),(x+w-5,y-h-7),(x+w-5,y-h-1),(x+w+4,y-h-1),(x+w+4,y-h+3)],L)
        xx=x+w*.47
        d.rounded_rectangle((xx-2,y-h*.62,xx+3,y-h*.40),radius=2,fill=K)
        d.line((xx,y-h*.59,xx,y-h*.45),fill=G,width=2)
        line([(x+3,y-h+7),(x+3,y-7)],H,1)
    def house(x,y,w,h):
        poly([(x,y),(x,y-h),(x+w,y-h),(x+w+8,y-h+6),(x+w+8,y-6),(x+w,y+4)],S)
        poly([(x,y),(x,y-h),(x+w*.24,y-h),(x+w*.24,y+3)],L)
        poly([(x-5,y-h+1),(x+w*.5,y-h-22),(x+w+13,y-h+6),(x+w+8,y-h+12),(x+w,y-h+4),(x-5,y-h+1)],S)
        poly([(x-5,y-h+1),(x+w*.5,y-h-22),(x+w*.43,y-h+4)],L)
        line([(x+w*.5,y-h-22),(x+w+13,y-h+6)],H,2)
        d.rectangle((x+w*.4,y-h*.60,x+w*.66,y-h*.36),fill=G,outline=K,width=2)
        line([(x+4,y-h*.14),(x+w,y-h*.06)],K,2)
    if kind in ('city','royal','castle','village'):
        poly([(20,121),(72,92),(140,117),(110,140),(50,142)],(49,48,53,255))
        if kind=='village':
            house(22,103,32,31);house(67,93,36,37);house(54,133,41,37);house(105,118,25,34)
        elif kind=='city':
            tower(25,110,26,63,False);tower(105,110,28,65,False);house(59,97,26,41);house(73,125,29,35)
            poly([(16,126),(16,101),(55,101),(55,126),(103,126),(103,101),(142,101),(142,126),(82,145)],S)
            d.rounded_rectangle((60,111,100,142),radius=18,fill=K)
            line([(20,103),(53,103)],H,2);line([(103,103),(139,103)],H,2)
        else:
            tower(24,116,32,72);tower(103,116,32,72)
            tower(55,109,28,72);tower(76,101,27,85)
            tower(51,133,61,59,False)
            d.rounded_rectangle((66,96,98,137),radius=16,fill=K)
            line([(68,134),(68,112),(82,97),(96,112),(96,134)],H,3)
            for i in range(4):
                y=114+i*5
                line([(73,y),(91,y)],G if kind=='royal' else L,1)
            if kind=='royal':
                poly([(45,36),(51,20),(62,30),(73,11),(85,31),(100,18),(109,36)],G)
                line([(45,36),(109,36)],H,4)
            else:
                d.ellipse((75,80,90,95),fill=(95,22,26,255),outline=H,width=2)
    elif kind in ('dragon','frost'):
        accent=(226,105,63,255) if kind=='dragon' else (101,203,255,255)
        # Lair crag with a carved-out mouth, winged heraldic dragon in front.
        poly([(10,128),(25,87),(36,75),(42,53),(59,80),(83,48),(106,84),(121,79),(151,126),(113,142),(46,144)],S)
        poly([(10,128),(36,75),(42,53),(56,86),(36,114)],L)
        poly([(59,80),(83,48),(97,83),(67,107)],L)
        d.rounded_rectangle((54,88,109,144),radius=24,fill=K,outline=L,width=3)
        # serpentine body, overlapped scale contours
        pts=[(64,111),(83,96),(87,82),(78,65),(90,45),(110,40),(121,47)]
        line(pts,K,24);line(pts,L,18);line([(61,110),(81,94),(85,81),(76,65),(88,45),(109,39)],H,4)
        poly([(86,71),(59,39),(14,20),(27,55),(22,73),(42,68),(51,88),(67,77),(67,97)],S)
        line([(14,20),(59,39),(86,71),(42,68),(27,55)],H,3)
        poly([(87,73),(110,49),(143,19),(132,57),(141,76),(120,71),(113,87),(99,81),(92,96)],S)
        line([(143,19),(110,49),(87,73),(120,71),(132,57)],H,3)
        poly([(91,48),(92,37),(99,22),(103,38),(118,32),(134,43),(126,53),(103,53)],L)
        poly([(118,43),(134,43),(133,51),(121,53)],K)
        line([(106,42),(113,42)],accent,4)
        for px in [125,128,131]:
            poly([(px,48),(px+2,48),(px+1,53)],H,None)
        line([(61,109),(49,119),(32,116),(23,104)],L,10)
        line([(49,117),(34,114),(23,104)],H,3)
        for q in [(78,78),(80,88),(71,101)]:
            line([(q[0]-5,q[1]),(q[0]+8,q[1]+2)],K,2)
    elif kind=='boss':
        # Skull and curling horns, map emblem suitable for dark lairs.
        poly([(38,65),(24,41),(15,20),(45,34),(60,52),(100,52),(116,34),(145,19),(137,45),(123,66)],S)
        line([(15,20),(45,34),(60,52)],H,4);line([(145,19),(116,34),(100,52)],H,4)
        poly([(29,68),(51,35),(82,29),(111,39),(132,71),(124,108),(102,124),(96,141),(64,141),(58,124),(36,107)],L)
        poly([(47,51),(77,43),(76,141),(64,141),(58,124),(36,107),(29,68)],(175,175,179,255))
        poly([(45,72),(72,76),(67,97),(43,96),(35,84)],K)
        poly([(88,76),(115,72),(125,84),(116,96),(93,97)],K)
        for x in (53,106):
            d.ellipse((x-5,82,x+5,91),fill=(244,52,55,255))
        poly([(80,92),(70,109),(80,105),(90,109)],K)
        d.rounded_rectangle((61,118,99,139),radius=5,fill=K)
        for x in range(65,99,8):
            d.rectangle((x,119,x+5,131),fill=H)
        line([(63,45),(56,64),(68,69)],K,3)
    elif kind=='monster':
        poly([(48,132),(39,83),(52,52),(58,21),(72,41),(88,41),(104,20),(112,55),(122,86),(109,132)],S)
        poly([(48,132),(39,83),(52,52),(58,21),(72,41),(74,122)],L)
        poly([(51,77),(70,81),(65,90),(50,85)],K)
        poly([(90,81),(109,77),(110,85),(95,90)],K)
        line([(54,83),(64,85)],(225,122,57,255),4)
        line([(95,85),(105,83)],(225,122,57,255),4)
        poly([(61,105),(99,105),(93,123),(67,123)],K)
        for i in range(67,95,7):poly([(i,106),(i+4,106),(i+2,115)],H,None)
    elif kind=='camp':
        poly([(25,118),(75,37),(133,118),(88,136)],S)
        poly([(25,118),(75,37),(69,120)],L)
        poly([(75,37),(88,136),(69,120)],K)
        line([(75,37),(88,136)],H,3)
        poly([(115,129),(108,110),(120,90),(125,109),(136,98),(137,120)],(226,104,58,255))
    else:
        poly([(54,132),(54,68),(81,18),(107,68),(107,132)],S)
        poly([(54,68),(81,18),(74,132),(54,132)],L)
        d.ellipse((69,70,92,92),fill=G,outline=K,width=3)
    im.resize((96,96),Image.Resampling.LANCZOS).save(OUT/f'{kind}.png')
terrain('realm',4800);terrain('heart',400);fire_frame()
for k in ('city','royal','castle','village','dragon','frost','boss','monster','camp','shrine'):icon(k)
