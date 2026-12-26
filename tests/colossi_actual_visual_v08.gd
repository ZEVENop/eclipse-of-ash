extends SceneTree
func _initialize():call_deferred("run")
func run():
 var r=load("res://world/realm.gd").new();root.add_child(r);r.build();preload("res://world/pbr_polish.gd").apply(r)
 var c=load("res://world/cursed_colossi.gd").new();root.add_child(c);c.build(r)
 var cam:=Camera3D.new();root.add_child(cam);cam.current=true;cam.fov=65;cam.far=740
 # Camera proof from behind the keep (inspection viewpoint, not a new road).
 cam.position=c.view_center+Vector3(7,18,-42)
 cam.look_at(c.view_center+Vector3.UP*10.5)
 r.set_time_of_day(23.0);r.update_realm(.016,cam.position)
 for j in range(4):await process_frame
 await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png("res://QA/v08/colossi-rear-world-stone.png")
 c.force_event()
 # Advance the actual animated skeleton timelines without hundreds of
 # software-rendered setup frames; capture the in-game live melee moment.
 for j in range(237):
  c.update(1.0/60,cam.position)
  for record in c.colossi:
   if record.actor.rig.player:record.actor.rig.player.advance(1.0/60)
 for j in range(4):await process_frame
 await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png("res://QA/v08/colossi-rear-world-melee.png")
 print("REAR_DUEL_VISUAL distance ",c.combat_separation," blade gap ",c.closest_blade_distance," clashes ",c.blade_clashes)
 quit()
