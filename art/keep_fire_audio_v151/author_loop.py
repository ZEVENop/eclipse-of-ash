"""Original castle torch Foley ambience, using only existing authored crackle.
Two differently ordered sections crossfade without a click. No music or
external audio."""
from pathlib import Path
import wave,json,numpy as np
r=Path(__file__).resolve().parents[2]
with wave.open(str(r/'assets/sound/crackle.wav'),'rb') as f:
 assert f.getnchannels()==1 and f.getsampwidth()==2
 rate=f.getframerate();x=np.frombuffer(f.readframes(f.getnframes()),'<i2').astype(float)/32768.
n=round(rate*.20)
a=x.copy();b=np.roll(x,round(rate*.91))*.93
# Overlap two natural segments, then close the loop by overlapping the final
# tail with the beginning. Fade weights sum one, no gain spike.
fade=np.linspace(0.,1.,n)
y=np.concatenate([a[:-n],a[-n:]*(1.-fade)+b[:n]*fade,b[n:]])
seam=y[-n:]*(1.-fade)+y[:n]*fade
y=np.concatenate([seam,y[n:-n]])
# The cyclic join is at the original near-neighbour boundary; no hard cut.
y-=np.mean(y)
y*=min(1.,.30/max(abs(y)))
pcm=np.int16(np.clip(y,-1.,1.)*32767)
path=r/'assets/sound/keep_fire_loop_v151.wav'
with wave.open(str(path),'wb') as w:w.setnchannels(1);w.setsampwidth(2);w.setframerate(rate);w.writeframes(pcm.astype('<i2').tobytes())
print(json.dumps({'duration_seconds':len(y)/rate,'pcm_frames':len(y),'rate':rate,'rms':float(np.sqrt(np.mean(y*y))),'peak':float(max(abs(y))),'cyclic_boundary_delta':float(abs(y[0]-y[-1]))},indent=2))
