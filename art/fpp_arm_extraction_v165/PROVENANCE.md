# C113 first-person arm extraction: exact output, bounded CPU improvement
Base C112 `combat/weapon_geometry_v22.gd`, SHA256 `9c120d2def3c500b58db1805db58e6bbfc131e5beb90bb15e891618da759d771`. No external assets. Optimizes only one-time extraction from actual humanoid rig when a first-person presentation is created. Reuses rest transforms, inverse-transposed normal matrices, inverse local frames, bind indices and wrist names; preserves all vertex/triangle order, weighting, surfaces, original material identities, UV, normals and metadata. Does not claim ongoing frame-rate improvement.
Original=original baseline, then three external candidate variants; all 8 actual rig/weapon/drink cases including original Fallen Knight, legacy Knight, Dwarf, Mage and Elf passed exact comparisons. Selected V3 typed index arrays after native/desktop GL repeat 11 paired alternating trials.
| Case | Native median ms old → new | Desktop GL median ms old → new |
|---|---:|---:|
| fallen_knight drink false | 56.303 → 50.033 | 60.755 → 49.136 |
| hero_rigged drink false | 40.498 → 35.528 | 39.527 → 36.329 |
| dwarf drink false | 35.395 → 31.858 | 33.982 → 30.528 |
| dwarf drink true | 21.876 → 16.994 | 21.296 → 16.602 |
| mage drink false | 14.971 → 12.057 | 12.937 → 10.606 |
| mage drink true | 11.069 → 8.652 | 10.160 → 8.063 |
| elf drink false | 14.649 → 11.886 | 12.982 → 11.036 |
| elf drink true | 12.226 → 10.170 | 10.888 → 8.392 |

These are same-host construction CPU timings (Godot 4.3, native headless and desktop llvmpipe Compatibility GL), not Android hardware, not gameplay FPS. The new regression verifies original C112 mesh-array fingerprints and source material indices for all eight cases, and normal actual Simple Chill view change/walk/return. The fingerprints were reproduced in both native and desktop GL on the original. No original character, geometry, animation, audio or combat content changed.
