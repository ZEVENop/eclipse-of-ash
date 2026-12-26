#!/usr/bin/env python3
"""Fetch the exact creator-uploaded public CC0 GLBs, with pinned byte validation.
No credentials, account, purchase, or signed/private download URLs needed.
"""
import argparse, base64, hashlib, json, pathlib, tempfile, urllib.request, zipfile
from concurrent.futures import ThreadPoolExecutor
script=pathlib.Path(__file__).resolve().parent
p=argparse.ArgumentParser();p.add_argument('destination',type=pathlib.Path);a=p.parse_args()
dest=a.destination/'quaternius';dest.mkdir(parents=True,exist_ok=True)
items=json.loads((script/'rigged_sources.json').read_text())
def fetch(x):
    target=dest/x['name']
    def valid(f):
        return f.exists() and f.stat().st_size==x['bytes'] and hashlib.sha256(f.read_bytes()).hexdigest()==x['sha256']
    if valid(target):
        print('Verified cached',x['name']);return
    # A pinned, redistributable CC0 source archive is vendored to make CI independent
    # of temporary CDN blocks. Every member still passes the same byte hash.
    archive=script/'rigged-cc0.zip'
    if archive.exists():
        with zipfile.ZipFile(archive) as z:
            data=z.read(x['name']) if x['name'] in z.namelist() else None
        if data is None:
            extra=script/'cc0_sources_extra'/(x['name']+'.b64')
            if extra.exists():data=base64.b64decode(extra.read_text())
        if data is None:
            raise RuntimeError('Missing pinned CC0 source: '+x['name'])
        if len(data)!=x['bytes'] or hashlib.sha256(data).hexdigest()!=x['sha256'] or data[:4]!=b'glTF':
            raise RuntimeError('Vendored CC0 source failed hash: '+x['name'])
        with tempfile.NamedTemporaryFile(dir=dest,delete=False) as f:
            f.write(data);tmp=pathlib.Path(f.name)
        tmp.replace(target)
        print('Verified vendored CC0',x['name']);return
    # Asset URL is the public model-viewer GLB linked on the verified author's CC0 page.
    req=urllib.request.Request(x['asset_url'],headers={'User-Agent':'EclipseOfAshAssetBuild/1.0','Accept':'model/gltf-binary, */*'})
    with urllib.request.urlopen(req,timeout=120) as r:
        data=r.read()
    if len(data)!=x['bytes'] or hashlib.sha256(data).hexdigest()!=x['sha256'] or data[:4]!=b'glTF':
        raise RuntimeError('Source bytes changed or unavailable: '+x['source_page'])
    with tempfile.NamedTemporaryFile(dir=dest,delete=False) as f:
        f.write(data);tmp=pathlib.Path(f.name)
    tmp.replace(target)
    print('Fetched and verified',x['name'])
with ThreadPoolExecutor(max_workers=4) as ex:list(ex.map(fetch,items))
