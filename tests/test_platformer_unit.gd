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
	for autoload_name in ["GameDB", "SaveManager", "InputManager", "SFXManager", "GameManager", "QuestManager", "StoryManager"]:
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
		for eid in ["enemy_zombie", "enemy_hambie", "enemy_gwinam_bully", "enemy_gwinam_chase", "enemy_gwinam_boss"]:
			_check(db.get_enemy(eid) != null, "Enemy '%s' resolved" % eid)
		for pid in ["powerup_first_aid", "powerup_energy_drink", "powerup_painkillers", "powerup_hambie_serum"]:
			_check(db.get_powerup(pid) != null, "Consumable '%s' resolved" % pid)
		for sid in ["stage_act_2_hallways", "stage_act_2_labs", "stage_act_2", "stage_act_3", "stage_ch_2", "stage_ch_3", "stage_ch_4", "stage_ch_5", "stage_ch_6", "stage_ch_7", "stage_ch_8"]:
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
		sm.add_scrap(5)
		sm.add_medkit(2)
		sm.add_lure(1)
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
		_check(sm.save_game(), "SaveManager.save_game() preserves active slot after load_slot")
		_check(sm.get_scrap() == 5 and sm.get_medkit_count() == 2 and sm.get_lure_count() == 1, "SaveManager slot 99 persists scrap, medkits, and lures")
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
		sm.add_xp(2500)
		_check(sm.get_max_hp() == 245, "SaveManager caps HP level bonus at +140 HP (Nam-ra 245 HP)")
		sm.reset_state()
		sm.set_class_id("namra")
		sm.add_xp(100)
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
		_check(gm.get_prev_area("ch_2") == "act_1" and gm.get_next_area("ch_2") == "ch_3", "GameManager AREA_ORDER prev/next works")
		_check(gm.get_prev_area("act_1") == "" and gm.get_next_area("act_3") == "", "GameManager AREA_ORDER endpoints are bounded")
		gm.set_pending_spawn_side("east")
		_check(gm.consume_spawn_side() == "east" and gm.consume_spawn_side() == "", "GameManager consume_spawn_side returns once and clears")
		if sm != null:
			sm.reset_state()
			_check(not gm.can_enter_scene("ch_5"), "Ch.5 locked before progression or visit")
			sm.add_unlock_flag("visited_area_ch_5")
			_check(gm.can_enter_scene("ch_5"), "can_enter_scene unlocks via visited_area_ flag")
			sm.reset_state()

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

	# 7. QuestManager & StoryManager
	var qm := root.get_node_or_null("QuestManager")
	if qm != null and sm != null:
		sm.reset_state()
		_check(qm.is_in_progress("quest_ch1_weapon"), "Starter quest_ch1_weapon is in progress")
		sm.add_unlock_flag("equipped_first_weapon")
		_check(qm.is_completed("quest_ch1_weapon") and qm.is_in_progress("quest_ch1_way_out"), "QuestManager advances Ch.1 questline on flag_set")
		qm.report_parry()
		qm.report_parry()
		qm.report_parry()
		_check(qm.is_completed("quest_side_parry_master"), "QuestManager completes parry_count side quest after 3 parries")
		qm.report_event("rooftop_crate_broken")
		_check(qm.get_progress("quest_ch9_prep").get("current", 0) == 0, "Inactive Ch.9 prep quest does not progress early")
		var qdata: Dictionary = qm.to_save_data()
		qm.reset()
		_check(not qm.is_completed("quest_side_parry_master"), "QuestManager.reset clears completion")
		qm.load_save_data(qdata)
		_check(qm.is_completed("quest_side_parry_master"), "QuestManager save/load round-trip restores completion")
		sm.reset_state()

	var stm := root.get_node_or_null("StoryManager")
	if stm != null:
		for cid in ["ch1_lunch_break", "ch2_locked_in", "ch3_shakedown", "ch4_first_aid", "ch5_recordings", "ch6_volume", "ch7_hambie", "ch8_combination", "ch9_last_signal", "ch9_ending"]:
			_check(stm.has_cutscene(cid), "StoryManager parsed cutscene '%s'" % cid)
		_check(not stm.check_condition("nonexistent_flag"), "StoryManager.check_condition returns false for unset flag")
		if sm != null:
			stm._queued_cutscenes.append("ch5_recordings")
			sm.reset_state()
			_check(stm._queued_cutscenes.is_empty(), "SaveManager.reset_state clears queued StoryManager cutscenes")

	print("=== Platformer Unit Tests Summary: %d passed, %d failed ===" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)
