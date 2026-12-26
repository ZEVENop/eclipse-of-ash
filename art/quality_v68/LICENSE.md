# Original Knight scabbard leather (v68)
- Source photographs: Poly Haven, Rob Tuytel, **Brown Leather**, https://polyhaven.com/a/brown_leather — https://polyhaven.com/license (CC0).
- Official source API: https://api.polyhaven.com/files/brown_leather. Exact 1K JPEG files match API byte counts and MD5:
  - albedo 503348 bytes, 080b3bf1372766ff2c7ff121ed07b5e8
  - OpenGL normal 863280 bytes, b63ae0121a415c23d74eed0b07fc6065
  - roughness 686142 bytes, 0f3a0148c8d2d25fbeca67e64e79bca0
- Original newly authored hand-stitched edge and pressed diamond tooling; no proprietary artwork copied.
- Only the existing SheathedSword leather primitive gets new longitudinal UV + one distinct scanned material. Exact positions, indices, skin weights, native 79-bone rig, original 26 clips, visible blade, other mesh surfaces and texture slots preserved. No new surface or draw. Packed three 256x1024 PNG maps; original source photographs retained under art/ and excluded from runtime.
- The final binding uses a very small oblique projection along the scabbard depth to avoid an edge-on zero-area UV. Minimum absolute twice-UV-area across all 128 leather triangles is above 0.000011.
- Rebuild against the original AW source, using this folder as the scan source: python -B scabbard_leather_v68.py PATH_TO_AW_PROJECT PATH_TO_SCAN_SOURCE PATH_TO_OUTPUT.
