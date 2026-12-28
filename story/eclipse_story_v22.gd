extends RefCounted
## The Debt of Heaven. Original Eclipse Blade campaign writing and persistent
## character choices. No dependence on Creator, difficulty, economy, or scene
## nodes: Game performs the explicit rewards and checkpoints returned here.
const VERSION:int=4
const Debt=preload("res://story/debt_of_heaven_mission.gd")
var debt_phase:int=Debt.INACTIVE
var guided_start:bool=false
var simple_knight:bool=false
# 0 = previous save/legacy (no new awakening), 1 = awakening at fire, 2 = stood up.
var awakening_stage:int=0
# Optional final chapter detour; never changes the required story or world.
var witness_journey:bool=false
const OATHS:Array[String]=["protect","expose"]
const WITNESSES:Dictionary={
 "keeper":"Mara · the burned muster-roll",
 "riel":"Riel · the erased card",
 "gnome":"Ivo · the returned soldier",
 "forge":"Brann · the unmarked iron",
 "king":"Aurelian · the royal confession"
}
var oath:String=""
var witnesses:Dictionary={}

func enabled(c)->bool:
 return not c.chill and not c.survival

func reset()->void:
 oath=""
 witnesses.clear()
 debt_phase=Debt.INACTIVE
 guided_start=false
 simple_knight=false
 awakening_stage=0
 witness_journey=false

func save_state()->Dictionary:
 return {"version":VERSION,"oath":oath,"witnesses":witnesses.duplicate(true),"debt_phase":debt_phase,"guided_start":guided_start,"simple_knight":simple_knight,"awakening_stage":awakening_stage,"witness_journey":witness_journey}

func load_state(data)->void:
 reset()
 if not data is Dictionary:return
 debt_phase=Debt.sanitize(data.get("debt_phase",Debt.INACTIVE))
 guided_start=data.get("guided_start",false)==true
 simple_knight=data.get("simple_knight",false)==true
 var awake=data.get("awakening_stage",0)
 if simple_knight and guided_start and (awake is float or awake is int):
  if awake==1 or awake==2:awakening_stage=int(awake)
 witness_journey=simple_knight and guided_start and data.get("witness_journey",false)==true
 var saved_oath:String=str(data.get("oath",""))
 if saved_oath in OATHS:oath=saved_oath
 var found=data.get("witnesses",{})
 if found is Dictionary:
  for key in WITNESSES:
   if found.get(key,false)==true:witnesses[key]=true

func witness_count()->int:return witnesses.size()

func can_covenant(c)->bool:
 return enabled(c) and c.all_lords_defeated() and witness_count()>=3

func witness_offer(c)->bool:
 return simple_knight and guided_start and enabled(c) and c.ending.is_empty() and c.all_lords_defeated() and witness_count()<3

func witness_target(c)->String:
 if not witness_journey or not witness_offer(c):return ""
 if not witnesses.has("keeper"):return "tavernkeep"
 if not witnesses.has("riel"):return "riel"
 if not witnesses.has("forge"):return "upgrade_forge"
 return ""

func origin(class_id:String)->String:
 match class_id:
  "mage":return "The court struck your name from its college."
  "elf":return "Your bow guarded the road the court abandoned."
  "dwarf":return "Your forge refused the crown's cursed iron."
  _:return "Your crest is scorched. The crown named you a deserter before the moon took your name." if simple_knight and guided_start else "Your shield bore a crown that abandoned its own."

func lesson(class_id:String)->String:
 match class_id:
  "mage":return "Your staff carries Eclipse magic. Cast with space, watch your mana, and dodge before an enemy closes."
  "elf":return "Your bow is your strength. Aim from range, keep moving, and release an arrow before claws reach you."
  "dwarf":return "Your axe hits hard, but its recovery leaves you exposed. Strike when an enemy misses; keep stamina to roll."
  _:return "Face the blow with your shield. Basic slashes spend no stamina or mana; save stamina for heavy blows, guarding and rolls." if simple_knight and guided_start else "Your shield must face the blow. Use the sword when a foe is open, and save stamina for a well-timed roll."

func _key(id:String,merchant:Dictionary)->String:
 if id=="merchant":return str(merchant.get("type","merchant"))
 if id in ["alchemy_vendor","cauldron","outdoor_alchemist"]:return "alchemy"
 return id

func _witness_for(key:String)->String:
 return str({"tavernkeep":"keeper","riel":"riel","gnome":"gnome","upgrade_forge":"forge","king":"king"}.get(key,""))

func _eligible(c,key:String)->bool:
 if not c.ending.is_empty():return false
 match key:
  "tavernkeep":return c.tavernkeeper
  "riel":return c.riel and not oath.is_empty()
  "gnome":return c.fiend
  "upgrade_forge":return c.sigil
  "king":return c.beacon
 return false

func page(c,id:String,merchant:Dictionary,class_id:String)->Dictionary:
 if not enabled(c):return {}
 var key:=_key(id,merchant)
 var line:String=""
 var who:String=""
 var role:String=""
 var options:Array=[]
 var voice:String=""
 match key:
  "tavernkeep":
   who="Barkeeper";role="Mara · The Embered Flagon, former quartermaster"
   if c.ending=="covenant":line="At last I remember every name on my muster-roll. I made up the beds anyway. Tonight, we tell their stories."
   elif c.ending=="freedom":line="The shutters are open at dawn. I cannot remember all the faces I lost, but no other mother will pay that debt."
   elif c.ending=="throne":line="Your seal rules the moon now. Keep your word. There is no feast worth another missing child."
   elif c.all_lords_defeated():line="There are beds made up for the missing. I never stopped making them. Finish this, and let their families sleep."
   elif c.beacon:line="Your keep's beacon burns again. Travelers say the moon flinched. At least someone has dared to answer it."
   elif c.tavernkeeper:line="A man came home wearing a coat I mended. He called me Mother. I knew the stitching, not his face. Riel keeps the names the crown erased."
   else:line=origin(class_id)+" I watched the soldiers come home. One called me Mother. I did not know him. Sit."
  "riel":
   who="Riel";role="Archivist of the Eclipse Cards"
   if c.ending=="covenant":line="My brother's card is no longer blank. His name is Ciran. I had forgotten the sound of it. Thank you."
   elif c.ending=="freedom":line="The cards are silent. My brother is gone, yet no other name will disappear. I will learn how to live with that."
   elif c.ending=="throne":line="The cards answer your seal. Remember that every line was a person, and that power is not permission."
   elif c.all_lords_defeated():line="The moon's keeper is gone. With three living testimonies, the beacon can return the stolen names. You have %d."%witness_count()
   elif c.beacon:line="The seal answered your beacon. The Hollow Winged Knight guards the breach. He tore the king’s ledger apart. The moon bound him in chains."
   elif c.sigil:line="That is not a demon mark. It bears Aurelian's seal. The dead in the cave guard the second half of his bargain."
   elif c.riel:line="The road patrols carry orders in royal ink. Break their line and face the watcher. Its seal will tell us what the crown hid."
   else:line="I turned a card for my brother and found no name. Now another bears your crest and no name. The moon took more than the dead. Let me teach you to resist it." if simple_knight and guided_start else "I turned a card for my brother and found no name at all. The moon took it. Let me teach you to fight what erased him."
   if c.riel and oath.is_empty() and c.ending.is_empty():
    options.append(["story_oath_protect","Protect the living · healing gift"])
    options.append(["story_oath_expose","Expose the crown · 15 gold"])
  "gnome":
   who="Ivo";role="Returned soldier · Bell keeper of the old bridge"
   line="When I came home, my mother shut the door. I still remember her. If your name is gone too, do not believe the crown when it says you never existed." if simple_knight and guided_start else "When I came home, my mother shut the door. I still remember her. Each night I ring this bell, in case some other soldier finds his way home."
   if c.fiend:line="The watcher has fallen, but the bells still toll. I counted the soldiers when they crossed. None were deserters."
  "upgrade_forge":
   who="Brann";role="Smith of Thornwick"
   line="I remember a little hand around my finger. Not his face. I make iron that can outlast what the moon steals."
   if debt_phase==Debt.VISIT_BRANN:
    line="I had a son once. I remember a little hand around my finger. Not his face."
    voice="17_brann"
   if c.sigil and debt_phase!=Debt.VISIT_BRANN:line="That seal is Aurelian's. I know the stamp: it arrived with a warrant for nameless armour. I can tell you who signed it."
  "alchemy":
   who="Sera";role="Herbalist of the old roads"
   line="The curse steals memory long before it steals breath. Keep a remedy, and use the old fires to rest. Do not follow every shadow."
  "king":
   who="King Aurelian";role="The crown of the silent kingdom"
   if c.ending=="covenant":line="They speak the names in the streets. I will hear every one. Let the court record what I did."
   elif c.ending=="freedom":line="I have lost my seal and the names it carried. I cannot undo what I signed. The next dawn is not mine."
   elif c.ending=="throne":line="You take the mantle I could not bear. I will kneel to your seal, as I once knelt to the moon."
   elif c.all_lords_defeated():line="I promised their children they would come home. I gave the moon their names, not mine. I built a kingdom that could not remember them."
   elif c.beacon:line="The beacon still knows you. Yes, I signed the bargain. A war was ending; a worse one began. Ask what the price was."
   else:line="You stand in the hall I swore to preserve. The soldiers were lost to the war. Let their names rest."
  "guard":
   line="Our king orders us not to read the old muster-rolls. I saw my own brother's name vanish. Keep to the marked roads."
  "potion":
   line="Remedies help the flesh, not the name. There are old fires where the moon's reach grows weaker. Rest there."
  "forge":
   line="Royal iron carries a stamp no one dares speak of. I make honest steel for travelers, for a price."
  "tavern":
   line="When the bells ring, we put out another bowl. Someone might yet find the road home."
  "skills":
   line="Eyes on your enemy, hands steady. Power is not what you carry but what you can use when frightened."
  "general":
   line="Supply roads open while someone tends the fires. Traders keep the kingdom alive, not its crown."
 if line.is_empty():return {}
 if c.ending.is_empty():
  match key:
   "tavernkeep":
    if c.tavernkeeper and debt_phase==Debt.INACTIVE and (not guided_start or c.riel):
     options.append(["debt_begin","Find the soldier Mara cannot remember"])
    elif debt_phase==Debt.RETURN_MARA:
     options.append(["debt_return","Show her the stitched coat patch"])
   "gnome":
    if debt_phase==Debt.FIND_IVO:options.append(["debt_ivo","Ask Ivo about his mother"])
   "upgrade_forge":
    if debt_phase==Debt.VISIT_BRANN:options.append(["debt_brann","Can we recover the names? · Accept iron reinforcement"])
 # The single knight can ask personal questions as evidence emerges.
 # These are optional, non-rewarding conversations, not extra grind gates.
 var talk_label:String="Ask about the kingdom"
 if simple_knight and guided_start:
  var trace:=_name_trace(c,key) if c.ending.is_empty() else _epilogue_trace(c,key)
  if not trace.is_empty():
   talk_label=str(trace.question)
   if trace.has("opening"):
    line=str(trace.opening)
    voice=""
 var witness:=_witness_for(key)
 if not witness.is_empty() and not witnesses.has(witness) and _eligible(c,key):
  options.append(["story_witness","Record sworn testimony"])
 return {"line":line,"who":who,"role":role,"options":options,"voice":voice,"talk_label":talk_label}

func _name_trace(c,key:String)->Dictionary:
 # The same characters remember different pieces; no name is revealed early.
 match key:
  "tavernkeep":
   if debt_phase==Debt.COMPLETE:return {"question":"Did I leave anyone waiting?","answer":"There were two bowls on the table when you left with the regiment. You always put yours back in the cupboard, even when I told you not to. I remember that much. I wish I could tell you who waited for you."}
   if c.tavernkeeper:return {"question":"Did you know me before the eclipse?","answer":"You sat by the door once. Your cloak left rain on the floor. I can remember the rain, the empty chair... but not your face. Forgive me."}
  "riel":
   if c.beacon:return {"question":"Why does the beacon know me?","answer":"It was lit with a promise, not a name. The moon can erase a person from a ledger. It cannot erase what they chose to do. Follow the promise to the one who broke it."}
   if c.sigil:return {"question":"Was I meant to die that night?","answer":"Your card was not crossed out. Someone scraped it clean. A death leaves a mark; this was done by a living hand. The seal tells us whose authority allowed it."}
   if c.riel:return {"question":"What did my card say?","answer":"There is a card with your crest. The ink is hollow where the name should be. I can still see two thumbprints on it. Whoever erased you had to hold the card still."}
  "gnome":
   if c.fiend:return {"question":"Did I cross the bridge with you?","answer":"I remember you turning back when the bell rang. Not to save the crown. To carry someone across. I could hear the iron dragging behind you. I am sorry I cannot remember who."}
  "upgrade_forge":
   if c.sigil:return {"question":"Who ordered the iron fitted?","answer":"A private warrant came from the palace. It named a soldier only as Number Seven. I kept the blank strip where the name ought to have been. I will not burn it, whatever they threaten."}
   if debt_phase==Debt.COMPLETE:return {"question":"Whose iron is in my arm?","answer":"That weld is mine. I know the hammer marks as well as my own fingerprints. But I did not fit it to a man, only an empty gauntlet. Someone finished the work after the eclipse."}
  "king":
   if c.beacon:return {"question":"Why did you choose my regiment?","answer":"Because you would march when others refused. I thought loyalty made the price bearable. I could not bear to look at the muster-roll after I signed it. Do not mistake my shame for innocence."}
 return {}

# The ending is not only a title card: each original person remembers the
# consequence of the player's choice. These lines are optional postgame
# dialogue, never a new required quest, reward, world change, or voice claim.
func _epilogue_trace(c,key:String)->Dictionary:
 var e:String=c.ending
 if e not in ["freedom","throne","covenant"]:return {}
 match key:
  "tavernkeep":
   match e:
    "freedom":return {"question":"What of the empty beds?","answer":"I will keep one bowl by the window. I cannot remember who it was for, but I can make sure no new family has to do the same."}
    "covenant":return {"question":"What will you do with the muster-roll?","answer":"I will read it aloud at supper. Every name, even those who never came home. No clerk will be allowed to burn it again."}
    "throne":return {"question":"Do you trust my seal?","answer":"I trust the hand that helped me carry a coat. A seal means nothing until its bearer keeps a promise. Let the empty beds remain empty."}
  "riel":
   match e:
    "freedom":return {"question":"What became of your brother's card?","answer":"I put it in a small frame. There is no name on it, only the thumbprint. I will tell his story as far as I can remember."}
    "covenant":return {"question":"What did Ciran's card reveal?","answer":"His last entry says he was carrying a wounded soldier. He was not a deserter. At last my brother has a grave we can visit."}
    "throne":return {"question":"Will you keep the royal record?","answer":"I will keep two ledgers. One for the crown, one for the people. If a name disappears from either, you will hear of it."}
  "gnome":
   match e:
    "freedom":return {"opening":"Mara remembers the stitching, not my name. We sat together anyway. For the first time, the bell did not ring.","question":"Will you cross the bridge again?","answer":"Yes, but without the muster-roll. I am going home as I am, not as the king wrote me. Mother says the kettle is ready."}
    "covenant":return {"opening":"She called me Ivo. I had heard the bell for so long that it took me a moment to answer.","question":"What will become of the bell?","answer":"It will ring for arrivals now, not missing soldiers. When someone comes home, we will let the whole village hear it."}
    "throne":return {"opening":"The bell went quiet when your seal took the moon. I know now who could make it ring again.","question":"What do you ask of me?","answer":"Let the soldiers cross as people, not numbers. Write their names on the road orders, then let them choose whether to return."}
  "upgrade_forge":
   match e:
    "freedom":return {"opening":"I cannot remember my son's face. I know the weight of his little hand. I have laid down the old royal warrant.","question":"What iron will you forge now?","answer":"Hinges, ploughs, honest blades. No more armour with a blank strip where a man's name ought to be."}
    "covenant":return {"opening":"His name came back while I was hammering. I struck the anvil wrong and laughed for the first time in years.","question":"What will you do with the warrant?","answer":"I will hang it beside the forge. A reminder that iron can outlive a lie, and that the smith must answer for what he makes."}
    "throne":return {"opening":"The royal stamp has changed hands. The iron is still mine, and the warrants will still bear a name.","question":"Will you forge for the new crown?","answer":"Only if I know whose armour I am making. Promise me that, and there will be good iron for those who need it."}
  "alchemy":
   match e:
    "freedom":return {"opening":"The fever of forgotten names is gone. For the first time, my remedies can do no more than heal the flesh.","question":"What remains to be healed?","answer":"The living still grieve. Bring them to the fires. There is no vial for that hurt, but nobody should bear it alone."}
    "covenant":return {"opening":"I opened my patient's book. The little names by the remedy bottles have returned. I had forgotten writing them.","question":"Will the old remedies still help?","answer":"Yes. Give them to travellers, not to the crown. Tonight, the medicine is for people whose names I can say."}
    "throne":return {"opening":"The curse obeys your seal for now. My patients are not royal property, and I will not mark their remedies with it.","question":"What do you fear?","answer":"That a future illness will be called disobedience. When someone is sick, let them ask for help without asking the crown."}
  "king":
   match e:
    "freedom":return {"question":"How will the court answer for the debt?","answer":"The families will come at dawn. I have no names to offer them, only the truth of the warrant I signed. I will not hide behind a seal."}
    "covenant":return {"question":"Will you speak their names yourself?","answer":"Every one. The clerk tried to spare my name from the roll. Let mine stand at the end, beside the bargain I made."}
    "throne":return {"question":"What would you tell the new bearer?","answer":"Never confuse silence with consent. I mistook soldiers who could not answer for soldiers who agreed. They will not forget twice."}
 return {}

func reply(c,id:String,merchant:Dictionary,choice:String)->Dictionary:
 if not enabled(c):return {}
 var key:=_key(id,merchant)
 if choice=="talk" and simple_knight and guided_start:
  var trace:=_name_trace(c,key) if c.ending.is_empty() else _epilogue_trace(c,key)
  if not trace.is_empty():return {"line":str(trace.answer),"changed":false}
 if choice.begins_with("debt_"):
  if not c.ending.is_empty():return {}
  if choice=="debt_begin" and key=="tavernkeep" and c.tavernkeeper and debt_phase==Debt.INACTIVE and (not guided_start or c.riel):
   debt_phase=Debt.FIND_IVO
   return {"line":"Find him at the old bridge. He said his name was Ivo. I am frightened that he might be telling the truth.","changed":true}
  if choice=="debt_ivo" and key=="gnome" and debt_phase==Debt.FIND_IVO:
   debt_phase=Debt.RECOVER_PATCH
   if simple_knight and guided_start:
    return {"line":"[Ivo remembers.] Mother! I said I'd be home. ... Mum... The patch tore away on the bridge road. Three crooked red stitches. Please find it.","changed":true,"voice":"ivo_recalled_homecoming"}
   return {"line":"[Ivo remembers the moment he returned.] Mother! I said I'd be home. ... The patch tore away on the bridge road. Three crooked red stitches. Please find it.","changed":true,"voice":"09_soldier"}
  if choice=="debt_return" and key=="tavernkeep" and debt_phase==Debt.RETURN_MARA:
   debt_phase=Debt.VISIT_BRANN
   if simple_knight and guided_start:
    return {"line":"I... I made that patch. I remember making it. ... [Recalling Ivo:] Who did you say you were? I still cannot remember him. Take word to Brann.","changed":true,"voice":"mara_recalled_homecoming"}
   return {"line":"I... I made that patch. I remember making it. ... I still cannot remember him. Take word to Brann at the Ironblood Forge.","changed":true,"voice":"10_mara"}
  if choice=="debt_brann" and key=="upgrade_forge" and debt_phase==Debt.VISIT_BRANN:
   debt_phase=Debt.COMPLETE
   return {"line":"Maybe. But first... you need something to hold on to.\nIron reinforcement earned · Armour +1.","changed":true,"armor":1,"voice":"19_brann"}
  return {}
 if choice=="story_oath_protect" or choice=="story_oath_expose":
  if key!="riel" or not c.riel or not oath.is_empty() or not c.ending.is_empty():return {}
  oath="protect" if choice=="story_oath_protect" else "expose"
  if oath=="protect":return {"line":"Then we save what is left, not simply punish what was lost. Take this crimson potion. Remember the living.","changed":true,"potion":1}
  return {"line":"Then let the seal condemn its maker. Take these 15 coins for the road. Names are stronger than swords, when people speak them.","changed":true,"gold":15}
 if choice=="story_witness":
  var witness:=_witness_for(key)
  if witness.is_empty() or witnesses.has(witness) or not _eligible(c,key):return {}
  witnesses[witness]=true
  var proof:String=""
  var testimony_voice:String=""
  match witness:
   "keeper":proof="I mended his coat, and the moon stole the name that belonged to it. I kept the muster-roll page the clerk tried to burn."
   "riel":proof="My brother's card turned blank before he died. The moon collected living names, not only the dead."
   "gnome":proof="The last army crossed at midnight. The bells rang without hands. The king's seal opened the road below."
   "forge":proof="The palace ordered every shield scraped clean. This iron still bears the private stamp of Aurelian."
   "king":
    proof="I told their children they would come home. I gave them my word. ... I spared my own name. Bear witness to what I chose."
    testimony_voice="04_king"
    if simple_knight and guided_start:
     proof="I told their children they would come home. I gave them my word. ... [He recalls the bargain:] Not mine. Take theirs. Bear witness to what I chose."
     testimony_voice="king_recalled_bargain"
  return {"line":"%s  ·  Witness %d/3 recorded."%[proof,mini(witness_count(),3)],"changed":true,"voice":testimony_voice}
 if choice!="talk":return {}
 var lore:String=""
 match key:
  "tavernkeep":
   lore="Riel is here in the tavern. The old road leads to the valley, then into the forest. Rest at the fires; the moon cannot steal their warmth."
  "riel":
   if c.side_defeats.get("dragon",false) or c.side_defeats.get("dragon_frost",false) or c.side_defeats.get("dragon_onyx",false):
    lore="The dragons refused Aurelian's oath. He named them enemies. Their scales remember a kingdom older than his crown."
   else:lore="Every stolen name is held under the moon. The iron seal opens its first lock. Three sworn voices can restore those names, if the last keeper falls."
  "gnome":
   lore="Past the watching stone, find the iron seal and the cave. Beyond the cave, ride the storm road to your ancestral keep. Light the beacon."
  "upgrade_forge":
   lore="The grove's goblins wear scavenged royal badges. Their captains hold the supply road. Defeat them, then recover the seal."
  "alchemy":
   lore="The caves are home to the king's nameless dead. Their attacks are slow but cruel. Heal before the storm ascent."
  "king":
   lore="The Demon King demands a witness for every vow. The moon made the bargain binding. The old beacon is the only seal strong enough to undo it." if c.beacon else "The soldiers died in the war. What else can a ruler say of the war? Go, and leave an old king his silence."
  "guard","forge","potion","general","tavern","skills":
   lore="Keep a fire between journeys. The road remembers those the palace has forgotten."
  _:return {}
 return {"line":lore,"changed":false}

func ending_text(c,choice:String)->Dictionary:
 if choice.is_empty():
  var ready:=can_covenant(c)
  if simple_knight and guided_start:
   return {"title":"THE LEDGER OF NIGHT","body":"The Demon King is gone. Three living voices can return the stolen names. "+("Your witnesses are ready. The beacon awaits your oath." if ready else "Testimonies %d/3. Mara and Riel wait at the Embered Flagon; Brann at Ironblood Forge. Follow their trail, or choose now."%witness_count()),"covenant":ready,"seek_witnesses":witness_offer(c)}
  return {"title":"THE LEDGER OF NIGHT","body":"The Demon King is gone. The debt of heaven is unpaid. At your beacon, the moon awaits one final oath. "+("Three sworn voices can return the stolen names." if ready else "Gather three sworn voices to reclaim the lost names, or choose the kingdom's fate now."),"covenant":ready}
 if choice=="freedom":
  return {"title":"A DAWN WITHOUT NAMES","body":"The moon’s pact shatters, leaving a scar in the sky. The living are free, but the forgotten dead lose their last witness. "+("Your oath saved a future; mourn what it cost." if oath=="protect" else ("The crown's lie dies with the proof." if oath=="expose" or not (simple_knight and guided_start) else "Remember those the dawn cannot restore.")),"covenant":false}
 if choice=="throne":
  return {"title":"THE IRON WITNESS","body":"You inherit the watchful moon and command its legions to stand down. The kingdom is safe tonight; every future vow will require your mercy.","covenant":false}
 if choice=="covenant":
  return {"title":"THE NAMES RETURN","body":"Three living voices speak the lost names. The pact unravels; dawn returns without a crown to own it. The old fires burn for those who never came home.","covenant":false}
 return {}

## Optional read-only evidence log. Every page is derived from an earned
## flag in the same campaign save; no new rewards, grind or hidden spoilers.
func recovered_memories(c)->Array[Dictionary]:
 var found:Array[Dictionary]=[]
 if not (simple_knight and guided_start and enabled(c)):return found
 if awakening_stage>0:found.append({"title":"THE NAMELESS","body":"You survived the betrayal beside Thornwick's fire. Your crest is scorched, your name missing. Your arm feels like iron."})
 if c.tavernkeeper:found.append({"title":"MARA'S EMPTY CHAIR","body":"Mara remembers a coat she mended, not the man wearing it. The soldiers returned as strangers to their own families."})
 if c.riel:found.append({"title":"THE ERASED CARD","body":"Riel found a card with no name. The moon took more than the dead; the missing identities can be traced through the crown's orders."})
 if debt_phase>=Debt.RECOVER_PATCH:found.append({"title":"IVO AT THE BELL","body":"Ivo remembers his mother, but she does not recognize him. He rings the old bridge bell for soldiers still trying to return."})
 if debt_phase>=Debt.RETURN_MARA:found.append({"title":"THREE RED STITCHES","body":"The torn coat patch bears three crooked red stitches. It is something the moon could not erase."})
 if debt_phase>=Debt.VISIT_BRANN:found.append({"title":"A HOME WITHOUT A SON","body":"Even with the patch, Mara cannot recover her son's face. The missing names are not ordinary memories."})
 if debt_phase==Debt.COMPLETE:found.append({"title":"BRANN'S IRON","body":"Brann remembers a child's hand, not his face. His iron reinforcement carries a promise that something real can outlast the curse."})
 if c.scouts>=3:found.append({"title":"THE ROYAL PATROL","body":"The broken road was guarded by soldiers carrying royal orders. The crown has a hand in the disappearing names."})
 if c.fiend:found.append({"title":"THE WATCHER FALLS","body":"The valley watcher protected the crown's seal. Its defeat opened the road to the iron proof."})
 if c.sigil:found.append({"title":"THE SIGIL OF IRON","body":"The recovered seal bears Aurelian's mark. The betrayal belongs to the court, not merely the creatures beneath it."})
 if c.undead>=2 and c.elites>=2:found.append({"title":"THE NAMELESS DEAD","body":"The Bone Knight and Necromancer guarded the bargain's second half. The cave held soldiers the crown had left without names."})
 if c.beacon:found.append({"title":"THE LAST OATH","body":"Obsidian Keep's beacon answered your promise. The moon can erase a ledger entry, but it has not erased the old oath."})
 if c.warden:found.append({"title":"THE BROKEN OATH","body":"The Hollow Winged Knight tore the ledger apart. The moon chained him to the breach; now the way to its keepers lies open."})
 if c.vespera:found.append({"title":"THE ASHEN ROAD","body":"The Crimson Banshee has fallen beyond the Demon Portal. The road leads deeper into the custody of the missing names."})
 if c.marrow:found.append({"title":"THE BLIGHTED ROLL","body":"The Plague Lord guarded a roll of stolen names. Your path leads from the ash fields toward the nameless souls."})
 if c.kaelen:found.append({"title":"THE LOST SOULS","body":"The Soul Reaper collected lost identities among the Obsidian Spires. The refuge fire remains a place of rest."})
 if c.regent:found.append({"title":"THE FALSE OATH","body":"The Fallen Archangel protected the throne gate. The old promise has broken, and the ruined royal city lies beyond."})
 if c.demon_ignis:found.append({"title":"THE LOST ARMY","body":"General Malakor reduced soldiers to names on a ledger. His defeat ends the army's false promise."})
 if c.demon_king and c.all_lords_defeated():found.append({"title":"THE LEDGER'S KEEPER","body":"The Demon King is gone. Your name was one of many taken. The beacon now awaits the fate of the bargain."})
 if witness_count()>0:
  var names:Array[String]=[]
  for k in ["keeper","riel","gnome","forge","king"]:
   if witnesses.has(k):names.append(str(WITNESSES[k]).split(" · ")[0])
  found.append({"title":"LIVING TESTIMONY","body":"Sworn testimony recorded: "+", ".join(names)+". These are the voices you have actually heard."})
 match c.ending:
  "freedom":found.append({"title":"A DAWN WITHOUT NAMES","body":"You broke the moon's pact. The living are free, but the forgotten dead have lost their last witness."})
  "throne":found.append({"title":"THE IRON WITNESS","body":"You inherited the watchful moon. The legions stand down; the future of the kingdom depends upon your mercy."})
  "covenant":found.append({"title":"THE NAMES RETURN","body":"Three living voices spoke the missing names. Dawn has returned without a crown to own it."})
 return found
