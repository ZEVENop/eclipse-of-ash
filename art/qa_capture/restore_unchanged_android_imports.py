#!/usr/bin/env python3
"""Preserve byte-identical previous APK imported resources when source and
import configuration did not intentionally change. Never restore changed raw
GLB/PNG etc. Run on frozen release checkout after successful Godot import.
Usage: script CURRENT_PROJECT BASELINE_PROJECT PREVIOUS_SIGNED_APK
"""
import sys,re,hashlib
from pathlib import Path
from zipfile import ZipFile
current,baseline,apk=map(Path,sys.argv[1:4])
def digest(p):return hashlib.sha256(p.read_bytes()).digest()
def import_paths(p):
    text=p.read_text(errors="replace")
    return set(re.findall(r'res://(\.godot/imported/[^"\s,\]]+)',text))
def effective_params(p):
    s=p.read_text(errors="replace")
    # Params, type and importer govern resource contents; uid/path metadata
    # and generated dest file lists may legitimately be rewritten by editor.
    head=s.split("[deps]",1)[0]
    params=s.split("[params]",1)[1].strip() if "[params]" in s else ""
    return tuple(re.findall(r'^(?:importer|type)="[^"]+"',head,re.M)),params
n=0; unchanged=0; changed=0; missing=[]
with ZipFile(apk) as old:
 names=set(old.namelist())
 for imp in current.rglob("*.import"):
    rel=imp.relative_to(current)
    if ".godot" in rel.parts or not (baseline/rel).exists():continue
    raw=current/str(rel).removesuffix(".import");prev=baseline/str(rel).removesuffix(".import")
    if not raw.is_file() or not prev.is_file():continue
    if raw.stat().st_size!=prev.stat().st_size or digest(raw)!=digest(prev) or effective_params(imp)!=effective_params(baseline/rel):
        changed+=1;continue
    unchanged+=1
    targets=import_paths(imp)&import_paths(baseline/rel)
    for target in sorted(targets):
        packed="assets/"+target
        if packed not in names:continue
        dest=current/target
        if not dest.exists():
            missing.append(target);continue
        data=old.read(packed)
        if hashlib.sha256(data).digest()!=digest(dest):
            dest.write_bytes(data);n+=1
    # All previously shipped import targets that are still referenced by this
    # unchanged source must exist locally (platform-specific others may not).
print(f"UNCHANGED_IMPORTS {unchanged} intentionally_changed_or_reconfigured={changed} restored={n} missing_cache={len(missing)}")
for item in missing:print("MISSING",item)
if missing:sys.exit(1)
