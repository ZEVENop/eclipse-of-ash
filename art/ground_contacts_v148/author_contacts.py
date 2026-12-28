"""Original dry boot Foley variants derived only from the project's three
existing authored non-metal footsteps. No copied audio or music. Each has
same length/rate, bounded loudness, quiet attack, finite release. Stone
has dry rubber/leather/grit transient; loose ground has subdued soft sole
thump and a short non-tonal granular leaf/soil texture."""
from pathlib import Path
import wave,json
import numpy as np
from scipy.signal import butter,sosfiltfilt
root=Path(__file__).resolve().parents[2];src=root/'assets/sound';out=src/'ground_contacts';out.mkdir(exist_ok=True)
def write(path,signal,rate):
 a=np.int16(np.clip(signal,-1,1)*32767)
 with wave.open(str(path),'wb') as w:w.setnchannels(1);w.setsampwidth(2);w.setframerate(rate);w.writeframes(a.astype('<i2').tobytes())
def filt(a,cut,kind,rate):
 return sosfiltfilt(butter(3,cut,btype=kind,fs=rate,output='sos'),a)
metrics={}
for i,name in enumerate(['footstep','footstep2','footstep3'],1):
 with wave.open(str(src/(name+'.wav')),'rb') as w:
  rate=w.getframerate();x=np.frombuffer(w.readframes(w.getnframes()),'<i2').astype(float)/32768
 t=np.arange(len(x))/rate;rng=np.random.default_rng(14800+i);noise=rng.normal(size=len(x))
 # Stone is a crisp, dry sole contact; the slightly staggered grit envelope
 # is broadband noise rather than a metallic or musical resonator.
 transient=np.exp(-((t-.020)/.016)**2)+.29*np.exp(-((t-.066)/.020)**2)
 grit=filt(noise,[1650,4700],'bandpass',rate)*transient*.031
 stone=.78*x+.36*filt(x,1650,'highpass',rate)+grit
 # Earth/grass is padded. Granular soft movement fades quickly under the
 # original sole thump rather than dominating it.
 rustle=filt(noise,[680,3100],'bandpass',rate)
 env=np.exp(-((t-.040)/.025)**2)*.65+np.exp(-((t-.096)/.039)**2)*.40
 earth=.89*filt(x,1850,'lowpass',rate)+.16*x+rustle*env*.035
 for tag,s in [('stone',stone),('earth',earth)]:
  # Avoid audible hard cuts, keep existing step duration.
  fade=np.minimum(np.clip(t/.004,0.,1.),np.clip((t[-1]-t)/.025,0.,1.))
  s=s*fade
  rms=np.sqrt(np.mean(s*s));target=np.sqrt(np.mean(x*x))*(.98 if tag=='stone' else .90)
  s*=min(target/max(rms,1e-8),.66/max(np.max(abs(s)),1e-8))
  path=out/f'sole_{tag}{i}.wav';write(path,s,rate)
  high=filt(s,1850,'highpass',rate)
  metrics[path.name]={'duration':len(s)/rate,'peak':float(np.max(abs(s))),'rms':float(np.sqrt(np.mean(s*s))),'high_energy_ratio':float(np.sum(high*high)/np.sum(s*s))}
print(json.dumps(metrics,indent=2))
