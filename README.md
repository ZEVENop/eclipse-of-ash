# ECLIPSE BLADE

Original dark-fantasy open-world action RPG, developed in Godot 4.3 with original and licensed Blender assets.

## Open the current development build

Open `project.godot` in **Godot 4.3**, allow the resource import to finish, then run the project (F5). Runtime models and textures are included. See `art/ASSET_LICENSES.md` and the other attribution documents for the third-party asset licenses.

## Status: The Debt of Heaven — Simple Quality Development 0.23

- 112/112 native regression scripts passed. Verification includes the original game regressions, guided mission, AI/traffic pacing, animated Fallen Knight, story voices, adaptive detail, guided lighting, and preview memory release. Nearby over-budget ordinary flyers suspend cleanly while original large skyline creatures retain independent motion.
- This is an in-development source checkpoint, not a production Android release. Real-device performance and Play Store compatibility testing remain open.
- New Game opens a guided playable campaign with class selection, NPC conversations, a physical coat-patch quest, GPS, smith reinforcement, and persisted progress. Original world, alternate modes, and existing campaign objectives remain. The separate four-minute The Debt of Heaven cinematic preview is not embedded.
- Guided Story uses the alternate Fallen Knight armor from the original art study, five original previously approved story voice cues, more atmospheric night-ground lighting, adaptive environment details, and freed class-preview meshes on entry to gameplay. The original Cobalt Knight and non-guided modes remain intact. The packed GLB retains geometry, 26 original animation clips, and exact decoded texture pixels; Godot regenerates its embedded texture derivatives on clean import.
- Ivo now stands on the physical walkable verge of the old bridge approach. Real NPC conversation camera and quest approach were checked in native GL; the original hero, path, world geometry, and story remain.
- Guided Story only uses more weathered galaxy stone with its same cobalt/emerald mineral veins, original road geometry, collision and sky. Other modes retain the original material.
- Guided lock camera opens a clearer duel framing for close humanoid enemies while preserving original aiming, wall collisions, first-person switching and non-guided camera behavior.
- Guided Story Kingdom Map shows current quest journal, phase-specific original narrative clues, actual oath and recorded testimonies in the unused right margin. Original map geometry, GPS and touch controls are retained.
- Guided Ivo wears his retained soldier coat, belt and bell, with the same original head, body, rig, voice and eight exact original animation clips. His actual dialogue camera is slightly closer; non-guided outfit remains unchanged.
- Ivo, Mara, Brann and King Aurelian have voice-driven jaw shapes animated from the measured envelopes of their original approved voices. Silent dialogue, cue end and closing return to neutral; rest geometry, original clips and voice audio bytes remain unchanged. This is speech-energy-driven motion, not phoneme-accurate lip sync.
- The complete guided opening has a separate real input-driven 190m walkthrough (no test teleport, actual doors and reward). Bonfire uses feathered living flame ribbons and existing bark texture, and guided NPC portraits use closer framing and a local side key/rim. Original sky, seat collisions and legacy portrait lighting remain.
- Guided scouts patrol the actual forest road; camera-facing lock prefers visible reachable targets. Original solid rail collisions and legacy patrol homes remain. Guided shield faces the locked opponent while moving and camera direction in FPP; actual reflected damage separately tracked. Actual first scout guard and blade, reflection or earned Rune Burst tested by an independent physical input-driven New Game route.
- The guided royal iron seal uses an original modeled, weathered iron signet with brass heraldry and worn enamel, verified in native GL and collected on the actual road after the Watcher encounter. Original pickup location, legacy marker, sky and road remain.
- Actual western Deep Forest road is joined to the central road, dry-bank grade corrected, and a north-side bend preserves the solid Goblin Den while allowing travel. Exact visible arena approaches are included in the road atlas. Actual mounted route from the lit beacon to Warden and real boss combat verified separately.
- The surface portal road now follows the real open end of the castle descent and bends south around both original cursed colossus pinnacles. Actual mounted GPS route, dismount and interaction entering Demon Realm verified; original solid rails, colossi and celestial world remain.
- Guided Demon Realm portal entry saves the safe pocket and preserves the surface checkpoint; explicit return retains the surface bonfire. Real keeper death animation completes before next boss stage, including airborne descent onto legal ground. Native checkpoint and death pacing tests plus actual portal ride, independent Continue and Banshee combat verified.
- Guided Ashen Refuge is a real optional sanctuary, campfire and realm checkpoint. Physical bridge traversal, resting, healing, restored flasks and independent Continue into the real Soul Reaper fight verified. Legacy realm remains unchanged.
- The castle descent south landing now has a real conforming stone apron and matching floor collision. Both actual forward horse GPS and final reverse journey verified, including all three Demon King phases, real portal exit and the Freedom epilogue choice.
- Guided Ashen Wilds retain the original red sky, real floor and every collision. Neutral ash lighting, scanned basalt mineral tones, flowing molten crust, 324 low surface fragments and batched branching fractures improve natural detail. Native GL same-camera draw calls 47/37/80 to 47/32/72; no handset performance claim.
- Heliac Bridge caravan lanes leave the actual central passage clear without removing physical horse and wagon hulls or original rails. Real three-testimony NPC journey, returned horseback and the Covenant epilogue verified using genuine combat-earned save.
- Actual guided Fallen Knight and live class selector share eleven private charcoal/oxblood cloth and tempered steel materials, original GLB and animation/skin/rig unchanged. Same-camera day, dusk and night verified in native GL; original Cobalt and other classes unaffected.
- Guided Thornwick verges now use 168 small original geometric grass and wildflower clusters in three cullable low-cost batches, clear of all roads and registered obstacles. Legacy starts without them; no world, sky or collision change. Same-camera native OpenGL proof shows subtle real flowers.
- Same-material skin draw batching for living citadel crew and royal mounted trainees retains the original meshes, rigs, physical tack and every original union LOD index list. The native GL A/B checks show lower draw counts and unchanged primitive counts without changing sky, flight, horses or rider animations.
- Four actual allied mounts preserve original rigs, tack, seats and physical collisions with exact repeated material batches. Sky actor material LOD restores authored overrides before any surface layout change; batch cache has a bounded strong-reference LRU. Native regression gate checks stale material indices, exact mesh attributes, ride/dismount and stream/cache stress; controlled GL A/B has fewer draws with identical primitive counts. Handset performance remains unverified.
- Guided hamlet verges use existing credited CC0 leafy grass and normal scan with worn green/brown patches, without changing road/terrain geometry, original sky or legacy mode. Actual native frozen GL repeated draw/primitive counts unchanged; 35 physical heights and original render meshes retained. Controlled native software bench showed no slowdown; no handset claim.
- Exact skinned batching eligibility reads native mesh-format metadata to avoid decompressing geometry on repeated streaming checks; original merge retains all decoded channels and LODs. Actual 9 authored meshes/85 surfaces match original decoded layout, invalid nonindexed/custom rejected, native repeat eligibility faster. No handset FPS claim.
- Only the normal Android player export preset is included. Production signing keys and private recordings are not included.

For Android development, install the official Godot 4.3 Android export templates and configure the Android SDK/JDK in Godot. Do not regenerate the included runtime assets unless intentionally rebuilding artwork.

## Current game systems

Five settlements, a streamed open world, a mountain-top player keep, royal palace, separate hostile fortress, living celestial faces, dragons, monsters, real horse and companion movement, bonfire checkpoints, map/GPS, mobile controls and story progression.

## Source notes

The runtime assets and code derive from the validated CU development checkpoint and the verified Simple Test mission update. Private development notes, superseded render previews, historical internal QA manifests, and the obsolete branch-specific CI workflow are intentionally not published. The root of this repository is the current Godot project; legacy KNIGHTBOUND files do not form part of this working tree. Credit notices are preserved.
