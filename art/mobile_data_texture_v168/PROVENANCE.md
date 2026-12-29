# Selective original PBR data texture budget (C116)

This batch changes only 19 import wrappers and makes five existing Fallen Knight GLB image bytes explicit. It changes no original GLB, geometry, skin, animation, materials, color texture, UVs, level, collisions, gameplay, celestial objects or source image resolution. Five previously auto-extracted Knight normal images are literal copies of the original GLB buffer views (with image indices and original SHA256 below), not recomposed or regenerated images.

55 actual loaded candidate data maps were compared. Initial auto detection selected only three; an actual live-material audit proved 16 remaining normal maps were StandardMaterial3D normal_texture-only before explicitly selecting normal encoding. 19 passed conservative independent ETC2 and S3TC decoding criteria. Unsuitable maps remain original. Normal angular thresholds p95 <= 4 degrees, p99 <= 9, PSNR >= 40 dB and p99 channel error <= 8; roughness thresholds PSNR>=40 dB, per-channel PSNR>=37 and p99 channel error <= 8. All original albedo, other data maps and source assets unchanged.

| Actual source asset | Original SHA256 | ETC2 PSNR | S3TC PSNR | GLB embedded image index (if explicit) |
|---|---|---:|---:|---|
|`assets/world/mushroom_cap_normal_v22.png`|`8990f2c71297d5821e0c59d8fb43e3a07411ff30baa5c69758eeaa7111ee2be2`|50.36|47.40|—|
|`assets/pbr/wood_planks_dirt_nor_gl.jpg`|`c4f15283e43a4a1049e52a277ce91702ce7a6e0f67a347e213ea6f293469ae19`|56.75|49.28|—|
|`assets/actors/b05_30_ember_dragon_fire_dragon_Ember scorched obsidian horn V22 keratin normal.png`|`52c926fa10c3e4e659752fcb635bd6f57c779e3dc61380b89ab28f3673031965`|57.83|49.03|—|
|`assets/actors/b05_30_ember_dragon_fire_dragon_Ember magma throat belly V22 keratin normal.png`|`31e873afd709b1c6830189c6bc4042ad9d1928ec2a6fc4ddb45d90c4929fd40f`|51.04|48.08|—|
|`assets/actors/b05_30_ember_dragon_fire_dragon_Ember carbon red lava scales V22 keratin normal.png`|`cb6d1b571d4562a220ce925955447ad2030125c502a1970a4a8901e086b8a3e5`|49.33|46.61|—|
|`assets/actors/b05_30_ember_dragon_fire_dragon_Ember burnt oxblood wing leather V22 membrane tension normal.png`|`9712f3384b445042503cfe18debf1ef3fb06ee5e3b9482249701d038dddeda27`|55.62|49.23|—|
|`assets/actors/b05_29_frost_wyvern_ice_dragon_Ancient glacial ivory horns V22 keratin normal.png`|`d13a97b7b770583e8dc57c5e002a750d657e03e994324953974dedc0cf354d9d`|57.85|49.03|—|
|`assets/actors/b05_29_frost_wyvern_ice_dragon_Frost pale plated underbelly V22 keratin normal.png`|`ec13285dd004d9d981fcace6e83f9c7fb68885b18eb4f2c6ac5155fb3e134554`|51.02|48.07|—|
|`assets/actors/b05_29_frost_wyvern_ice_dragon_Frost glacier slate scales V22 keratin normal.png`|`cd66e29c41b82f1815166253d6c655a735f948f3ff888a43c6544d90163df018`|49.31|46.60|—|
|`assets/actors/b05_31_black_onyx_dragon_OnyxWingRoughness.png`|`4063c58e928d0353ef5904e1d32b34fcdd60bddd6bd45104d2d19348c5673f20`|42.04|47.12|—|
|`assets/actors/b05_31_black_onyx_dragon_OnyxWingNormal.jpg`|`21e8cafe187a3b7e513cf7079682d5f462c3af39570805e532bfc0f6511a04f6`|48.47|45.64|—|
|`assets/actors/b05_28_hollow_winged_knight_b05_28_hollow_winged_knight_worn_steel_normal.png`|`b2a96c8ecbc1ae58e818c4081a4a6f44f422af527ca472862ec77611d3724e7b`|53.31|48.50|—|
|`assets/actors/b05_28_hollow_winged_knight_DemonKnight_trim_honed_normal.png`|`a7360fc32edd543751fce041ec0659d7ab95a7ea6088596f059c3f96f59513c9`|62.29|51.97|—|
|`assets/actors/b05_28_hollow_winged_knight_b05_28_hollow_winged_knight_wing_membrane_normal.png`|`98e5476b755c016f39ef8f919dafa564caeb30688ede8ba946e3d80ef92c194b`|43.56|42.05|—|
|`assets/actors/player_v22/fallen_knight_Knight steel Normal.png`|`d3cbc467586cbd49745f1de0d4c26132e0cfd098f46c7abefe56ca898a99ce2b`|51.36|48.08|0|
|`assets/actors/player_v22/fallen_knight_Fallen_meadow_CC0_normal.jpg`|`090ed3d149a6853fa27c1bcb5c622edcddc36da8f072b53e6f662cc4c6e030c0`|51.79|48.14|24|
|`assets/actors/player_v22/fallen_knight_Knight trim Normal.png`|`e210aa45eaedb5b7c2d080c4a779d685bf1570373aa259c38ef1af3b78bbd29a`|49.92|46.97|4|
|`assets/actors/player_v22/fallen_knight_Knight edge Normal.png`|`ebd20b36b580f2389ff0549896557f20bf8caa36f1aed70a09c937189961dec3`|49.93|46.98|2|
|`assets/actors/player_v22/fallen_knight_Leather Scabbard Normal.png`|`2207644b65375b6dee114d9b85c6920c86a2ead2d9d85401870273652355f3b7`|45.47|43.24|14|

A clean git-archive import reproduced all selected import wrappers and all five explicit source images exactly, and both codec resource SHA256s matched the measured candidate encoders. The original full 5170 C115 source paths changed only the 14 existing wrappers.

Actual controlled desktop GLES 3.2 scene high and the original live Fallen Knight and three dragon close-up views retained exact draw and primitive counts; monitored texture storage 510,396,526 -> 479,901,513 bytes, reduction 30,495,013 bytes. RGB comparison mean <=0.109/255 with p99 <= 2.0. Additional winged Knight original imported model front/back studio views retained 14 draws/9112 primitives, mean RGB differences <0.009/255. The first original live studio winged-boss framing was unusably far (spawned for QA only); replaced by separate controlled original imported GLB views. Not a handset, Android OS or FPS test.
