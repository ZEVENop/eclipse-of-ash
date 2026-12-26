#!/usr/bin/env python3
"""Build a review clip ONLY from genuine, successful Godot MovieWriter shots.
Cut prep frames and join clips. No fake frames, speed changes or external song.
Usage: script RECORDINGS_DIR OUT.mp4 [shot ...]
"""
import re,subprocess,sys,json
from pathlib import Path
root=Path(sys.argv[1]).resolve()
out=Path(sys.argv[2]).resolve()
shots=sys.argv[3:] or ["origins","village","npc","knight","mage","elf","dwarf","survival","ascent","citadel","sky","dragon"]
segments=[]
def run(cmd):
 subprocess.run(cmd,check=True)
def probe(p):
 return json.loads(subprocess.check_output(["ffprobe","-v","error","-show_streams","-show_format","-of","json",str(p)]))
for shot in shots:
 source=root/shot/"raw.avi";log=(root/shot/"log.txt").read_text()
 if "GAMEPLAY22_RESULT 0" not in log or re.search(r"Parse Error|SCRIPT ERROR|GAMEPLAY22_FAIL",log):
  raise SystemExit(f"{shot}: capture had failed gameplay QA")
 # Import errors on the exploratory pilot are not acceptable final footage.
 if "No loader found" in log or "Failed to load script" in log:
  raise SystemExit(f"{shot}: asset or script load failure")
 data=probe(source)
 streams=data["streams"]
 video=next(x for x in streams if x["codec_type"]=="video")
 audio=next((x for x in streams if x["codec_type"]=="audio"),None)
 assert audio, f"{shot}: actual game audio missing"
 fps_n,fps_d=map(int,video["avg_frame_rate"].split("/"))
 fps=fps_n/fps_d
 start=int(re.search(rf"GAMEPLAY22 {re.escape(shot)} start frame=(\d+)",log).group(1))
 end=int(re.search(rf"GAMEPLAY22 {re.escape(shot)} end frame=(\d+)",log).group(1))
 assert end>start and (end-start)/fps>=1
 # Cut only the warmup/setup; each segment starts from actual simulation
 # time and ends before the test exits. Preserve original aspect.
 dest=root/shot/"review_segment.mp4"
 run(["ffmpeg","-v","error","-y","-i",str(source),"-ss",f"{start/fps:.6f}","-t",f"{(end-start)/fps:.6f}",
      "-map","0:v:0","-map","0:a:0","-c:v","libx264","-crf","18","-preset","medium","-pix_fmt","yuv420p",
      "-c:a","aac","-b:a","160k","-ar","48000","-ac","2","-movflags","+faststart",str(dest)])
 segments.append(dest)
 print(f"verified scene {shot}: {(end-start)/fps:.2f}s actual fixed-step engine footage")
 # Contact sheet up to ~6 visual samples, including motion poses.
 form=f"fps=1,scale=480:-1,tile=3x2"
 run(["ffmpeg","-v","error","-y","-i",str(dest),"-vf",form,"-frames:v","1",str(root/shot/"review_contact.jpg")])
concat=root/"review_concat.txt"
concat.write_text("".join("file '"+str(x).replace("'","'\\''")+"'\n" for x in segments))
run(["ffmpeg","-v","error","-y","-f","concat","-safe","0","-i",str(concat),"-c","copy","-movflags","+faststart",str(out)])
info=probe(out)
assert len(info["streams"])>=2
print(f"Review {out.name}: duration={info['format']['duration']}, bytes={info['format']['size']}. REVIEW DECODED VIDEO AND AUDIO BEFORE SHARING.")
