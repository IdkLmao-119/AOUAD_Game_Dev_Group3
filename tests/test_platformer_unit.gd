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
		var pu := db.get_powerup("powerup_double_jump")
		var en := db.get_enemy("enemy_patrol")
		var st := db.get_stage("stage_act_1")
		_check(pu != null and pu.display_name == "Double Jump", "powerup_double_jump resolved")
		_check(en != null and is_equal_approx(en.move_speed, 90.0), "enemy_patrol resolved")
		_check(st != null and st.scene_id == "act_1", "stage_act_1 resolved")

	# 3. SaveManager
	var sm := root.get_node_or_null("SaveManager")
	if sm != null:
		sm.new_game("[b]Hero[/b]\n")
		_check(sm.get_player_name() == "bHerob", "SaveManager strips BBCode brackets and newlines from player_name")
		_check(not sm.add_unlock_flag("Bad Flag!"), "SaveManager rejects invalid unlock flag")
		_check(sm.add_unlock_flag("test_flag") and sm.has_unlock_flag("test_flag"), "SaveManager accepts snake_case unlock flag")
		_check(sm.unlock_powerup("powerup_double_jump") and sm.has_powerup("powerup_double_jump"), "SaveManager unlocks powerup_double_jump")
		sm.set_difficulty("hard")
		_check(sm.get_difficulty() == "hard", "SaveManager toggles difficulty to hard")
		_check(sm.save_slot(99), "SaveManager saves slot 99")
		sm.reset_state()
		_check(not sm.has_powerup("powerup_double_jump"), "SaveManager.reset_state clears powerups")
		_check(sm.load_slot(99) and sm.has_powerup("powerup_double_jump"), "SaveManager loads slot 99")
		sm.delete_save(99)
		_check(not sm.slot_exists(99), "SaveManager deletes slot 99")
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
		for clip_name in ["jump", "double_jump", "stomp", "hurt", "pickup", "goal"]:
			_check(sfx.has_clip(clip_name), "SFXManager generated clip '%s'" % clip_name)
		_check(sfx.play("jump"), "SFXManager.play('jump') succeeds")

	print("=== Platformer Unit Tests Summary: %d passed, %d failed ===" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)
