"""Preserve original game footstep recordings/length, soften brittle upper
scratch and retain the existing contact. No external sound or music."""
from pathlib import Path
import sys,wave,numpy as np
from scipy.signal import butter,sosfiltfilt
root=Path(sys.argv[1])/'assets/sound'
for name in ('footstep','footstep2','footstep3'):
 p=root/(name+'.wav')
 with wave.open(str(p)) as w:
  config=w.getparams();a=np.frombuffer(w.readframes(w.getnframes()),dtype='<i2').reshape(-1,config.nchannels).astype(np.float64)/32768
 assert config.sampwidth==2
 rate=config.framerate
 low=sosfiltfilt(butter(2,2450,btype='lowpass',fs=rate,output='sos'),a,axis=0)
 thud=sosfiltfilt(butter(2,[150,950],btype='bandpass',fs=rate,output='sos'),a,axis=0)
 x=.40*a+.60*low+.12*thud
 # Keep a little stone crunch; same peak envelope, no quantization clipping.
 x*=np.max(abs(a))/max(np.max(abs(x)),1e-7)
 b=np.rint(np.clip(x,-.999969,.999969)*32767).astype('<i2')
 with wave.open(str(p),'wb') as w:w.setparams(config);w.writeframes(b.tobytes())
 def metrics(sig):
  q=sig[:,0];spec=abs(np.fft.rfft(q*np.hanning(len(q))))**2;f=np.fft.rfftfreq(len(q),1/rate)
  return float(sum(spec*f)/sum(spec)),float(sum(spec[f>2500])/sum(spec))*100,float(20*np.log10(np.sqrt(np.mean(sig**2))+1e-12))
 print(name,config.nframes,config.framerate,'centroid/high%/rms',metrics(a),'->',metrics(b.astype(float)/32768))
