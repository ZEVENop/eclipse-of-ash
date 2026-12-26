extends RefCounted
## Authoritative 50 distinct roster loot tables.
const TABLES := {
 "water_slime": [
  4,
  {
   "slime_gel": 2,
   "water_core": 1
  }
 ],
 "golden_slime": [
  500,
  {
   "slime_gel": 5,
   "golden_gem": 2
  }
 ],
 "giant_slime_king": [
  85,
  {
   "slime_gel": 8,
   "water_core": 3,
   "slime_crown": 1
  }
 ],
 "goblin_scout": [
  10,
  {
   "rusty_dagger": 1,
   "goblin_ear": 1,
   "goblin_scrap": 1
  }
 ],
 "giant_goblin_chief": [
  70,
  {
   "rusty_dagger": 2,
   "goblin_scrap": 5,
   "coin_pouch": 3,
   "rune_stone": 1
  }
 ],
 "abyssal_demon_grunt": [
  18,
  {
   "demon_essence": 2,
   "demon_core": 1
  }
 ],
 "forest_slime": [
  6,
  {
   "slime_gel": 3,
   "treant_core": 1
  }
 ],
 "poison_slime": [
  9,
  {
   "slime_gel": 2,
   "poison_core": 1
  }
 ],
 "fire_magma_slime": [
  12,
  {
   "slime_gel": 2,
   "fire_core": 1
  }
 ],
 "goblin_archer": [
  9,
  {
   "coin_pouch": 1,
   "goblin_ear": 1
  }
 ],
 "goblin_shaman": [
  17,
  {
   "rune_stone": 1,
   "mana_crystal": 1,
   "goblin_ear": 1
  }
 ],
 "goblin_wolf_rider": [
  19,
  {
   "beast_fang": 2,
   "rusty_dagger": 1,
   "coin_pouch": 1
  }
 ],
 "armored_hobgoblin": [
  24,
  {
   "goblin_scrap": 4,
   "rusty_dagger": 1,
   "coin_pouch": 2
  }
 ],
 "risen_skeleton_warrior": [
  12,
  {
   "bone": 2,
   "skull": 1,
   "rusty_dagger": 1
  }
 ],
 "skeleton_crossbowman": [
  14,
  {
   "bone": 3,
   "coin_pouch": 1
  }
 ],
 "crypt_zombie": [
  9,
  {
   "bandage": 2,
   "bone": 1,
   "skull": 1
  }
 ],
 "cursed_wraith_banshee": [
  26,
  {
   "void_orb": 2,
   "skull": 1,
   "sapphire_soul_gem": 1
  }
 ],
 "bone_knight": [
  22,
  {
   "skull": 1,
   "bone": 4,
   "scrap_metal": 3,
   "health_potion": 1
  }
 ],
 "shadow_dire_wolf": [
  11,
  {
   "beast_fang": 2,
   "void_orb": 1
  }
 ],
 "forest_boar": [
  13,
  {
   "beast_fang": 2,
   "bone": 2
  }
 ],
 "giant_cave_spider": [
  25,
  {
   "venom_sac": 2,
   "poison_core": 1,
   "beast_fang": 1
  }
 ],
 "rock_golem": [
  35,
  {
   "gargoyle_stone": 3,
   "mana_crystal": 2
  }
 ],
 "swamp_troll": [
  42,
  {
   "bone": 3,
   "treant_core": 2,
   "venom_sac": 1
  }
 ],
 "eclipse_gargoyle": [
  45,
  {
   "gargoyle_stone": 4,
   "rune_stone": 2,
   "ruby_soul_gem": 1
  }
 ],
 "coven_witch": [
  34,
  {
   "mana_crystal": 2,
   "health_potion": 2,
   "void_orb": 1
  }
 ],
 "dark_warlock": [
  42,
  {
   "void_orb": 3,
   "rune_stone": 1,
   "mana_crystal": 2
  }
 ],
 "necromancer": [
  40,
  {
   "skull": 1,
   "void_orb": 2,
   "rune_stone": 2
  }
 ],
 "hollow_winged_knight": [
  100,
  {
   "rune_stone": 4,
   "mana_crystal": 3,
   "legendary_relic": 1
  }
 ],
 "frost_wyvern_ice_dragon": [
  180,
  {
   "dragon_heart": 1,
   "dragon_scales": 3,
   "sapphire_soul_gem": 2,
   "dragon_fang": 2,
   "dragon_claw": 2,
   "dragon_gem": 1,
   "dragon_armor": 1
  }
 ],
 "ember_dragon_fire_dragon": [
  210,
  {
   "dragon_heart": 2,
   "dragon_scales": 4,
   "ruby_soul_gem": 2,
   "dragon_fang": 3,
   "dragon_claw": 3,
   "dragon_gem": 1,
   "dragon_sword": 1
  }
 ],
 "black_onyx_dragon": [
  300,
  {
   "dragon_heart": 1,
   "dragon_scales": 5,
   "ruby_soul_gem": 1,
   "sapphire_soul_gem": 1,
   "dragon_fang": 2,
   "dragon_claw": 3,
   "dragon_gem": 1,
   "dragon_armor": 1
  }
 ],
 "ash_imp": [
  16,
  {
   "demon_essence": 1,
   "fire_core": 1,
   "abyssal_shard": 1
  }
 ],
 "hellhound": [
  23,
  {
   "demon_essence": 2,
   "beast_fang": 2
  }
 ],
 "blood_fiend": [
  25,
  {
   "demon_essence": 2,
   "dragon_claw": 1,
   "ruby_soul_gem": 1
  }
 ],
 "obsidian_gargoyle": [
  38,
  {
   "obsidian_shard": 3,
   "gargoyle_stone": 2,
   "abyssal_shard": 1
  }
 ],
 "shadow_stalker": [
  43,
  {
   "demon_essence": 3,
   "void_orb": 2,
   "abyssal_shard": 1
  }
 ],
 "abyssal_knight": [
  55,
  {
   "demon_core": 2,
   "obsidian_shard": 3,
   "abyssal_shard": 2
  }
 ],
 "brimstone_brute": [
  62,
  {
   "hellfire_core": 3,
   "demon_core": 2,
   "ruby_soul_gem": 1
  }
 ],
 "hellfire_warlock": [
  53,
  {
   "hellfire_core": 2,
   "mana_crystal": 3,
   "demon_core": 1
  }
 ],
 "soul_reaper": [
  175,
  {
   "void_orb": 4,
   "sapphire_soul_gem": 2,
   "abyssal_shard": 3,
   "legendary_relic": 1
  }
 ],
 "crimson_banshee": [
  135,
  {
   "ruby_soul_gem": 2,
   "void_orb": 4,
   "demon_essence": 4,
   "legendary_relic": 1
  }
 ],
 "void_eye_beholder": [
  65,
  {
   "void_orb": 3,
   "mana_crystal": 2,
   "abyssal_shard": 2
  }
 ],
 "cerberus": [
  100,
  {
   "demon_core": 4,
   "hellfire_core": 3,
   "dragon_fang": 2
  }
 ],
 "eclipse_general_malakor": [
  185,
  {
   "demon_core": 6,
   "hellfire_core": 5,
   "abyssal_shard": 5,
   "legendary_relic": 2
  }
 ],
 "magma_colossus": [
  105,
  {
   "demon_core": 5,
   "hellfire_core": 6,
   "obsidian_shard": 4
  }
 ],
 "plague_lord": [
  130,
  {
   "demon_core": 3,
   "poison_core": 5,
   "venom_sac": 4,
   "legendary_relic": 1
  }
 ],
 "fallen_archangel": [
  230,
  {
   "void_orb": 5,
   "abyssal_shard": 6,
   "sapphire_soul_gem": 3,
   "legendary_relic": 3
  }
 ],
 "abyssal_wyrm": [
  270,
  {
   "dragon_heart": 2,
   "dragon_scales": 4,
   "abyssal_shard": 8,
   "demon_core": 5,
   "dragon_fang": 3,
   "legendary_relic": 3
  }
 ],
 "royal_demon_guard": [
  122,
  {
   "demon_core": 5,
   "obsidian_shard": 5,
   "ruby_soul_gem": 2
  }
 ],
 "demon_king": [
  750,
  {
   "demon_essence": 15,
   "demon_core": 10,
   "abyssal_shard": 12,
   "legendary_relic": 5,
   "eclipse_crown": 1,
   "crystal_sword": 1
  }
 ]
}
