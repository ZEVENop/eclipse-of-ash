"""Fetch pinned CC0 files. Refresh the manifest only after reviewing the sources."""
import hashlib,json,subprocess,sys
from pathlib import Path
from concurrent.futures import ThreadPoolExecutor
def get(url):
    assert url.startswith(('https://api.polyhaven.com/','https://dl.polyhaven.org/'))
    raw=subprocess.check_output(['curl','-fsS','--retry','2','--max-time','100','-A','Knightbound/1.0 (github.com/ZEVENop/eclipse-of-ash)','-w','%{http_code}',url])
    if raw[-3:]!=b'200': raise ValueError(url)
    return raw[:-3]
def resolve(name):
    data=json.loads(get('https://api.polyhaven.com/files/'+name))
    if 'hdri' in data: return {'textures/'+name+'.hdr':data['hdri']['1k']['hdr']}
    if name in ['rock_07','pine_tree_01','large_castle_door']:
        root='models/'+name+'/'
        model=data['gltf']['1k']['gltf']
        parts=model.pop('include')
        return {root+name+'.gltf':model,**{root+k:v for k,v in parts.items()}}
    return {'textures/pbr/'+name+'/'+name+'_'+suffix+'_1k.jpg':data[key]['1k']['jpg'] for key,suffix in [('Diffuse','diffuse'),('nor_gl','nor_gl'),('Rough','rough')]}
def fetch(item):
    path,info=item
    target=Path('assets')/path
    assert not Path(path).is_absolute() and '..' not in Path(path).parts
    def valid(b):
        return len(b)==info['size'] and hashlib.md5(b).hexdigest()==info['md5'] and ('sha256' not in info or hashlib.sha256(b).hexdigest()==info['sha256'])
    if target.exists() and valid(target.read_bytes()): return
    b=get(info['url'])
    if not valid(b): raise ValueError(path)
    if path.endswith('.gltf'): assert json.loads(b)['asset']['version']=='2.0'
    if path.endswith('.jpg'): assert b.startswith(b'\xff\xd8')
    if path.endswith('.hdr'): assert b.startswith(b'#?')
    target.parent.mkdir(parents=True,exist_ok=True)
    target.write_bytes(b)
    print('verified',path,flush=True)
lock=Path('tools/cc0.json')
with ThreadPoolExecutor(6) as pool:
    if '--refresh' in sys.argv:
        files={}
        for group in pool.map(resolve,'cobblestone_floor_04 castle_brick_01 rock_face_03 brown_mud moonlit_golf rock_07 large_castle_door'.split()):
            files.update(group)
        lock.write_text(json.dumps(files,indent=2))
    files=json.loads(lock.read_text())
    list(pool.map(fetch,files.items()))
    for path,info in files.items():
        info['sha256']=hashlib.sha256((Path('assets')/path).read_bytes()).hexdigest()
    if '--refresh' in sys.argv: lock.write_text(json.dumps(files,indent=2))
    Path('ASSET_CREDITS.md').write_text('# Poly Haven assets — [CC0](https://polyhaven.com/license)\n\n'+''.join('- CC0 ['+k+']('+v['url']+')\n' for k,v in files.items()))
