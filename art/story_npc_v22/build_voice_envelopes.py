"""Analyze the original user-approved story voice cues and exact recollection edits at 50 Hz.
Exports a compact speech-energy track for the NPC jaw blend shape.
Audio files remain byte-for-byte unchanged. No music/font/model download.
"""
from pathlib import Path
import numpy as np, subprocess
ROOT=Path(__file__).resolve().parent.parent.parent
files=sorted((ROOT/'assets/sound/story').glob('*.ogg'))
assert {p.stem for p in files}=={"04_king","09_soldier","10_mara","17_brann","19_brann","ivo_recalled_homecoming","mara_recalled_homecoming","king_recalled_bargain"}
lines=['extends RefCounted','## Derived from existing original dialogue audio; 20 ms speech envelopes.','const RATE:float=50.0','const CUES:Dictionary={']
for p in files:
    raw=subprocess.check_output(['ffmpeg','-v','error','-i',str(p),'-f','f32le','-ac','1','-ar','16000','-'])
    x=np.frombuffer(raw,np.float32);rms=np.array([np.sqrt(np.mean(x[i:i+320]**2)) for i in range(0,len(x),320)])
    # Preserve silence and quiet breaths, normalize high-energy voiced
    # syllables to the authored range, then soften frame-to-frame chatter.
    scale=max(.04,np.percentile(rms,95))
    e=np.clip((rms-.004)/(scale-.004),0,1)**.78
    e=np.convolve(np.pad(e,(1,1),mode='constant'),[.20,.60,.20],mode='valid')
    e=np.clip(e,0,1);e[0]=0;e[-1]=0
    q=np.round(e*255).astype(int)
    lines.append(' "%s": [%s],'%(p.stem,','.join(map(str,q))))
lines+=['}','static func sample(cue:String,time:float)->float:',' if not CUES.has(cue) or time<0.0:return 0.0',' var data:Array=CUES[cue]',' var at:float=time*RATE',' var i:int=int(floor(at))',' if i<0 or i>=data.size()-1:return 0.0',' return lerpf(float(data[i]),float(data[i+1]),at-float(i))/255.0','']
(ROOT/'audio/story_voice_envelopes.gd').write_text('\n'.join(lines))
