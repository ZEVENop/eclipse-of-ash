#!/usr/bin/env python3
"""Compare imported resource bytes of successive APKs; intentional changes
are classified by source path/params rather than just trusting count.
Usage: script PREVIOUS_APK NEW_APK CURRENT_PROJECT BASELINE_PROJECT
"""
import re,sys,hashlib
from pathlib import Path
from zipfile import ZipFile
prev,new,current,baseline=map(Path,sys.argv[1:5])
def fp(p):return hashlib.sha256(p.read_bytes()).digest()
def params(path):
 t=path.read_text(errors="replace")
 return tuple(re.findall(r'^(?:importer|type)="[^"]+"',t.split("[deps]",1)[0],re.M)),t.split("[params]",1)[-1].strip()
by_import={}
for p in current.rglob("*.import"):
 r=p.relative_to(current)
 if ".godot" in r.parts:continue
 b=baseline/r
 raw=current/str(r).removesuffix(".import");old=baseline/str(r).removesuffix(".import")
 unchanged=b.is_file() and raw.is_file() and old.is_file() and raw.stat().st_size==old.stat().st_size and fp(raw)==fp(old) and params(p)==params(b)
 for x in re.findall(r'res://(\.godot/imported/[^"\s,\]]+)',p.read_text(errors="replace")):
  by_import["assets/"+x]=(str(r),unchanged)
with ZipFile(prev) as a,ZipFile(new) as b:
 ai={x.filename:x for x in a.infolist() if x.filename.startswith("assets/.godot/imported/")}
 bi={x.filename:x for x in b.infolist() if x.filename.startswith("assets/.godot/imported/")}
 errors=[]; same=0; changed=0; removed=0; added=0
 for name,old in ai.items():
  source,unchanged=by_import.get(name,("no-current-source",False))
  nxt=bi.get(name)
  if nxt is None:
   removed+=1
   if unchanged:errors.append(("removed unchanged",name,source))
   continue
  if old.CRC==nxt.CRC and old.file_size==nxt.file_size:same+=1
  else:
   changed+=1
   if unchanged:errors.append(("changed unchanged",name,source))
 added=len(bi.keys()-ai.keys())
 print(f"APK_PARITY identical={same} changed={changed} removed={removed} new={added} unexpected={len(errors)}")
 for e in errors:print(*e,sep=" | ")
 # zip CRC test ensures full contents decompress; apksigner checks signatures separately.
 assert b.testzip() is None
 if errors:sys.exit(1)
