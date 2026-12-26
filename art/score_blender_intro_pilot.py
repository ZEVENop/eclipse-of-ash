#!/usr/bin/env python3
"""20.0s new Blender animation pilot (one normal Eclipse Blade story only).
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
SR=32000;D=20;R=Path(__file__).resolve().parents[1];OUT=R/'art/intro_pilot_v13';OUT.mkdir(parents=True,exist_ok=True)
# 8 bars at 96 BPM, two bars per 5s shot, slow ominous to heroic impact.
score.BEAT=.625;score.NORMAL=['Dm','Bb','Gm','A','Dm','Bb','A','Dm'];score.NM=[[(0,69,1.6),(2,74,1.6)],[(0,70,2.5),(3,69,.7)],[(0,67,1.3),(2,70,1.5)],[(0,73,.8),(1,76,.9),(2,81,1.6)],[(0,74,.9),(1,77,.8),(2,81,1.7)],[(0,82,1.3),(2,77,1.6)],[(0,73,.9),(1,76,.9),(2,81,1.6)],[(0,74,3.7)]]
opt=ort.SessionOptions();opt.intra_op_num_threads=2;opt.inter_op_num_threads=1
M=Path(os.environ.get('KOKORO_MODEL_DIR','tts-model'))
k=Kokoro.from_session(FloatSpeedSession(ort.InferenceSession(str(M/'kokoro-v1.0.onnx'),sess_options=opt,providers=['CPUExecutionProvider'])),str(M/'voices-v1.0.bin'))
voice=.72*k.get_voice_style('am_fenrir')+.28*k.get_voice_style('am_michael')
spoken=np.zeros(D*SR,np.float32);fx=np.zeros(D*SR,np.float32)
lines=[(.65,4.75,'The eclipse returns. Darkness claims the kingdom.',.92),(5.75,9.75,'From the shadows, an ancient terror rises.',.90),(10.82,14.75,'One blade stands against the night.',.87)]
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
# restrained atmospheric cues, accent aligned to ACTUAL 15s title impact
for start,name,amp in [(0,'wind',.095),(4.7,'thunder',.13),(5.35,'crackle',.08),(15.00,'thunder',.19),(15.15,'bell',.16)]:
 p=R/'assets/sound'/f'{name}.wav';y=np.frombuffer(subprocess.check_output(['ffmpeg','-v','error','-i',str(p),'-ar',str(SR),'-ac','1','-f','f32le','-']),np.float32).copy();y*=amp/max(float(np.max(np.abs(y))),1e-6);a=round(start*SR);n=min(len(y),len(fx)-a);fx[a:a+n]+=y[:n]
music=score.render(False);assert len(music)==D*SR,(len(music),D*SR)
rms=np.sqrt(np.mean(spoken.reshape(-1,1600)**2,axis=1));g=1-.4*np.clip((ndimage.gaussian_filter1d(rms,1.5)-.028)/.1,0,1);g=np.interp(np.arange(len(spoken)),(np.arange(len(g))+.5)*1600,g)
mix=music*g[:,None]+np.stack([spoken+fx,spoken+fx],axis=1);mix*=min(1.,.89/max(float(np.max(np.abs(mix))),1e-6));mix[-int(.8*SR):]*=np.linspace(1,0,int(.8*SR))[:,None]
wav(OUT/'intro_pilot_narration.wav',spoken);wav(OUT/'intro_pilot_score.wav',music);wav(OUT/'intro_pilot_mix_20s.wav',mix)
print('DONE exact seconds',len(mix)/SR,'RMS',float(np.sqrt(np.mean(mix*mix))),'peak',np.max(np.abs(mix)),flush=True)
