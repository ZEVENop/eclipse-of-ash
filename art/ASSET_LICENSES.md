# Eclipse Blade — rigged actor asset provenance (Batch 2)

The following third-party models are **Quaternius**, originally released as CC0 1.0 Universal; the creator's individual public Poly Pizza asset pages explicitly mark **Public Domain (CC0)**. All meshes in this table are source meshes, not original sculpting or copied game IP. The seven exact binary GLBs were downloaded from the public URLs linked in their respective creator pages. Their SHA-256 hashes and byte lengths are pinned in `art/rigged_sources.json`. The license permits public redistribution, modification and commercial use. For license text see https://creativecommons.org/publicdomain/zero/1.0/legalcode.

The source models' actual skeletal skins, weighted geometry and named animation channels are retained. `art/rigged_variants.py` adds original 128px weathered PBR textures, palette changes, metric root transforms (troll barkeeper is an enlarged adult Farmer, not the rejected cartoon Yeti), selected original forged equipment meshes (helmet, weapon, chest icon, iron prosthesis, horse tack). It does not build any new organic anatomy. Roles listed as variants are intentionally the same source mesh with scale/palette/weapon changes, not uniquely sculpted new characters. The bespoke mounted-idle bone animation is original to this project; hero, mage, elf and dwarf each preserve their licensed rig and have a real Mounted_Idle clip. Hero and armored variants carry mutually exclusive Sword (wrist drawn) and SheathedSword (chest-weighted rear diagonal) nodes; game-side visibility selects one.

| Game asset(s) | Creator source | License |
|---|---|---|
| goblin_scout, goblin_warrior | [Orc by Quaternius](https://poly.pizza/m/5vO2YJsPEf) | CC0-1.0 |
| shaman | [Wizard by Quaternius](https://poly.pizza/m/o87Upt5uHX) | CC0-1.0 |
| undead | [Skeleton by Quaternius](https://poly.pizza/m/wODZYCgX5Z) | CC0-1.0 |
| hero_rigged, guardian, fallen_falcon, dwarf, monster, demon_knight | [King by Quaternius](https://poly.pizza/m/I1gTjmuK2m) | CC0-1.0 |
| necromancer, hollow_sage, riel, witch, warlock, mage, elf | [Hooded Adventurer by Quaternius](https://poly.pizza/m/y9KWOVG21R) | CC0-1.0 |
| villager, gnome, troll | [Farmer by Quaternius](https://poly.pizza/m/7pn3R6hPvE) | CC0-1.0 |
| horse_rigged | [Horse by Quaternius, September 7 2021](https://poly.pizza/m/qvTrSG9pZF) | CC0-1.0 |
| greatsword_fpp | Original manufactured geometry and texture, `art/rigged_variants.py` | project original |

## Reproduce & verify

```bash
python3 -m pip install numpy scipy Pillow
bash art/build_rigged_assets.sh
# Or keep a reusable validated source cache:
bash art/build_rigged_assets.sh /tmp/eclipse-source-cache
```

No private ZIP, account, GitHub secret, local-only workspace path, or paid source pack is required. The pinned CC0 originals are vendored as art/rigged-cc0.zip; the script verifies SHA-256 and byte size before generating the models, so a CDN block does not prevent CI builds. It falls back to the verified public URL only when the archive is absent. Generated GLBs are self-contained, including source skins and animations. The older `hero.glb`, `enemy.glb`, `wizard.glb` and `horse.glb` are untouched and retain the independent attribution in `art/actors_attribution.md`.

The newly downloaded Quaternius Bestiary and Fantasy Races packs have a newer **QAL v1.0** license that forbids asset redistribution; they were not used or included. Quaternius witch and animated wizard uploads marked CC BY were also excluded from this CC0-only batch. The supplied Mint model pack was inspected; the creator's catalog states CC0 but the supplied meshes are static (zero joints and zero animations), so none were substituted for verified rigged actor variants without fitting and testing a real skeleton.

## Additional original equipment & private audio
The Black Swordsman wears original geometry-based folded black cloak with thickness, manufactured skull-shaped belt/knee badges, and forged helm. The Fallen Falcon and Gnome add original forged wing/beak and blue hat props, respectively. These are stylized authored accessories, not third-party copyrighted character models. The optional user-supplied recording has been removed from the project and all v0.5 APK/source distributions. Public GitHub and CI regenerate original procedural ambience. The optional resource hook is nonfunctional without a privately provided track, which the export preset explicitly excludes.

Monster and Demon Knight are additional original manufactured armour variants of the same verified CC0 King skeletal source, with rigidly weighted forged horns, layered shoulder/torso plates and a UV-mapped thick mantle. The animated galaxy cloth shader and its Godot application helper are entirely original project code and require no third-party images.

## Goblin ranks and cave dragons
- `goblin_lv1.glb`–`goblin_lv4.glb`, `goblin_king.glb`: palette/metric and original forged protective accessory variants of [Orc by Quaternius](https://poly.pizza/m/5vO2YJsPEf), CC0-1.0, retaining actual skeletal clips; the King crown is original manufactured geometry.
- `dragon.glb`, `dragon_frost.glb`: [Dragon by Quaternius, July 11 2022](https://poly.pizza/m/VBvzjFIYws), CC0-1.0; actual 27-joint skin with attack, flight, hit and death clips. Dark ember/frost textures are original project variants.
- `dragon_void.glb`: [Dragon Evolved by Quaternius, October 23 2022](https://poly.pizza/m/LlwD0QNUPj), CC0-1.0; actual 46-joint source skin with flying idle/fast flying, headbutt, punch, hit and death. Creator's [official Ultimate Monsters CC0 pack](https://quaternius.com/packs/ultimatemonsters.html) confirms the license. Exact original GLB URLs, SHA-256 and lengths are pinned in `rigged_sources.json` and supplied in the vendored archive.

## v0.8 colossal dragons and companion armour
The large cave dragons use the authentic [Cethiel’s Dragon 3D by Drummyfish/tastyfish](https://blendswap.com/blend/22805), explicitly released CC0-1.0 by its creator; the original 2D source is also CC0. The pinned glTF conversion from [Argorlant’s credited project](https://github.com/Argorlant/forever-practice-yard#credits) preserves the original model, texture, rig and attack/stand/walk/death clips. Additional wing-flight animation uses the same 32-joint skeleton. The source archive and SHA-256 record are included. Aldric, Seren, Riel and Bram use verified CC0 King/Hooded Adventurer source rigs with entirely original specialized manufactured equipment, distinct cloth palettes and mount animations.

## Dire wolf anatomical model (v30)
Daniel Gruginski, Beasts, CC0 1.0 Universal, pinned commit 7158db36ad97b968c861f830185d78c3a39f70d6. See [source and adaptations](quality_v30/WOLF_ATTRIBUTION.md) and [CC0 legal text](quality_v30/Beasts_CC0_LICENSE.txt).

## Forest surface and twig art (v31)
Poly Haven [Tree Small 02](https://polyhaven.com/a/tree_small_02) broadleaf atlas,
[Pine Tree 01](https://polyhaven.com/a/pine_tree_01) needle sprig and bark diffuse/OpenGL normal, [CC0](https://polyhaven.com/license).
Original atlas color+alpha maps were verified against the provider's public API, cropped and masked to intact twig islands, packed into one 512x512 RGBA cutout atlas with color bleed.
The trunk, roots, branching topology, instanced crown planes, LOD geometry, and terrain integration are authored in world/forest_art_v31.gd, not the huge source model binaries.
To rebuild packed textures, run python art/quality_v31/prepare_atlas.py <verified_tree_source_dir> <output_dir> using the source package with tree_small_02/foliage_rgba.png and pine_tree_01/foliage_rgba.png, plus pine bark source maps.

## Ember Hellhound (v32)
Daniel Gruginski, Beasts ZombieWolf, pinned 7158db36ad97b968c861f830185d78c3a39f70d6, CC0 1.0 Universal. Actual source body/rig/twelve clips, original painted charred and emissive adaptation. See art/quality_v32/HELLHOUND_ATTRIBUTION.md and author license.

## Volcanic Ashen Wilds (v33)
Genuine 1K Poly Haven CC0 texture maps: [Rocks Ground 01](https://polyhaven.com/a/rocks_ground_01), [Rock Surface](https://polyhaven.com/a/rock_surface), [Volcanic Herringbone 01](https://polyhaven.com/a/volcanic_herringbone_01), [CC0 license](https://polyhaven.com/license). Diffuse/OpenGL normal/roughness maps verified exact provider API MD5 and byte size. Original irregular closed basalt geometry and matching real structural triangle collisions authored in world/demon_realm_v13.gd.

## Black Onyx anatomical dragon (v34)
Daniel Gruginski Beasts CC0 Dragon, pinned 7158db36ad97b968c861f830185d78c3a39f70d6; author SDF anatomy, skin, wing membrane, fourteen original authored clips. Original local dark ruby/ash palette, native envelope and grounded/airborne mapping; real author flight preserved. Author scripts and license in quality_v34. Local scikit-image polygonizer substitutes for missing Blender OpenVDB on same source distance field.

## Original cobalt Knight (v36)
Owner reference-inspired visual direction: original closed dark plate, gold trim, vivid blue cape and proportioned long blade. No reference character model, animation, screenshot or video pixels copied. Existing original authored Knight mesh, exact skin/rest hierarchy, 26 licensed source clips and authentic weapons refined locally. Source: art/quality_v36/knight_cobalt_v36.py.

## Layered native forest crown and local bark detail (v66)
Original v31 verified CC0 Poly Haven Tree Small 02 / Pine Tree 01 twig cutouts are retained under art/quality_v66. Five overlapping photographed branchlets are resampled and packed into each original 512×512 atlas half. No proprietary imagery or generated model substitution. The same cutout material, mip bleed, original twig card geometry and runtime texture dimensions are retained. The existing verified CC0 bark normal is optionally sampled by the nearest medium tile or high-detail nearby tiles, never under low or adaptive-pressure conditions. Rebuild with `python art/quality_v66/cluster_atlas.py art/quality_v66/verified_single_twig_source.png assets/world/forest_twigs_v31.png`.

## Knight scabbard v68

Poly Haven, Rob Tuytel, [Brown Leather](https://polyhaven.com/a/brown_leather), [CC0](https://polyhaven.com/license). Original stitched edging and pressed tooling on the existing stowed scabbard only; recorded scan source hashes and rebuild instructions are in [art/quality_v68/LICENSE.md](quality_v68/LICENSE.md).

## Anatomical Knight warhorse (v74)
**Horse** by **b2przemo** (BlendSwap asset 76528), [original listing](https://www.blendswap.com/blends/view/76528), [Creative Commons Attribution 3.0 Unported](https://creativecommons.org/licenses/by/3.0/). Original license HTML preserved in [quality_v74/b2przemo_original_license.html](quality_v74/b2przemo_original_license.html). Exact archival conversion from [nrz/ylikuutio pinned tree](https://github.com/nrz/ylikuutio/tree/46229ae44a4339311d01602c5b9a111f530b7322/res/objects/www.blendswap.com/76528_horse); original source only, no project code or other assets reused. Decimated, aligned to the original Quaternius live 50-bind skeleton, skin weights transferred and optimized against genuine source movement phases, original dark coat and tack adapted. See quality_v74/PROVENANCE.md. Attribution is also visible on the in-game title screen and included in export assets.

## Distinct anatomically proportioned Goblin Scout (BN)
Daniel Gruginski, [Goblins](https://github.com/danielgruginski/Goblins), CC0 1.0 Universal, pinned commit 080a8e45e0fda8f1cbb269463bd9bd9b6e658b20. Authentic weighted body, harness, loincloth, wraps, cap, sword and painted UV textures; seven original Eclipse Blade Quaternius-derived animation clips retargeted offline into the author's skeleton, not commercial animation packs. Exact original asset hashes, license, source archive, rebuild script and provenance: art/quality_bn/.
