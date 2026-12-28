# ECLIPSE BLADE — Ashwood Witness
Original animated forest colossus; 1 Blender unit = 1 m; height 24.31 m. Designed as a distant, real, neutral encounter on horseback/foot, not a copied reference and not a replacement for existing Demon or enemies.

## Validated content
| Asset | Triangles | Pre-export vertices | Bones |
|---|---:|---:|---:|
| ashwood_witness_lod0.glb | 14,332 | 8,745 | 20 |
| ashwood_witness_lod1.glb | 5,932 | 3,572 | 20 |
| ashwood_witness_lod2.glb | 3,658 | 2,075 | 20 |

4 material surfaces per LOD, embedded original derived bark texture, vertex colors, alpha-free foliage geometry and emissive eyes. Normal map included in LOD0/1. One identical skeleton/joint order and inverse bind matrix data across all LODs; SHA256 inverse binds 39033128b5ddf6da08e4d89d0035d63ed83f1047d73a185dd7a952518deff96a. Editable blend near asset includes packed textures and keyframes. Use GLB files directly for runtime.

Blender +Z up, +Y forward; glTF/Godot +Y up, -Z forward. Bounds of LOD0 (Blender coordinates): x -6.361 to 6.209; y -3.101 to 2.382; z .0086 to 24.311. Origin on ground midpoint.

GLB clips: Witness_Idle 8s, Witness_Walk 6s, Witness_Awaken 4.8s. Inspect Godot AnimationPlayer names after import; Blender may suffix its own imported action names. Idle and Walk loop, Awaken one shot. All have stationary root. Native re-import plus evaluated mesh sample (41 phases) confirmed walk min skinned foot vertex heights L=.0467m/R=.0033m; peak lift L=1.1254m/R=1.0814m. Neutral sole min L=.0524m/R=.0086m. Walk speed approximately 1.29032m/s in forward world direction. Stance contact moves 4.8m along ground over 3.72s. Blend from idle to walk, drive actor world translation only while walking, and blend to idle before stopping; don't move via animation root as well. Smoothly rotate actor toward waypoint; use near-player trigger 10–11m to stop. Native world slopes may require foot IK/terrain adjustments; flat-plane evaluation does not prove slope stability.

## Runtime integration
- First test a single near model instance. Add one actual actor on existing traversable meadow/outskirts; isolate new feature. Don't modify world sky, enemy roster, demon, horse, story, or old asset mesh files. Keep a stable spawn selected from existing realm sampler, not just a hard-coded height. Root should use exact actual legal_position / height_at / water_surface_at signatures. Sample route and footprint (±4m around path every ~2m), reject water and steep grades. Candidate outskirts of existing meadow z36–58 x offset 24–30 from path_x(z), only if native world checks confirm legal and no story blockers. Do not assume candidate coordinates are safe.
- Use collider segments around ankles/shins, bone-attached where feasible and feet where player/horse can land; omit ground collision layer so actor cannot be mistaken for terrain. Existing player mask1/camera mask2/ground mask4 recommend obstacle layer 1|2 with no ground mask. Actual collision dimensions should match physical bark geometry; do not use huge spherical wall around neutral character. Near player freeze motion to avoid shoving.
- Verify model is physically visible at 80–150m on real travel route, then walk/ride toward it while recording actual in-game actor position, camera frustum and image, and collision response. No forced teleport or fake camera. World giant should move slowly, idle at close range and optionally awaken once for a genuine encounter. Don't call it a boss unless actual combat behavior is implemented.
- Mobile LOD suggestion: <=45m LOD0, 45–150m LOD1, >=150m LOD2. Use hysteresis 5–10m, single actual skinned instance. Swap only mesh on same runtime skeleton when importing confirms bind mappings; otherwise use separate scenes and sync clip/time at switch (one active visible). Do not hide until real camera distance/far plane. Camera far720m in existing project suggests sentinel can be seen well beyond 150m if terrain and fog allow. If phone constraints are tight, default to mid/low and benchmark actual GPU frame times. 4 surfaces per actor not guaranteed 4 draw calls (shadows/additional passes).
- Honest test gates: native Godot import, actual AnimationPlayer track/bone checks, visible horse approach without teleport, collision at leg, one real actor moves over ground and remains grounded, camera and existing enemy tests unchanged, native build/GL preflight; Android device test if available. Blender model-only previews show art, not in-game or mobile performance.

## Rebuild
From giant-prep:
    python make_witness_bark.py ../Eclipse-Blade/assets/world output
    blender -b -t 1 --python build_ashwood_witness.py -- ../Eclipse-Blade/assets/world output
    blender -b -t 1 --python validate_ashwood.py -- output/ashwood_witness_lod0.glb output/animation_samples.json

See source, model-only actual GLB previews, mesh_stats.json and skinned vertex samples in this archive. Current art remains stylized dark fantasy, not guaranteed photoreal AAA.
