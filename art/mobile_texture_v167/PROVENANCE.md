# Selected desktop/Android GPU texture budget (C115)

All original CC0 source assets, author credits, 1024px dimensions, UVs, meshes, collision, shading parameters and names are unchanged. The only runtime asset changes are the Godot import wrappers below. They use the native S3TC and ETC2 codecs (not a resolution reduction).

| Original asset | Unchanged source SHA256 | ETC2 PSNR dB |
|---|---|---:|
| `assets/pbr/wilderness_v53/leafy_grass_diff_1k.jpg` | `cfa40bc9d9417d1852db8753a8d5917f110c40101179f63543c382e39bc05e4a` | 33.35 |
| `assets/world/forest_bark_v31.jpg` | `5c76836b01c3536fa0e24207b67bf4f3315b53ebe2b4ecc6f08dfcf3f8d74929` | 38.97 |
| `assets/world/forest_bark_normal_v31.jpg` | `05c46455531781b6cf18cae0648cf627f60ee942adaa8bcbfd1592fc2506a9e0` | 42.99 |
| `assets/pbr/demon_v33/rocks_ground_01_rough.jpg` | `cfdf41c4c78634f7fa11666ec39c190eb5f48880efe073fb20e9f243cb4e7398` | 39.11 |
| `assets/pbr/demon_v33/volcanic_herringbone_01_diff.jpg` | `1808e385be9a806a9c3629f3ca85bc92963b9aae922338f2eeab934cfaf4dc15` | 38.44 |
| `assets/pbr/demon_v33/volcanic_herringbone_01_rough.jpg` | `18ce2a617c08a43213cd4fb85b4abc130f82510061fedeb570cf4186595b44bc` | 45.88 |
| `assets/pbr/demon_v33/volcanic_herringbone_01_nor_gl.jpg` | `01e9b01f0168110b24b1ce036d9aeb7ee0658dc1540c8c3b8bd84411b9e78601` | 41.17 |
| `assets/pbr/demon_v33/rock_surface_diff.jpg` | `07edda2bbe4715b01aae2e4bac9f21f204cf4aae37b4733ef01de33281e5e60e` | 37.96 |
| `assets/pbr/demon_v33/rock_surface_rough.jpg` | `ca710d895b01cf323bf00f53194c43504a39d2c964fbfc343c4f45c7d41b10dc` | 42.25 |
| `assets/pbr/demon_v33/rock_surface_nor_gl.jpg` | `c645af7f6a20bf77421765e6f998873834821e1950a3a0a21c5ee9ced32cecc1` | 42.51 |

The original lichen rock remains lossless because its decoded base invariant is specifically verified by the existing MIP114 regression. Five other initial candidates failed conservative albedo/normal quality thresholds and remain unmodified.

The actual desktop Mesa OpenGL ES 3.2 software-rendered original and ETC2-only remap diagnostic matched seven controlled views in geometry draw/primitive counts. The monitored texture memory reduction was 32,855,198 bytes (32,851,102 at the lake), with rendered mean RGB differences below 0.160/255 in the original audit. Source image quality was independently checked by decoding the actual ETC2 payloads. The ten ETC2 image payloads total 8,913,056 bytes, excluding texture resource headers.

This is not an Android OS or physical handset test. The separate desktop packaged-asset test should use the GLES backend when checking the Android ETC2 payload. The original source images needed to reimport other codecs remain intact.

An additional actual controlled Demon Realm entry via the original Talk portal was tested at High and Low using the GLES backend. Original/ETC2 draw and primitive counts matched exactly (847/111011 and 451/109609); memory reduction 32,855,198 bytes; RGB mean differences 0.320 and 0.292 out of 255. This is controlled scene verification, not an uninterrupted playthrough.
