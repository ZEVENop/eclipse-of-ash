extends SceneTree
var failures:=0
func _initialize():call_deferred("run")
func frames(n:int)->void:
 for i in n:await process_frame
func check(ok:bool,what:String)->void:
 print(("GRID19_PASS " if ok else "GRID19_FAIL ")+what)
 if not ok:failures+=1
func bounds(grid:Control)->bool:
 var bounds:=grid.get_global_rect()
 var viewport:=grid.get_viewport_rect()
 print("GRID19_BOUNDS ",bounds," viewport=",viewport)
 return viewport.encloses(bounds)
func touch(card:Control,start:Vector2,drag:Vector2)->void:
 var down:=InputEventScreenTouch.new();down.index=0;down.pressed=true;down.position=start;card._gui_input(down)
 if drag!=Vector2.ZERO:
  var move:=InputEventScreenDrag.new();move.index=0;move.position=start+drag;card._gui_input(move)
 var up:=InputEventScreenTouch.new();up.index=0;up.pressed=false;up.position=start+drag;card._gui_input(up)
func run()->void:
 root.size=Vector2i(960,540)
 var g:Node3D=load("res://main.tscn").instantiate()
 root.add_child(g)
 await frames(5)
 g.start_game(false,false)
 await frames(12)
 var ed:Node3D=g.creator_editor
 ed.toggle_edit();ed.open_catalog()
 await frames(4)
 var picker:Control=ed.chooser
 check(picker.visible and not ed.editor_panel.visible and picker.grid.columns==4 and picker.cards.size()==12,"Dedicated 4×3 visual picker replaces popup")
 check(bounds(picker),"16:9 fits viewport")
 root.size=Vector2i(1280,540)
 await frames(5)
 check(bounds(picker),"Ultrawide fits viewport")
 var fully_contained:=true
 for card in picker.cards:
  var card_rect:Rect2=card.get_global_rect()
  for child in card.find_children("*","Control",true,false):
   if child.visible and not card_rect.grow(1).encloses(child.get_global_rect()):fully_contained=false
 check(fully_contained,"Visible card pictures, badges and labels fit inside their card")
 picker.filter.pressed.emit()
 check(picker.item_count==50 and picker.page_count()==5,"Exactly 50 LIVE monsters across five pages")
 var initial:int=picker.selected
 var count:=0
 for p in picker.page_count():
  check(picker.page==p,"DOWN button opens page %d"%(p+1))
  for i in picker.cards.size():
   if not picker.cards[i].disabled:
    if picker.card_pictures[i].texture!=null:count+=1
  if p+1<picker.page_count():picker.next_button.pressed.emit()
 check(count==50,"Each of 50 roster cards has its actual model thumbnail")
 check(picker.selected==initial,"Page arrows never alter asset selection")
 picker.previous_button.pressed.emit();check(picker.page==3,"UP arrow opens previous page")
 var original:int=ed.records.size()
 touch(picker.cards[1],Vector2(12,12),Vector2(25,0))
 check(picker.selected==initial,"Dragging a card does not select")
 touch(picker.cards[1],Vector2(12,12),Vector2.ZERO)
 check(picker.selected==37 and ed.records.size()==original,"Stationary tap selects only; does not place")
 ed.place_aimed()
 check(ed.records.size()==original,"Placement disabled while picker open")
 picker.search.text="Goblin Scout";picker.search.text_changed.emit("Goblin Scout")
 check(picker.item_count==1 and picker.get_item_text(0)=="LIVE · Goblin Scout","Search finds expected real monster")
 picker.use_button.pressed.emit()
 check(not picker.visible and ed.editor_panel.visible,"Use Selected returns to editor")
 ed.place_aimed()
 check(is_instance_valid(ed.selected) and ed.selected.get_meta("creator_actor",false) and ed.selected.get_meta("roster_id","")=="goblin_scout","PLACE creates live chosen Goblin Scout")
 ed.undo()
 g.queue_free()
 await frames(2)
 quit(failures)
