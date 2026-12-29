extends RefCounted
const EclipseStory=preload("res://story/eclipse_story_v22.gd")
var story=EclipseStory.new()
signal milestone(chapter_changed:bool)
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
var vespera:=false
var marrow:=false
var kaelen:=false
var side_defeats:Dictionary={}
var roster_defeats:Dictionary={}
const PATROL_SLOTS:Dictionary={"scout":3,"warrior":3,"undead":2,"elite":2}
var story_patrols:Dictionary={}
var demon_ignis:=false
var demon_king:=false
var smith:=false
var ending:=""
var chill:=false
var survival:=false
var survival_kills:=0
var survival_target:=60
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
# One canonical chapter order; existing combat counters and boss flags remain
# authoritative so old saves retain every defeated enemy and unlocked area.
func quest_id()->String:
	if survival:return "survival"
	if chill:return "chill"
	if not ending.is_empty():return "complete"
	if not tavernkeeper:return "keeper"
	if not riel:return "riel"
	if scouts<3:return "scouts"
	if warriors<2:return "warriors"
	if not fiend:return "watcher"
	if not sigil:return "seal"
	if undead<2:return "dead"
	if elites<2:return "guards"
	if not rode_storm:return "ascent"
	if not beacon:return "beacon"
	if not warden:return "warden"
	if not vespera:return "banshee"
	if not marrow:return "plague"
	if not kaelen:return "reaper"
	if not regent:return "archangel"
	if not demon_ignis:return "general"
	if not demon_king:return "demon_king"
	return "final"

func goal() -> String:
	var witness:String=story.witness_target(self)
	if not witness.is_empty():
		return "VI · Living Testimony · "+str({"tavernkeep":"Speak with Mara at the Embered Flagon","riel":"Speak with Riel at the Embered Flagon","upgrade_forge":"Speak with Brann at Ironblood Forge"}[witness])
	if not chill and not survival and ending.is_empty():
		if story.awakening_stage==1:return "I · THE NAMELESS · Rise beside the old fire"
		var debt_goal:String=story.Debt.goal(story.debt_phase)
		if not debt_goal.is_empty():return debt_goal
	match quest_id():
		"survival":return "LAST DAWN · All infected cleared. You survived." if survival_kills>=survival_target else "SURVIVE · Reclaim infected towns and graves (%d/%d)"%[survival_kills,survival_target]
		"chill":return "CHILL · Explore freely; all hostile encounters disabled."
		"keeper":return "I · The Missing Names · Speak to Mara at the Embered Flagon"
		"riel":return "I · The Missing Names · Seek Riel in the tavern"
		"scouts":return "II · The Broken Road · Outer Forest scouts (%d/3)"%scouts
		"warriors":return "II · The Broken Road · Deep Forest warriors (%d/2)"%warriors
		"watcher":return "II · The Broken Road · Defeat the Eclipse Gargoyle in the valley"
		"seal":return "II · The King's Seal · Recover the Sigil of Iron in the forest"
		"dead":return "III · The Nameless Dead · Cave Entrance undead (%d/2)"%undead
		"guards":return "III · The Nameless Dead · Inner Cave guardians (%d/2)"%elites
		"ascent":return "III · The Last Oath · Ride the warhorse up Storm Ascent"
		"beacon":return "III · The Last Oath · Light the beacon at Obsidian Keep"
		"warden":return "IV · The Broken Oath · Defeat the Hollow Winged Knight"
		"banshee":return "V · Ashen Road · Enter the Demon Realm; defeat Crimson Banshee"
		"plague":return "V · Ashen Fields · Defeat the Plague Lord"
		"reaper":return "V · Obsidian Spires · Defeat the Soul Reaper"
		"archangel":return "V · Throne Gate · Defeat the Fallen Archangel"
		"general":return "V · Royal Army Plaza · Defeat General Malakor"
		"demon_king":return "V · The Ledger's Keeper · Defeat the Demon King"
		"final":return "VI · The Ledger of Night · Return to the Eclipse Beacon"
		_:return "THE ECLIPSE HAS ENDED · Explore the kingdom"
func quest_lore()->String:
	var witness:String=story.witness_target(self)
	if not witness.is_empty():
		return str({"tavernkeep":"Mara kept a burned muster-roll. At the tavern, record her sworn testimony.","riel":"Riel holds the erased cards. Choose an oath if asked, then record her testimony.","upgrade_forge":"Brann has the royal iron warrant. Visit the forge and record his testimony."}[witness])
	if not chill and not survival and ending.is_empty():
		if story.awakening_stage==1:return "You survived the betrayal. Your name is gone, and your arm feels like iron. Rise; Mara saw the soldiers return."
		var debt_clue:String=story.Debt.lore(story.debt_phase)
		if not debt_clue.is_empty():return debt_clue
		if story.simple_knight and story.guided_start:
			match quest_id():
				"keeper":return "Your crest is burned, your name erased. Mara kept the names of the crown's missing soldiers."
				"riel":return "Mara remembers the coat, not the face. Riel keeps cards that once held the names of the living."
				"scouts":return "The patrols carry the crown's orders. Dismount before them; lock onto one scout at blade's reach. Guard or use Riel's Rune Burst if surrounded."
				"warriors":return "The crown's patrol wears stolen names like medals. Rest before the Deep Forest. If surrounded, tap More > Skills > Rune Burst, then strike."
				"watcher":return "The watcher protects the crown's last honest seal. Lock on and guard its flying bolts; let the old stone's magic turn against it."
				"seal":return "The Watcher has fallen. Follow the road into the Deep Forest; the iron seal may name the hand that betrayed your regiment."
				"dead":return "Aurelian's seal leads where the cave holds soldiers without names. Guard, then strike when they approach."
				"guards":return "The Bone Knight and Necromancer guard the bargain's second half. Rest before entering the inner cave."
				"ascent":return "The old road carried you home. Mount on a safe road and ride the storm to Obsidian Keep."
				"beacon":return "The beacon remembers your oath, not your name. Follow the winding keep road and light the original fire."
				"warden":return "The Oathkeeper once tore the ledger apart. Follow the marked western road to his ruin; lock and guard his spell bolts."
				"banshee":return "Find the Demon Portal. If a caravan blocks its arch, step aside. Beyond the fog, guard the Banshee's bolts."
				"plague":return "The Blighted Roll holds stolen names. Cross the lava bridge; rest at Ashen Refuge. Clear nearby foes first."
				"reaper":return "The Collector of Nameless Souls keeps the lost identities among the Obsidian Spires. The fire at Ashen Refuge is still yours."
				"archangel":return "The false oath guarded the throne gate. Its fallen protector stands between the nameless and the ruined royal city."
				"general":return "The Marshal of the Lost Army made soldiers into names on a ledger. Find his royal army plaza and end the false promise."
				"demon_king":return "The last Keeper waits at the throne. Behind him are the names of the dead and living, not a kingdom worth their sacrifice."
				"final":return "Your name was only one of many. Decide whether to restore them, end the bargain, or inherit its burden."
		if story.guided_start and quest_id()=="scouts":
			return "The road patrols guard the seal. Dismount before the patrol; lock onto one scout and strike at blade's reach. Guard and counter, or use Riel's Rune Burst if surrounded."
	match quest_id():
		"keeper","riel":return "Exiled from the royal order, seek the two people who remember the missing soldiers."
		"scouts","warriors","watcher":return "The road patrols guard Aurelian's seal. Break their line, then challenge the valley watcher."
		"seal","dead","guards":return "The seal carries the old crown's mark. The king's nameless dead guard the road to your ancestral keep."
		"ascent","beacon":return "Your beacon once guided the army home. Rekindle it; it can answer the moon's bargain."
		"warden":return "The Oathkeeper tore apart the ledger. The moon chained him to the breach. Free him to reach the keepers."
		"banshee","plague","reaper","archangel","general","demon_king":return "The demon throne houses the custodians of the stolen names. Defeat each keeper in order."
		"final":return "The throne is empty. Choose whether to destroy the ledger, inherit it, or restore the lost names with sworn witnesses."
	return ""
func objective_z() -> float:
	match quest_id():
		"chill":return 2.0
		"keeper","riel":return -5.5
		"scouts":return -85.0
		"warriors":return -98.0
		"watcher":return -68.0
		"seal":return -101.0
		"dead":return -121.0
		"guards":return -145.0
		"ascent":return -153.0
		_:return -197.0
func patrol_family(kind:String)->String:
	return str({"scout":"scout","warrior":"warrior","shaman":"warrior","undead":"undead","elite":"elite","necromancer":"elite"}.get(kind,""))

func valid_patrol_id(key:String)->bool:
	var bits:PackedStringArray=key.split(":")
	if bits.size()!=2 or not PATROL_SLOTS.has(bits[0]) or not bits[1].is_valid_int():return false
	return int(bits[1])>=0 and int(bits[1])<int(PATROL_SLOTS[bits[0]]) and bits[1]==str(int(bits[1]))

func defeat(kind:String,patrol_id:String="") -> void:
	if survival or chill:return
	var prior:String=quest_id()
	kills+=1
	if not patrol_id.is_empty():
		if not valid_patrol_id(patrol_id) or not patrol_id.begins_with(patrol_family(kind)+":") or story_patrols.has(patrol_id):return
		story_patrols[patrol_id]=true
	match kind:
		"scout":scouts+=1
		"warrior","shaman":warriors+=1
		"undead":undead+=1
		"elite","necromancer":elites+=1
		"fiend":fiend=true
		"warden":warden=true
		"regent":regent=true
		"vespera":vespera=true
		"marrow":marrow=true
		"kaelen":kaelen=true
		"demon_general_ignis":demon_ignis=true
		"demon_king":demon_king=true
		"goblin_king","dragon","dragon_frost","dragon_onyx":side_defeats[kind]=true
	var changed:bool=quest_id()!=prior
	if changed or not patrol_id.is_empty():milestone.emit(changed)
func update(z:float) -> void:
	act=0 if z>-43 else (1 if z>-107 else (2 if z>-172 else 3))
	if z>-43:zone_title="I · THORNWICK HAMLET · SAFE"
	elif z>-79:zone_title="II · VALLEY OF THE WATCHING STONE"
	elif z>-90:zone_title="OUTER FOREST · LEVEL 1"
	elif z>-112:zone_title="DEEP FOREST · LEVEL 2"
	elif z>-128:zone_title="CAVE ENTRANCE · LEVEL 3"
	elif z>-156:zone_title="INNER CAVE · LEVEL 4"
	elif z>-172:zone_title="III · STORM ASCENT"
	elif z>-255:zone_title="YOUR KEEP · OBSIDIAN CASTLE"
	elif absf(z+950)<60:zone_title="EMBERMERE · SANCTUARY"
	elif absf(z+2200)<60:zone_title="MOONWILLOW · SANCTUARY"
	elif absf(z+3550)<60:zone_title="GLOAMREACH · SANCTUARY"
	elif absf(z+4875)<60:zone_title="IRONHOLLOW · SANCTUARY"
	elif z<-5900:zone_title="WITCH CITADEL · FLYING WARLOCKS"
	else:zone_title="THE KINGDOM ROAD"
func all_lords_defeated()->bool:
	return warden and vespera and marrow and kaelen and regent and demon_ignis and demon_king
func boss_epithet(kind:String)->String:
	return str({"fiend":"Watcher of the King's Seal","warden":"The Oathkeeper Bound by the Moon","vespera":"Herald of Stolen Voices","marrow":"Scribe of the Blighted Roll","kaelen":"Collector of Nameless Souls","regent":"Guardian of the False Oath","demon_general_ignis":"Marshal of the Lost Army","demon_king":"Keeper of the Ledger"}.get(kind,"Lord of the Eclipse"))

func story_dialogue(id:String,merchant:Dictionary,class_id:String)->Dictionary:
	return story.page(self,id,merchant,class_id)
func story_reply(id:String,merchant:Dictionary,choice:String)->Dictionary:
	return story.reply(self,id,merchant,choice)
func save_story()->Dictionary:
	var data:Dictionary=story.save_state()
	data["patrols"]=story_patrols.duplicate(true)
	return data
func load_story(data)->void:
	story.load_state(data)
	story_patrols.clear()
	if data is Dictionary and data.get("patrols",{}) is Dictionary:
		for key in data.get("patrols",{}):
			if valid_patrol_id(str(key)) and data.patrols[key]==true:story_patrols[str(key)]=true
	# Before v22 only numerical quest counters were saved. Claim exactly that
	# many stable primary patrol slots to preserve progress without restoring
	# already-counted enemies or imposing an extra grind on an old save.
	var counters:Dictionary={"scout":scouts,"warrior":warriors,"undead":undead,"elite":elites}
	for family in PATROL_SLOTS:
		var found:int=0
		for key in story_patrols:
			if str(key).begins_with(str(family)+":"):found+=1
		var target:int=clampi(int(counters[family]),0,int(PATROL_SLOTS[family]))
		for i in range(int(PATROL_SLOTS[family])):
			if found>=target:break
			var key:String="%s:%d"%[family,i]
			if not story_patrols.has(key):story_patrols[key]=true;found+=1

func can_choose(e:String)->bool:
	if survival or chill or not all_lords_defeated() or not ending.is_empty():return false
	if e=="freedom" or e=="throne":return true
	return e=="covenant" and story.can_covenant(self)
func ending_text(e:String="")->Dictionary:return story.ending_text(self,e)
func choose(e:String) -> bool:
	if not can_choose(e):return false
	ending=e
	story.witness_journey=false
	return true
