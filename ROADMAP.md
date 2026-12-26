# Eclipse Blade — Requested changes and checks
## Preserve without rebuild
- [x] Existing Thornwick street layout and cobblestone, starry violet sky, Blinking Sun/Moon, Eye Mountain, Heliac bridge, warhorse, **cliffside castle/arch/cathedral GLBs**.
- [x] Existing branch history; main branch unchanged.
## Batch 1: mobile urgent fixes
- [x] Safe village, no monster spawning/chasing into town, four noncombat villagers, all five hostile tiers placed outside, freely traversable road.
- [x] Heavy walk 1.85 m/s, sprint 5.5, acceleration/deceleration, analog joystick + sprint lock; animation timing placeholders until rig import.
- [x] CharacterBody3D capsule collision, terrain floor, jump gravity/is_on_floor; actual sphere-cast SpringArm3D camera; horizontal/vertical look, ±65° pitch, FPP/TPP & weapon view, Lock.
- [x] Rounded mobile buttons with Guard/Parry, jump, heavy, skill placeholders; hidden keyboard hints; pause/quality/toggle controls.
- [x] Yellow GPS, full map with 8 existing zone pins, distance and custom waypoint; update map as world expands.
- [x] Mission and Chill (enemy-free), water ripple/puddles, varied warm/cool lights, wet stone, camera wall colliders, cave landmarks.
- [x] Branding ECLIPSE BLADE; boot intro immediate skip; stretch/expand. User's actual phone rerun pending.
- [ ] Measure 30–60 fps on physical midrange phone; not inferred from software renderer.
## Batch 2: licensed assets / animation
- [ ] Verified CC0 rigged sources and actual imported GLBs; hero rig/clips, coat/armor/skull accessories, ~2.2m diagonal sword, FPP rig, optional Mage/Elf/Dwarf, NPCs/goblin/forest/cave/bosses/witches, horse.
- [ ] RIEL, Troll, Gnome (bell tower), and villager rigs; app icon Wolf-Beast blood-red moon.
- [ ] Preserve existing castle/bridge/celestial assets. Improve props and village interiors without changing beloved cliff castle.
- [ ] Add five villages including existing Thornwick; Witch Citadel flying witch/warlock only; 500m chunk streaming and 6–12km explorable scale, verify route. 
## Batch 3: gameplay depth
- [ ] Enterable Tavern, Alchemist Cottage, Forge, Bonfire/shrine and dialogue/rest/upgrade/save, RIEL skills unlock.
- [ ] HP/Mana/Stamina, 3 skills (Eclipse Slash, Shadow Dash, Emerald Rune Burst), cooldown/mana/VFX/SFX, ranged hold-to-aim classes, necromancer projectiles/parry.
- [ ] Mission chain Tavern/RIEL → forest/cave & Heliac → mounted ascent/castle beacon; free exploration regardless objective; GPS.
- [ ] Hitstop, sparks, damage numbers, camera shake; original royalty-free BGM fallback & optional user-supplied file hook `res://audio/bgm_golden_brown.ogg` (do not redistribute unlicensed music); sound cues and settings.
- [ ] Android CI on Godot 4.3 with native debug APK, actual import/runtime/test results, physical phone feedback; report limitations honestly.

## v0.4 integration evidence
- Actual 6.2 km corridor and five sanctuary labels including Thornwick are implemented; 12 × 500m chunk positions and ≤3 active regions verified (not 12 km and not dense AAA level coverage).
- Verified rigged assets, skeletal mount pose, interior and magic integration tested; actual 4.3 OpenGL integration smoke passed 38 before final minor art refinements.
- All key bug fixes completed in code, and source lists which exact details remain to verify on a physical phone; see QA_REPORT.md.
