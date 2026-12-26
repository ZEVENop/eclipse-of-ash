Private capture helpers: restore these files into workspace gameplay-capture/
next to v22work and toolchain before using. They are excluded from Android
export. Use the game's real UI and camera via tests/gameplay_record_v22.gd.
Record each isolated test shot to a native Godot MovieWriter AVI, then trim
prep/loading frames using log's GAMEPLAY22 boundaries and verify real decoded
frames and game audio. MovieWriter's 24fps fixed simulation is not evidence
of hardware framerate. Use a normal Player project, never Creator feature.
