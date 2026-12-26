"""Original deterministic, non-tonal boot/earth Foley. No metal samples."""
import math, random, struct, wave
from pathlib import Path
SR=22050
OUT=Path(__file__).resolve().parents[1]/"assets"/"sound"
def contact(seed):
    rnd=random.Random(seed)
    length=int(SR*.245)
    low=mid=grit=0.0
    result=[]
    heel_shift=rnd.uniform(.006,.017)
    toe_shift=rnd.uniform(.071,.093)
    for i in range(length):
        t=i/SR
        noise=rnd.uniform(-1,1)
        low=.955*low+.045*noise
        mid=.76*mid+.24*noise
        grit=.27*grit+.73*noise
        heel=max(0,t-heel_shift)
        toe=max(0,t-toe_shift)
        hit=(1-math.exp(-heel*135))*math.exp(-heel*37) if t>heel_shift else 0
        brush=(1-math.exp(-heel*48))*math.exp(-heel*23) if t>heel_shift else 0
        roll=(1-math.exp(-toe*95))*math.exp(-toe*37) if t>toe_shift else 0
        # Muted leather heel impact and a short gritty sole/toe release.
        # No sinusoidal ringing or metal-on-metal transient.
        result.append(4.1*low*hit+1.35*(mid-low)*brush+.39*(grit-mid)*roll)
    peak=max(abs(x) for x in result) or 1
    return [int(max(-1,min(1,x*.64/peak))*32767) for x in result]
for i in range(3):
    name="footstep" if i==0 else f"footstep{i+1}"
    with wave.open(str(OUT/(name+".wav")),"wb") as wav:
        wav.setparams((1,2,SR,0,"NONE","not compressed"))
        data=contact(718+i*117)
        wav.writeframes(struct.pack("<"+"h"*len(data),*data))
