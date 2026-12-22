extends RefCounted
var act:=0
var kills:=0
var scouts:=0
var warriors:=0
var undead:=0
var elites:=0
var sigil:=false
var fiend:=false
var warden:=false
var regent:=false
var smith:=false
var ending:=""
var chill:=false
var zone_title:="I · THORNWICK HAMLET · SAFE"
const NAMES = ["I · THORNWICK HAMLET","II · VALLEY OF THE WATCHING STONE","III · STORM ASCENT","IV · THE OBSIDIAN SPIRE"]
func goal() -> String:
	if chill:return "CHILL · Explore freely; all enemy encounters disabled."
	if not smith:return "Speak to the Thornwick alchemist (optional before leaving)."
	if scouts<3:return "Outer Forest · Defeat Lv.1 Scouts (%d/3)" % scouts
	if warriors<2:return "Deep Forest · Defeat Lv.2 Warriors (%d/2)" % warriors
	if not fiend:return "Valley · Parry the Heliac's fireballs and defeat it."
	if undead<2:return "Cave Entrance · Defeat Lv.3 Undead (%d/2)" % undead
	if elites<2:return "Inner Cave · Defeat Lv.4 Guardians (%d/2)" % elites
	if not sigil:return "Collect the Sigil of Iron from the forest."
	if not (warden and regent):return "Ride to the castle. Defeat the Warden and Fallen Falcon."
	return "Choose the fate of the kingdom."
func objective_z() -> float:
	if chill:return -190.0
	if not smith:return -13.0
	if scouts<3:return -85.0
	if warriors<2:return -98.0
	if not fiend:return -68.0
	if not sigil:return -101.0
	if undead<2:return -121.0
	if elites<2:return -145.0
	if not warden:return -183.0
	return -197.0
func defeat(kind:String) -> void:
	kills+=1
	match kind:
		"scout":scouts+=1
		"warrior","shaman":warriors+=1
		"undead":undead+=1
		"elite","necromancer":elites+=1
		"fiend":fiend=true
		"warden":warden=true
		"regent":regent=true
func update(z:float) -> void:
	# Exploration stays completely open in Mission and Chill: no quest-gated walls.
	act=0 if z>-43 else (1 if z>-107 else (2 if z>-172 else 3))
	if z>-43:zone_title="I · THORNWICK HAMLET · SAFE"
	elif z>-79:zone_title="II · VALLEY OF THE WATCHING STONE"
	elif z>-90:zone_title="OUTER FOREST · LEVEL 1"
	elif z>-112:zone_title="DEEP FOREST · LEVEL 2"
	elif z>-128:zone_title="CAVE ENTRANCE · LEVEL 3"
	elif z>-156:zone_title="INNER CAVE · LEVEL 4"
	elif z>-172:zone_title="III · STORM ASCENT"
	else:zone_title="IV · OBSIDIAN CITADEL · BOSS ARENA"
func choose(e:String) -> bool:
	if not (warden and regent):return false
	ending=e
	return true
