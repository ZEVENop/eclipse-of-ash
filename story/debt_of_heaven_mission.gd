extends RefCounted
## Optional tracked opening mission, parallel to the existing campaign.
## Explicit choices and world interaction are the only state transitions.
const INACTIVE:int=0
const FIND_IVO:int=1
const RECOVER_PATCH:int=2
const RETURN_MARA:int=3
const VISIT_BRANN:int=4
const COMPLETE:int=5
const TITLES:Dictionary={
 FIND_IVO:"Find Ivo, the returned soldier, beside the old bridge",
 RECOVER_PATCH:"Recover Ivo's torn coat patch beside the bridge road",
 RETURN_MARA:"Bring the coat patch back to Mara at the Embered Flagon",
 VISIT_BRANN:"Visit Brann at the Ironblood Forge"
}
static func goal(phase:int)->String:
 return "I · A HOME WITHOUT A SON · "+str(TITLES[phase]) if TITLES.has(phase) else ""
static func lore(phase:int)->String:
 match phase:
  FIND_IVO:return "Mara knows a coat she mended, but not the man wearing it. Ivo keeps the bell just before the old bridge."
  RECOVER_PATCH:return "Three crooked red stitches may prove he is her son. Search the bridge road on foot; the torn cloth lies beside the stones."
  RETURN_MARA:return "The patch bears the familiar stitches. Bring it back to the Embered Flagon; a mother may remember what the moon has taken."
  VISIT_BRANN:return "Mara still cannot recognize her son. Brann knows the crown's iron. Find the smith at Ironblood Forge."
 return ""
static func active(phase:int)->bool:
 return TITLES.has(phase)
static func sanitize(value)->int:
 if not value is int and not value is float:return INACTIVE
 if float(value)!=floorf(float(value)) or value<INACTIVE or value>COMPLETE:return INACTIVE
 return int(value)
