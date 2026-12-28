"""Original grounded double-sole landing Foley from the game's existing original,
authored stone and earth steps. No external samples or music."""
from pathlib import Path
import json,wave
import numpy as np
from scipy.signal import butter,sosfiltfilt
root=Path(__file__).resolve().parents[2]
out=root/'assets/sound/ground_contacts'
def read(path):
 with wave.open(str(path),'rb') as f:
  assert f.getnchannels()==1 and f.getsampwidth()==2
  return f.getframerate(),np.frombuffer(f.readframes(f.getnframes()),'<i2').astype(float)/32768.
def filtered(x,cut,rate,kind='lowpass'):
 return sosfiltfilt(butter(3,cut,btype=kind,fs=rate,output='sos'),x)
metrics={}
for surface in ['stone','earth']:
 rate,x=read(out/f'sole_{surface}1.wav');other,y=read(out/f'sole_{surface}2.wav');assert rate==other==22050
 n=round(.34*rate);t=np.arange(n)/rate;s=np.zeros(n)
 # The forefoot follows the leading boot by a few dozen milliseconds,
 # while the low body component stays derived from the same real sole waveform.
 s[:len(x)]+=.82*x
 delayed=round(rate*.026);s[delayed:delayed+len(y)]+=.54*y
 low=filtered(s,480 if surface=='stone' else 360,rate)
 s=.83*s+.48*low
 if surface=='earth':s=filtered(s,2150,rate)
 s*=np.minimum(np.clip(t/.004,0.,1.),np.clip((t[-1]-t)/.034,0.,1.))
 s*=min(.112/max(np.sqrt(np.mean(s*s)),1e-8),.78/max(abs(s)))
 a=np.int16(np.clip(s,-1,1)*32767)
 path=out/f'landing_{surface}.wav'
 with wave.open(str(path),'wb') as f:f.setnchannels(1);f.setsampwidth(2);f.setframerate(rate);f.writeframes(a.astype('<i2').tobytes())
 high=filtered(s,1850,rate,'highpass')
 metrics[path.name]={'duration_seconds':len(s)/rate,'peak':float(max(abs(s))),'rms':float(np.sqrt(np.mean(s*s))),'high_energy_ratio':float(np.sum(high*high)/np.sum(s*s))}
print(json.dumps(metrics,indent=2))
