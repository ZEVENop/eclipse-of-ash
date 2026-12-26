"""Reproduce candidate 46 non-dragon roster + actual Survival override from
verified original pre-v22 GLB filenames (provided baseline directory).
Never edits live project or 4 world-author-owned dragons. Review output first.
"""
from pathlib import Path
import sys,json,shutil
import hero_wanderer_polish_v22 as u
import monster_material_rework_v22 as mat
import monster_shape_rework_v22 as shape
import monster_creature_refinement_v22 as creature
import monster_repair_bakes_v22 as repaired
import monster_batch_materials_v22 as batching
import validate_monster_rework_v22 as validation
if __name__=='__main__':
    baseline=Path(sys.argv[1]);out=Path(sys.argv[2])
    stages=[out/x for x in ['01_material','02_shape','03_creature','04_final']]
    for d in stages:
        (d/'world').mkdir(parents=True,exist_ok=True)
        shutil.copy2(mat.ROOT/'world/monster_roster_v13.gd',d/'world/monster_roster_v13.gd')
    report=[]
    for n,id,rel in mat.roster():
        if n in mat.DRAGONS:continue
        src=baseline/Path(rel).name;j,b,rec=mat.rework(src,id)
        p=stages[0]/rel;p.parent.mkdir(parents=True,exist_ok=True);u.glb_write(p,j,b)
        rec.update(number=n,id=id,path=rel,bytes_before=src.stat().st_size,bytes_after=p.stat().st_size);report.append(rec)
    (stages[0]/'material_audit_v22.json').write_text(json.dumps(report,indent=2))
    shape.run(stages[0],stages[1]);creature.run(stages[1],stages[2])
    j,b,rec=mat.rework(baseline/'survival_crypt_zombie.glb','survival_crypt_zombie')
    u.glb_write(stages[2]/'assets/actors/survival_crypt_zombie.glb',j,b)
    (stages[2]/'survival_zombie_material_v22.json').write_text(json.dumps(rec,indent=2))
    recs=[]
    for n,id,rel in mat.roster():
        if id in repaired.ORIGINAL_SKIN:
            a,b=repaired.repair(stages[2]/rel,id);recs.append({'number':n,'id':id,'repaired_black_albedo':a,'repaired_black_normal':b})
    (stages[2]/'repaired_bakes_v22.json').write_text(json.dumps(recs,indent=2))
    batching.run(stages[2],stages[3],baseline)
    validation.validate(stages[3],baseline)
