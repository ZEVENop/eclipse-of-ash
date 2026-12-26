"""Actual CC0 Beasts ZombieWolf source build, custom ember-hound paint.
Only local Blender mesh/rig/texture/animation work; no source outside pinned public asset repo.
"""
import bpy,sys,pathlib,json,math
import numpy as np
root=pathlib.Path(sys.argv[sys.argv.index('--')+1]).resolve()
out=pathlib.Path(sys.argv[sys.argv.index('--')+2]).resolve();out.mkdir(parents=True,exist_ok=True)
sys.path.insert(0,str(root/'src'))
import beast_common
beast_common.ROOT=str(out)
import zwolf_build as ZB, zwolf_paint as ZP, zwolf_body as Z, zwolf_anim as ZA
import beast_paint as BP
from beast_common import smoothstep,fbm
from beast_body import PART
body,rig,report=ZB.build_model(body_tris=4700,paint=False,rig=True)
print('HELLHOUND_SOURCE_GEOMETRY',report,flush=True)
ZB.work_layer(True)
ZP.unwrap(body)
D=BP.bake_data(body,size=1024)
# Original author per-part anatomy shader, with charred volcanic material,
# copper/ash coat and bone-pale ribs. No external image or proprietary design.
ZP.COATS['dark'].update(saddle='#242123',grizzle='#66504a',side='#392e30',buff='#493638',tawny='#62433a',cream='#5e4c48',face='#463438',muzzle='#322628',mark='#171518',dirt='#3b2c27')
ZP.ROT.update(skin='#403333',skin2='#58423d',rot='#634633',bruise='#291d26',vein='#392b28',blood='#45231b',wet='#8d3720',flesh='#ae512d',cavity='#23100d',bone='#c2ae91',bone_dark='#755546',edge='#99745a',crust='#281613',eye='#ffb04b',eye_dim='#c15a23',gum='#572b23',lip='#241b1d',palate='#4b2521',tooth='#d6c1a2',tooth_root='#6b5038',tongue='#7d3f32',tongue_dark='#4e2b29',nose='#281e1c',pad='#322322',claw='#282020')
col,sm=ZP.paint(D,'dark')
# Narrow ember heat follows the true sculpt cavity and an actual eye part,
# never a fake floating light or broad glow on the entire wolf.
valid=D['valid'];P=D['P'].reshape(-1,3);Pu=Z.hw_inv(P)
e,side=Z.wound_e(Pu);g,other=Z.gash_e(Pu);part=D['part'].ravel()
noise=fbm(Pu*72.,2,seed=890)
cavity=(part==PART['fur'])*side*smoothstep(.95,.7,e)*smoothstep(.06,.30,D['aux'].ravel())
fissure=side*(part==PART['fur'])*np.exp(-((e-.84)/.066)**2)*smoothstep(-.30,.36,noise)
gash=other*(part==PART['fur'])*np.exp(-((g-.86)/.09)**2)*smoothstep(-.25,.33,noise)
# Pattern is localized in the cavity and side seam, not the exposed pale ribs.
heat=np.maximum(.62*fissure+.14*cavity,.37*gash)
eye=(part==PART['eye']);heat=np.maximum(heat,eye*.95)
heat=np.clip(heat.reshape(valid.shape),0,1)*valid
emit=np.stack([heat,heat*.29,heat*.055],-1)
base=col.copy();base[:,:,0]=np.maximum(base[:,:,0],heat*.70);base[:,:,1]=np.maximum(base[:,:,1],heat*.22);base[:,:,2]=np.maximum(base[:,:,2],heat*.055)
p=BP.write_texture(D,base,sm,"T_EmberHound",body,"M_EmberHound")
em=BP.write_texture(D,emit,np.ones_like(sm),"T_EmberHound_Emissive")
print("HELLHOUND_PAINT",p,em,"eye_texels",int((eye.reshape(valid.shape)&valid).sum()),"hot_texels",int((heat>.2).sum()),flush=True)
ZB.work_layer(False)
acts=ZA.build_clips();ZA.clear();print("HELLHOUND_CLIPS",[(n,int(a["frames"])) for n,a in acts.items()],flush=True)
bpy.ops.wm.save_as_mainfile(filepath=str(out/'EmberHound-author-source.blend'))
import beast_gdx
opts={p.identifier for p in bpy.ops.export_scene.gltf.get_rna_type().properties}
beast_gdx.GLTF={k:v for k,v in beast_gdx.GLTF.items() if k in opts}
beast_gdx.GLTF["export_image_format"]="AUTO"
print("HELLHOUND_EXPORT",beast_gdx.export_glb(ZA,rig_name="WolfRig",meshes=("ZombieWolfBody",),name="EmberHound",tex_prefix="T_EmberHound"),flush=True)
