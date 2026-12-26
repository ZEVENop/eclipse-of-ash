#!/usr/bin/env python3
"""Original MIDI-orchestral Eclipse Blade score; offline FluidSynth / GM soundfont.
Reusable original orchestral note-event synthesizer for the short lore cards.
No network, licensed song or video cutscene. Imported by score_lore_cards_v13.py.
Requires libfluidsynth.so.3, GM SF2 (TIMGM default), ffmpeg, numpy, scipy.
"""
from pathlib import Path
import ctypes as C, os, subprocess, wave
import numpy as np
from scipy import signal, ndimage
R=Path(__file__).resolve().parents[1]; MEDIA=R/'cutscenes/media'; AUDIO=R/'art/cinematic_audio'; SR=32000; BEAT=.75
SF=Path(os.environ.get('ECLIPSE_SF2','/usr/share/sounds/sf2/TimGM6mb.sf2'))
F=C.CDLL('libfluidsynth.so.3')
def bind(n,ret,*args):
 fn=getattr(F,n);fn.restype=ret;fn.argtypes=args;return fn
p=C.c_void_p; i=C.c_int; d=C.c_double; s=C.c_char_p
newset=bind('new_fluid_settings',p);setnum=bind('fluid_settings_setnum',i,p,s,d);setint=bind('fluid_settings_setint',i,p,s,i);newsynth=bind('new_fluid_synth',p,p);sfload=bind('fluid_synth_sfload',i,p,s,i);program=bind('fluid_synth_program_select',i,p,i,i,i,i);cc=bind('fluid_synth_cc',i,p,i,i,i);on=bind('fluid_synth_noteon',i,p,i,i,i);off=bind('fluid_synth_noteoff',i,p,i,i);write=bind('fluid_synth_write_float',i,p,i,p,i,i,p,i,i);delete=bind('delete_fluid_synth',None,p);delset=bind('delete_fluid_settings',None,p)
# ch, GM instrument, mix volume, pan, reverb send
INST=[(0,48,75,39,62),(1,49,62,88,60),(2,42,75,52,53),(3,46,82,75,70),(4,73,85,54,72),(5,60,78,70,55),(6,47,87,64,51),(7,52,58,83,73),(8,0,70,35,60),(10,14,75,60,67),(11,43,64,71,45)]
# Root MIDI bass, chord voicing MIDI notes. Two fully original cue arrangements.
CH={'Dm':(38,[57,62,65]),'Bb':(34,[53,58,62]),'F':(41,[57,60,65]),'C':(36,[55,60,64]),'Gm':(43,[55,58,62]),'A':(33,[57,61,64]),'Eb':(39,[55,58,63]),'Fs':(33,[57,60,65])}
NORMAL=['Dm','Bb','F','C','Dm','Gm','Bb','A','Dm','Bb','Gm','A','Dm','Bb','Fs','Dm']
SURV=['Dm','Eb','Dm','A','Gm','Eb','Dm','A','Dm','Bb','Gm','Dm']
# Motif and answers: intentional melodic line, not a static drone. 4 beats/bar.
NM=[[(0,69,.8),(1,74,.8),(2,77,.8),(3,76,.8)],[(0,74,1.6),(2,70,.8),(3,69,.8)],[(0,72,.85),(1,77,.85),(2,79,1.7)],[(0,76,.85),(1,74,.85),(2,72,1.7)],[(0,69,.65),(.75,74,.65),(1.5,77,.65),(2.25,81,.65),(3,79,.85)],[(0,74,.8),(1,79,.8),(2,82,1.7)],[(0,77,.75),(1,74,.75),(2,70,.75),(3,74,.8)],[(0,73,.8),(1,76,.8),(2,81,1.7)],[(0,81,.55),(.75,77,.55),(1.5,74,.75),(2.5,77,1.2)],[(0,82,.8),(1,81,.8),(2,77,1.7)],[(0,79,.8),(1,74,.8),(2,70,1.7)],[(0,73,.8),(1,76,.8),(2,81,1.7)],[(0,74,.85),(1,77,.85),(2,81,1.7)],[(0,82,.85),(1,81,.85),(2,77,1.7)],[(0,76,.85),(1,72,.85),(2,69,1.7)],[(0,74,3.5)]]
SM=[[(0,62,1.3),(2,65,1.25)],[(0,63,1.6),(2.5,58,1.0)],[(0,62,.7),(1.5,65,.65),(3,64,.65)],[(0,61,1.9),(2.5,69,1.0)],[(0,67,1.1),(2,70,1.4)],[(0,67,.8),(1.5,63,.8),(3,58,.75)],[(0,62,.9),(1.25,65,.8),(2.5,64,1.0)],[(0,61,1.0),(1.5,64,.8),(3,69,.75)],[(0,74,.9),(1.25,72,.85),(2.5,69,1.1)],[(0,70,.9),(1.25,65,.75),(2.5,62,1.1)],[(0,67,.8),(1.5,70,.9),(3,65,.7)],[(0,62,3.5)]]
def score(survival):
 chords=SURV if survival else NORMAL; melody=SM if survival else NM; bar_length=4*BEAT;dur=len(chords)*bar_length; events=[]
 def note(ch,bar,beat,n,length,vel):
  a=int(round((bar*bar_length+beat*BEAT)*SR));b=min(int(dur*SR)-1,int(round((bar*bar_length+(beat+length)*BEAT)*SR)))
  if a<b:events.extend([(a,1,ch,n,vel),(b,0,ch,n,0)])
 for bar,cn in enumerate(chords):
  root,chord=CH[cn]; section=bar//(2 if len(chords) in [6,8] else 4)
  # Long strings, low cellos: warm opening, tense middle, resolve.
  for j,n in enumerate(chord):
   note(0,bar,0,n-12 if j==0 else n,3.85,46+section*5 if not survival else 43+section*4)
   if (section>=1 or not survival): note(1,bar,.10,n+12 if j==2 and section==3 else n,3.65,33+section*5)
  note(2,bar,0,root+12,1.75,65 if not survival else 53);note(2,bar,2,root+19,1.7,62 if not survival else 49)
  note(11,bar,0,root,3.8,43 if not survival else 35)
  # Harp and muted piano broken chords; vary rhythm with danger.
  arp=[chord[0],chord[1],chord[2],chord[1],chord[0]+12,chord[2],chord[1],chord[2]]
  for k,n in enumerate(arp):
   if survival and (k%2==1 and section==0):continue
   note(3,bar,k*.5,n,.45,45+section*7+(9 if k%4==0 else 0))
   if survival and k%2==0:note(8,bar,k*.5,n-12,.35,40+section*5)
  # Flute carries recognizable heroic tune; survival melody sparse, optionally tubular bells.
  ch=4 if (not survival or section==2) else 10
  for beat,n,l in melody[bar]:
   note(ch,bar,beat,n,l,68+section*4 if not survival else 54+section*5)
   if not survival and section>=1:note(5,bar,beat,n-12,l,54+section*5)
   if survival and section==1:note(2,bar,beat,n-12,l,47)
  if (not survival and section>=1) or (survival and section==2):
   for n in chord:note(7,bar,.25,n,3.3,36+section*4)
  # Timpani accents mark eclipse, attack and awakening, not constant impacts.
  if section>=1:
   note(6,bar,0,root,.56,66+section*4)
   if not survival or bar%2==0:note(6,bar,2.75,root+7,.45,54+section*4)
  if survival and bar in [0,4,8,11]:note(10,bar,.15,chord[0]+12,2.4,52)
 return dur, sorted(events)
def render(survival):
 dur,events=score(survival);settings=newset();setnum(settings,b'synth.sample-rate',float(SR));setnum(settings,b'synth.gain',.8);setint(settings,b'synth.reverb.active',1);setint(settings,b'synth.chorus.active',0);syn=newsynth(settings);sf=sfload(syn,str(SF).encode(),1);assert sf>=0
 for ch,prog,vol,pan,rev in INST:
  assert program(syn,ch,sf,0,prog)==0;cc(syn,ch,7,vol);cc(syn,ch,10,pan);cc(syn,ch,91,rev)
 samples=np.zeros((int(dur*SR),2),np.float32);pos=0
 for when,state,ch,n,v in events+[(len(samples),0,0,0,0)]:
  count=when-pos
  if count:
   planar=np.empty((2,count),np.float32)
   assert write(syn,count,planar[0].ctypes.data,0,1,planar[1].ctypes.data,0,1)==0
   samples[pos:when]=planar.T;pos=when
  if state:on(syn,ch,n,v)
  else:off(syn,ch,n)
 delete(syn);delset(settings)
 # Keep dialogue band clear, stereo width and a natural fade down at end.
 samples=signal.sosfilt(signal.butter(2,75,btype='highpass',fs=SR,output='sos'),samples,axis=0).astype(np.float32)
 samples=signal.sosfilt(signal.butter(2,8000,btype='lowpass',fs=SR,output='sos'),samples,axis=0).astype(np.float32)
 rms=np.sqrt(np.mean(samples*samples));samples*=.092/max(rms,1e-7)
 fade=np.ones(len(samples),np.float32);fade[:SR//3]=np.linspace(0,1,SR//3);fade[-int(.8*SR):]=np.linspace(1,0,int(.8*SR));samples*=fade[:,None]
 return samples

def wav(path,data):
 with wave.open(str(path),'wb') as w:w.setparams((data.shape[1],2,SR,0,'NONE','not compressed'));w.writeframes((np.clip(data,-.999,.999)*32767).astype('<i2').tobytes())