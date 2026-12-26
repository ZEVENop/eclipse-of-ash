extends Control
## Paint a real loading screen before the heavier 3D kingdom is assembled.
## The actual menu/class selection and intro still live in main.tscn.
const WORLD_SCENE:="res://main.tscn"
const HEADING_FONT=preload("res://assets/maps/atlas_serif.ttf")
var heading:Label
var status:Label
var bar:ProgressBar
var started:=false
var world_ready:=false
var loading_layer:CanvasLayer
var loading_surface:Control
func _ready()->void:
 mouse_filter=Control.MOUSE_FILTER_STOP
 set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 loading_layer=CanvasLayer.new();loading_layer.layer=200;add_child(loading_layer)
 loading_surface=Control.new();loading_layer.add_child(loading_surface)
 loading_surface.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 loading_surface.mouse_filter=Control.MOUSE_FILTER_STOP
 var bg:=ColorRect.new();bg.color=Color("#090716")
 loading_surface.add_child(bg);bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 var box:=VBoxContainer.new()
 loading_surface.add_child(box);box.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
 box.offset_left=-225.0;box.offset_top=-75.0;box.offset_right=225.0;box.offset_bottom=75.0
 box.alignment=BoxContainer.ALIGNMENT_CENTER
 heading=Label.new();heading.text="ECLIPSE BLADE"
 heading.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
 heading.add_theme_font_override("font",HEADING_FONT)
 heading.add_theme_font_size_override("font_size",42)
 heading.add_theme_color_override("font_color",Color("#d9b77e"));box.add_child(heading)
 var subtitle:=Label.new();subtitle.text="THE LEDGER OF NIGHT"
 subtitle.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
 subtitle.add_theme_font_override("font",HEADING_FONT)
 subtitle.add_theme_font_size_override("font_size",16)
 subtitle.add_theme_color_override("font_color",Color("#b9a78a"));box.add_child(subtitle)
 var spacer:=Control.new();spacer.custom_minimum_size=Vector2(1,12);box.add_child(spacer)
 status=Label.new();status.text="Awakening the kingdom…";status.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
 status.add_theme_font_size_override("font_size",16);status.add_theme_color_override("font_color",Color("#a9a6c0"));box.add_child(status)
 bar=ProgressBar.new();bar.custom_minimum_size=Vector2(330,7);bar.show_percentage=false;bar.max_value=100.0
 var track:=StyleBoxFlat.new();track.bg_color=Color("#252330");track.set_corner_radius_all(2)
 var fill:=StyleBoxFlat.new();fill.bg_color=Color("#bb9661");fill.set_corner_radius_all(2)
 bar.add_theme_stylebox_override("background",track)
 bar.add_theme_stylebox_override("fill",fill)
 box.add_child(bar)
 call_deferred("_request")
func _request()->void:
 await get_tree().process_frame
 var result:=ResourceLoader.load_threaded_request(WORLD_SCENE,"PackedScene",true)
 if result!=OK:
  status.text="Retrying realm load…"
  await get_tree().process_frame
  var scene:=load(WORLD_SCENE) as PackedScene
  _install(scene)
 else:started=true
func _process(_dt:float)->void:
 if not started or world_ready:return
 var progress:Array=[]
 var state:=ResourceLoader.load_threaded_get_status(WORLD_SCENE,progress)
 if not progress.is_empty():bar.value=clampf(float(progress[0])*8.0,0.0,8.0)
 if state==ResourceLoader.THREAD_LOAD_LOADED:
  started=false;world_ready=true
  status.text="Preparing terrain, settlements and sky…";bar.value=8
  call_deferred("_attach")
 elif state==ResourceLoader.THREAD_LOAD_FAILED or state==ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
  started=false;status.text="Loading realm directly…";call_deferred("_fallback")
func _attach()->void:
 await get_tree().process_frame
 _install(ResourceLoader.load_threaded_get(WORLD_SCENE) as PackedScene)
func _fallback()->void:
 await get_tree().process_frame
 _install(load(WORLD_SCENE) as PackedScene)
func _install(scene:PackedScene)->void:
 if scene==null:
  status.text="Realm could not load. Restart the game.";return
 var game:=scene.instantiate()
 if not ("staged_boot" in game) or not game.has_signal("boot_completed"):
  status.text="Realm initialization failed. Restart the game."
  game.free()
  return
 game.staged_boot=true
 game.boot_progress.connect(func(percent:float,detail:String):
  bar.value=percent
  status.text=detail)
 get_tree().root.add_child(game)
 # The game deliberately yields while building, preventing a frozen loading
 # message. Keep the loading CanvasLayer above any newly-created game UI.
 await game.boot_completed
 get_tree().current_scene=game
 queue_free()
