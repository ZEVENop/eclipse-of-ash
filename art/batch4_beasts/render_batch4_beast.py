import bpy,os,importlib.util
HERE=os.path.dirname(__file__);spec=importlib.util.spec_from_file_location('new',os.path.join(HERE,'create_batch4_beasts.py'));M=importlib.util.module_from_spec(spec);spec.loader.exec_module(M)
slug=os.path.basename(bpy.data.filepath).split('.')[0]
d={'b04_19_shadow_dire_wolf':(1.75,1.3),'b04_20_forest_boar':(1.25,1.3),'b04_21_giant_cave_spider':(1.20,1.75),'b04_22_rock_golem':(2.70,1.08),'b04_23_swamp_troll':(2.75,1.1),'b04_24_eclipse_gargoyle':(2.9,1.9)}
h,r=d[slug]
M.P.render_studio(slug,bpy.data.objects['CreatureArmature'],[],h,r)
