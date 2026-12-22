# Original celestial/landmark assets

All five 3D models and embedded albedo textures were authored as original procedural Blender meshes and raster materials for Eclipse of Ash. Authoring source: `art/cosmic_blender.py`. No reference frame pixels, screenshots, logos, video media, or third-party model/texture files are redistributed in these GLBs. The references informed palette, mood, silhouette, and theme only.

| Asset | Original design | Animation nodes (Godot) |
|---|---|---|
| `assets/cosmic/sun.glb` | Basalt face sculpt, separately formed teeth, molten sinuous coronas | `EyeLeft`, `EyeRight`, `Corona`, `MouthPivot` |
| `assets/cosmic/moon.glb` | Silver-blue lunar stone visage with three elliptical rings | `EyeLeft`, `EyeRight`, `Lunar_Rings`, `MouthPivot` |
| `assets/cosmic/hybrid.glb` | Half ember / half moon stone fiend with fiery and icy corona | `EyeLeft`, `EyeRight`, `Corona`, `MouthPivot` |
| `assets/cosmic/eye_mountain.glb` | Faulted shale peak, swept horns, cavern mouth, green mineral iris | `MountainEye` |
| `assets/cosmic/face_tree.glb` | Twisting moss/bark boughs and root network, ember eyes, carved maw | `TreeEyeLeft`, `TreeEyeRight` |

Blender 4.3.2 glTF exporter encoded original 256² texture images directly into the GLBs. Root pivots are centered (celestials) or base-centered (landmarks), Blender front is -Y, Godot front is +Z. Animate eyelids independently of the baked UV stone/bark surface; a blink may scale each eye pivot's local Y close to zero, keeping surrounding static geometry locked.
