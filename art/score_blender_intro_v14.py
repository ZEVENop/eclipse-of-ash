#!/usr/bin/env python3
"""30.0s revised Blender animation pilot (one normal Eclipse Blade story only).
Three short offline Kokoro neural English male lines; original orchestral score.
Requires local kokoro-onnx+ONNXRuntime, model-files-v1.1 and FluidSynth GM SF2.
This is a review audio stem: do not wire final APK until the owner approves film.
"""
import os,sys,wave,subprocess,tempfile
from pathlib import Path
import numpy as np
from scipy import ndimage
import onnxruntime as ort
from kokoro_onnx import Kokoro
import score_cinematic_v13 as score
from score_lore_cards_v13 import FloatSpeedSession,wav
SR=32000;D=30;R=Path(__file__).resolve().parents[1];OUT=R/'art/intro_pilot_v14';OUT.mkdir(parents=True,exist_ok=True)
# 12 bars at 96 BPM; dark brass/choral motif, rising battle pressure, final resolve.
score.BEAT=.625;score.NORMAL=['Dm','Eb','Dm','A','Gm','Eb','Dm','A','Dm','Bb','A','Dm'];score.NM=[[(0,57,1.8),(2,62,1.65)],[(0,63,2.8)],[(0,57,.9),(1,62,1.0),(2,65,1.7)],[(0,61,.85),(1,64,.85),(2,69,1.6)],[(0,67,.75),(1,70,.7),(2,74,.7),(3,70,.7)],[(0,63,.9),(1,67,.9),(2,70,1.6)],[(0,62,.8),(1,65,.7),(2,69,.8),(3,74,.7)],[(0,61,2.3),(2.5,69,1.1)],[(0,62,.7),(1,65,.7),(2,69,1.5)],[(0,70,.8),(1,74,.8),(2,77,1.5)],[(0,73,.8),(1,76,.8),(2,81,1.5)],[(0,74,3.4)]]
score.INST=[(ch,60 if ch==4 else 52 if ch==5 else prog,vol,pan,rev) for ch,prog,vol,pan,rev in score.INST]
opt=ort.SessionOptions();opt.intra_op_num_threads=2;opt.inter_op_num_threads=1
M=Path(os.environ.get('KOKORO_MODEL_DIR','tts-model'))
k=Kokoro.from_session(FloatSpeedSession(ort.InferenceSession(str(M/'kokoro-v1.0.onnx'),sess_options=opt,providers=['CPUExecutionProvider'])),str(M/'voices-v1.0.bin'))
voice=.72*k.get_voice_style('am_fenrir')+.28*k.get_voice_style('am_michael')
spoken=np.zeros(D*SR,np.float32);fx=np.zeros(D*SR,np.float32)
lines=[(.55,3.8,'The moon turned to blood.',.87),(9.15,15.4,'The legions of the abyss marched upon the kingdom.',.89),(21.2,25.6,'One blade would defy the night.',.88)]
for idx,(a,b,text,speed) in enumerate(lines):
 x,sr=k.create(text,voice=voice,speed=speed,lang='en-us');newrate=round(sr*.95);tempo=max(.99,len(x)/newrate/(b-a)*1.01)
 if tempo>1.16:raise RuntimeError('shorten line '+text)
 with tempfile.TemporaryDirectory() as d:
  p=Path(d)/'voice.wav';q=Path(d)/'proc.wav'
  with wave.open(str(p),'wb') as w:w.setparams((1,2,sr,0,'NONE','not compressed'));w.writeframes((np.clip(x,-.999,.999)*32767).astype('<i2').tobytes())
  subprocess.run(['ffmpeg','-v','error','-y','-i',str(p),'-af',f'asetrate={newrate},aresample={SR},atempo={tempo:.4f},highpass=f=72,lowpass=f=10500,bass=g=2:f=145:w=0.6,acompressor=threshold=0.21:ratio=2.0:attack=9:release=115','-ar',str(SR),'-ac','1',str(q)],check=True)
  with wave.open(str(q),'rb') as w:y=np.frombuffer(w.readframes(w.getnframes()),dtype='<i2').astype(np.float32)/32768
 assert len(y)<=(b-a)*SR,(text,len(y)/SR,b-a)
 y*=.72/max(float(np.max(np.abs(y))),1e-6);edge=min(350,len(y)//2);y[:edge]*=np.linspace(0,1,edge);y[-edge:]*=np.linspace(1,0,edge);off=round(a*SR);spoken[off:off+len(y)]+=y
 for delay,amp in [(0.037,.10),(.078,.05),(.126,.026)]:
  st=off+round(delay*SR);n=min(len(y),len(spoken)-st);spoken[st:st+n]+=y[:n]*amp
 print(idx+1,'voice seconds',len(y)/SR,'slot',b-a,'tempo',tempo,'line',text,flush=True)
# Original ambience and Foley, aligned to six rendered shots (4/5/7/5/5/4 sec).
for start,name,amp in [(0,'wind',.095),(3.7,'thunder',.17),(4.45,'wind',.10),(8.86,'thunder',.16),(9.2,'sword',.15),(10.2,'parry',.10),(11.25,'sword',.13),(12.8,'cannon',.105),(14.1,'parry',.11),(16.05,'heartbeat',.16),(16.25,'wind',.09),(19.1,'thunder',.13),(21.1,'sword',.11),(25.8,'thunder',.20),(26.15,'bell',.18)]:
 p=R/'assets/sound'/f'{name}.wav';y=np.frombuffer(subprocess.check_output(['ffmpeg','-v','error','-i',str(p),'-ar',str(SR),'-ac','1','-f','f32le','-']),np.float32).copy();y*=amp/max(float(np.max(np.abs(y))),1e-6);a=round(start*SR);n=min(len(y),len(fx)-a);fx[a:a+n]+=y[:n]
# Synthesized dark animal-like low roar from deterministic harmonic throat resonances + filtered rough breath.
from scipy import signal
rng=np.random.default_rng(872)
for start,sec,amp in [(5.45,2.4,.16),(17.0,1.8,.14)]:
 t=np.arange(int(sec*SR))/SR; f=76-28*(t/sec)+4*np.sin(2*np.pi*6*t); phase=2*np.pi*np.cumsum(f)/SR
 growl=sum(np.sin(phase*i)*(.7**(i-1)) for i in range(1,7))
 noise=signal.sosfilt(signal.butter(2,[115,800],btype='bandpass',fs=SR,output='sos'),rng.normal(0,1,len(t)))
 env=np.minimum(1,t/.24)*np.minimum(1,(sec-t)/.45); y=(growl*.55+noise*.7)*env*(.82+.18*np.sin(2*np.pi*12*t));y*=amp/max(abs(y).max(),1e-5);off=round(start*SR);fx[off:off+len(y)]+=y
music=score.render(False);assert len(music)==D*SR,(len(music),D*SR)
rms=np.sqrt(np.mean(spoken.reshape(-1,1600)**2,axis=1));g=1-.4*np.clip((ndimage.gaussian_filter1d(rms,1.5)-.028)/.1,0,1);g=np.interp(np.arange(len(spoken)),(np.arange(len(g))+.5)*1600,g)
mix=music*g[:,None]+np.stack([spoken+fx,spoken+fx],axis=1);mix*=min(1.,.89/max(float(np.max(np.abs(mix))),1e-6));mix[-int(.8*SR):]*=np.linspace(1,0,int(.8*SR))[:,None]
wav(OUT/'intro_pilot_narration.wav',spoken);wav(OUT/'intro_pilot_score.wav',music);wav(OUT/'intro_pilot_mix_30s.wav',mix)
print('DONE exact seconds',len(mix)/SR,'RMS',float(np.sqrt(np.mean(mix*mix))),'peak',np.max(np.abs(mix)),flush=True)
