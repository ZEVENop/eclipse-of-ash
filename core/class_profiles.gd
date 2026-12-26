extends RefCounted
## Four playable origins. "swordsman" stays as the internal save/combat key
## for Knight, so existing worlds, progression and inventory remain portable.
const ORDER := ["swordsman","mage","elf","dwarf"]
const PROFILES := {
	"swordsman":{"name":"Knight","title":"Oathbound Vanguard","role":"VANGUARD","accent":"#cfaa78","description":"A steadfast warrior clad in weathered armor. Keep your footing, guard the enemy’s blows, and answer with decisive sword strikes.","hp":100.0,"damage":38.0,"agility":1.0,"mana":100.0,"melee":1.0,"weapon":"Longsword + heater shield · 7 STA","ability":"Giant Golden Slash · Five golden blades"},
	"mage":{"name":"Mage","title":"Pilgrim of the Veil","role":"SORCERER","accent":"#baa4da","description":"An itinerant scholar of ancient magic. Keep enemies at a distance, using deep reserves of mana to devastate groups.","hp":85.0,"damage":27.0,"agility":1.0,"mana":140.0,"melee":1.0,"weapon":"Arcane staff · 5 MP per cast","ability":"Arcane Explosion · Wide area spell"},
	"elf":{"name":"Elf","title":"Warden of the Wilds","role":"RANGER","accent":"#a0b78b","description":"A swift woodland ranger. Control the battlefield with precise arrows, quick movement and volleys from beyond a blade’s reach.","hp":90.0,"damage":22.0,"agility":1.18,"mana":90.0,"melee":1.0,"weapon":"Longbow · 4 STA per arrow","ability":"Arrow Rain · Volley from above"},
	"dwarf":{"name":"Dwarf","title":"Guardian of Stoneforge","role":"GUARDIAN","accent":"#bd967c","description":"A stout mountain guardian. Endure the heaviest blows and strike with a heavy battle axe, trading speed for strength.","hp":120.0,"damage":43.7,"agility":0.9,"mana":90.0,"melee":1.15,"weapon":"Battle axe · 7 STA per strike","ability":"Earth Slam · Jump and crack the ground"}
}
static func normalize(key:String)->String:
	var clean:=key.strip_edges().to_lower().trim_prefix("class_")
	return clean if ORDER.has(clean) else "swordsman"
static func get_profile(key:String)->Dictionary:
	return PROFILES[normalize(key)]
