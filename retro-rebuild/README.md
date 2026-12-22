# Eclipse Blade — Native 4.3 upgrade

A fresh, standalone Godot 4.3 / Blender 4.3.2 dark-fantasy vertical slice, separate from legacy Knightbound. Original textured models, indigo skies, a cobblestone village, bridge, living landmarks, forest and a winding storm ascent. Designed for landscape Android landscape touch controls. Mission and Chill modes. This is an alpha prototype, not a finished AAA release.

## Build
1. Install Blender 4.3.2, Godot 4.3 Standard, Python 3 with numpy and Pillow.
2. The ZIP distribution includes packed GLB models and generated textures/audio. If starting from text-only source, run `bash art/build_assets.sh` from this directory.
3. Open `project.godot` in Godot. Let assets import. Run the main scene.
4. `godot --headless --path . --script tests/smoke.gd` checks model imports, intro beats and skip, mount, first person, sheathing, sword, fireball deflection, campaign gate, ending choice.
5. For an APK, Android SDK platform 34, build tools 34.0.0, Java 17, official Godot 4.3 Android export templates and Android export credentials are needed. Set them in Godot Editor Settings > Export > Android; select the **Android** export preset; export a debug APK. No network permission needed by the game.

## Controls
WASD / direction pad; SPACE / STRIKE; Q / BOLT; E / CANNON; G hold GUARD; SHIFT / ROLL; M / MOUNT; F / TALK; V / VIEW (first/third-person); R / SHEATHE; right-mouse or upper-right swipes rotate camera. Touch buttons are arranged for landscape. Speak to the Thornwick alchemist; defeat the ashborn, deflect the Heliac fiend's fireballs, recover the Iron Sigil, ride to the keep and defeat two bosses. Chill mode lets you explore without combat.

## Structure
- `core/game.gd` scene orchestration and input; `world/realm.gd` topology, lighting and procedural assembly
- `combat/` actor pivot animation, stamina, health, deflection, poise, damage and effects
- `story/campaign.gd` four-act progression, endings; `cutscenes/eclipse_intro.gd` four 75-second narrative beats
- `ui/hud.gd` title, HUD, responsive touch control, cinematic subtitles and ending choice
- `audio/soundscape.gd` synthesized original spatial sound cues
- `art/*blender.py` reproducible Blender source generator; `art/create_sky_audio.py` original sky and audio
- `assets/*` generated and imported runtime assets (see art attribution docs)

## Scope and limitations
Original procedural Blender models with embedded textures and named pivots, rendered in-engine; no reference videos or third-party copyrighted models included. Not a photorealistic Dark Souls recreation: animation rigs are pivot-based, terrain/level collision uses simplified height and obstacle checks, player and enemy behaviors are intentionally compact demo systems. Cutscene is an in-engine storyboard without full character rig/cinematic production. No real Android device or Play Store compatibility tested. Target 30–60 FPS requires physical Android profiling; software-rendered movie duration is not a phone benchmark.

## Batch 1 phone feedback fixes (v0.3)
Thornwick is safe, with four friendly villagers and no mission gate lock. Hostile five-tier packs are outside the town. CharacterBody3D + actual floor collision, jump/gravity, collision SpringArm camera, vertical and horizontal aim, round controls and joystick, real minimap GPS and full route map, wet roads and water ripple, safe Chill exploration. Verify on phone before asserting its FPS. See ROADMAP.md for unfinished stages; original cliff castle architecture remains byte-identical.

## Batch 2–3 integration (v0.4)
Verified-license CC0 rigged humanoid and horse models with AnimationPlayer, staged armor/iron arm, true seated mounted pose, diagonal sword/FPP asset, four class slots. Reused all original castle/bridge/celestial GLBs byte-for-byte. Connected 12 × 500 m streamed terrain chunks (at most 3 active), six-km road corridor, four additional village clusters and a Witch Citadel with flying casters. Enterable pocket Tavern/Cottage/Forge/Shrine, actual wall/floor collision and checkpoint, licensed rigged NPCs, healing/mana/upgrade interactions, RIEL's skills and three-step quest, optional boss roster. Original local soundtrack and conditional personal BGM hook only (no copyrighted recording bundled). Main road remains explorable regardless of quest progress.
The game remains a retro-stylized alpha with compact enemy AI and reusable CC0 model variants, not a finished AAA game. The full 6 km corridor does not have full density of bespoke cities or quests; physical mobile benchmarks and final graphical polish are not established. Some role variants share source skeletons/meshes. See `art/ASSET_LICENSES.md` and `ROADMAP.md`. Run the smoke harness under actual OpenGL (e.g. `LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a godot --rendering-method gl_compatibility --rendering-driver opengl3 --audio-driver Dummy --fixed-fps 60 --script tests/smoke.gd`).

## v0.5 open-world refinement
- Original castle, bridge and celestial meshes preserved; terrain expanded around the route, walkable forest/cave pockets and loop trails, distant mountain LOD rings, instanced vegetation, streams and ruins.
- The extended 500 m chunks provide 450 m physical terrain width, a broad legal exploration area and a maximum of three active chunks.
- Contextual TALK/MOUNT, top utility rail and ARM controls; revised seated animation and diagonally strapped sword; actual furniture and shop collision tests.
- Heliac and castle boss encounters are gated by completed objectives, not invisible walls; freely explore the castle.
- The seven original CC0 actor files are pinned in a small vendored archive so CI does not depend on external model CDN availability. The personal music track is excluded; original sound remains.
