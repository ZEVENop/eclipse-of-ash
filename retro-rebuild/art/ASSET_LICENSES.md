# Eclipse Blade — rigged actor asset provenance (Batch 2)

The following third-party models are **Quaternius**, originally released as CC0 1.0 Universal; the creator's individual public Poly Pizza asset pages explicitly mark **Public Domain (CC0)**. All meshes in this table are source meshes, not original sculpting or copied game IP. The seven exact binary GLBs were downloaded from the public URLs linked in their respective creator pages. Their SHA-256 hashes and byte lengths are pinned in `art/rigged_sources.json`. The license permits public redistribution, modification and commercial use. For license text see https://creativecommons.org/publicdomain/zero/1.0/legalcode.

The source models' actual skeletal skins, weighted geometry and named animation channels are retained. `art/rigged_variants.py` adds original 128px weathered PBR textures, palette changes, metric root transforms (troll barkeeper is an enlarged adult Farmer, not the rejected cartoon Yeti), selected original forged equipment meshes (helmet, weapon, chest icon, iron prosthesis, horse tack). It does not build any new organic anatomy. Roles listed as variants are intentionally the same source mesh with scale/palette/weapon changes, not uniquely sculpted new characters. The bespoke mounted-idle bone animation is original to this project; hero, mage, elf and dwarf each preserve their licensed rig and have a real Mounted_Idle clip. Hero and armored variants carry mutually exclusive Sword (wrist drawn) and SheathedSword (chest-weighted rear diagonal) nodes; game-side visibility selects one.

| Game asset(s) | Creator source | License |
|---|---|---|
| goblin_scout, goblin_warrior | [Orc by Quaternius](https://poly.pizza/m/5vO2YJsPEf) | CC0-1.0 |
| shaman | [Wizard by Quaternius](https://poly.pizza/m/o87Upt5uHX) | CC0-1.0 |
| undead | [Skeleton by Quaternius](https://poly.pizza/m/wODZYCgX5Z) | CC0-1.0 |
| hero_rigged, guardian, fallen_falcon, dwarf | [King by Quaternius](https://poly.pizza/m/I1gTjmuK2m) | CC0-1.0 |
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
