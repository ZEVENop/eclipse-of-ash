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
var tavernkeeper:=false
var riel:=false
var beacon:=false
var rode_storm:=false
var zone_title:="I · THORNWICK HAMLET · SAFE"
const NAMES = ["I · THORNWICK HAMLET","II · VALLEY OF THE WATCHING STONE","III · STORM ASCENT","IV · THE OBSIDIAN SPIRE"]
func mission_step()->int:
	if not (tavernkeeper and riel):return 1
	if not (scouts>=3 and warriors>=2 and undead>=2 and elites>=2 and fiend and sigil):return 2
	if not beacon:return 3
	return 4
func goal() -> String:
	if chill:return "CHILL · Explore freely; all hostile encounters disabled."
	if not tavernkeeper:return "1 · Enter The Embered Flagon. Speak to the Barkeeper."
	if not riel:return "1 · Speak to RIEL in the Tavern. Learn magic."
	if scouts<3:return "2 · Outer Forest · Level 1 Scouts (%d/3)" % scouts
	if warriors<2:return "2 · Deep Forest · Level 2 Warriors (%d/2)" % warriors
	if not fiend:return "2 · Valley · Parry the Heliac's fireballs."
	if not sigil:return "2 · Recover the Sigil of Iron in the forest."
	if undead<2:return "2 · Cave Entrance · Level 3 Undead (%d/2)" % undead
	if elites<2:return "2 · Inner Cave · Level 4 Guardians (%d/2)" % elites
	if not rode_storm:return "3 · Mount the warhorse and ride the Storm Ascent."
	if not beacon:return "3 · Reach Gothic Citadel and light the Eclipse Beacon."
	if not (warden and regent):return "MISSION COMPLETE · Optional: challenge Warden and Fallen Falcon."
	return "MISSION COMPLETE · Explore the extended kingdom."
func objective_z() -> float:
	if chill:return -6000.0
	if not tavernkeeper or not riel:return -5.5
	if scouts<3:return -85.0
	if warriors<2:return -98.0
	if not fiend:return -68.0
	if not sigil:return -101.0
	if undead<2:return -121.0
	if elites<2:return -145.0
	if not rode_storm:return -153.0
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
	act=0 if z>-43 else (1 if z>-107 else (2 if z>-172 else 3))
	if z>-43:zone_title="I · THORNWICK HAMLET · SAFE"
	elif z>-79:zone_title="II · VALLEY OF THE WATCHING STONE"
	elif z>-90:zone_title="OUTER FOREST · LEVEL 1"
	elif z>-112:zone_title="DEEP FOREST · LEVEL 2"
	elif z>-128:zone_title="CAVE ENTRANCE · LEVEL 3"
	elif z>-156:zone_title="INNER CAVE · LEVEL 4"
	elif z>-172:zone_title="III · STORM ASCENT"
	elif z>-202:zone_title="IV · OBSIDIAN CASTLE"
	elif absf(z+950)<60:zone_title="EMBERMERE · SANCTUARY"
	elif absf(z+2200)<60:zone_title="MOONWILLOW · SANCTUARY"
	elif absf(z+3550)<60:zone_title="GLOAMREACH · SANCTUARY"
	elif absf(z+4875)<60:zone_title="IRONHOLLOW · SANCTUARY"
	elif z<-5900:zone_title="WITCH CITADEL · FLYING WARLOCKS"
	else:zone_title="THE KINGDOM ROAD"
func choose(e:String) -> bool:
	if not (warden and regent):return false
	ending=e
	return true
