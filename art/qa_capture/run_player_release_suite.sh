#!/usr/bin/env bash
# Run on frozen integrated source after single successful 4.3 editor import.
set -euo pipefail
ROOT="${WORKSPACE_ROOT:?}"
P="${1:?Frozen project}"
O="${2:?Output logs}"
G="$ROOT/toolchain/Godot_v4.3-stable_linux.x86_64"
mkdir -p "$O"
tests=(
 staged_boot_v22 player_migration_v22 player_fall_v22 player_survival_v22
 story_campaign_v22 story_save_roundtrip_v22 story_intro_v22
 npc_dialogue_v20 npc_context_labels_v22 skyward_waygates_v22
 class_selector_v22 hud_presentation_v22 mobile_render_profile_v46 mobile_viewport_v20 mobile_controls_v20 mobile_pointer_cancel_v47
 forged_heroes_v22 hero_wanderer_v22 hero_face_asset_v22
 combat_weighted_v22 knight_cobalt_v36 knight_warhorse_v37 knight_mantle_v38 knight_fuller_v42 knight_relief_v49 combat_classes_v22 hero_party_dragon_v49 combat_forged_classes_v22 combat_defense_v22
 gait_frame_independent_v22 camera_locomotion_v22 camera_quadruped_v23 camera_escape_v24 enemy_combat_motion_v22 wolf_art_v30 hellhound_art_v32
 dragon_ground_strike_v22 dragon_detail_v44 dragon_lair_spawn_v44 onyx_art_v34 demon_spires_v33 sky_contact_v22 actor_material_lod_v22 dragon_material_lod_v22 dragon_flight_cache_v22
 environment_batching_v22 frozen_colossus_render_v43 spire_art_v39 cathedral_facade_v40 environment_detail_v22 forest_art_v31 environment_presentation_v22
 citadel_study_v22 citadel_bedrock_v52 traversal_surfaces_v19 terrain_partition_v41 wilderness_ground_v24 wilderness_microdetail_v29 storm_region_v25 galaxy_road_v19 daylight_presentation_v45 celestial_realism_v13 lunar_demons_v50 demon_knight_art_v50 sky_crew_v19
 monster_rebuild_v22 monster_imported_lods_v22 hero_monster_asset_dependencies_v22 monster_roster_v14 wilderness_roster_v21
 world_stream_v20 stream_smooth_v21 smooth_v21
)
# Allow selecting a subset and resuming after the first exact failure.
if [ "$#" -gt 2 ];then tests=("${@:3}");fi
failed=0
for name in "${tests[@]}";do
 if [ ! -f "$P/tests/$name.gd" ];then
  echo "MISSING TEST $name";failed=$((failed+1));continue
 fi
 W="$O/$name";mkdir -p "$W"/{home,cache,data,config}
 args=()
 if [ "$name" = class_selector_v22 ];then args=(-- --v22-authored-only);fi
 set +e
 HOME="$W/home" XDG_CACHE_HOME="$W/cache" XDG_DATA_HOME="$W/data" XDG_CONFIG_HOME="$W/config" timeout 300 "$G" --headless --path "$P" --script "$P/tests/$name.gd" "${args[@]}" 2>&1 | awk '/PASS|FAIL|RESULT|METRIC|SCRIPT ERROR|Parse Error|No loader found|Failed to load|Assertion failed|^WARNING:|^Godot Engine/{print;fflush()}' > "$W/log.txt"
 result=${PIPESTATUS[0]}
 set -e
 if [ "$result" -ne 0 ] || grep -qE 'SCRIPT ERROR|Parse Error|No loader found|Failed to load script|Assertion failed|_FAIL' "$W/log.txt";then
  echo "FAIL $name exit=$result";tail -10 "$W/log.txt";failed=$((failed+1))
 else
  echo "PASS $name";grep -E 'RESULT|PASS$' "$W/log.txt"|tail -2 || true
 fi
done
echo "PLAYER_RELEASE_SUITE_RESULT failures=$failed tests=${#tests[@]}"
test "$failed" = 0
