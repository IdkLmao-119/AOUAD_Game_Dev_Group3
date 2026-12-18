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
const DEFAULT_CLASS_ID := "scavenger"
const MAX_HINTS := 5
const CLASSES := {
	"brawler": {"display_name": "Lee Su-hyeok (Brawler)", "short_name": "Brawler", "base_hp": 120, "base_damage": 12, "base_stamina": 80, "perk": "Iron Grip: 2x weapon durability", "uniform_accent": Color(0.28, 0.62, 0.96, 1.0)},
	"medic": {"display_name": "Nam On-jo (Medic)", "short_name": "Medic", "base_hp": 90, "base_damage": 7, "base_stamina": 100, "perk": "Field Dressing: 2x healing", "uniform_accent": Color(0.30, 0.85, 0.60, 1.0)},
	"scavenger": {"display_name": "Lee Cheong-san (Scavenger)", "short_name": "Scavenger", "base_hp": 100, "base_damage": 9, "base_stamina": 90, "perk": "Scrap Sense: glowing loot", "uniform_accent": Color(0.95, 0.72, 0.25, 1.0)},
	"namra": {"display_name": "Choi Nam-ra (Halfbie)", "short_name": "Halfbie", "base_hp": 105, "base_damage": 11, "base_stamina": 95, "perk": "Halfbie Blood: 50% less Serum infection", "uniform_accent": Color(0.76, 0.36, 0.94, 1.0)},
}

signal slot_saved(slot: int)
signal slot_loaded(slot: int)
signal unlock_flag_added(flag: String)
signal powerups_changed
signal difficulty_changed(difficulty: String)
signal player_name_changed(player_name: String)
signal progression_changed(level: int, xp: int, class_id: String)
signal hints_changed(hints_left: int)
signal inventory_changed(scrap: int, medkits: int, lures: int)

var _current_slot: int = 0
var _player_name: String = DEFAULT_PLAYER_NAME
var _difficulty: String = NEW_GAME_DIFFICULTY
var _saved_scene: String = DEFAULT_START_SCENE
var _unlock_flags: Array[String] = []
var _unlocked_powerups: Array[String] = []
var _class_id: String = DEFAULT_CLASS_ID
var _xp: int = 0
var _level: int = 1
var _hints_left: int = MAX_HINTS
var _scrap: int = 0
var _medkit_count: int = 0
var _lure_count: int = 0
var _weapon_id: String = ""
var _weapon_durability: int = -1
var _checkpoint_scene: String = ""
var _checkpoint_pos: Vector2 = Vector2.ZERO
var _saved_hp: int = -1
var _saved_infection: int = 0
var _fullscreen: bool = false


func _ready() -> void:
	load_settings.call_deferred()


func new_game(player_name: String = DEFAULT_PLAYER_NAME) -> void:
	var keep_diff := _difficulty
	reset_state()
	_difficulty = keep_diff
	set_player_name(player_name)


func reset_state() -> void:
	var prev_cp_scene := _checkpoint_scene
	_current_slot = 0
	_player_name = DEFAULT_PLAYER_NAME
	_difficulty = NEW_GAME_DIFFICULTY
	_saved_scene = DEFAULT_START_SCENE
	_unlock_flags.clear()
	_unlocked_powerups.clear()
	_class_id = DEFAULT_CLASS_ID
	_xp = 0
	_level = 1
	_hints_left = MAX_HINTS
	_scrap = 0
	_medkit_count = 0
	_lure_count = 0
	_weapon_id = ""
	_weapon_durability = -1
	_checkpoint_scene = ""
	_checkpoint_pos = Vector2.ZERO
	_saved_hp = -1
	_saved_infection = 0
	if not prev_cp_scene.is_empty():
		var gm := get_node_or_null("/root/GameManager")
		if gm != null and gm.has_method("forget"):
			gm.call("forget", "checkpoint_" + prev_cp_scene)
	inventory_changed.emit(_scrap, _medkit_count, _lure_count)
	var qm := get_node_or_null("/root/QuestManager")
	if qm != null and qm.has_method("reset"):
		qm.call("reset")
	var stm := get_node_or_null("/root/StoryManager")
	if stm != null:
		if stm.has_method("stop"):
			stm.call("stop")
		if stm.has_method("clear_queued_cutscenes"):
			stm.call("clear_queued_cutscenes")


func build_save_data() -> Dictionary:
	var gm := get_node_or_null("/root/GameManager")
	var qm := get_node_or_null("/root/QuestManager")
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
		"unlock_flags": _unlock_flags.duplicate(),
		"unlocked_powerups": _unlocked_powerups.duplicate(),
		"class_id": _class_id,
		"xp": _xp,
		"level": _level,
		"hints_left": _hints_left,
		"scrap": _scrap,
		"medkits": _medkit_count,
		"lures": _lure_count,
		"weapon_id": _weapon_id,
		"weapon_durability": _weapon_durability,
		"checkpoint_scene": _checkpoint_scene,
		"checkpoint_pos": [_checkpoint_pos.x, _checkpoint_pos.y],
		"player_hp": _saved_hp,
		"player_infection": _saved_infection,
		"quests": qm.call("to_save_data") if qm != null and qm.has_method("to_save_data") else {},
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
	for flag in data.get("unlock_flags", []):
		add_unlock_flag(str(flag))
	for pid in data.get("unlocked_powerups", []):
		unlock_powerup(str(pid))
	set_class_id(str(data.get("class_id", DEFAULT_CLASS_ID)))
	_xp = maxi(0, int(data.get("xp", 0)))
	_level = maxi(1, int(data.get("level", 1 + (_xp / 100))))
	_hints_left = clampi(int(data.get("hints_left", MAX_HINTS)), 0, MAX_HINTS)
	_scrap = maxi(0, int(data.get("scrap", 0)))
	_medkit_count = maxi(0, int(data.get("medkits", 0)))
	_lure_count = maxi(0, int(data.get("lures", 0)))
	var wid := str(data.get("weapon_id", ""))
	if not wid.is_empty() and GameDB.has_weapon(wid):
		_weapon_id = wid
		_weapon_durability = int(data.get("weapon_durability", -1))
	else:
		_weapon_id = ""
		_weapon_durability = -1
	var cp_scene := str(data.get("checkpoint_scene", ""))
	var cp_arr: Variant = data.get("checkpoint_pos", [])
	if not cp_scene.is_empty() and cp_arr is Array and (cp_arr as Array).size() >= 2:
		_checkpoint_scene = cp_scene
		_checkpoint_pos = Vector2(float(cp_arr[0]), float(cp_arr[1]))
		if _checkpoint_pos != Vector2.ZERO:
			var gm := get_node_or_null("/root/GameManager")
			if gm != null and gm.has_method("remember"):
				gm.call("remember", "checkpoint_" + _checkpoint_scene, _checkpoint_pos)
	else:
		_checkpoint_scene = ""
		_checkpoint_pos = Vector2.ZERO
	_saved_hp = int(data.get("player_hp", -1))
	_saved_infection = clampi(int(data.get("player_infection", 0)), 0, 99)
	var qm := get_node_or_null("/root/QuestManager")
	if qm != null and qm.has_method("load_save_data"):
		var qdata: Variant = data.get("quests", {})
		qm.call("load_save_data", qdata if qdata is Dictionary else {})
	progression_changed.emit(_level, _xp, _class_id)
	hints_changed.emit(_hints_left)
	inventory_changed.emit(_scrap, _medkit_count, _lure_count)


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
	s = s.replace("[", "").replace("]", "").replace("/", "")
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
	if not GameDB.has_powerup(powerup_id):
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


func has_skill(skill_flag: String) -> bool:
	return has_unlock_flag(skill_flag)


func get_scrap() -> int:
	return _scrap


func add_scrap(amount: int) -> void:
	if amount <= 0:
		return
	_scrap += amount
	inventory_changed.emit(_scrap, _medkit_count, _lure_count)


func spend_scrap(amount: int) -> bool:
	if amount <= 0 or _scrap < amount:
		return false
	_scrap -= amount
	inventory_changed.emit(_scrap, _medkit_count, _lure_count)
	return true


func get_medkit_count() -> int:
	return _medkit_count


func add_medkit(amount: int = 1) -> void:
	if amount <= 0:
		return
	_medkit_count += amount
	inventory_changed.emit(_scrap, _medkit_count, _lure_count)


func consume_medkit() -> bool:
	if _medkit_count <= 0:
		return false
	_medkit_count -= 1
	inventory_changed.emit(_scrap, _medkit_count, _lure_count)
	return true


func get_lure_count() -> int:
	return _lure_count


func add_lure(amount: int = 1) -> void:
	if amount <= 0:
		return
	_lure_count += amount
	inventory_changed.emit(_scrap, _medkit_count, _lure_count)


func consume_lure() -> bool:
	if _lure_count <= 0:
		return false
	_lure_count -= 1
	inventory_changed.emit(_scrap, _medkit_count, _lure_count)
	return true


func get_class_id() -> String:
	return _class_id


func set_class_id(cid: String) -> void:
	var normalized := cid.to_lower().strip_edges()
	if not CLASSES.has(normalized):
		normalized = DEFAULT_CLASS_ID
	if normalized == _class_id:
		return
	_class_id = normalized
	progression_changed.emit(_level, _xp, _class_id)


func get_class_config(cid: String = _class_id) -> Dictionary:
	return CLASSES.get(cid, CLASSES[DEFAULT_CLASS_ID])


func get_xp() -> int:
	return _xp


func get_xp_into_level() -> int:
	return _xp % 100


func get_most_recent_slot() -> int:
	var best_slot := 0
	var best_ts := ""
	for slot in [1, 2, 3]:
		var info := get_slot_info(slot)
		if bool(info.get("exists", false)):
			var ts := str(info.get("timestamp", ""))
			if best_slot == 0 or ts > best_ts:
				best_slot = slot
				best_ts = ts
	return best_slot


func get_level() -> int:
	return _level


func add_xp(amount: int) -> int:
	if amount <= 0:
		return 0
	_xp += amount
	var new_level := 1 + (_xp / 100)
	var gained := maxi(0, new_level - _level)
	_level = new_level
	if gained > 0:
		var sfx := get_node_or_null("/root/SFXManager")
		if sfx != null and sfx.has_method("play"):
			sfx.play("level_up")
	progression_changed.emit(_level, _xp, _class_id)
	return gained


func get_max_hp() -> int:
	var hp_bonus := mini(140, mini(_level - 1, 9) * 10 + maxi(0, _level - 10) * 4)
	return int(get_class_config().get("base_hp", 100)) + hp_bonus


func get_max_stamina() -> float:
	return float(int(get_class_config().get("base_stamina", 90)) + (_level - 1) * 5)


func get_base_damage() -> int:
	return int(get_class_config().get("base_damage", 9)) + (_level - 1)


func get_hints_left() -> int:
	return _hints_left


func use_hint() -> bool:
	if _hints_left <= 0:
		return false
	_hints_left -= 1
	hints_changed.emit(_hints_left)
	return true


func set_equipped_weapon(wid: String, durability: int) -> void:
	if wid.is_empty():
		_weapon_id = ""
		_weapon_durability = -1
	elif GameDB.has_weapon(wid):
		_weapon_id = wid
		_weapon_durability = durability


func get_equipped_weapon_id() -> String:
	return _weapon_id


func get_equipped_weapon_durability() -> int:
	return _weapon_durability


func set_checkpoint(scene_id: String, pos: Vector2) -> void:
	_checkpoint_scene = scene_id
	_checkpoint_pos = pos


func clear_checkpoint() -> void:
	if not _checkpoint_scene.is_empty():
		var gm := get_node_or_null("/root/GameManager")
		if gm != null and gm.has_method("forget"):
			gm.call("forget", "checkpoint_" + _checkpoint_scene)
	_checkpoint_scene = ""
	_checkpoint_pos = Vector2.ZERO


func get_checkpoint_scene() -> String:
	return _checkpoint_scene


func get_checkpoint_pos() -> Vector2:
	return _checkpoint_pos


func set_player_vitals(hp_val: int, infection_val: int) -> void:
	if hp_val <= 0 or infection_val >= 100:
		return
	_saved_hp = hp_val
	_saved_infection = clampi(infection_val, 0, 99)


func clear_player_vitals() -> void:
	_saved_hp = -1
	_saved_infection = 0


func get_saved_hp() -> int:
	return _saved_hp


func get_saved_infection() -> int:
	return _saved_infection


func save_game(slot: int = _current_slot) -> bool:
	if slot < 1:
		return false
	return save_slot(slot)


func load_game(slot: int = _current_slot) -> bool:
	return load_slot(slot)


func save_slot(slot: int) -> bool:
	if slot < 1:
		return false
	_current_slot = slot
	var ok := _write_json(_slot_path(slot), build_save_data())
	if ok:
		slot_saved.emit(slot)
	return ok


func load_slot(slot: int) -> bool:
	var data := _read_json(_slot_path(slot))
	if data.is_empty():
		return false
	apply_save_data(data)
	_current_slot = slot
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
		"powerup_count": (data.get("unlocked_powerups", []) as Array).size(),
		"difficulty": str(data.get("difficulty", NEW_GAME_DIFFICULTY)),
		"player_name": _clean_player_name(str(data.get("player_name", DEFAULT_PLAYER_NAME))),
		"class_id": str(data.get("class_id", DEFAULT_CLASS_ID)),
		"level": maxi(1, int(data.get("level", 1))),
	}


func is_fullscreen() -> bool:
	return _fullscreen


func set_fullscreen(enabled: bool) -> void:
	_fullscreen = enabled
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if enabled else DisplayServer.WINDOW_MODE_WINDOWED)


func apply_chapter_select_loadout(scene_id: String) -> void:
	var order := ["act_1", "ch_2", "ch_3", "ch_4", "ch_5", "ch_6", "ch_7", "ch_8", "act_3"]
	var idx := order.find(scene_id)
	if idx <= 0:
		return
	add_xp(idx * 80)
	if idx >= 1:
		add_unlock_flag("skill_silent_step")
	if idx >= 2:
		unlock_powerup("powerup_double_jump")
		add_unlock_flag("unlock_double_jump")
		add_unlock_flag("skill_parry")
	if idx >= 3:
		add_unlock_flag("skill_med_kit_plus")
	if idx >= 4:
		add_unlock_flag("skill_noise_lure")
	if idx >= 5:
		add_unlock_flag("skill_iron_lungs")
	if idx >= 6:
		add_unlock_flag("skill_adrenaline")
	if idx >= 7:
		add_unlock_flag("skill_heavy_swing")
		add_medkit(1)
		add_lure(1)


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
		"fullscreen": _fullscreen,
	})


func load_settings() -> bool:
	var data := _read_json(SETTINGS_PATH)
	if data.is_empty():
		return false
	var volumes: Dictionary = data.get("volumes", {})
	var gm := get_node_or_null("/root/GameManager")
	if gm != null and gm.has_method("apply_volume_settings") and not volumes.is_empty():
		gm.apply_volume_settings(volumes)
	set_fullscreen(bool(data.get("fullscreen", false)))
	return true


func _slot_path(slot: int) -> String:
	return "%sslot_%d.json" % [SAVE_DIR, slot]


func _is_valid_slug(value: String) -> bool:
	return GameDB.is_valid_slug(value)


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
		if DirAccess.copy_absolute(abs_path, abs_bak) != OK:
			return false
		if DirAccess.remove_absolute(abs_path) != OK:
			return false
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
