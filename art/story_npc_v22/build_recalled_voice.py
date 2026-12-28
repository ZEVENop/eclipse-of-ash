"""Rebuild the original V5 recollections from the owner's local voice package.
No speech synthesis, network access, music or other source material.
The three 24-bit mono PCM joins preserve original performances unchanged.
Ogg serials vary on re-encode; decoded PCM is reproducible, not container bytes.
Usage: python art/story_npc_v22/build_recalled_voice.py /path/to/V5_voice_package.zip
"""
from pathlib import Path
import hashlib, io, subprocess, sys, tempfile, wave, zipfile
ROOT=Path(__file__).resolve().parent.parent.parent
SOURCE={
 "09_soldier":"5c78d0257e7979d60fb75673746b0ed05d7fbd6a34b87f610dab02911f2a3e03",
 "12_soldier":"d224975650f92c391b30bb22b6c04993011cf22988b1d6c0943f838429b74142",
 "10_mara":"986edf6d1f05b552a7a1d54f49e961fdbd15a133f3a8aa295c289d35970ab7e6",
 "11_mara":"3a2e32c83eb68000ed8c37205b009d25281b14765e39709375f43357f963257f",
 "04_king":"8b0f7ffd4b42b7faaa5fe43d63f90dae45d4494c351723004a85791dee84d844",
 "08_king":"3b58bf8eec5acec7fe8690e65face502614bf7298812993c0594de301923653d",
}
MIXES={
 "ivo_recalled_homecoming":("09_soldier","12_soldier",1.8),
 "mara_recalled_homecoming":("10_mara","11_mara",1.65),
 "king_recalled_bargain":("04_king","08_king",1.3),
}
with zipfile.ZipFile(sys.argv[1]) as z:
 pcm={}
 for name,sha in SOURCE.items():
  raw=z.read("voice_v5/final/"+name+".wav")
  assert hashlib.sha256(raw).hexdigest()==sha,name
  with wave.open(io.BytesIO(raw),"rb") as f:
   assert (f.getnchannels(),f.getsampwidth(),f.getframerate())==(1,3,48000),name
   pcm[name]=f.readframes(f.getnframes())
 with tempfile.TemporaryDirectory() as temp:
  for name,(a,b,gap) in MIXES.items():
   wav=Path(temp)/(name+".wav")
   with wave.open(str(wav),"wb") as f:
    f.setnchannels(1);f.setsampwidth(3);f.setframerate(48000)
    f.writeframes(pcm[a]+bytes(int(48000*gap)*3)+pcm[b])
   out=ROOT/"assets/sound/story"/(name+".ogg")
   subprocess.run(["ffmpeg","-v","error","-y","-i",str(wav),"-c:a","libvorbis","-q:a","5","-ac","1","-ar","48000",str(out)],check=True)
   print(name,hashlib.sha256(out.read_bytes()).hexdigest())
