#!/usr/bin/env python3
"""Read-only candidate report. Never automatically deletes files.
Usage project baseline dependency_JSON report_JSON.
Review exact candidates; remove only generated old GLB-prefix textures
with no actual dependency and no textual references in project.
"""
import sys,json
from pathlib import Path
from hashlib import sha256
p,base,deps,report=map(Path,sys.argv[1:5])
references=set(json.loads(deps.read_text()))
actors=p/"assets/actors"
changed=[]
for glb in actors.rglob("*.glb"):
 rel=glb.relative_to(p);old=base/rel
 if not old.exists() or sha256(glb.read_bytes()).digest()!=sha256(old.read_bytes()).digest():changed.append(glb)
textrefs=[]
for path in p.rglob("*"):
 if not path.is_file() or path.suffix not in (".gd",".tscn",".tres",".gdshader",".json",".cfg"):continue
 if any(x in path.relative_to(p).parts for x in (".godot","QA","tests","art")):continue
 textrefs.append(path.read_text(errors="ignore"))
alltext="\n".join(textrefs)
candidates=set()
for glb in changed:
 for png in glb.parent.glob(glb.stem+"_*.png"):
  rel=png.relative_to(p).as_posix()
  if rel in references or rel in alltext:continue
  # The prefix only establishes that it is a candidate; require an actual
  # prior generated importer sidecar and a changed model path.
  if not Path(str(png)+".import").exists():continue
  candidates.add(rel)
out=sorted(candidates)
report.write_text(json.dumps(out,indent=2))
print("orphan_candidates",len(out),"changed_glbs",len(changed),"actual_refs",len(references))
