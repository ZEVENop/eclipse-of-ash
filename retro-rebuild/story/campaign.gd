extends RefCounted
var act:=0
var kills:=0
var sigil:=false
var fiend:=false
var warden:=false
var regent:=false
var smith:=false
var ending:=""
var chill:=false
const NAMES = ["I · THORNWICK HAMLET","II · VALLEY OF THE WATCHING STONE","III · STORM ASCENT","IV · THE OBSIDIAN SPIRE"]
func goal() -> String:
	if chill: return "CHILL · Explore, ride and speak to the villagers."
	match act:
		0: return "Defeat the three ashborn (%s/3). Speak to the alchemist." % mini(kills,3)
		1: return "Deflect the fiend's fireballs. Recover the Sigil of Iron."
		2: return "Ride the cliff road into the storm. Reach the obsidian gate."
		_: return "Defeat the Astral Warden and the Hollow Regent."
func defeat(kind:String) -> void:
	kills+=1
	if kind=="fiend":fiend=true
	if kind=="warden":warden=true
	if kind=="regent":regent=true
func update(z:float) -> void:
	if chill:
		act=0 if z>-42 else (1 if z>-107 else (2 if z>-172 else 3))
		return
	if act==0 and kills>=3 and smith and z<-42:act=1
	elif act==1 and fiend and sigil and z<-106:act=2
	elif act==2 and z<-171:act=3
func choose(e:String) -> bool:
	if not (warden and regent):return false
	ending=e
	return true
