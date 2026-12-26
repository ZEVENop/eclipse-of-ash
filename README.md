# ECLIPSE BLADE

Original dark-fantasy open-world action RPG, developed in Godot 4.3 with original and licensed Blender assets.

## Open the current development build

Open `project.godot` in **Godot 4.3**, allow the resource import to finish, then run the project (F5). Runtime models and textures are included. See `art/ASSET_LICENSES.md` and the other attribution documents for the third-party asset licenses.

## Status: CU development checkpoint

- Verified 73/73 native Godot regression tests on the accepted CU source.
- This is an in-development source checkpoint, not a production Android release. Real-device performance and Play Store compatibility testing remain open.
- The new Blender cinematic, Ledger of Night, is being rendered separately and is not yet integrated.
- Only the normal Android player export preset is included. Production signing keys and private recordings are not included.

For Android development, install the official Godot 4.3 Android export templates and configure the Android SDK/JDK in Godot. Do not regenerate the included runtime assets unless intentionally rebuilding artwork.

## Current game systems

Five settlements, a streamed open world, a mountain-top player keep, royal palace, separate hostile fortress, living celestial faces, dragons, monsters, real horse and companion movement, bonfire checkpoints, map/GPS, mobile controls and story progression.

## Source notes

The runtime assets and code derive from the validated CU development checkpoint. Private development notes, superseded render previews, historical internal QA manifests, and the obsolete branch-specific CI workflow are intentionally not published. The root of this repository is the current Godot project; legacy KNIGHTBOUND files do not form part of this working tree. Credit notices are preserved.
