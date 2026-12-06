extends SceneTree

var _passed := 0
var _failed := 0


func _init() -> void:
	call_deferred("_run")


func _check(cond: bool, label: String) -> void:
	if cond:
		_passed += 1
		print("[PASS] ", label)
	else:
		_failed += 1
		push_error("[FAIL] " + label)
		print("[FAIL] ", label)


func _run() -> void:
	print("=== Platformer Unit Tests ===")

	# 1. Autoloads
	for autoload_name in ["GameDB", "SaveManager", "InputManager", "SFXManager", "GameManager"]:
		_check(root.get_node_or_null(autoload_name) != null, "Autoload '%s' is registered" % autoload_name)

	# 2. GameDB
	var db := root.get_node_or_null("GameDB")
	if db != null:
		_check(db.is_loaded, "GameDB is loaded")
		_check(db.load_errors.is_empty() and db.load_warnings.is_empty(), "GameDB loaded with 0 errors and 0 warnings")
		var pu = db.get_powerup("powerup_double_jump")
		var en = db.get_enemy("enemy_patrol")
		var st = db.get_stage("stage_act_1")
		_check(pu != null and pu.display_name == "Double Jump", "powerup_double_jump resolved")
		_check(en != null and is_equal_approx(en.move_speed, 90.0), "enemy_patrol resolved")
		_check(st != null and st.scene_id == "act_1", "stage_act_1 resolved")
		for wid in ["weapon_chair", "weapon_mop", "weapon_knife"]:
			_check(db.get_weapon(wid) != null, "Weapon '%s' resolved" % wid)
		for eid in ["enemy_zombie", "enemy_hambie", "enemy_gwinam_chase", "enemy_gwinam_boss"]:
			_check(db.get_enemy(eid) != null, "Enemy '%s' resolved" % eid)
		for pid in ["powerup_first_aid", "powerup_energy_drink", "powerup_painkillers", "powerup_hambie_serum"]:
			_check(db.get_powerup(pid) != null, "Consumable '%s' resolved" % pid)
		for sid in ["stage_act_2", "stage_act_3"]:
			_check(db.get_stage(sid) != null, "Stage '%s' resolved" % sid)

	# 3. SaveManager
	var sm := root.get_node_or_null("SaveManager")
	if sm != null:
		sm.new_game("[b]Hero[/b]\n")
		_check(sm.get_player_name() == "bHerob", "SaveManager strips BBCode brackets and newlines from player_name")
		_check(not sm.add_unlock_flag("Bad Flag!"), "SaveManager rejects invalid unlock flag")
		_check(sm.add_unlock_flag("test_flag") and sm.has_unlock_flag("test_flag"), "SaveManager accepts snake_case unlock flag")
		_check(sm.unlock_powerup("powerup_double_jump") and sm.has_powerup("powerup_double_jump"), "SaveManager unlocks powerup_double_jump")
		_check(not sm.unlock_powerup("powerup_unknown"), "SaveManager rejects unknown powerup ID via GameDB")
		sm.set_difficulty("hard")
		_check(sm.get_difficulty() == "hard", "SaveManager toggles difficulty to hard")
		_check(sm.save_slot(99), "SaveManager saves slot 99")
		var gm_sm := root.get_node_or_null("GameManager")
		if gm_sm != null:
			gm_sm.current_scene_id = "act_1"
		_check(sm.save_slot(99), "SaveManager overwrites existing slot 99 on Windows")
		_check(sm.get_slot_info(99).get("scene_name", "") == "Act 1 - School Canteen", "SaveManager slot 99 records scene_name 'Act 1 - School Canteen'")
		if gm_sm != null:
			gm_sm.current_scene_id = ""
		sm.reset_state()
		_check(not sm.has_powerup("powerup_double_jump"), "SaveManager.reset_state clears powerups")
		_check(sm.load_slot(99) and sm.has_powerup("powerup_double_jump"), "SaveManager loads slot 99")
		sm.set_difficulty("hard")
		sm.new_game("Runner")
		_check(sm.get_difficulty() == "hard", "SaveManager.new_game preserves difficulty")
		_check(not sm.save_game(), "SaveManager.new_game clears _current_slot so save_game() does not overwrite")
		sm.delete_save(99)
		_check(not sm.slot_exists(99), "SaveManager deletes slot 99")
		sm.reset_state()
		sm.set_class_id("brawler")
		_check(sm.get_max_hp() == 120, "Brawler class has 120 base HP")
		sm.set_class_id("medic")
		_check(sm.get_max_hp() == 90, "Medic class has 90 base HP")
		sm.set_class_id("scavenger")
		_check(sm.get_max_hp() == 100, "Scavenger class has 100 base HP")
		sm.set_class_id("namra")
		_check(sm.get_max_hp() == 105, "Nam-ra Halfbie class has 105 base HP")
		_check(sm.add_xp(100) == 1 and sm.get_level() == 2 and sm.get_max_hp() == 115, "100 XP levels up to Lv.2 (+10 HP)")
		_check(sm.add_xp(35) == 0 and sm.get_xp_into_level() == 35, "get_xp_into_level returns 35")
		var hints_ok := true
		for _i in range(5):
			hints_ok = hints_ok and sm.use_hint()
		_check(hints_ok and not sm.use_hint() and sm.get_hints_left() == 0, "Mentor hints cap at 5 uses")
		sm.reset_state()

	# 4. InputManager
	var im := root.get_node_or_null("InputManager")
	if im != null:
		im.set_context(im.InputContext.MENU)
		_check(not im.is_gameplay_enabled(), "InputManager blocks gameplay in MENU context")
		im.set_context(im.InputContext.GAMEPLAY)
		_check(im.is_gameplay_enabled(), "InputManager enables gameplay in GAMEPLAY context")

	# 5. GameManager audio buses
	var gm := root.get_node_or_null("GameManager")
	if gm != null:
		for bus_name in ["Master", "Music", "SFX"]:
			_check(AudioServer.get_bus_index(bus_name) != -1, "Audio bus '%s' exists" % bus_name)
		gm.set_bus_volume("SFX", 0.5)
		_check(is_equal_approx(gm.get_bus_volume("SFX"), 0.5), "GameManager volume round-trip works")
		gm.set_bus_volume("SFX", 1.0)

	# 6. SFXManager
	var sfx := root.get_node_or_null("SFXManager")
	if sfx != null:
		for clip_name in [
			"jump", "double_jump", "stomp", "hurt", "pickup", "goal",
			"swing", "dodge", "lure", "alarm", "level_up",
			"land", "ui_click", "crate_break", "weapon_break",
			"keypad_beep", "keypad_error", "heal", "parry", "save"
		]:
			_check(sfx.has_clip(clip_name), "SFXManager generated clip '%s'" % clip_name)
		for track_name in ["menu", "tension", "boss"]:
			_check(sfx.has_music(track_name) and sfx.play_music(track_name), "SFXManager music track '%s' plays" % track_name)
		sfx.stop_music()
		_check(sfx.play("jump"), "SFXManager.play('jump') succeeds")

	print("=== Platformer Unit Tests Summary: %d passed, %d failed ===" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)
