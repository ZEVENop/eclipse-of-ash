# Story NPC v22 anatomy and art provenance

The adult head bases are derived from **Blender Studio Human Base Meshes v1.4.1**, CC0.
Source: https://mirror.blender.org/demo/asset-bundles/human-base-meshes/human-base-meshes-bundle-v1.4.1.zip
Official license listing: https://www.blender.org/download/demo-files/
Official CC0 attribution confirmation: https://projects.blender.org/blender/blender/commit/4c4293010c2e21122b54681cd22556b727efbb11
Downloaded ZIP SHA-256: `811f43accbb31a88266d932f8f5563b2d13586fca0ba2693aad1f5fe582b3515`. Extracted only the relevant adult head and eye geometry; female full-body asset cropped to neck/head, male bust cropped below neck in generator. The original Blender sculpture is not distributed in the game.

The original body/rig/skin animations are the project's existing Quaternius CC0 Farmer, Hooded Adventurer and King derivatives, see ../rigged_sources.json. New silhouettes, hair, skin color/shading, garment textures, brows, beards, leather aprons, pouches and medallions are original generated variants specific to this game. No reference-game mesh, texture or character likeness is used.

## Guided-story returned soldier variation
`ivo_story.glb` extends the actual existing `ivo.glb`: the original head, felt hat, body, skinning, UVs, indices, refined normals and all eight animation clips are unchanged. Two original skinned meshes add a folded midnight-wool remnant coat, leather strap, worn stitches, tarnished belt and a small bell, built by `python art/story_npc_v22/build_story_npcs.py ivo_story` from the project's CC0-derived Ivo model. The unmodified Ivo outfit remains the default for legacy modes. No new third-party art or reference-game content is included.

## Guided Ivo felt-hat and textile refinement
The guided alternate `ivo_story.glb` retains the original model's exact binary accessor prefix, node hierarchy, skin, animation channels, speech-jaw morph and every non-hat mesh. Only the original BlueGnomeHat's three felt/band primitives are gently welded/subdivided from 202 to 808 triangles with the same Head joint and unchanged original UV interpolation; raw original-corner movement is bounded to 0.000075 model units. Three existing authored textile image views (felt, faded band and midnight coat) receive continuous original texture derivatives. Skin, beard/hair, eyes, face, mouth, body, original voice, legacy `ivo.glb`, physical actor and story are untouched. Reproduce with `python art/story_npc_v22/refine_ivo_hat_v118.py <original-guided-ivo.glb> <output.glb>`; the original guided input SHA256 is `37d621430b90c9a1d52eb59e63e0101e9313f0afdfa6476b23d35b3401d0789d` (accepted pre-refinement Git history). No reference-game model or texture used.
