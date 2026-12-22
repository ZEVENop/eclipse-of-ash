# Eclipse Blade v0.4 — QA / implementation report
Target: Godot 4.3 stable, Android GL Compatibility, arm64, landscape.
 
## Verified during development
- v0.3 actual OpenGL 4.3 smoke: 23 assertions, safe zone, real jump, physical camera, mount, guard reflection, free travel, etc.; signed APK and GitHub Actions artifact for commit 710bfc4bae26b7ca93da02c5115593a4892ed5b2 passed.
- v0.4 integration OpenGL smoke prior to final accessory/UI refinements: 38 assertions including 6km streaming, Tavern entry and RIEL skills, physical shop collision layer, actual skeletal rider, 3 skills, first person, Witch Citadel actor group.
- Original eight castle/bridge/cliff/sun/moon/eye-mountain GLBs checked byte-identical against previous v0.2 source. All user reference materials remain private/outside repository.
- Actual imported GLBs have licensed skeletal skins and animation clips; the 19 role variants share seven CC0 source models. See art/ASSET_LICENSES.md. The Ultimate Pack supplied static GLBs have no rig or animations and were not misrepresented as rigged; unverified experiments not included.
- Actual 20:9 (1200×540) OpenGL gameplay screenshot full-bleed with circular mobile button hitboxes; Android device verification still required.
- Mounted root offsets aligned to saddle, real Mounted_Idle bone pose (hips and bent thighs), separate back/drawn 2.20m sword, cloak and manufactured badges. Physics capsule and SpringArm, interiors and streaming module smoke checked.
- Private APK may contain the user-supplied personal testing OGG; settings select original royalty-free procedural ambience or provided track when available. Public repository contains no copyrighted recording; source distribution has only the hook.
 
## Remaining genuine limitations
This is a playable retro alpha, not a finished AAA RPG. Physical Android FPS and device-specific installation have not been measured for v0.4. Art/model variants, weapon hit animation timing, camera/input feel, and terrain/house collision need user phone playtest; no claim of visually perfect foot planting, cloth simulation, five bespoke full cities or verified all 185 user checklist entries. Corridor is ~6.2 km long with chunks, not dense AAA open-world production coverage. Mission systems, dialogue, bosses and interiors are compact implementation foundations. Final quality should be iterated with real-device feedback.

## Final frozen v0.4 result
- 39 actual Godot 4.3 GL Compatibility OpenGL assertions passed, **SMOKE PASS**, exit 0, no script/runtime errors; only Mesa V-Sync limitation warning. Additional true capsule collision test physically stopped at the potion-shop counter instead of passing through it.
- Final signed ARM64 APK exported on official Godot 4.3 + Android SDK 34, apksigner v1/v2/v3 success; package com.eclipseblade.game, versionCode 4, versionName 0.4.0-blade.
- Frozen actual engine footage (10s, 960×540/20 fps, H.264/AAC) verified Tavern entry and seated horse near the unchanged castle. Model screenshot confirms diagonal back sword and mounted sitting; detailed physical phone clipping and FPS not yet established.
