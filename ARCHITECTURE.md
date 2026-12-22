# Medieval Knight RPG MVP — Architecture

Engine: Godot 4.x, GDScript, OpenXR. One shared player rig serves
first-person (FPP) and VR. Retro low-poly 3D with pixel-art textures,
nearest-neighbour filtering, Compatibility renderer for VR performance.

## Folder structure

```text
knight-rpg/
  project.godot
  README.md
  assets/
    textures/        pixel-art textures, nearest filter
    models/          low-poly meshes (glTF)
    audio/
      music/
      ambience/
      sfx/
    fonts/
  scenes/
    main.tscn
    player/
      player.tscn          shared FPP + VR rig
      sword.tscn
      shield.tscn
    world/
      kingdom_hub.tscn
      forest_meadow.tscn
      dark_fortress.tscn
      campfire.tscn
    characters/
      npc.tscn
      enemy.tscn
      horse.tscn
      princess.tscn
      demon_king.tscn
    ui/
      hud.tscn
      quest_tracker.tscn
      dialogue_box.tscn
      pause_menu.tscn
  scripts/
    autoload/
      game_state.gd        play mode, world flags, signals
      save_system.gd
      audio_manager.gd
    player/
      player.gd
      input_provider.gd    keyboard/mouse, gamepad, XR thumbsticks
      combat.gd
      interactor.gd
    world/
      day_night_cycle.gd
      campfire.gd
      zone_trigger.gd
    characters/
      npc.gd
      enemy_ai.gd
      horse.gd
      boss_demon_king.gd
    systems/
      quest_manager.gd
      dialogue_manager.gd
    ui/
      hud.gd
      quest_tracker.gd
  data/
    quests/          quest resources (.tres)
    dialogue/        dialogue resources
  tests/             headless logic tests where practical
```

## State architecture: Mission Mode and Chill Mode

One world, one player, two policies. The mode is never a separate
scene and never duplicates the player.

`GameState` (autoload) owns:

- `play_mode`: `MISSION` or `CHILL`
- `mode_changed(new_mode)` signal, emitted on every toggle
- world flags: princess rescued, demon king defeated, fortress unlocked
- references to quest state, kept separate from play mode

Systems subscribe to `mode_changed` and ask `GameState.is_chill()`:

- Enemy AI: in Chill Mode enemies do not aggro unless damaged.
  Toggling to Chill mid-fight de-aggros enemies, who return home.
  Boss arena forces Mission Mode for the fight.
- Quest tracker and markers: hidden in Chill Mode, progress kept.
  Toggling back restores the same objective.
- Audio: adventure music crossfades to ambient nature and acoustic
  music in Chill Mode.
- HUD: quest panel and markers fade out in Chill Mode. HP and
  stamina stay available but unobtrusive.
- Time: the day/night cycle runs in both modes. Resting at a
  campfire advances time in both modes.

Toggle rules:

- One input action toggles the mode anywhere in free roam.
- Blocked only during dialogue, the boss fight, and cutscenes.
- A short fade and music crossfade sell the transition. No loading,
  no player respawn, position and horse state are untouched.

Quest progression is a separate state machine
(`NOT_STARTED -> ACTIVE -> COMPLETED`) per quest, driven by
`QuestManager`. Chill Mode pauses presentation, never progress.

## Shared FPP + VR player rig

```text
Player (CharacterBody3D)
  CollisionShape3D
  XROrigin3D
    XRCamera3D          FPP camera and VR head, same node
    LeftController (XRController3D)
    RightController (XRController3D)
  SwordMount / ShieldMount
  Interactor (RayCast3D)
```

- VR available: initialise OpenXR, head tracking drives the camera,
  thumbstick locomotion with snap turn and horizon locking on horse.
- No headset: XR off, mouse look rotates the rig, keyboard and
  gamepad drive the same movement code.
- `input_provider.gd` is the only place that knows which device is
  active. Movement, combat and interaction read abstract actions.

## Roadmap

0. Project setup: Godot 4 project, input actions, folder skeleton,
   greybox kingdom hub, GitHub repo.
1. Player + VR/FPP rig: walk, sprint, jump, mouse look, OpenXR
   toggle, comfort options. Test: walk the hub in both modes.
2. World blockout: hub, meadow/forest, fortress exterior, campfire,
   day/night cycle. Test: full map walkable, no falling through.
3. Chill Mode: mode toggle, enemy de-aggro policy, quest UI hide,
   music crossfade, sit/rest at campfire. Test: toggle anywhere.
4. Horse: mount/dismount, walk/trot/gallop, whistle call, VR
   horizon lock. Test: ride hub to forest and back.
5. Combat: sword attack, shield block, HP/stamina, one enemy type
   with aggro rules per mode. Test: win and lose a fight.
6. Quests and NPCs: dialogue, quest tracker, markers, princess
   rescue quest chain, fortress unlock.
7. Demon King boss: arena, attack patterns, defeat flag, ending.
8. Save/load, pause menu, polish pass, export builds (desktop FPP,
   OpenXR VR).

Each module ships as copy-paste-ready scripts with exact editor
setup steps and a test checklist, one module at a time.
