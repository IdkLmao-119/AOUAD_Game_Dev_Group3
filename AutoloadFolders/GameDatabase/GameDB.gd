extends Node

signal database_loaded
signal database_load_failed(errors: PackedStringArray)

const DATA_DIR := "res://data/"
const KINDS := ["powerup", "enemy", "stage"]

var strict_mode := false
var quiet := false
var is_loaded := false
var load_errors := PackedStringArray()
var load_warnings := PackedStringArray()

var _slug_regex := RegEx.new()
var _records := {}


func _init() -> void:
	_slug_regex.compile("^[a-z][a-z0-9_]*$")
	_reset_storage()


func _ready() -> void:
	if not is_loaded:
		load_all()


func _reset_storage() -> void:
	_records.clear()
	for kind in KINDS:
		_records[kind] = {}


func load_all() -> bool:
	_reset_storage()
	load_errors.clear()
	load_warnings.clear()
	is_loaded = false

	_scan_and_load(DATA_DIR)
	return _finalize_load()


func load_records(records: Array) -> bool:
	_reset_storage()
	load_errors.clear()
	load_warnings.clear()
	is_loaded = false

	for record in records:
		_validate_and_register(record, "")

	return _finalize_load()


func reload() -> bool:
	return load_all()


func _finalize_load() -> bool:
	if strict_mode and load_warnings.size() > 0:
		for warning in load_warnings:
			load_errors.append("Strict mode warning: " + warning)

	if not quiet:
		for warning in load_warnings:
			push_warning("GameDB: " + warning)
		for err in load_errors:
			push_error("GameDB: " + err)

	is_loaded = load_errors.is_empty()
	if is_loaded:
		database_loaded.emit()
	else:
		database_load_failed.emit(load_errors)
	return is_loaded


func _scan_and_load(dir_path: String) -> void:
	var dir := DirAccess.open(dir_path)
	if dir == null:
		load_errors.append("Failed to open data directory: " + dir_path)
		return

	dir.list_dir_begin()
	var file_name := dir.get_next()
	while file_name != "":
		if file_name.begins_with("."):
			file_name = dir.get_next()
			continue
		var full_path := dir_path.path_join(file_name)
		if dir.current_is_dir():
			_scan_and_load(full_path)
		elif file_name.ends_with(".tres"):
			var res := ResourceLoader.load(full_path)
			if res == null:
				load_errors.append("Failed to load resource: " + full_path)
			elif res is DatabaseEntry:
				_validate_and_register(res, full_path)
			else:
				load_warnings.append("Ignored non-DatabaseEntry resource: " + full_path)
		file_name = dir.get_next()
	dir.list_dir_end()


func _validate_and_register(entry: Variant, source_path: String) -> void:
	if not (entry is DatabaseEntry):
		load_errors.append("Invalid record type (expected DatabaseEntry): " + str(entry))
		return

	var db_entry := entry as DatabaseEntry
	var kind := _resolve_kind(db_entry)
	if kind == "":
		load_errors.append("Unknown DatabaseEntry subclass for id '%s'" % db_entry.id)
		return

	var ctx := source_path if source_path != "" else db_entry.id
	if db_entry.id == "" or _slug_regex.search(db_entry.id) == null:
		load_errors.append("Invalid or empty id '%s' (%s)" % [db_entry.id, ctx])
		return

	var prefix := db_entry.get_id_prefix()
	if prefix != "" and not db_entry.id.begins_with(prefix):
		load_errors.append("Id '%s' must start with '%s' (%s)" % [db_entry.id, prefix, ctx])
		return

	if db_entry.display_name.strip_edges() == "":
		load_errors.append("Empty display_name for '%s' (%s)" % [db_entry.id, ctx])
		return

	if _records[kind].has(db_entry.id):
		load_errors.append("Duplicate %s id '%s' (%s)" % [kind, db_entry.id, ctx])
		return

	if source_path != "":
		var base_name := source_path.get_file().get_basename()
		if base_name != db_entry.id:
			load_warnings.append("Filename '%s' does not match id '%s' (%s)" % [base_name, db_entry.id, source_path])

	if not _validate_kind_fields(db_entry, ctx):
		return

	_records[kind][db_entry.id] = db_entry


func _resolve_kind(entry: DatabaseEntry) -> String:
	if entry is PowerUpData:
		return "powerup"
	if entry is EnemyData:
		return "enemy"
	if entry is StageData:
		return "stage"
	return ""


func _validate_kind_fields(entry: DatabaseEntry, ctx: String) -> bool:
	var valid := true
	if entry is PowerUpData:
		var p := entry as PowerUpData
		if p.second_jump_scale <= 0.0:
			load_errors.append("PowerUpData.second_jump_scale must be > 0.0 (%s)" % ctx)
			valid = false
	elif entry is EnemyData:
		var e := entry as EnemyData
		if e.move_speed <= 0.0:
			load_errors.append("EnemyData.move_speed must be > 0.0 (%s)" % ctx)
			valid = false
		if e.contact_damage < 1:
			load_errors.append("EnemyData.contact_damage must be >= 1 (%s)" % ctx)
			valid = false
	elif entry is StageData:
		var s := entry as StageData
		if s.scene_id.strip_edges() == "":
			load_errors.append("StageData.scene_id must not be empty (%s)" % ctx)
			valid = false
		if s.unlock_flag != "" and _slug_regex.search(s.unlock_flag) == null:
			load_errors.append("StageData.unlock_flag '%s' must match slug regex (%s)" % [s.unlock_flag, ctx])
			valid = false
	return valid


func get_summary() -> String:
	return "GameDB(powerups=%d, enemies=%d, stages=%d, errors=%d, warnings=%d)" % [
		_records["powerup"].size(),
		_records["enemy"].size(),
		_records["stage"].size(),
		load_errors.size(),
		load_warnings.size(),
	]


func get_record(kind: String, id: String) -> DatabaseEntry:
	if not _records.has(kind):
		return null
	return _records[kind].get(id, null)


func has_record(kind: String, id: String) -> bool:
	return _records.has(kind) and _records[kind].has(id)


func get_ids(kind: String) -> Array:
	if not _records.has(kind):
		return []
	return _records[kind].keys()


func get_all(kind: String) -> Array:
	if not _records.has(kind):
		return []
	return _records[kind].values()


func get_powerup(id: String) -> PowerUpData:
	return get_record("powerup", id) as PowerUpData


func get_enemy(id: String) -> EnemyData:
	return get_record("enemy", id) as EnemyData


func get_stage(id: String) -> StageData:
	return get_record("stage", id) as StageData


func has_powerup(id: String) -> bool:
	return has_record("powerup", id)


func has_enemy(id: String) -> bool:
	return has_record("enemy", id)


func has_stage(id: String) -> bool:
	return has_record("stage", id)


func get_all_powerups() -> Array[PowerUpData]:
	var result: Array[PowerUpData] = []
	for item in get_all("powerup"):
		result.append(item as PowerUpData)
	return result


func get_all_enemies() -> Array[EnemyData]:
	var result: Array[EnemyData] = []
	for item in get_all("enemy"):
		result.append(item as EnemyData)
	return result


func get_all_stages() -> Array[StageData]:
	var result: Array[StageData] = []
	for item in get_all("stage"):
		result.append(item as StageData)
	return result
