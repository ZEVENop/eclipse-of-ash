# World art assets
All world meshes and albedo textures in `assets/world/` were composed for this project via the original, deterministic Blender Python script `art/world_blender.py` using Blender 4.3.2. There are no downloaded art sources, copied reference-image pixels, proprietary game models, external textures, fonts or sound in this kit. Original texture bitmaps are preserved under `art/world_textures/`; the GLBs are self-contained with embedded PNG images. Reference images inform the general dark medieval palette and art direction only and are not included in the generated runtime assets.

## Import convention
Coordinates below are Godot X/Y/Z bounding dimensions in meters (Godot Y up; playable/front façade oriented towards -Z for house, tower, and shop). Base origin is generally centered horizontally at ground level. The bridge road lies along the Z axis with a deck top at Y=3.01 m; the bridge openings run along X. Placement requires independent collision proxies; the art props are visual meshes only.

| Runtime file | X × Y × Z (m) | Purpose |
|---|---:|---|
| house.glb | 5.45 × 6.15 × 4.69 | Crooked medieval limewash/Oak timber house, slate roof, mullioned lantern/window, masonry foundation/chimney |
| tower.glb | 4.53 × 11.98 × 4.74 | Masonry turret/terracotta spire, Gothic entry arch, carved string courses, pennant |
| bridge.glb | 5.31 × 4.20 × 9.05 | Arched viaduct, stone voussoirs, cobblestone deck, capped parapets |
| potion_shop.glb | 4.43 × 3.38 × 3.33 | Market stall, original glowing bottles, iron cauldron, bubbling potion, candle lanterns |
| cobble.glb | 4.0 × 0.18 × 4.0 | Irregular mossy raised cobblestone tile |
| cliff.glb | 7.18 × 7.9 × 6.04 | Irregular layered rocky crag |
| mushroom.glb | 1.46 × 1.09 × 1.10 | Small cluster of muted purple mushrooms and gills |
| foliage.glb | 1.59 × 0.78 × 1.63 | Modelled fern leaf cluster |

Run: `blender -b -t 4 -P art/world_blender.py` from the project root.

## Additional architectural landmarks
`art/architecture_blender.py` reuses the original deterministic materials and geometry helpers above with new darker masonry, slate, and colored glazing materials. It generates:
- `gatehouse.glb`: open arch portal with real 5.4 m wide × 8.1 m high aperture, layered stone ribbing, individual voussoirs, buttressed end walls, crenellated parapet and crocketed pinnacles. Ground-centered, both faces decorated; Godot +Z front. Overall bounds 12.0 × 12.05 × 4.4 m.
- `cathedral.glb`: original fortified Gothic cathedral nave and tall five-spire keep with carved window surrounds, rose window, stained apertures, string courses, crockets, flying buttresses and turret finials. Ground-centered, Godot +Z front; overall bounds 19.2 × 23.94 × 13.71 m. Visual exterior only. No external imagery, textures, models, or franchise assets.

Rebuild the two additional meshes via `blender -b -t 4 -P art/architecture_blender.py`.
