extends RefCounted
## Keep exploration and the main story independent. Old builds shared one file;
## recognize an old Chill checkpoint without deleting or rewriting its bytes.
const STORY: String = "user://eclipse_blade.save"
const CHILL: String = "user://eclipse_chill.save"
const SURVIVAL: String = "user://eclipse_survival.save"

static func legacy_chill() -> bool:
 if not FileAccess.file_exists(STORY):return false
 var data=JSON.parse_string(FileAccess.get_file_as_string(STORY))
 return data is Dictionary and data.get("chill",false)==true

static func has_story() -> bool:
 return FileAccess.file_exists(STORY) and not legacy_chill()

static func has_chill() -> bool:
 return FileAccess.file_exists(CHILL) or legacy_chill()

static func preserve_legacy_chill() -> bool:
 # No change when a dedicated Chill slot already exists. Otherwise copy the
 # exact legacy bytes before a new Story can replace the shared checkpoint.
 if not legacy_chill() or FileAccess.file_exists(CHILL):return true
 var old:=FileAccess.get_file_as_bytes(STORY)
 if old.is_empty():return false
 var temp:=CHILL+".migration_tmp"
 var file:=FileAccess.open(temp,FileAccess.WRITE)
 if file==null:return false
 file.store_buffer(old)
 file.close()
 if FileAccess.get_file_as_bytes(temp)!=old:return false
 if FileAccess.file_exists(CHILL):return true
 return DirAccess.rename_absolute(ProjectSettings.globalize_path(temp),ProjectSettings.globalize_path(CHILL))==OK and FileAccess.get_file_as_bytes(CHILL)==old

static func read_path(in_survival:bool,in_chill:bool) -> String:
 if in_survival:return SURVIVAL
 if in_chill:
  if FileAccess.file_exists(CHILL):return CHILL
  if legacy_chill():
   if preserve_legacy_chill():return CHILL
   return STORY
  return CHILL
 return STORY if has_story() else ""

static func write_path(in_survival:bool,in_chill:bool) -> String:
 if in_survival:return SURVIVAL
 if in_chill:return CHILL
 return STORY if preserve_legacy_chill() else ""
