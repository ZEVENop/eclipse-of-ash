"""Local CC0 Daniel Gruginski Beasts authored Dragon, raw candidate only.
No change to the production game. Source root redirected before imports.
"""
import bpy,sys,pathlib,json,math
root=pathlib.Path(sys.argv[sys.argv.index('--')+1]).resolve()
out=pathlib.Path(sys.argv[sys.argv.index('--')+2]).resolve();out.mkdir(parents=True,exist_ok=True)
sys.path.insert(0,str(root/'src'))
import beast_common
beast_common.ROOT=str(out)
import ooze_body,subprocess,os,numpy as np
def local_polygonize(D,i0,voxel,adapt=0.):
    q=out/'sdf-input.npz';r=out/'sdf-output.npz'
    np.savez(q,D=D,i0=i0,voxel=voxel)
    env=dict(os.environ,PYTHONPATH=str(pathlib.Path(os.environ['DRAGON_PY_DEPS']).resolve()))
    subprocess.run([os.environ['DRAGON_PYTHON'],str(pathlib.Path(__file__).with_name('dragon_sdf_mesher.py')),str(q),str(r)],env=env,check=True)
    with np.load(r) as a:V=a['v'].copy();F=a['f'].tolist()
    q.unlink();r.unlink()
    return V,[tuple(f) for f in F]
ooze_body.sdf_mesh=local_polygonize
import dragon_build as DB, dragon_body as BODY, dragon_skin as SKIN, dragon_paint as PAINT, dragon_anim as ANIM, beast_rig
scn=DB.setup_scene()
bpy.context.window.scene=scn
rig=beast_rig.build_armature(BODY.rest_bones(),name=BODY.RIG,coll_name='DRG_Rig')
BODY.wing_collections(rig)
objs,rep=SKIN.build(rig)
print('DRAGON_SOURCE_GEOMETRY',rep,'bones',len(rig.data.bones),flush=True)
# Genuine authored dark scales and ribbed membrane paint. Use 2K/1K for mobile candidate.
PAINT.PRESETS['ash'].update(back='211f25',back_dark='101016',flank='3b343a',scale_hi='625b68',crevice='100d12',belly='514345',belly_hi='85736b',belly_edge='31262b',horn_base='7c777d',horn_tip='16141d',membrane='30212b',membrane_thin='68505c',vein='231a25',rim='251b27',eye='ff8a22',eye_dark='9a360a',eye_glow='ffd090')
PAINT.RELIEF=3.2;PAINT.RELIEF_WING=2.7
paint=PAINT.build(size=2048,wing_size=1024,presets=('ash',))
print('DRAGON_SOURCE_PAINT',paint,flush=True)
acts=ANIM.build_clips();ANIM.clear();print('DRAGON_SOURCE_ACTIONS',[(n,int(a['frames'])) for n,a in acts.items()],flush=True)
bpy.ops.wm.save_as_mainfile(filepath=str(out/'OnyxDragon-author-source.blend'))
import beast_gdx
opts={p.identifier for p in bpy.ops.export_scene.gltf.get_rna_type().properties}
beast_gdx.GLTF={k:v for k,v in beast_gdx.GLTF.items() if k in opts}
beast_gdx.GLTF['export_image_format']='AUTO'
print('DRAGON_SOURCE_EXPORT',beast_gdx.export_glb(ANIM,rig_name=BODY.RIG,meshes=('DragonBody','DragonWingMembrane'),name='OnyxDragon',tex_prefix='T_Dragon'),flush=True)
