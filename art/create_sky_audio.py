"""Original source assets, deterministic; no third-party reference copies."""
import numpy as np
from PIL import Image, ImageFilter
import math, wave, os
os.makedirs('assets/sky',exist_ok=True); os.makedirs('assets/sound',exist_ok=True)
rng=np.random.default_rng(520)
w,h=2048,1024
def noise(width,height,octaves):
    out=np.zeros((height,width),np.float32)
    weight=0.
    for i,(x,y) in enumerate(octaves):
        a=rng.random((y,x))*255
        a=np.asarray(Image.fromarray(a.astype('uint8')).resize((width,height),Image.Resampling.BICUBIC)).astype('float32')/255
        z=0.65**i; out+=a*z; weight+=z
    return out/weight
n=noise(w,h,[(8,4),(20,10),(48,24),(96,48),(192,96),(384,192)])
m=noise(w,h,[(5,3),(14,7),(38,19),(75,36),(150,75)])
yy,xx=np.mgrid[0:h,0:w]
latitude=yy/h; longitude=xx/w
band=np.exp(-((latitude-.40-.15*np.sin(longitude*math.tau*2)-.08*np.cos(longitude*math.tau*3))/0.19)**2)
gas=np.clip((n-.36)*3.4,0,1)*band
bright=np.clip((m-.53)*3.8,0,1)*band
detail=np.clip((n*.7+m*.3-.49)*6,0,1)*band
r=9+gas*33+bright*112+detail*9
g=6+gas*17+bright*30+detail*39
b=40+gas*130+bright*102+detail*72
haze=np.exp(-((latitude-.56)/.11)**2)*24
r+=haze*.36; g+=haze*.3; b+=haze
arr=np.clip(np.stack([r,g,b],axis=2),0,255).astype('uint8')
for i in range(6200):
 x=int(rng.integers(0,w));y=int(rng.integers(0,int(h*.75))); star=rng.uniform(110,245)
 arr[y,x]=np.clip(np.maximum(arr[y,x],np.array([star*.82,star*.9,star])),0,255)
 if i%63==0:
  for dx,dy in [(0,1),(0,-1),(1,0),(-1,0)]:
   if 0<=y+dy<h:arr[y+dy,(x+dx)%w]=np.maximum(arr[y+dy,(x+dx)%w],np.array([75,99,160])).astype('uint8')
Image.fromarray(arr).save('assets/sky/cosmos.jpg',quality=93)
# rough terrain with layered stone/soil texture
for name,colors in [('earth',((17,22,28),(91,94,97))),('rock',((29,32,48),(128,123,131)))]:
 n=noise(512,512,[(8,8),(24,24),(48,48),(120,120),(340,340)])
 v=np.clip((n-.2)*1.65,0,1); lo=np.array(colors[0]);hi=np.array(colors[1])
 img=np.clip(lo+(hi-lo)*v[:,:,None]+rng.normal(0,5,(512,512,1)),0,255).astype('uint8')
 Image.fromarray(img).save('assets/sky/'+name+'.jpg',quality=95)
# original synthesized audio, mono 22.05kHz for engine positional use
sr=22050
def save(name,d,signal):
 t=np.arange(int(sr*d))/sr; a=signal(t); a=np.asarray(a); a=np.clip(a,-.96,.96)
 with wave.open('assets/sound/'+name+'.wav','wb') as f:f.setnchannels(1);f.setsampwidth(2);f.setframerate(sr);f.writeframes((a*32767).astype('<i2').tobytes())
def sin(t,f):return np.sin(np.pi*2*f*t)
def noise1(t,seed):
 rr=np.random.default_rng(seed); x=rr.standard_normal(len(t)+20); return np.convolve(x,np.ones(20)/20,mode='valid')[:len(t)]
def strike(t):return (.6*noise1(t,17)+.15*sin(t,115)+.12*sin(t,878))*np.exp(-t*8)
def sound_loop(t):
 return .08*(sin(t,43.65)+sin(t,65.41)+sin(t,87.3))+.026*(sin(t,174.6)+sin(t,261.64))*(.5+.5*sin(t,.21))+.018*noise1(t,41)
save('ambience',20,sound_loop)
save('sword',.65,strike)
save('parry',.85,lambda t:(.24*sin(t,920)+.13*sin(t,1327)+.09*sin(t,1850))*np.exp(-4*t))
save('cannon',1.35,lambda t:(.57*noise1(t,89)+.47*sin(t,65*np.exp(-t*.22)))*np.exp(-4*t))
save('thunder',5,lambda t:(.58*noise1(t,64)+.2*sin(t,37)+.1*sin(t,51))*np.exp(-t*.55)*(1-.5*np.exp(-t*5)))
save('bell',3,lambda t:(.25*sin(t,220)+.12*sin(t,560)+.07*sin(t,795))*np.exp(-t*1.4))
save('coin',.6,lambda t:(.24*sin(t,830)+.13*sin(t,1245))*np.exp(-t*7))
save('wind',5,lambda t:noise1(t,151)*.11*(.6+.4*sin(t,.6)))
save('heartbeat',.75,lambda t:.36*sin(t,57)*(np.exp(-t*17)+np.exp(-np.maximum(0,t-.24)*20)*(t>.24)))

save('spell',1.1,lambda t:(.19*sin(t,520+220*t)+.08*sin(t,780)+.13*noise1(t,79))*np.exp(-t*2.8))
save('crackle',2.5,lambda t:noise1(t,33)*(.12+.15*np.maximum(0,sin(t,7)))+noise1(t,10)*np.maximum(0,sin(t,2.2))*.12)

# Distinct close player foot/hoof sounds: broadband heel/crunch and hard clop.
# Generated with fixed seeds and smooth envelopes, no borrowed recordings.
def movement_noise(t, seed):
    r=np.random.default_rng(seed)
    white=r.standard_normal(len(t)+12)
    smooth=np.convolve(white,np.ones(12)/12,mode='valid')[:len(t)]
    return white[:len(t)]*.28+smooth*.72

def footstep(t):
    contact=(1-np.exp(-t*250))*np.exp(-t*27)
    scuff=(1-np.exp(-t*68))*np.exp(-t*18)
    toe=np.maximum(0,t-.065)
    toe_env=(1-np.exp(-toe*225))*np.exp(-toe*40)*(t>.065)
    return (.46*sin(t,112)+.18*sin(t,212))*contact + .45*movement_noise(t,722)*scuff + .27*movement_noise(t,723)*toe_env

def hoofstep(t):
    contact=(1-np.exp(-t*630))*np.exp(-t*36)
    clack=(1-np.exp(-t*1000))*np.exp(-t*75)
    after=np.maximum(0,t-.044)
    after_env=(1-np.exp(-after*520))*np.exp(-after*45)*(t>.044)
    return (.57*sin(t,137)+.23*sin(t,288))*contact + (.30*sin(t,557)+.18*sin(t,886)+.42*movement_noise(t,821))*clack + (.24*sin(after,192)+.25*movement_noise(t,822))*after_env

def movement_sample(signal):
    def normalized(t):
        y=signal(t)
        return y*.86/max(0.001,np.max(np.abs(y)))
    return normalized

save('footstep',.24,movement_sample(footstep))
save('hoof',.26,movement_sample(hoofstep))
