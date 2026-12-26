"""Render native Blender animated poses from packed editable major-boss rigs."""
import bpy,sys,os
from pathlib import Path
root=Path(__file__).resolve().parents[2];args=sys.argv[sys.argv.index('--')+1:]
id=int(args[0]);stem={48:'b08_48_abyssal_wyrm',50:'b08_50_demon_king'}[id]
bpy.ops.wm.open_mainfile(filepath=str(root/'art/batch08'/f'{stem}.blend'))
arm=next(o for o in bpy.context.scene.objects if o.type=='ARMATURE')
scene=bpy.context.scene;scene.render.resolution_x=scene.render.resolution_y=512;scene.cycles.samples=12;scene.render.threads_mode='FIXED';scene.render.threads=2
for name,f,label in ([('move',13,'flight_pose')] if id==48 else [('idle',8,'phase1_folded'),('phase2_idle',8,'phase2_persistent_open')]):
 for tr in arm.animation_data.nla_tracks:tr.mute=tr.name!=name
 scene.frame_set(f);bpy.context.view_layer.update();scene.render.filepath=str(root/'QA/v13/batch08'/f'{stem}_{label}.png');bpy.ops.render.render(write_still=True)
