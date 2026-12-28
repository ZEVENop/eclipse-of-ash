extends RefCounted
## Independent modes and crash-safe checkpoints. A previous known-good save
## is retained per slot; a damaged primary never replaces that recovery copy.
const STORY: String = "user://eclipse_blade.save"
const CHILL: String = "user://eclipse_chill.save"
const SURVIVAL: String = "user://eclipse_survival.save"
const PREVIOUS: String = ".previous"

static func _parse(path:String) -> Variant:
 if not FileAccess.file_exists(path):return null
 var json:=JSON.new()
 if json.parse(FileAccess.get_file_as_string(path))!=OK:return null
 return json.data

static func _valid(path:String,slot:String) -> bool:
 var data=_parse(path)
 if not data is Dictionary or data.is_empty():return false
 if slot==CHILL:return data.get("chill",false)==true
 if slot==STORY:return data.get("chill",false)!=true
 return true

static func legacy_chill() -> bool:
 return _valid(STORY,CHILL)

static func _best(slot:String) -> String:
 if _valid(slot,slot):return slot
 if _valid(slot+PREVIOUS,slot):return slot+PREVIOUS
 return ""

static func has_story() -> bool:
 return not _best(STORY).is_empty()

static func has_chill() -> bool:
 return not _best(CHILL).is_empty() or legacy_chill()

static func has_survival() -> bool:
 return not _best(SURVIVAL).is_empty()

static func _stage(path:String,bytes:PackedByteArray) -> bool:
 var file:=FileAccess.open(path,FileAccess.WRITE)
 if file==null:return false
 file.store_buffer(bytes)
 file.flush()
 var written:bool=file.get_error()==OK
 file.close()
 return written and FileAccess.get_file_as_bytes(path)==bytes

static func _promote(source:String,target:String) -> bool:
 return DirAccess.rename_absolute(ProjectSettings.globalize_path(source),ProjectSettings.globalize_path(target))==OK

static func preserve_legacy_chill() -> bool:
 # No change when a valid dedicated Chill slot or backup already exists.
 # Else preserve the exact old shared bytes before a new Story replaces it.
 if not legacy_chill() or not _best(CHILL).is_empty():return true
 var old:=FileAccess.get_file_as_bytes(STORY)
 if old.is_empty():return false
 var temp:=CHILL+".migration_tmp"
 if not _stage(temp,old):return false
 if not _best(CHILL).is_empty():return true
 return _promote(temp,CHILL) and FileAccess.get_file_as_bytes(CHILL)==old

static func read_path(in_survival:bool,in_chill:bool) -> String:
 if in_survival:return _best(SURVIVAL)
 if in_chill:
  var best:=_best(CHILL)
  if not best.is_empty():return best
  if legacy_chill():
   if preserve_legacy_chill():return CHILL
   return STORY
  return ""
 return _best(STORY)

static func write_path(in_survival:bool,in_chill:bool) -> String:
 if in_survival:return SURVIVAL
 if in_chill:return CHILL
 return STORY if preserve_legacy_chill() else ""

static func write_checkpoint(path:String,checkpoint:Dictionary) -> bool:
 if path not in [STORY,CHILL,SURVIVAL]:return false
 var bytes:=JSON.stringify(checkpoint).to_utf8_buffer()
 var next:=path+".next"
 # Stage the complete new data before touching any known-good file.
 if not _stage(next,bytes) or not _valid(next,path):return false
 if _valid(path,path):
  var old:=FileAccess.get_file_as_bytes(path)
  var backup_temp:=path+PREVIOUS+".tmp"
  if not _stage(backup_temp,old) or not _promote(backup_temp,path+PREVIOUS):
   return false
 # If primary is damaged/missing, never replace a previous good backup with it.
 # Same-directory rename replaces primary as one filesystem operation.
 return _promote(next,path) and FileAccess.get_file_as_bytes(path)==bytes
