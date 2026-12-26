extends RefCounted
## Exact owner authoritative 50; legacy/prototype fallback until real authored GLB is imported.
const ROWS:Array=[
 ["water_slime","Water Slime","water_slime","water","","slime",1,34,7,1.18,0.85,"#388bc8","#3ebce8","none","none","water","water_core"],
 ["golden_slime","Golden Slime","golden_slime","rare","","rare",4,105,13,2.15,0.95,"#d9a821","#ffc82d","none","none","gold","golden_gem"],
 ["giant_slime_king","Giant Slime King","giant_king_slime","water","","boss_slime",4,370,26,0.68,2.4,"#245a9b","#5fe5ff","none","royal","slime_royal","slime_crown"],
 ["goblin_scout","Goblin Scout","scout","forest","goblin_lv1","melee",1,38,10,1.75,0.75,"#67834b","#000000","dagger","none","none","goblin_scrap"],
 ["giant_goblin_chief","Giant Goblin Chief","goblin_king","forest","goblin_king","boss",5,460,30,1.4,1.3,"#59753b","#b68724","greatblade","chief","war","rune_stone"],
 ["abyssal_demon_grunt","Abyssal Demon Grunt","abyssal_demon_grunt","demon_realm","demon_knight","melee",2,120,18,1.45,1.0,"#6c2228","#f03b45","spear","horned_helmet","blood","demon_core"],
 ["forest_slime","Forest Slime","forest_slime","forest","","slime",1,42,8,1.25,0.95,"#4a9b4e","#7fce69","none","none","moss","treant_core"],
 ["poison_slime","Poison Slime","poison_slime","swamp","","poison",2,55,11,0.95,1.0,"#668128","#9be521","none","none","toxin","poison_core"],
 ["fire_magma_slime","Fire / Magma Slime","fire_slime","cave","","fire",2,62,12,1.15,1.05,"#b72c13","#ff8b24","none","none","embers","fire_core"],
 ["goblin_archer","Goblin Archer","goblin_archer","forest","goblin_scout","archer",2,54,13,1.4,0.8,"#597d43","#000000","bow","none","none","goblin_ear"],
 ["goblin_shaman","Goblin Shaman","shaman","forest","goblin_warrior","spell",3,88,18,1.0,1.0,"#648443","#70d475","staff","none","magic","goblin_ear"],
 ["goblin_wolf_rider","Goblin Wolf-Rider","goblin_wolf_rider","forest","goblin_lv3","charge",3,115,22,2.7,1.0,"#8f7136","#fa7a27","bomb","none","sparks","coin_pouch"],
 ["armored_hobgoblin","Armored Hobgoblin","warrior","forest","goblin_lv2","heavy",2,65,13,1.35,0.94,"#57733e","#000000","sword","none","none","coin_pouch"],
 ["risen_skeleton_warrior","Risen Skeleton Warrior","undead","graveyard","undead","melee",3,88,16,1.3,1.0,"#d8ceaf","#000000","sword","none","none","rusty_dagger"],
 ["skeleton_crossbowman","Skeleton Crossbowman","skeleton_archer","graveyard","undead","archer",3,76,19,1.2,0.96,"#c5ba9c","#000000","bow","none","none","coin_pouch"],
 ["crypt_zombie","Crypt Zombie","zombie","graveyard","villager","melee",1,65,13,0.95,0.95,"#60784c","#000000","claws","none","infection","skull"],
 ["cursed_wraith_banshee","Cursed Wraith / Banshee","cursed_wraith_banshee","graveyard","undead","fly",3,98,16,1.65,1.17,"#878a60","#8abd50","claws","none","grave","sapphire_soul_gem"],
 ["bone_knight","Bone Knight","elite","graveyard","royal_sentinel","heavy",4,142,22,1.05,1.18,"#a8a594","#328894","rusted_sword","helmet","grave","health_potion"],
 ["shadow_dire_wolf","Shadow Dire Wolf","shadow_wolf","forest","","beast",2,78,15,2.65,1.1,"#25273b","#885ef1","fangs","none","shadow","void_orb"],
 ["forest_boar","Forest Boar","forest_boar","forest","","charge",2,76,15,2.2,1.0,"#72504a","#cd6d3b","axe","horns","rage","bone"],
 ["giant_cave_spider","Giant Cave Spider","cave_spider_queen","cave","","beast",3,138,22,1.7,1.15,"#30232d","#b52f5b","fangs","none","venom","beast_fang"],
 ["rock_golem","Rock Golem","rock_golem","mountain","","heavy",3,188,24,0.72,1.45,"#5b6940","#86b64e","branches","none","moss","mana_crystal"],
 ["swamp_troll","Swamp Troll","troll","swamp","troll","heavy",4,210,27,1.05,1.35,"#d6d0bf","#75cabd","scythe","bone","grave","venom_sac"],
 ["eclipse_gargoyle","Eclipse Gargoyle","fiend","mountain","","boss_fly",4,120,22,0.9,1.05,"#777c89","#7590b2","claws","none","stone","ruby_soul_gem"],
 ["coven_witch","Coven Witch","witch","witch_citadel","witch","fly_spell",4,105,21,1.45,1.05,"#72597f","#b985f2","broom","witch_hat","arcane","void_orb"],
 ["dark_warlock","Dark Warlock","warlock","witch_citadel","warlock","fly_spell",5,135,25,1.5,1.09,"#302647","#793fcf","broom","void","void","mana_crystal"],
 ["necromancer","Necromancer","necromancer","graveyard","necromancer","spell",4,122,22,1.08,1.24,"#34374a","#73a87c","staff","none","souls","rune_stone"],
 ["hollow_winged_knight","Hollow Winged Knight","warden","main_boss","demon_knight","boss",5,340,31,1.15,1.8,"#616c79","#68e0df","staff","sage","hollow","legendary_relic"],
 ["frost_wyvern_ice_dragon","Frost Wyvern / Ice Dragon","dragon_frost","cave","dragon_ivory","dragon",6,670,39,8.5,1.7,"#bfdff3","#6adbff","fangs","horns","emerald","dragon_armor"],
 ["ember_dragon_fire_dragon","Ember Dragon / Fire Dragon","dragon","cave","dragon_hydra","dragon",6,620,38,10.5,1.66,"#7b2028","#f76a36","fangs","horns","flame","dragon_sword"],
 ["black_onyx_dragon","Black Onyx Dragon","dragon_onyx","cave","dragon_onyx","dragon",7,720,43,9.5,1.78,"#201c32","#8364c7","fangs","horns","shadow","dragon_armor"],
 ["ash_imp","Ash Imp","fire_imp","demon_realm","goblin_king","fly",2,78,15,2.2,0.72,"#c9442e","#ff8d36","claws","horns","fire","abyssal_shard"],
 ["hellhound","Hellhound","hellhound","demon_realm","","beast",3,120,20,2.7,1.14,"#411e1b","#f08138","fangs","none","fire","beast_fang"],
 ["blood_fiend","Blood Fiend","blood_fiend","demon_realm","","stalker",3,108,19,2.75,0.98,"#591f32","#ee3557","claws","none","blood","ruby_soul_gem"],
 ["obsidian_gargoyle","Obsidian Gargoyle","obsidian_gargoyle","demon_realm","demon_knight","fly",5,295,39,1.7,1.48,"#352438","#b866ed","greatsword","horns","dread","abyssal_shard"],
 ["shadow_stalker","Shadow Stalker","shadow_assassin","demon_realm","elf","stalker",4,160,32,2.95,1.06,"#231f33","#934cd5","twin_blades","hood","shadow","abyssal_shard"],
 ["abyssal_knight","Abyssal Knight","obsidian_demon_knight","demon_realm","demon_knight","heavy",4,230,29,1.1,1.35,"#2b2631","#b54345","greatsword","horned_helmet","obsidian","abyssal_shard"],
 ["brimstone_brute","Brimstone Brute","hellfire_berserker","demon_realm","monster","heavy",4,260,34,1.75,1.48,"#772f23","#ff6b29","axes","horns","rage","ruby_soul_gem"],
 ["hellfire_warlock","Hellfire Warlock","abyssal_pyromancer","demon_realm","warlock","fire",4,184,31,1.08,1.2,"#49242c","#fd782d","flame_staff","hood","inferno","demon_core"],
 ["soul_reaper","Soul Reaper","kaelen","demon_realm","guardian","boss_spell",5,270,35,1.01,1.5,"#2c354c","#53d5ed","soul_staff","horns","souls","legendary_relic"],
 ["crimson_banshee","Crimson Banshee","vespera","demon_realm","witch","boss_fly",6,400,42,1.3,1.55,"#5a275e","#e15bdf","rift_staff","rift","void","legendary_relic"],
 ["void_eye_beholder","Void Eye / Beholder","void_eye_beholder","demon_realm","warlock","fly_spell",3,118,21,1.0,1.04,"#3d2432","#b34c91","ritual_dagger","hood","curse","abyssal_shard"],
 ["cerberus","Cerberus","brimstone_hound","demon_realm","","charge",5,375,40,2.3,1.7,"#5d2923","#ffae3e","fangs","horns","flame","dragon_fang"],
 ["eclipse_general_malakor","Eclipse General Malakor","demon_general_ignis","demon_realm","royal_captain","boss",7,610,48,1.2,1.7,"#7b3026","#fa6328","greatsword","general","flame","legendary_relic"],
 ["magma_colossus","Magma Colossus","magma_golem","demon_realm","","heavy",5,370,42,0.72,1.66,"#482a26","#ff5b18","fists","none","lava","obsidian_shard"],
 ["plague_lord","Plague Lord","marrow","demon_realm","necromancer","boss_spell",6,460,44,1.08,1.6,"#456747","#90db69","plague_staff","bone","plague","legendary_relic"],
 ["fallen_archangel","Fallen Archangel","regent","demon_realm","fallen_falcon","boss",7,680,49,1.52,1.6,"#373140","#a65bd0","greatsword","falcon","eclipse","legendary_relic"],
 ["abyssal_wyrm","Abyssal Wyrm","abyssal_wyrm","demon_realm","dragon_onyx","boss_fly",7,820,50,2.2,1.6,"#45404a","#db7c57","claws","horns","ash","legendary_relic"],
 ["royal_demon_guard","Royal Demon Guard","royal_demon_guard","demon_realm","royal_pikeman","heavy",6,425,43,1.4,1.45,"#6c2228","#f03b45","spear","horned_helmet","blood","ruby_soul_gem"],
 ["demon_king","THE DEMON KING","demon_king","demon_realm","demon_knight","final_boss",8,1250,62,1.3,2.05,"#351d2c","#ff293c","demon_greatblade","legendary","king","crystal_sword"]
]
const PROTOTYPES:Dictionary={"water_slime":"water_slime","golden_slime":"golden_slime","giant_slime_king":"giant_king_slime","goblin_scout":"goblin_scout","giant_goblin_chief":"giant_goblin_chief","abyssal_demon_grunt":"crimson_spear_fiend","forest_slime":"forest_slime","poison_slime":"poison_slime","fire_magma_slime":"fire_slime","goblin_archer":"goblin_archer","goblin_shaman":"goblin_shaman","goblin_wolf_rider":"goblin_bomber","armored_hobgoblin":"goblin_warrior","risen_skeleton_warrior":"skeleton_footman","skeleton_crossbowman":"skeleton_archer","crypt_zombie":"survival_zombie","cursed_wraith_banshee":"graveyard_ghoul","bone_knight":"undead_knight","shadow_dire_wolf":"shadow_wolf","forest_boar":"horned_minotaur","giant_cave_spider":"cave_spider_queen","rock_golem":"moss_treant","swamp_troll":"bone_reaper","eclipse_gargoyle":"stone_gargoyle","coven_witch":"flying_witch","dark_warlock":"void_warlock","necromancer":"dark_necromancer","hollow_winged_knight":"hollow_sage","frost_wyvern_ice_dragon":"emerald_cave_wyvern","ember_dragon_fire_dragon":"three_headed_ember_hydra","black_onyx_dragon":"black_onyx_dragon","ash_imp":"fire_imp","hellhound":"hellhound","blood_fiend":"blood_bat_fiend","obsidian_gargoyle":"winged_dread_knight","shadow_stalker":"shadow_assassin","abyssal_knight":"obsidian_demon_knight","brimstone_brute":"hellfire_berserker","hellfire_warlock":"abyssal_pyromancer","soul_reaper":"soul_devourer","crimson_banshee":"vespera_rift_mistress","void_eye_beholder":"cursed_cultist","cerberus":"brimstone_hound","eclipse_general_malakor":"demon_general_ignis","magma_colossus":"magma_golem","plague_lord":"marrow_plague_weaver","fallen_archangel":"fallen_falcon","abyssal_wyrm":"ash_stalker","royal_demon_guard":"crimson_spear_fiend","demon_king":"demon_king"}
const ALIASES:Dictionary={"giant_king_slime":"giant_slime_king","crimson_spear_fiend":"royal_demon_guard","fire_slime":"fire_magma_slime","goblin_bomber":"goblin_wolf_rider","goblin_warrior":"armored_hobgoblin","skeleton_footman":"risen_skeleton_warrior","skeleton_archer":"skeleton_crossbowman","survival_zombie":"crypt_zombie","graveyard_ghoul":"cursed_wraith_banshee","undead_knight":"bone_knight","shadow_wolf":"shadow_dire_wolf","horned_minotaur":"forest_boar","cave_spider_queen":"giant_cave_spider","moss_treant":"rock_golem","bone_reaper":"swamp_troll","stone_gargoyle":"eclipse_gargoyle","flying_witch":"coven_witch","void_warlock":"dark_warlock","dark_necromancer":"necromancer","hollow_sage":"hollow_winged_knight","emerald_cave_wyvern":"frost_wyvern_ice_dragon","three_headed_ember_hydra":"ember_dragon_fire_dragon","fire_imp":"ash_imp","blood_bat_fiend":"blood_fiend","winged_dread_knight":"obsidian_gargoyle","shadow_assassin":"shadow_stalker","obsidian_demon_knight":"abyssal_knight","hellfire_berserker":"brimstone_brute","abyssal_pyromancer":"hellfire_warlock","soul_devourer":"soul_reaper","vespera_rift_mistress":"crimson_banshee","cursed_cultist":"void_eye_beholder","brimstone_hound":"cerberus","demon_general_ignis":"eclipse_general_malakor","magma_golem":"magma_colossus","marrow_plague_weaver":"plague_lord","fallen_falcon":"fallen_archangel","ash_stalker":"shadow_stalker","pilot_abyssal_demon_grunt":"abyssal_demon_grunt","kaelen_mirror_mask":"soul_reaper"}
const AUTHORED_MODELS:Dictionary={"water_slime":"res://assets/actors/pilot_water_slime.glb","golden_slime":"res://assets/actors/pilot_golden_slime.glb","giant_slime_king":"res://assets/actors/pilot_giant_slime_king.glb","goblin_scout":"res://assets/actors/pilot_goblin_scout.glb","giant_goblin_chief":"res://assets/actors/pilot_giant_goblin_chief.glb","abyssal_demon_grunt":"res://assets/actors/pilot_abyssal_demon_grunt.glb","forest_slime":"res://assets/actors/b02_07_forest_slime.glb","poison_slime":"res://assets/actors/b02_08_poison_slime.glb","fire_magma_slime":"res://assets/actors/b02_09_fire_slime.glb","goblin_archer":"res://assets/actors/b02_10_goblin_archer.glb","goblin_shaman":"res://assets/actors/b02_11_goblin_shaman.glb","goblin_wolf_rider":"res://assets/actors/b02_12_goblin_wolf_rider.glb","armored_hobgoblin":"res://assets/actors/b02_13_armored_hobgoblin.glb","risen_skeleton_warrior":"res://assets/actors/b03_14_risen_skeleton_warrior.glb","skeleton_crossbowman":"res://assets/actors/b03_15_skeleton_crossbowman.glb","crypt_zombie":"res://assets/actors/b03_16_crypt_zombie.glb","cursed_wraith_banshee":"res://assets/actors/b03_17_cursed_wraith_banshee.glb","bone_knight":"res://assets/actors/b03_18_bone_knight.glb","shadow_dire_wolf":"res://assets/actors/b04_19_shadow_dire_wolf.glb","forest_boar":"res://assets/actors/b04_20_forest_boar.glb","giant_cave_spider":"res://assets/actors/b04_21_giant_cave_spider.glb","rock_golem":"res://assets/actors/b04_22_rock_golem.glb","swamp_troll":"res://assets/actors/b04_23_swamp_troll.glb","eclipse_gargoyle":"res://assets/actors/b04_24_eclipse_gargoyle.glb","coven_witch":"res://assets/actors/b05_25_coven_witch.glb","dark_warlock":"res://assets/actors/b05_26_dark_warlock.glb","necromancer":"res://assets/actors/b05_27_necromancer.glb","hollow_winged_knight":"res://assets/actors/b05_28_hollow_winged_knight.glb","frost_wyvern_ice_dragon":"res://assets/actors/b05_29_frost_wyvern_ice_dragon.glb","ember_dragon_fire_dragon":"res://assets/actors/b05_30_ember_dragon_fire_dragon.glb","black_onyx_dragon":"res://assets/actors/b05_31_black_onyx_dragon.glb","ash_imp":"res://assets/actors/b06_32_ash_imp.glb","hellhound":"res://assets/actors/b06_33_hellhound.glb","blood_fiend":"res://assets/actors/b06_34_blood_fiend.glb","obsidian_gargoyle":"res://assets/actors/b06_35_obsidian_gargoyle.glb","shadow_stalker":"res://assets/actors/b06_36_shadow_stalker.glb","abyssal_knight":"res://assets/actors/b07_37_abyssal_knight.glb","brimstone_brute":"res://assets/actors/b07_38_brimstone_brute.glb","hellfire_warlock":"res://assets/actors/b07_39_hellfire_warlock.glb","soul_reaper":"res://assets/actors/b07_40_soul_reaper.glb","crimson_banshee":"res://assets/actors/b07_41_crimson_banshee.glb","void_eye_beholder":"res://assets/actors/b07_42_void_eye_beholder.glb","cerberus":"res://assets/actors/b07_43_cerberus.glb","eclipse_general_malakor":"res://assets/actors/b08_44_eclipse_general_malakor.glb","magma_colossus":"res://assets/actors/b08_45_magma_colossus.glb","plague_lord":"res://assets/actors/b08_46_plague_lord.glb","fallen_archangel":"res://assets/actors/b08_47_fallen_archangel.glb","abyssal_wyrm":"res://assets/actors/b08_48_abyssal_wyrm.glb","royal_demon_guard":"res://assets/actors/b08_49_royal_demon_guard.glb","demon_king":"res://assets/actors/b08_50_demon_king.glb"}
const PILOT_MODELS:Dictionary={"water_slime":"res://assets/actors/pilot_water_slime.glb","golden_slime":"res://assets/actors/pilot_golden_slime.glb","giant_slime_king":"res://assets/actors/pilot_giant_slime_king.glb","goblin_scout":"res://assets/actors/pilot_goblin_scout.glb","giant_goblin_chief":"res://assets/actors/pilot_giant_goblin_chief.glb","abyssal_demon_grunt":"res://assets/actors/pilot_abyssal_demon_grunt.glb"}
static var _records:Dictionary={}
static var _legacy:Dictionary={}
static func _load()->void:
 if not _records.is_empty():return
 for i in range(ROWS.size()):
  var r:Array=ROWS[i]
  var path:String="" if str(r[4]).is_empty() else "res://assets/actors/"+str(r[4])+".glb"
  var row:Dictionary={"number":i+1,"id":r[0],"name":r[1],"legacy_kind":r[2],"biome":r[3],"model":path,"role":r[5],"tier":int(r[6]),"hp":float(r[7]),"atk":float(r[8]),"speed":float(r[9]),"scale":float(r[10]),"tint":Color(str(r[11])),"emission":Color(str(r[12])),"weapon":r[13],"crown":r[14],"aura":r[15],"loot_key":r[0],"loot_item":r[16],"realm":"demon" if i==5 or i>=31 else "main","prototype_id":PROTOTYPES[r[0]],"authored_model":AUTHORED_MODELS[r[0]],"batch":1 if i<6 else (2 if i<13 else (3 if i<18 else (4 if i<24 else (5 if i<31 else (6 if i<36 else (7 if i<43 else 8))))))}
  _records[r[0]]=row
  _legacy[r[2]]=r[0]
static func get_record(id:String)->Dictionary:
 _load()
 id=canonical_id(id)
 var row:Dictionary=_records.get(id,{})
 if row.is_empty():return row
 row=row.duplicate()
 var path:String=AUTHORED_MODELS[id]
 if ResourceLoader.exists(path):
  row.model=path
  row.pilot=true
  row.authored=true
 else:row.authored=false
 return row
static func by_legacy(kind:String)->Dictionary:
 _load();return get_record(str(_legacy.get(kind,"")))
static func all_records()->Array:
 _load()
 var result:Array=[]
 for id in _records:result.append(get_record(id))
 return result
static func ids_for_biome(biome:String)->Array[String]:
 _load()
 var ids:Array[String]=[]
 for id in _records:
  if _records[id].biome==biome:ids.append(id)
 return ids

static func canonical_id(id:String)->String:return str(ALIASES.get(id,id))
static func migrate_defeats(saved:Dictionary)->Dictionary:
 var result:Dictionary={}
 for id in saved:
  var key:String=canonical_id(str(id))
  if not get_record(key).is_empty():result[key]=saved[id]
 return result
