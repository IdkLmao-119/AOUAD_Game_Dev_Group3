extends Node

const SAVE_DIR := "user://saves/"
const SETTINGS_PATH := "user://settings.json"
const SAVE_FORMAT_VERSION := 1
const SETTINGS_FORMAT_VERSION := 1
const VOLUME_KEYS := ["master", "music", "sfx"]
const NEW_GAME_DIFFICULTY := "casual"
const DEFAULT_START_SCENE := "act_1"
const NON_SAVABLE_SCENES := ["main_menu", "save_slots"]
const MAX_PLAYER_NAME_LENGTH := 16
const DEFAULT_PLAYER_NAME := "Runner"

signal slot_saved(slot: int)
signal slot_loaded(slot: int)
signal unlock_flag_added(flag: String)
signal powerups_changed
signal difficulty_changed(difficulty: String)
signal coins_changed(amount: int)
signal player_name_changed(player_name: String)

var _current_slot: int = 1
var _player_name: String = DEFAULT_PLAYER_NAME
var _difficulty: String = NEW_GAME_DIFFICULTY
var _saved_scene: String = DEFAULT_START_SCENE
var _coins: int = 0
var _unlock_flags: Array[String] = []
var _unlocked_powerups: Array[String] = []
var _slug_regex := RegEx.new()


func _ready() -> void:
	_slug_regex.compile("^[a-z][a-z0-9_]*$")
	load_settings.call_deferred()


func new_game(player_name: String = DEFAULT_PLAYER_NAME) -> void:
	reset_state()
	set_player_name(player_name)


func reset_state() -> void:
	_player_name = DEFAULT_PLAYER_NAME
	_difficulty = NEW_GAME_DIFFICULTY
	_saved_scene = DEFAULT_START_SCENE
	_coins = 0
	_unlock_flags.clear()
	_unlocked_powerups.clear()


func build_save_data() -> Dictionary:
	var gm := get_node_or_null("/root/GameManager")
	var scene_id := _saved_scene
	if gm != null and "current_scene_id" in gm:
		var cid: String = str(gm.current_scene_id)
		if not cid.is_empty() and not (cid in NON_SAVABLE_SCENES):
			scene_id = cid
			_saved_scene = cid
	var scene_name := scene_id
	if gm != null and gm.has_method("get_scene_display_name"):
		scene_name = gm.get_scene_display_name(scene_id)
	return {
		"version": SAVE_FORMAT_VERSION,
		"timestamp": Time.get_datetime_string_from_system(false, true),
		"player_name": _player_name,
		"difficulty": _difficulty,
		"scene_id": scene_id,
		"scene_name": scene_name,
		"coins": _coins,
		"unlock_flags": _unlock_flags.duplicate(),
		"unlocked_powerups": _unlocked_powerups.duplicate(),
	}


func apply_save_data(data: Dictionary) -> void:
	reset_state()
	if data.is_empty():
		return
	set_player_name(str(data.get("player_name", DEFAULT_PLAYER_NAME)))
	set_difficulty(str(data.get("difficulty", NEW_GAME_DIFFICULTY)))
	var scene_id := str(data.get("scene_id", DEFAULT_START_SCENE))
	if not scene_id.is_empty() and not (scene_id in NON_SAVABLE_SCENES):
		_saved_scene = scene_id
	set_coins(int(data.get("coins", 0)))
	for flag in data.get("unlock_flags", []):
		add_unlock_flag(str(flag))
	for pid in data.get("unlocked_powerups", []):
		unlock_powerup(str(pid))


func get_saved_scene() -> String:
	return _saved_scene


func get_player_name() -> String:
	return _player_name


func set_player_name(raw_name: String) -> void:
	var cleaned := _clean_player_name(raw_name)
	if cleaned == _player_name:
		return
	_player_name = cleaned
	player_name_changed.emit(_player_name)


func _clean_player_name(raw_name: String) -> String:
	var s := raw_name.strip_edges()
	s = s.replace("[", "").replace("]", "")
	if s.length() > MAX_PLAYER_NAME_LENGTH:
		s = s.substr(0, MAX_PLAYER_NAME_LENGTH).strip_edges()
	return DEFAULT_PLAYER_NAME if s.is_empty() else s


func get_difficulty() -> String:
	return _difficulty


func set_difficulty(diff: String) -> void:
	var normalized := diff.to_lower().strip_edges()
	if normalized != "casual" and normalized != "hard":
		normalized = NEW_GAME_DIFFICULTY
	if normalized == _difficulty:
		return
	_difficulty = normalized
	difficulty_changed.emit(_difficulty)


func add_unlock_flag(flag: String) -> bool:
	if not _is_valid_slug(flag) or flag in _unlock_flags:
		return false
	_unlock_flags.append(flag)
	unlock_flag_added.emit(flag)
	return true


func has_unlock_flag(flag: String) -> bool:
	return flag in _unlock_flags


func get_unlock_flags() -> Array[String]:
	return _unlock_flags.duplicate()


func unlock_powerup(powerup_id: String) -> bool:
	if not _is_valid_slug(powerup_id):
		return false
	if not _db_knows("has_powerup", powerup_id):
		return false
	if powerup_id in _unlocked_powerups:
		return false
	_unlocked_powerups.append(powerup_id)
	powerups_changed.emit()
	return true


func has_powerup(powerup_id: String) -> bool:
	return powerup_id in _unlocked_powerups


func get_unlocked_powerups() -> Array[String]:
	return _unlocked_powerups.duplicate()


func get_coins() -> int:
	return _coins


func set_coins(amount: int) -> void:
	var clamped := maxi(0, amount)
	if clamped == _coins:
		return
	_coins = clamped
	coins_changed.emit(_coins)


func add_coins(amount: int) -> void:
	set_coins(_coins + amount)


func save_game(slot: int = _current_slot) -> bool:
	return save_slot(slot)


func load_game(slot: int = _current_slot) -> bool:
	return load_slot(slot)


func save_slot(slot: int) -> bool:
	_current_slot = slot
	var ok := _write_json(_slot_path(slot), build_save_data())
	if ok:
		slot_saved.emit(slot)
	return ok


func load_slot(slot: int) -> bool:
	var data := _read_json(_slot_path(slot))
	if data.is_empty():
		return false
	_current_slot = slot
	apply_save_data(data)
	slot_loaded.emit(slot)
	return true


func delete_save(slot: int) -> bool:
	var base := _slot_path(slot)
	var removed := false
	for path in [base, base + ".bak", base + ".tmp"]:
		if FileAccess.file_exists(path):
			if DirAccess.remove_absolute(ProjectSettings.globalize_path(path)) == OK:
				removed = true
	return removed


func slot_exists(slot: int) -> bool:
	var path := _slot_path(slot)
	return FileAccess.file_exists(path) or FileAccess.file_exists(path + ".bak")


func get_slot_info(slot: int) -> Dictionary:
	var data := _read_json(_slot_path(slot))
	if data.is_empty():
		return {
			"exists": false,
			"timestamp": "",
			"version": 0,
			"scene_id": "",
			"scene_name": "",
			"coins": 0,
			"powerup_count": 0,
			"difficulty": NEW_GAME_DIFFICULTY,
			"player_name": DEFAULT_PLAYER_NAME,
		}
	return {
		"exists": true,
		"timestamp": str(data.get("timestamp", "")),
		"version": int(data.get("version", SAVE_FORMAT_VERSION)),
		"scene_id": str(data.get("scene_id", DEFAULT_START_SCENE)),
		"scene_name": str(data.get("scene_name", "")),
		"coins": int(data.get("coins", 0)),
		"powerup_count": (data.get("unlocked_powerups", []) as Array).size(),
		"difficulty": str(data.get("difficulty", NEW_GAME_DIFFICULTY)),
		"player_name": _clean_player_name(str(data.get("player_name", DEFAULT_PLAYER_NAME))),
	}


func save_settings() -> bool:
	var volumes := {}
	var gm := get_node_or_null("/root/GameManager")
	if gm != null and gm.has_method("get_volume_settings"):
		volumes = gm.get_volume_settings()
	else:
		for k in VOLUME_KEYS:
			volumes[k] = 1.0
	return _write_json(SETTINGS_PATH, {
		"version": SETTINGS_FORMAT_VERSION,
		"volumes": volumes,
	})


func load_settings() -> bool:
	var data := _read_json(SETTINGS_PATH)
	if data.is_empty():
		return false
	var volumes: Dictionary = data.get("volumes", {})
	var gm := get_node_or_null("/root/GameManager")
	if gm != null and gm.has_method("apply_volume_settings") and not volumes.is_empty():
		gm.apply_volume_settings(volumes)
	return true


func _slot_path(slot: int) -> String:
	return "%sslot_%d.json" % [SAVE_DIR, slot]


func _is_valid_slug(value: String) -> bool:
	return not value.is_empty() and _slug_regex.search(value) != null


func _db_knows(method_name: String, id: String) -> bool:
	var db := get_node_or_null("/root/GameDatabase")
	if db != null and db.has_method(method_name):
		return bool(db.call(method_name, id))
	return true


func _write_json(path: String, data: Dictionary) -> bool:
	var abs_dir := ProjectSettings.globalize_path(path.get_base_dir())
	DirAccess.make_dir_recursive_absolute(abs_dir)
	var tmp_path := path + ".tmp"
	var file := FileAccess.open(tmp_path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(data, "\t"))
	file.close()

	var abs_path := ProjectSettings.globalize_path(path)
	var abs_tmp := ProjectSettings.globalize_path(tmp_path)
	var abs_bak := ProjectSettings.globalize_path(path + ".bak")
	if FileAccess.file_exists(path):
		DirAccess.copy_absolute(abs_path, abs_bak)
	return DirAccess.rename_absolute(abs_tmp, abs_path) == OK


func _read_json(path: String) -> Dictionary:
	for candidate in [path, path + ".bak"]:
		if not FileAccess.file_exists(candidate):
			continue
		var file := FileAccess.open(candidate, FileAccess.READ)
		if file == null:
			continue
		var parsed = JSON.parse_string(file.get_as_text())
		file.close()
		if parsed is Dictionary:
			return parsed
	return {}
