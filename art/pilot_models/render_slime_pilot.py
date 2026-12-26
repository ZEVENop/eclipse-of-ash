"""Rerender an editable pilot .blend source in neutral pose without re-export."""
import bpy,os,sys,importlib.util
P=os.path.dirname(__file__)
spec=importlib.util.spec_from_file_location('slime',os.path.join(P,'create_slime_pilot.py'))
m=importlib.util.module_from_spec(spec);spec.loader.exec_module(m)
slug=os.path.basename(bpy.data.filepath).split('.')[0]
d={'pilot_water_slime':(1.10,.76),'pilot_golden_slime':(1.02,.76),'pilot_giant_slime_king':(1.79,1.13)}
h,r=d[slug]
m.render_studio(slug,bpy.data.objects['GelArmature'],[],h,r)
