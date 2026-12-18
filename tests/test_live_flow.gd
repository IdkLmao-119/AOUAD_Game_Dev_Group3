extends SceneTree

var _passed := 0
var _failed := 0
var _had_prev_settings := false
var _prev_settings_text := ""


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


func _snapshot_settings() -> void:
	if FileAccess.file_exists("user://settings.json"):
		var f := FileAccess.open("user://settings.json", FileAccess.READ)
		if f != null:
			_had_prev_settings = true
			_prev_settings_text = f.get_as_text()
			f.close()


func _restore_settings() -> void:
	if _had_prev_settings:
		var f := FileAccess.open("user://settings.json", FileAccess.WRITE)
		if f != null:
			f.store_string(_prev_settings_text)
			f.close()
	elif FileAccess.file_exists("user://settings.json"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://settings.json"))


func _wait_scene_change(target_id: String) -> bool:
	var gm := root.get_node("GameManager")
	var stm := root.get_node("StoryManager")
	for _i in range(240):
		await process_frame
		if not gm.is_changing_scene and gm.current_scene_id == target_id and current_scene != null:
			if stm.is_playing():
				stm.skip()
				await process_frame
				await process_frame
			return true
	return false


func _run() -> void:
	print("=== Live Scene-Transition Flow Tests ===")
	_snapshot_settings()
	var sm := root.get_node("SaveManager")
	var gm := root.get_node("GameManager")
	var im := root.get_node("InputManager")
	var sfx := root.get_node("SFXManager")
	sm.delete_save(97)
	sm.reset_state()

	# 1. MainMenu -> SaveSlots
	gm.change_scene("main_menu")
	_check(await _wait_scene_change("main_menu"), "Live transition to main_menu completes")
	_check(im.context == im.InputContext.MENU and sfx.get_current_music() == "menu", "main_menu sets MENU context and menu music")

	gm.change_scene("save_slots")
	_check(await _wait_scene_change("save_slots"), "Live transition to save_slots completes")

	# 2. Walk every campaign stage via real change_scene_to_file()
	sm.new_game("LiveTester")
	sm.set_class_id("brawler")
	sm.save_slot(97)

	for stage in [
		{"id": "act_1", "music": "tension"},
		{"id": "ch_2", "music": "tension"},
		{"id": "ch_3", "music": "tension"},
		{"id": "ch_4", "music": "tension"},
		{"id": "ch_5", "music": "tension"},
		{"id": "ch_6", "music": "tension"},
		{"id": "ch_7", "music": "tension"},
		{"id": "ch_8", "music": "tension"},
		{"id": "act_3", "music": "boss"},
	]:
		var sid: String = stage["id"]
		gm.travel_to_area(sid, "west")
		_check(await _wait_scene_change(sid), "Live transition to %s completes" % sid)
		_check(im.is_gameplay_enabled(), "%s enables GAMEPLAY input after cutscene skip" % sid)
		_check(sfx.get_current_music() == stage["music"], "%s plays '%s' music track" % [sid, stage["music"]])
		_check(current_scene.get_node_or_null("Player") != null, "%s has Player node" % sid)

	# 3. Verify live checkpoint + weapon persistence across MainMenu reload cycle
	gm.travel_to_area("ch_2", "west")
	_check(await _wait_scene_change("ch_2"), "Return live transition to ch_2 completes")
	var p := current_scene.get_node("Player")
	p.equip_weapon("weapon_chair")
	p.weapon_durability = 6
	sm.set_equipped_weapon("weapon_chair", 6)
	var cp := get_nodes_in_group("checkpoints")[0]
	cp.activate_checkpoint(p)
	var cp_pos: Vector2 = cp.global_position
	sm.save_slot(97)

	gm.change_scene("main_menu")
	_check(await _wait_scene_change("main_menu"), "Live return to main_menu saves leaving scene")
	sm.reset_state()
	_check(sm.load_slot(97), "Slot 97 loads cleanly from MainMenu")
	gm.change_scene(sm.get_saved_scene())
	_check(await _wait_scene_change("ch_2"), "Continue transition restores ch_2")
	var p_after := current_scene.get_node("Player")
	_check(
		p_after.global_position.distance_to(cp_pos) < 5.0
		and p_after.weapon_id == "weapon_chair"
		and p_after.weapon_durability == 6,
		"Live Continue spawns Player at saved checkpoint with weapon_chair (dur=6)"
	)

	# Teardown
	sm.delete_save(97)
	sm.reset_state()
	gm.current_scene_id = ""
	sfx.stop_music()
	_restore_settings()
	sm.load_settings()

	print("=== Live Scene-Transition Flow Summary: %d passed, %d failed ===" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)
