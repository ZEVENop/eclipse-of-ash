import bpy,os,importlib.util
HERE=os.path.dirname(__file__);spec=importlib.util.spec_from_file_location('new',os.path.join(HERE,'create_batch2_slimes.py'));M=importlib.util.module_from_spec(spec);spec.loader.exec_module(M)
slug=os.path.basename(bpy.data.filepath).split('.')[0]
d={'b02_07_forest_slime':(1.15,.76),'b02_08_poison_slime':(1.20,.78),'b02_09_fire_slime':(1.09,.77)}
h,r=d[slug]
M.P.render_studio(slug,bpy.data.objects['GelArmature'],[],h,r)
