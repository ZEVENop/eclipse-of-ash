#!/usr/bin/env python3
"""18s separate lore-card scores, expressive offline English male neural voice.
Requires kokoro-onnx 0.4.9, onnxruntime, model and voices from
https://github.com/thewh1teagle/kokoro-onnx/releases (model-files-v1.1),
Kokoro 82M by hexgrad https://huggingface.co/hexgrad/Kokoro-82M (Apache-2.0).
No model/config included in the APK. Only the final 18-second Ogg audio files.
"""
from pathlib import Path
import os, wave, subprocess, tempfile, sys
import numpy as np
from scipy import signal, ndimage
import onnxruntime as ort
from kokoro_onnx import Kokoro
import score_cinematic_v13 as score
R=Path(__file__).resolve().parents[1]; A=R/'art/cinematic_audio'; M=R/'cutscenes/media';SR=32000;D=18
MODEL=Path(os.environ.get('KOKORO_MODEL_DIR','tts-model'))
class FloatSpeedSession:
    # 0.4.9 wrapper used int32 speed for input_ids, v1.0 export wants float32.
    def __init__(self, s): self.s=s
    def __getattr__(self,n):return getattr(self.s,n)
    def run(self, names, feeds, *args, **kwargs):
        feeds=dict(feeds);feeds['speed']=np.asarray(feeds['speed'],dtype=np.float32)
        return self.s.run(names,feeds,*args,**kwargs)
LINES={
'kingdom':[
 (.45,'Thornwick. The kingdom stood unbroken... until the eclipse.',.92),
 (6.35,'Three ancient dragons descended. One betrayal opened the gates.',.99),
 (12.55,'Rise, Ironbound! Reclaim the kingdom.',.90)],
'survival':[
 (.55,'The last night. The eclipse returned. The city fell silent.',.94),
 (6.45,'The dead rose... The living vanished.',.86),
 (12.55,'You are alone. Survive until dawn.',.87)]}
# Six musically connected bars (18s) rather than a cut of the rejected trailer.
score.NORMAL=['Dm','Bb','Gm','A','Bb','Dm'];score.NM=[[(0,69,.9),(1,74,.9),(2,77,1.7)],[(0,74,1.4),(2,70,.85),(3,69,.8)],[(0,74,.8),(1,79,.8),(2,82,1.7)],[(0,73,.8),(1,76,.8),(2,81,1.7)],[(0,82,.8),(1,81,.8),(2,77,1.7)],[(0,74,3.5)]]
score.SURV=['Dm','Eb','Gm','A','Bb','Dm'];score.SM=[[(0,62,1.3),(2,65,1.25)],[(0,63,1.6),(2.5,58,1.)],[(0,67,1.1),(2,70,1.4)],[(0,61,1.),(1.5,64,.8),(3,69,.75)],[(0,70,.9),(1.25,65,.75),(2.5,62,1.1)],[(0,62,3.5)]]
def wav(p,x):
 if x.ndim==1:x=x[:,None]
 with wave.open(str(p),'wb') as w:w.setparams((x.shape[1],2,SR,0,'NONE','not compressed'));w.writeframes((np.clip(x,-.999,.999)*32767).astype('<i2').tobytes())
def main():
 opt=ort.SessionOptions();opt.intra_op_num_threads=2;opt.inter_op_num_threads=1
 raw=ort.InferenceSession(str(MODEL/'kokoro-v1.0.onnx'),sess_options=opt,providers=['CPUExecutionProvider'])
 k=Kokoro.from_session(FloatSpeedSession(raw),str(MODEL/'voices-v1.0.bin'));voice=.72*k.get_voice_style('am_fenrir')+.28*k.get_voice_style('am_michael')
 A.mkdir(exist_ok=True);M.mkdir(exist_ok=True)
 for mode,lines in LINES.items():
  voice_mix=np.zeros(D*SR,np.float32); ambient=np.zeros(D*SR,np.float32)
  for j,(start,line,rate) in enumerate(lines):
   text=line.replace('Ironbound','Iron Bound');raw_a,sr=k.create(text,voice=voice,speed=rate,lang='en-us')
   # Take breaths and pauses as performed. Do not clip lines to hit timings.
   end=(6*(j+1))-.25;slot=end-start
   with tempfile.TemporaryDirectory() as tmp:
    src=Path(tmp)/'voice.wav';dst=Path(tmp)/'out.wav'
    with wave.open(str(src),'wb') as w:w.setparams((1,2,sr,0,'NONE','not compressed'));w.writeframes((np.clip(raw_a,-.999,.999)*32767).astype('<i2').tobytes())
    pitch=.95; newrate=round(sr*pitch);dur=len(raw_a)/newrate;tempo=max(.99,dur/slot*1.02)
    if tempo>1.16:raise RuntimeError(f'line {line} too long for card; shorten before rendering, rate={tempo:.2f}')
    subprocess.run(['ffmpeg','-v','error','-y','-i',str(src),'-af',f'asetrate={newrate},aresample={SR},atempo={tempo:.4f},highpass=f=72,lowpass=f=10500,bass=g=2:f=145:w=0.6,acompressor=threshold=0.21:ratio=2.0:attack=9:release=115','-ar',str(SR),'-ac','1',str(dst)],check=True)
    with wave.open(str(dst),'rb') as w:x=np.frombuffer(w.readframes(w.getnframes()),dtype='<i2').astype(np.float32)/32768.
   if len(x)>slot*SR:raise RuntimeError(f'line overflows its card: {line}, {len(x)/SR:.2f}>{slot:.2f}')
   p=max(float(np.max(np.abs(x))),1e-6);x*=.73/p
   edge=min(400,len(x)//2);x[:edge]*=np.linspace(0,1,edge);x[-edge:]*=np.linspace(1,0,edge)
   at=round(start*SR);voice_mix[at:at+len(x)]+=x
   for delay,g in [(0.037,.10),(.074,.053),(.121,.025)]:
    off=at+round(delay*SR);n=min(len(x),len(voice_mix)-off)
    if n>0:voice_mix[off:off+n]+=x[:n]*g
   print(mode,j+1,'duration',round(len(x)/SR,2),'slot',round(slot,2),'tempo',round(tempo,3),'text:',line,flush=True)
  # A single restrained sound accent at each card; no harsh effects over voice.
  for t,name,vol in [(0.15,'bell',.13),(6.05,'thunder',.12),(12.10,'wind',.10)]:
   file=R/'assets/sound'/f'{name}.wav';q=subprocess.check_output(['ffmpeg','-v','error','-i',str(file),'-ar',str(SR),'-ac','1','-f','f32le','-']);y=np.frombuffer(q,np.float32).copy();y*=vol/max(float(np.max(np.abs(y))),1e-6);at=int(t*SR);n=min(len(ambient)-at,len(y));ambient[at:at+n]+=y[:n]
  music=score.render(mode=='survival');assert len(music)==len(voice_mix)
  rms=np.sqrt(np.mean(voice_mix.reshape(-1,1600)**2,axis=1));gain=1-.43*np.clip((ndimage.gaussian_filter1d(rms,1.5)-.028)/.10,0,1);gain=np.interp(np.arange(len(voice_mix)),(np.arange(len(gain))+.5)*1600,gain)
  mix=np.stack([voice_mix+ambient,voice_mix+ambient],axis=1)+music*gain[:,None]
  mix*=min(1.,.90/max(float(np.max(np.abs(mix))),1e-6)); mix[-int(.34*SR):]*=np.linspace(1,0,int(.34*SR))[:,None]
  wav(A/f'{mode}_lore_narration_v13.wav',voice_mix);wav(A/f'{mode}_lore_score_v13.wav',music);wav(A/f'{mode}_lore_mix_v13.wav',mix)
  path=M/f'{mode}_lore_v13.ogg';subprocess.run(['ffmpeg','-v','error','-y','-i',str(A/f'{mode}_lore_mix_v13.wav'),'-c:a','libvorbis','-q:a','6',str(path)],check=True);subprocess.run(['ffmpeg','-v','error','-i',str(path),'-f','null','-'],check=True)
  print('DONE',mode,18,'sec','RMS',float(np.sqrt(np.mean(mix*mix))),'peak',float(np.max(np.abs(mix))),path.stat().st_size,flush=True)
if __name__=='__main__':main()
