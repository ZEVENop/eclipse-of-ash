# Exact remote terrain pad cache

The four established city centers and royal palace are outside the editable central terrain. Each plateau uses the same immutable analytical base value, now computed once as Float64. The original analytical expressions are retained as a fallback. No changed terrain mesh, collision, road, map, props, story, shader or texture data. This reduces redundant repeated trigonometric evaluations during remote settlement construction and physical height queries.

Native real-game test: alternating four warm samples of 45,000 actual points per mode, physical height query upper median 25.015 vs 48.604 ms; analytical terrain 337.863 vs 393.981 ms. All values exactly equal across cached/uncached runs. Physical remote town start grounded and 1.56958m continuous walk. Independent actual desktop Compatibility GL: 24.574 vs 45.509 ms; analytical 328.855 vs 346.914 ms; 1.54736m continuous walk; frozen 563 draws / 515364 primitives identical. Mean RGB difference 0.01452/255; 99th percentile zero, small environmental shader animation remains. No phone FPS or general frame-time claim.

Three earlier trial designs (two face-tree write caches and a castle torch light cap) were rejected because measured performance did not consistently improve. Their original source is retained; raw audit saved separately. No related changes in this candidate.
