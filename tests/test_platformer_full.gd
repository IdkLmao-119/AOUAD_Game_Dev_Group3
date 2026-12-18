extends SceneTree

var _passed := 0
var _failed := 0
var _skipped := 0

var _had_prev_settings := false
var _prev_settings_text := ""
var _saw_choices := false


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


func _skip(label: String, reason: String) -> void:
	_skipped += 1
	print("[SKIP] ", label, " (", reason, ")")


func _is_headless() -> bool:
	return DisplayServer.get_name() == "headless"


func _step_physics(frames: int) -> void:
	for _i in range(frames):
		await physics_frame


func _step_process(frames: int) -> void:
	for _i in range(frames):
		await process_frame


func _release_all_inputs() -> void:
	for action in [
		"move_left", "move_right", "jump", "attack", "heavy_attack",
		"dodge", "parry", "interact", "mentor_hint", "quest_log",
		"use_medkit", "throw_lure", "area_map", "tl_pause", "ui_cancel"
	]:
		if InputMap.has_action(action) and Input.is_action_pressed(action):
			Input.action_release(action)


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


func _cleanup_test_state() -> void:
	_release_all_inputs()
	paused = false
	var sm := root.get_node_or_null("SaveManager")
	if sm != null:
		for slot in [97, 98, 99]:
			sm.delete_save(slot)
		sm.reset_state()
	var gm := root.get_node_or_null("GameManager")
	if gm != null:
		gm.set_paused(false)
		gm.is_changing_scene = false
		gm.current_scene_id = ""
		gm.clear_sound_lure()
		gm.consume_spawn_side()
		for sid in gm.SCENES.keys():
			gm.forget(sid)
			gm.forget("checkpoint_" + sid)
		gm.apply_volume_settings({"master": 1.0, "music": 1.0, "sfx": 1.0})
	var im := root.get_node_or_null("InputManager")
	if im != null:
		im.set_context(im.InputContext.NONE)
	var stm := root.get_node_or_null("StoryManager")
	if stm != null:
		if stm.is_playing():
			stm.stop()
		stm.clear_queued_cutscenes()
	var sfx := root.get_node_or_null("SFXManager")
	if sfx != null:
		sfx.stop_music()
	Engine.time_scale = 1.0
	if sm != null:
		sm.set_fullscreen(false)
	_restore_settings()
	if sm != null:
		sm.load_settings()


func _run() -> void:
	print("=== Full Automated QA Test Suite (display=%s) ===" % DisplayServer.get_name())
	_snapshot_settings()

	await _test_save_settings_and_menus()
	await _test_player_movement_and_physics()
	await _test_combat_crafting_skills_and_hud()
	await _test_enemies_and_ai()
	await _test_all_chapters_and_legacy_scenes()
	await _test_quests_questlog_and_travel()
	await _test_story_and_windowed_modals()

	_cleanup_test_state()
	print("=== Full QA Test Suite Summary: %d passed, %d failed, %d skipped ===" % [_passed, _failed, _skipped])
	quit(0 if _failed == 0 else 1)


# ---------------------------------------------------------------------------
# 1. Save/Load, Corruption Recovery, Settings, MainMenu & SaveSlots
# ---------------------------------------------------------------------------
func _test_save_settings_and_menus() -> void:
	var sm := root.get_node("SaveManager")
	var gm := root.get_node("GameManager")

	# Name sanitization
	sm.new_game("   ")
	_check(sm.get_player_name() == "Runner", "SaveManager defaults blank player name to 'Runner'")
	sm.set_player_name("[color=red]A/B\\C12345678901234567890[/color]")
	_check(
		not ("[" in sm.get_player_name()) and not ("]" in sm.get_player_name()) and not ("/" in sm.get_player_name()) and sm.get_player_name().length() <= 16,
		"SaveManager strips brackets/slashes and caps player name at 16 chars"
	)

	# Save corruption fallback (.bak recovery)
	sm.delete_save(98)
	sm.new_game("BackupTester")
	sm.add_scrap(7)
	_check(sm.save_slot(98), "SaveManager saves initial slot 98 (scrap=7)")
	sm.add_scrap(5)
	_check(sm.save_slot(98), "SaveManager overwrites slot 98 creating .bak (scrap=12)")
	var slot98_path := "user://saves/slot_98.json"
	var corrupt_file := FileAccess.open(slot98_path, FileAccess.WRITE)
	if corrupt_file != null:
		corrupt_file.store_string("{corrupt_json")
		corrupt_file.close()
	sm.reset_state()
	_check(sm.load_slot(98) and sm.get_scrap() == 7, "SaveManager falls back to .bak when primary save JSON is corrupt")
	sm.delete_save(98)

	# Checkpoint, equipped weapon, durability & vitals persistence across save/load + _die() vitals reset
	sm.reset_state()
	gm.current_scene_id = "ch_2"
	var im := root.get_node("InputManager")
	im.set_context(im.InputContext.GAMEPLAY)
	var ch2_persist := (load("res://WorldScenesAndScripts/Chapters/Ch2LockedIn.tscn") as PackedScene).instantiate()
	root.add_child(ch2_persist)
	await _step_process(2)
	var p_persist := ch2_persist.get_node("Player")
	p_persist.equip_weapon("weapon_knife")
	p_persist.weapon_durability = 4
	sm.set_equipped_weapon("weapon_knife", 4)
	p_persist.hp = 63
	p_persist.infection = 35
	p_persist._emit_stats()
	var cp_persist := get_nodes_in_group("checkpoints")[0]
	cp_persist.activate_checkpoint(p_persist)
	var saved_hp_after_cp: int = p_persist.hp
	var saved_cp_pos: Vector2 = cp_persist.global_position
	_check(sm.save_slot(97), "SaveManager saves slot 97 with checkpoint, weapon, and vitals")
	ch2_persist.queue_free()
	await _step_process(2)

	sm.reset_state()
	gm.current_scene_id = "ch_2"
	_check(sm.load_slot(97) and sm.get_equipped_weapon_id() == "weapon_knife" and sm.get_equipped_weapon_durability() == 4, "SaveManager.load_slot(97) restores weapon_knife and durability 4")
	var ch2_reload := (load("res://WorldScenesAndScripts/Chapters/Ch2LockedIn.tscn") as PackedScene).instantiate()
	root.add_child(ch2_reload)
	await _step_process(2)
	var p_reload := ch2_reload.get_node("Player")
	_check(
		p_reload.global_position.distance_to(saved_cp_pos) < 5.0
		and p_reload.weapon_id == "weapon_knife"
		and p_reload.weapon_durability == 4
		and p_reload.hp == saved_hp_after_cp
		and p_reload.infection == 35,
		"Reloading Ch2 spawns Player at checkpoint with weapon, durability, HP, and infection intact"
	)
	gm.is_changing_scene = true
	p_reload._die()
	gm.is_changing_scene = false
	_check(
		sm.get_saved_hp() == -1 and sm.get_saved_infection() == 0
		and sm.get_equipped_weapon_id() == "weapon_knife"
		and sm.get_checkpoint_pos().distance_to(saved_cp_pos) < 5.0
		and p_reload._dying == true
		and ("Respawning" in gm._title_label.text or "Restarting" in gm._title_label.text),
		"Player._die() shows death feedback, guards re-entry, clears vitals, and preserves checkpoint/weapon"
	)
	ch2_reload.queue_free()
	await _step_process(2)
	sm.delete_save(97)
	sm.reset_state()
	gm.current_scene_id = ""
	im.set_context(im.InputContext.NONE)

	# Complete gamepad bindings check
	var joy_ok := true
	for jact in ["tl_pause", "attack", "dodge", "interact", "mentor_hint", "parry", "heavy_attack", "use_medkit", "throw_lure", "quest_log", "area_map"]:
		var has_joy := false
		for ev in InputMap.action_get_events(jact):
			if ev is InputEventJoypadButton:
				has_joy = true
				break
		if not has_joy:
			joy_ok = false
	_check(joy_ok, "InputManager registers joypad button bindings for all 11 gameplay actions")

	# Portrait fallback check
	var stm_p := root.get_node("StoryManager")
	var portraits_ok := true
	for spk in ["cheongsan", "suhyeok", "onjo", "namra", "gwinam"]:
		var sinfo: Dictionary = stm_p.get_speaker_info(spk)
		if not (sinfo.get("portrait") is AtlasTexture):
			portraits_ok = false
	_check(portraits_ok, "StoryManager.get_speaker_info returns AtlasTexture portrait fallbacks for all 5 main characters including gwinam")

	# External WAV audio asset overrides check
	var sfx_mgr := root.get_node("SFXManager")
	_check(sfx_mgr._overrides.size() >= 20, "SFXManager loads external WAV overrides for all 20 SFX clips")
	var music_wavs_ok := true
	for mname in ["menu", "tension", "boss"]:
		if not ResourceLoader.exists("res://Assets/Audio/music/%s.wav" % mname):
			music_wavs_ok = false
	_check(music_wavs_ok, "All 3 looping music WAV assets exist under Assets/Audio/music/")

	# Settings persistence & 0.0 mute + Master volume + Fullscreen
	gm.apply_volume_settings({"master": 0.65, "music": 0.0, "sfx": 0.4})
	sm._fullscreen = true
	_check(sm.save_settings(), "SaveManager.save_settings writes user://settings.json")
	gm.apply_volume_settings({"master": 1.0, "music": 1.0, "sfx": 1.0})
	sm._fullscreen = false
	_check(sm.load_settings(), "SaveManager.load_settings reloads user://settings.json")
	_check(is_equal_approx(gm.get_bus_volume("Master"), 0.65), "Master bus volume 0.65 persists across reload")
	_check(is_equal_approx(gm.get_bus_volume("Music"), 0.0), "Music bus volume 0.0 mutes cleanly and persists")
	_check(is_equal_approx(gm.get_bus_volume("SFX"), 0.4), "SFX bus volume 0.4 persists across reload")
	_check(sm.is_fullscreen() == true, "Fullscreen setting persists across reload")
	sm.set_fullscreen(false)
	gm.apply_volume_settings({"master": 1.0, "music": 1.0, "sfx": 1.0})

	# Chapter Select starter loadout check
	sm.new_game("ChapSelect")
	sm.apply_chapter_select_loadout("act_1")
	_check(sm.get_level() == 1 and not sm.has_skill("skill_silent_step"), "Chapter select act_1 keeps fresh Lv.1 loadout")
	sm.new_game("ChapSelect")
	sm.apply_chapter_select_loadout("ch_8")
	var all_7_skills := true
	for sk in ["skill_silent_step", "skill_parry", "skill_med_kit_plus", "skill_noise_lure", "skill_iron_lungs", "skill_adrenaline", "skill_heavy_swing"]:
		if not sm.has_skill(sk):
			all_7_skills = false
	_check(
		all_7_skills and sm.has_powerup("powerup_double_jump") and sm.get_level() > 1 and sm.get_medkit_count() == 1 and sm.get_lure_count() == 1,
		"Chapter select ch_8 grants Double Jump, all 7 prior skills, scaled level, 1 medkit, and 1 lure"
	)
	sm.reset_state()

	# Export preset & packed story .txt verification
	if FileAccess.file_exists("res://export_presets.cfg"):
		_check(true, "export_presets.cfg exists for Windows Desktop export")
		var ep_file := FileAccess.open("res://export_presets.cfg", FileAccess.READ)
		var ep_text := ep_file.get_as_text() if ep_file != null else ""
		if ep_file != null:
			ep_file.close()
		_check("*.txt" in ep_text, "export_presets.cfg includes *.txt story files")
	else:
		_check(FileAccess.file_exists("res://project.binary"), "Packed export (.pck) contains project.binary")
		var story_packed := true
		for spath in StoryManager.STORY_FILES:
			if not FileAccess.file_exists(String(spath)):
				story_packed = false
		_check(story_packed, "Packed export (.pck) includes all *.txt story files")

	# MainMenu verification
	var menu_scene := load("res://UIScenesAndScript/MainMenu/MainMenu.tscn") as PackedScene
	_check(menu_scene != null, "MainMenu.tscn loads")
	if menu_scene != null:
		var menu := menu_scene.instantiate()
		root.add_child(menu)
		await _step_process(2)
		var all_chapter_btns := true
		for btn_name in ["%ContinueButton", "%StartButton", "%QuickPlayButton", "%Act1Button", "%Act2Button", "%Ch3Button", "%Ch4Button", "%Ch5Button", "%Ch6Button", "%Ch7Button", "%Ch8Button", "%Act3Button", "%ControlsButton", "%OptionsButton", "%ExitButton"]:
			if menu.get_node_or_null(btn_name) == null:
				all_chapter_btns = false
		_check(all_chapter_btns, "MainMenu contains Continue, Start, QuickPlay, all 9 Chapter buttons, Controls, Options, Exit")
		var expected_continue: bool = sm.get_most_recent_slot() > 0
		_check(menu.get_node("%ContinueButton").visible == expected_continue, "MainMenu ContinueButton visibility matches existing save slots")
		menu._on_controls_pressed()
		var ctrl_text := String(menu.get_node("ControlsOverlay/ControlsCenter/ControlsPanel/ControlsMargin/ControlsVBox/ControlsBody").text)
		_check(
			menu.get_node("%ControlsOverlay").visible == true
			and ("Heavy Break" in ctrl_text) and ("Medkit" in ctrl_text) and ("Quest Log" in ctrl_text) and ("Pad:" in ctrl_text),
			"MainMenu ControlsOverlay opens and lists full keyboard + gamepad bindings"
		)
		menu._close_controls()
		_check(menu.get_node("%ControlsOverlay").visible == false, "MainMenu CloseControls hides ControlsOverlay")
		menu._on_options_button_pressed()
		_check(menu.get_node("%OptionsMenu").visible == true and menu.get_node("%MenuContent").visible == false, "MainMenu Options button swaps to OptionsMenu")
		menu.get_node("%OptionsMenu").call("close")
		_check(menu.get_node("%OptionsMenu").visible == false and menu.get_node("%MenuContent").visible == true, "MainMenu Options close restores MenuContent")
		menu.queue_free()
		await _step_process(2)

	# Options pause screen (MasterSlider, FullscreenButton, ControlsOverlay)
	var opt_scene := load("res://UIScenesAndScript/Options/Options.tscn") as PackedScene
	if opt_scene != null:
		var opt := opt_scene.instantiate()
		opt.show_main_menu_button = true
		root.add_child(opt)
		await _step_process(2)
		_check(opt.get_node_or_null("%MasterSlider") != null and opt.get_node_or_null("%FullscreenButton") != null and opt.get_node("%ControlsButton").visible, "Options exposes MasterSlider, FullscreenButton, and ControlsButton in Pause mode")
		opt._on_controls_button_pressed()
		_check(opt.get_node("%ControlsOverlay").visible == true, "Options ControlsButton opens ControlsOverlay")
		opt._close_controls()
		_check(opt.get_node("%ControlsOverlay").visible == false, "Options CloseControls hides ControlsOverlay")
		opt.queue_free()
		await _step_process(2)

	# SaveSlots verification (non-destructive to slots 1-3)
	var slots_scene := load("res://UIScenesAndScript/SaveSlots/SaveSlots.tscn") as PackedScene
	_check(slots_scene != null, "SaveSlots.tscn loads")
	if slots_scene != null:
		var slots := slots_scene.instantiate()
		root.add_child(slots)
		await _step_process(2)
		_check(slots._slot_buttons.size() == 3, "SaveSlots lists 3 save slot buttons")
		var perks_ok := true
		for cid in ["brawler", "medic", "scavenger", "namra"]:
			slots._select_class(cid)
			var expected_name := String(sm.CLASSES[cid]["display_name"])
			if not (expected_name in slots.get_node("%ClassPerkLabel").text):
				perks_ok = false
		_check(perks_ok, "SaveSlots class selector updates ClassPerkLabel for all 4 classes")
		slots._select_slot(1)
		_check(slots.get_node("%MakeSaveButton").disabled == false, "SaveSlots enables action button after selecting Slot 1")
		slots._open_name_prompt()
		_check(slots.get_node("%NamePromptOverlay").visible == true, "SaveSlots opens NamePromptOverlay")
		slots._close_name_prompt()
		_check(slots.get_node("%NamePromptOverlay").visible == false, "SaveSlots closes NamePromptOverlay")
		slots.queue_free()
		await _step_process(2)


# ---------------------------------------------------------------------------
# 2. Player Movement, Physics, Traversal & Pit Hazards
# ---------------------------------------------------------------------------
func _test_player_movement_and_physics() -> void:
	var sm := root.get_node("SaveManager")
	var gm := root.get_node("GameManager")
	var im := root.get_node("InputManager")
	sm.reset_state()
	gm.current_scene_id = ""
	gm.clear_sound_lure()
	im.set_context(im.InputContext.GAMEPLAY)

	var act1_scene := load("res://WorldScenesAndScripts/1_Act1/Act1.tscn") as PackedScene
	var act1 := act1_scene.instantiate()
	root.add_child(act1)
	await _step_process(2)
	await _step_physics(2)

	var player := act1.get_node("Player")
	player.global_position = Vector2(220.0, 470.0)
	player.velocity = Vector2.ZERO
	await _step_physics(4)
	_check(player.is_on_floor(), "Player stands on Act1 floor for movement tests")

	# Walk right & left
	var x0: float = player.global_position.x
	Input.action_press("move_right")
	await _step_physics(10)
	Input.action_release("move_right")
	_check(player.global_position.x > x0 + 5.0 and player.facing_dir == 1.0, "Player walks right and updates facing_dir=1.0")

	player.velocity = Vector2.ZERO
	var x1: float = player.global_position.x
	Input.action_press("move_left")
	await _step_physics(10)
	Input.action_release("move_left")
	_check(player.global_position.x < x1 - 5.0 and player.facing_dir == -1.0, "Player walks left and updates facing_dir=-1.0")

	# Settle back on floor
	player.global_position = Vector2(220.0, 470.0)
	player.velocity = Vector2.ZERO
	await _step_physics(4)

	# Jump + variable jump release
	Input.action_press("jump")
	await _step_physics(2)
	var vy_jump: float = player.velocity.y
	_check(vy_jump < -300.0, "Jump applies strong upward velocity")
	Input.action_release("jump")
	await _step_physics(2)
	_check(player.velocity.y < 0.0 and player.velocity.y > vy_jump * 0.75, "Early jump release halves upward velocity")

	# Coyote time
	player.global_position = Vector2(220.0, 470.0)
	player.velocity = Vector2.ZERO
	await _step_physics(3)
	player.global_position = Vector2(660.0, 460.0) # over pit gap between Terrain3 and Terrain5
	player.coyote_timer = 0.08
	await _step_physics(2)
	_check(not player.is_on_floor() and player.coyote_timer > 0.0, "Player airborne with active coyote_timer")
	Input.action_press("jump")
	await _step_physics(2)
	Input.action_release("jump")
	_check(player.velocity.y < -300.0, "Coyote time allows jump shortly after leaving ledge")

	# Jump buffer
	player.global_position = Vector2(220.0, 456.0)
	player.velocity = Vector2(0.0, 180.0)
	player.coyote_timer = 0.0
	await _step_physics(2)
	Input.action_press("jump")
	var jumped_from_buffer := false
	for _f in range(10):
		await _step_physics(1)
		if player.velocity.y < -300.0:
			jumped_from_buffer = true
			break
	Input.action_release("jump")
	_check(jumped_from_buffer, "Jump buffer triggers jump upon landing")

	# Wall slide & wall jump against temporary vertical wall
	var wall := StaticBody2D.new()
	wall.collision_layer = 1
	wall.collision_mask = 0
	wall.position = Vector2(330.0, 300.0)
	var wall_col := CollisionShape2D.new()
	var wall_rect := RectangleShape2D.new()
	wall_rect.size = Vector2(20.0, 260.0)
	wall_col.shape = wall_rect
	wall.add_child(wall_col)
	act1.add_child(wall)

	player.global_position = Vector2(306.0, 240.0)
	player.velocity = Vector2(0.0, 160.0)
	Input.action_press("move_right")
	var slid := false
	for _f in range(12):
		await _step_physics(1)
		if player.wall_sliding and player.velocity.y <= 135.0:
			slid = true
			break
	_check(slid, "Player wall-slides against vertical wall with capped fall speed")
	Input.action_press("jump")
	await _step_physics(2)
	Input.action_release("jump")
	Input.action_release("move_right")
	_check(player.velocity.x < -100.0 and player.velocity.y < -300.0, "Wall jump kicks player away from wall and upward")
	await _step_physics(2)
	wall.queue_free()
	await _step_process(1)

	# DoubleJumpPickup & mid-air jump
	var dj_scene := load("res://WorldScenesAndScripts/PowerUps/DoubleJumpPickup.tscn") as PackedScene
	var dj := dj_scene.instantiate()
	dj.position = Vector2(260.0, 470.0)
	act1.add_child(dj)
	await _step_process(1)
	dj._on_body_entered(player)
	_check(player.has_double_jump and sm.has_powerup("powerup_double_jump") and sm.has_unlock_flag("unlock_double_jump"), "DoubleJumpPickup unlocks double jump in Player and SaveManager")
	player.global_position = Vector2(660.0, 240.0)
	player.velocity = Vector2(0.0, 40.0)
	player.coyote_timer = 0.0
	player.double_jump_ready = true
	Input.action_press("jump")
	await _step_physics(2)
	Input.action_release("jump")
	_check(player.velocity.y < -300.0 and not player.double_jump_ready, "Double jump launches mid-air and consumes double_jump_ready")

	# Pit fall in Casual mode
	sm.set_difficulty("casual")
	player.hp = 80
	player.invuln_timer = 0.0
	player.last_safe_position = Vector2(220.0, 470.0)
	player.global_position = Vector2(220.0, 850.0)
	await _step_physics(1)
	_check(player.hp == 60 and player.global_position.distance_to(Vector2(220.0, 470.0)) < 5.0, "Pit fall (y > KILL_Y) deals 20 DMG and returns player to last_safe_position in Casual")

	_release_all_inputs()
	act1.queue_free()
	await _step_process(2)


# ---------------------------------------------------------------------------
# 3. Combat, Weapons, Consumables, Skills, Crafting & Leveling
# ---------------------------------------------------------------------------
func _test_combat_crafting_skills_and_hud() -> void:
	var sm := root.get_node("SaveManager")
	var gm := root.get_node("GameManager")
	var im := root.get_node("InputManager")
	sm.reset_state()
	gm.current_scene_id = ""
	gm.clear_sound_lure()
	im.set_context(im.InputContext.GAMEPLAY)

	var act1 := (load("res://WorldScenesAndScripts/1_Act1/Act1.tscn") as PackedScene).instantiate()
	root.add_child(act1)
	await _step_process(2)
	await _step_physics(2)

	var player := act1.get_node("Player")
	var hud := act1.get_node("CanvasLayer/GameHUD")

	# All 3 weapons
	sm.set_class_id("scavenger")
	_check(player.equip_weapon("weapon_chair") and player.weapon_damage == 18 and player.weapon_durability == 5, "weapon_chair stats match GameDB (18 dmg, 5 dur)")
	_check(player.equip_weapon("weapon_mop") and player.weapon_damage == 13 and player.weapon_durability == 8, "weapon_mop stats match GameDB (13 dmg, 8 dur)")
	_check(player.equip_weapon("weapon_knife") and player.weapon_damage == 16 and player.weapon_durability == 10, "weapon_knife stats match GameDB (16 dmg, 10 dur)")

	# Weapon repair & weapon break
	player.weapon_durability = 2
	_check(player.repair_weapon(10) and player.weapon_durability == 12, "repair_weapon(+10) restores durability up to max+4")
	var crate_scene := load("res://WorldScenesAndScripts/Interactables/BreakableCrate.tscn") as PackedScene
	var c_scav := crate_scene.instantiate()
	c_scav.position = player.global_position + Vector2(28.0, 0.0)
	act1.add_child(c_scav)
	player.facing_dir = 1.0
	player.weapon_durability = 1
	var scrap_before: int = sm.get_scrap()
	player.attack_melee()
	await _step_process(1)
	_check(player.weapon_id == "" and player.weapon_name == "Fists" and player.weapon_durability == -1, "Weapon breaks at 0 durability and reverts to Fists")
	_check(not player.repair_weapon(10), "repair_weapon returns false when bare-handed")
	_check(sm.get_scrap() == scrap_before + 3, "Scavenger gains +3 Scrap from BreakableCrate")

	sm.set_class_id("brawler")
	var c_brawl := crate_scene.instantiate()
	c_brawl.position = player.global_position + Vector2(28.0, 0.0)
	act1.add_child(c_brawl)
	scrap_before = sm.get_scrap()
	player.attack_melee()
	player.attack_melee()
	await _step_process(1)
	_check(sm.get_scrap() == scrap_before + 2, "Brawler gains +2 Scrap from BreakableCrate")

	# Dodge Roll + Iron Lungs + Perfect Dodge
	sm.set_class_id("scavenger")
	player.stamina = 90.0
	player.dodge_timer = 0.0
	player.invuln_timer = 0.0
	_check(player.dodge_roll() and is_equal_approx(player.stamina, 65.0) and player.invuln_timer >= 0.25, "Dodge roll spends 25 stamina and grants i-frames")
	sm.add_unlock_flag("skill_iron_lungs")
	player.stamina = 90.0
	player.dodge_timer = 0.0
	_check(player.dodge_roll() and is_equal_approx(player.stamina, 72.0), "skill_iron_lungs lowers dodge roll cost to 18 stamina")

	var enemy := act1.get_node("PatrolEnemy")
	enemy.global_position = player.global_position + Vector2(40.0, 0.0)
	enemy._attack_state = enemy.AttackState.WINDUP
	player.stamina = 50.0
	player.dodge_timer = 0.0
	player.dodge_roll() # 50 - 18 + 10 = 42
	_check(is_equal_approx(player.stamina, 42.0), "Perfect Dodge refunds +10 stamina near WINDUP enemy")
	enemy._attack_state = enemy.AttackState.IDLE

	# Parry + skill_parry + vulnerable 1.5x hit
	player.stamina = 90.0
	player.parry_cooldown = 0.0
	player.dodge_timer = 0.0
	_check(player.parry_stance() and is_equal_approx(player.parry_timer, 0.28) and is_equal_approx(player.parry_cooldown, 0.55), "Base parry sets 0.28s window and 0.55s cooldown")
	sm.add_unlock_flag("skill_parry")
	player.parry_timer = 0.0
	player.parry_cooldown = 0.0
	_check(player.parry_stance() and is_equal_approx(player.parry_timer, 0.36) and is_equal_approx(player.parry_cooldown, 0.42), "skill_parry widens window to 0.36s and lowers cooldown to 0.42s")
	enemy.hp = 100
	enemy.max_hp = 100
	enemy.global_position = player.global_position + Vector2(30.0, 0.0)
	player.invuln_timer = 0.0
	player.take_damage(15, enemy.global_position.x)
	var expected_riposte: int = int(round(float(30 + player.base_damage * 2) * 1.5))
	_check(enemy._vulnerable_timer > 1.0 and enemy.hp == 100 - expected_riposte, "skill_parry deals 30 + 2*base_damage riposte (x1.5 vulnerable) and marks enemy vulnerable")
	var hp_after_riposte: int = enemy.hp
	enemy._poise_timer = 0.0
	enemy.take_hit(10, player.global_position.x, 0.0)
	_check(enemy.hp == hp_after_riposte - 15, "Vulnerable enemy takes 1.5x damage after parry")

	# Heavy Break (attack_heavy)
	player.stamina = 50.0
	player.attack_cooldown_timer = 0.0
	enemy.hp = 100
	enemy._vulnerable_timer = 0.0
	enemy.stagger_timer = 0.0
	enemy._attack_state = enemy.AttackState.IDLE
	player.facing_dir = 1.0
	enemy.global_position = player.global_position + Vector2(28.0, 0.0)
	player.attack_heavy()
	_check(is_equal_approx(player.stamina, 50.0), "Heavy attack falls back to normal melee (0 stamina) before skill_heavy_swing")
	sm.add_unlock_flag("skill_heavy_swing")
	player.attack_cooldown_timer = 0.0
	enemy.hp = 100
	enemy.stagger_timer = 0.0
	player.attack_heavy()
	_check(is_equal_approx(player.stamina, 30.0) and enemy.stagger_timer >= 1.0 and enemy.hp <= 100 - int(round(float(player.base_damage) * 1.65)), "skill_heavy_swing spends 20 stamina, deals >=1.65x DMG, and stuns >=1.0s")

	# Consumables, Adrenaline & HUD Buff Badges
	player.hp = 40
	player.max_hp = 100
	player.apply_powerup("powerup_first_aid")
	_check(player.hp == 90, "powerup_first_aid heals 50 HP for non-Medic")
	sm.add_unlock_flag("skill_med_kit_plus")
	sm.set_class_id("medic")
	player.hp = 10
	player.max_hp = 90
	player.apply_powerup("powerup_first_aid") # 50*2*1.5 = 150 -> capped at 90
	_check(player.hp == 90, "Medic + skill_med_kit_plus amplifies First Aid Kit healing")

	player.apply_powerup("powerup_energy_drink")
	player.apply_powerup("powerup_painkillers")
	player.apply_powerup("powerup_hambie_serum")
	_check(is_equal_approx(player.speed_buff_mult, 1.3) and player.speed_buff_timer > 0.0, "Energy Drink applies 1.3x speed buff")
	_check(is_equal_approx(player.defense_buff_mult, 0.5) and player.defense_buff_timer > 0.0, "Painkillers apply 0.5x damage taken buff")
	_check(is_equal_approx(player.attack_buff_mult, 1.5) and sm.has_unlock_flag("used_hambie_serum"), "Hambie Serum applies 1.5x attack buff and sets used_hambie_serum")

	player.invuln_timer = 0.0
	player.parry_timer = 0.0
	var hp_pre_pain: int = player.hp
	player.take_damage(20)
	_check(player.hp == hp_pre_pain - 10, "Painkillers halves incoming damage (20 -> 10)")

	# Real bug probe: HUD buff badges
	player._emit_hud_state()
	_check(
		hud.get_node("%SpdLabel").visible and hud.get_node("%DefLabel").visible and hud.get_node("%DmgLabel").visible,
		"GameHUD displays SPD, DEF, and DMG buff badges when Energy Drink, Painkillers, and Serum are active"
	)

	# Adrenaline threshold
	sm.set_class_id("scavenger")
	player.max_hp = 100
	player.hp = 35
	_check(not player.is_adrenaline_active(), "Adrenaline inactive at 35/100 HP without skill_adrenaline")
	sm.add_unlock_flag("skill_adrenaline")
	_check(player.is_adrenaline_active() and is_equal_approx(player.get_attack_mult(), 1.5 * 1.35), "skill_adrenaline activates at <40% HP and boosts attack mult by 1.35x")
	player._emit_hud_state()
	_check(hud._adrenaline_active == true, "GameHUD tracks active Adrenaline vignette state")

	# 100% infection death check without SceneTree reload error
	gm.current_scene_id = "act_1"
	gm.is_changing_scene = true
	player.infection = 80
	player.apply_powerup("powerup_hambie_serum")
	_check(player.infection == 100 and gm.recall("act_1", null) == null, "100% Hambie Serum infection triggers player _die() path")
	gm.is_changing_scene = false
	gm.current_scene_id = ""

	# CraftingBench (all 4 recipes + failure paths) & crafted item usage
	var bench := (load("res://WorldScenesAndScripts/Interactables/CraftingBench.tscn") as PackedScene).instantiate()
	act1.add_child(bench)
	await _step_process(1)
	sm._scrap = 0
	_check(not bench.craft_recipe("first_aid_kit", player), "CraftingBench rejects craft when Scrap < cost")
	sm.add_scrap(20)
	player.weapon_id = ""
	player.weapon_max_durability = -1
	_check(not bench.craft_recipe("repair_weapon", player), "CraftingBench rejects repair_weapon when bare-handed")
	_check(bench.craft_recipe("makeshift_mop", player) and player.weapon_id == "weapon_mop", "CraftingBench crafts Reinforced Mop Bat")
	player.weapon_durability = 2
	_check(bench.craft_recipe("repair_weapon", player) and player.weapon_durability == 12, "CraftingBench repairs equipped weapon (+10 uses)")
	_check(bench.craft_recipe("first_aid_kit", player) and sm.get_medkit_count() == 1, "CraftingBench crafts First-Aid Kit")
	_check(bench.craft_recipe("noise_lure", player) and sm.get_lure_count() == 1, "CraftingBench crafts Pocket Noise Lure")

	player.hp = player.max_hp
	_check(not player.use_crafted_medkit(), "Crafted medkit blocked at full HP")
	player.hp = 20
	_check(player.use_crafted_medkit() and player.hp == 75 and sm.get_medkit_count() == 0, "Crafted medkit heals 55 HP with skill_med_kit_plus and consumes 1 kit")
	sm.add_unlock_flag("skill_noise_lure")
	gm.clear_sound_lure()
	_check(player.throw_crafted_lure() and gm.get_active_lure_remaining() > 6.5 and sm.get_lure_count() == 0, "Crafted lure activates 7.5s sound lure with skill_noise_lure")

	# Leveling math (+5 stamina, +1 base damage per level)
	sm.reset_state()
	sm.set_class_id("scavenger")
	var base_stam: float = sm.get_max_stamina()
	var base_dmg: int = sm.get_base_damage()
	sm.add_xp(100)
	_check(is_equal_approx(sm.get_max_stamina(), base_stam + 5.0) and sm.get_base_damage() == base_dmg + 1, "Leveling to Lv.2 grants +5 Max Stamina and +1 Base Damage")

	act1.queue_free()
	await _step_process(2)


# ---------------------------------------------------------------------------
# 4. Enemies, AI, Silent Step, Lure, Super-Armor & Hard Mode
# ---------------------------------------------------------------------------
func _test_enemies_and_ai() -> void:
	var sm := root.get_node("SaveManager")
	var gm := root.get_node("GameManager")
	var db := root.get_node("GameDB")
	var im := root.get_node("InputManager")
	sm.reset_state()
	gm.current_scene_id = ""
	gm.clear_sound_lure()
	im.set_context(im.InputContext.GAMEPLAY)

	var act1 := (load("res://WorldScenesAndScripts/1_Act1/Act1.tscn") as PackedScene).instantiate()
	root.add_child(act1)
	await _step_process(2)
	await _step_physics(2)

	var player := act1.get_node("Player")
	player.global_position = Vector2(220.0, 470.0)
	player.velocity = Vector2.ZERO

	# All 6 enemy types match GameDB and load sprite sheets
	var enemy_scene := load("res://WorldScenesAndScripts/Enemies/PatrolEnemy.tscn") as PackedScene
	var all_enemies_ok := true
	var enemy_sprites_ok := true
	for eid in ["enemy_patrol", "enemy_zombie", "enemy_hambie", "enemy_gwinam_bully", "enemy_gwinam_chase", "enemy_gwinam_boss"]:
		var e := enemy_scene.instantiate()
		e.enemy_id = eid
		e.position = Vector2(400.0, 470.0)
		act1.add_child(e)
		var d: Resource = db.get_enemy(eid)
		if d == null or e.max_hp != d.max_hp or not is_equal_approx(e.move_speed, d.move_speed) or not is_equal_approx(e.chase_speed, d.chase_speed) or e.contact_damage != d.contact_damage or e.unkillable != d.unkillable:
			all_enemies_ok = false
		if e._get_sprite_texture() == null:
			enemy_sprites_ok = false
		e.queue_free()
	await _step_process(1)
	_check(all_enemies_ok, "All 6 enemy types load exact stats from GameDB")
	_check(enemy_sprites_ok, "All 6 enemy types load non-null enemy sprite sheets")

	# Silent Step aggro reduction & sound lure override
	var patrol := act1.get_node("PatrolEnemy")
	patrol.global_position = Vector2(300.0, 477.0)
	patrol.direction = -1.0
	patrol.stagger_timer = 0.0
	patrol._attack_state = patrol.AttackState.IDLE
	player.global_position = Vector2(300.0 + patrol.aggro_range * 0.8, 470.0)
	player.velocity = Vector2.ZERO
	sm.add_unlock_flag("skill_silent_step")
	await _step_physics(3)
	_check(is_equal_approx(absf(patrol.velocity.x), patrol.move_speed), "skill_silent_step keeps enemy in patrol speed at 0.8x aggro_range")

	gm.set_sound_lure(patrol.global_position + Vector2(-180.0, 0.0), 5.0)
	await _step_physics(3)
	_check(patrol.direction == -1.0 and is_equal_approx(absf(patrol.velocity.x), patrol.chase_speed), "Active sound lure within 420px overrides player and pulls enemy")
	gm.clear_sound_lure()

	# Super-armor during WINDUP + state machine transitions
	patrol._attack_state = patrol.AttackState.WINDUP
	patrol._attack_timer = 0.05
	patrol.hp = 35
	patrol.stagger_timer = 0.0
	patrol.take_hit(20, player.global_position.x, 200.0)
	_check(patrol.hp == 25 and patrol.stagger_timer == 0.0, "Enemy WINDUP super-armor halves damage (20->10) and resists stagger")
	patrol._process_attack_state(0.06)
	_check(patrol._attack_state == patrol.AttackState.LUNGE, "Enemy transitions WINDUP -> LUNGE")
	patrol._process_attack_state(0.30)
	_check(patrol._attack_state == patrol.AttackState.RECOVER, "Enemy transitions LUNGE -> RECOVER")
	patrol._process_attack_state(0.50)
	_check(patrol._attack_state == patrol.AttackState.IDLE, "Enemy transitions RECOVER -> IDLE")

	# Hard mode contact damage (1.25x) & invuln (0.4s)
	sm.set_difficulty("hard")
	player.hp = 100
	player.invuln_timer = 0.0
	player.parry_timer = 0.0
	player.global_position = patrol.global_position + Vector2(20.0, 0.0)
	player.velocity = Vector2.ZERO
	patrol._on_hitbox_body_entered(player)
	var expected_hard_dmg: int = int(round(float(patrol.contact_damage) * 1.25))
	_check(player.hp == 100 - expected_hard_dmg and is_equal_approx(player.invuln_timer, 0.4), "Hard mode scales contact damage by 1.25x and shortens invuln_timer to 0.4s")

	# Unkillable chase Gwi-nam
	var chase := enemy_scene.instantiate()
	chase.enemy_id = "enemy_gwinam_chase"
	chase.position = Vector2(460.0, 470.0)
	act1.add_child(chase)
	await _step_process(1)
	chase.take_hit(999, player.global_position.x, 200.0)
	await _step_process(1)
	_check(is_instance_valid(chase) and not chase.is_queued_for_deletion() and chase.stagger_timer >= 0.25, "enemy_gwinam_chase is unkillable and only staggers on heavy hits")
	chase.queue_free()

	sm.reset_state()
	act1.queue_free()
	await _step_process(2)


# ---------------------------------------------------------------------------
# 5. Full 9-Chapter Campaign + Legacy Scenes
# ---------------------------------------------------------------------------
func _find_interactable(root_node: Node, interact_id: String) -> Node:
	for child in root_node.get_children():
		if child.get("interact_id") == interact_id:
			return child
	return null


func _test_all_chapters_and_legacy_scenes() -> void:
	var sm := root.get_node("SaveManager")
	var gm := root.get_node("GameManager")
	var im := root.get_node("InputManager")

	# Act 1 extension & barricade gate
	sm.reset_state()
	gm.current_scene_id = "act_1"
	im.set_context(im.InputContext.GAMEPLAY)
	var act1 := (load("res://WorldScenesAndScripts/1_Act1/Act1.tscn") as PackedScene).instantiate()
	root.add_child(act1)
	await _step_process(2)
	var act1_player := act1.get_node("Player")
	var act1_cps := get_nodes_in_group("checkpoints")
	var act1_benches := get_nodes_in_group("crafting_benches")
	var act1_locks := get_nodes_in_group("wave_lockdowns")
	_check(act1_cps.size() >= 2 and act1_benches.size() >= 1 and act1_locks.size() >= 1, "Act1 + act_1_ext spawns checkpoints, bench, and lockdown")
	act1._on_goal_body_entered(act1_player)
	_check(not act1.won, "Act1 Goal blocks exit before east doors are barricaded")
	var barricade := _find_interactable(act1, "east_barricade")
	_check(barricade != null and barricade.interact(act1_player) and sm.has_unlock_flag("canteen_barricaded"), "Act1 east_barricade sets canteen_barricaded")
	act1._on_goal_body_entered(act1_player)
	_check(act1.won and sm.has_unlock_flag("cleared_act_1") and sm.has_unlock_flag("skill_silent_step"), "Act1 Goal unlocks cleared_act_1 and skill_silent_step")
	act1.queue_free()
	await _step_process(2)

	# All 7 dedicated blueprint chapters (Ch.2 - Ch.8)
	var chapters := [
		{"id": "ch_2", "path": "res://WorldScenesAndScripts/Chapters/Ch2LockedIn.tscn", "skill": "skill_parry"},
		{"id": "ch_3", "path": "res://WorldScenesAndScripts/Chapters/Ch3TheBully.tscn", "skill": "skill_med_kit_plus"},
		{"id": "ch_4", "path": "res://WorldScenesAndScripts/Chapters/Ch4FirstAid.tscn", "skill": "skill_noise_lure"},
		{"id": "ch_5", "path": "res://WorldScenesAndScripts/Chapters/Ch5Recordings.tscn", "skill": "skill_iron_lungs"},
		{"id": "ch_6", "path": "res://WorldScenesAndScripts/Chapters/Ch6Volume.tscn", "skill": "skill_adrenaline"},
		{"id": "ch_7", "path": "res://WorldScenesAndScripts/Chapters/Ch7Hambie.tscn", "skill": "skill_heavy_swing"},
		{"id": "ch_8", "path": "res://WorldScenesAndScripts/Chapters/Ch8Combination.tscn", "skill": ""},
	]

	for ch in chapters:
		var cid: String = ch["id"]
		sm.reset_state()
		gm.current_scene_id = cid
		im.set_context(im.InputContext.GAMEPLAY)
		var packed := load(ch["path"]) as PackedScene
		_check(packed != null, "%s packed scene loads" % cid)
		if packed == null:
			continue
		var inst := packed.instantiate()
		root.add_child(inst)
		await _step_process(2)

		var p := inst.get_node_or_null("Player")
		var h := inst.get_node_or_null("CanvasLayer/GameHUD")
		var wp := inst.get_node_or_null("WestAreaPortal")
		_check(p != null and h != null, "%s has Player and GameHUD" % cid)
		_check(wp != null and wp.get("target_scene_id") == gm.get_prev_area(cid) and wp.get("spawn_side") == "east", "%s WestAreaPortal targets %s east" % [cid, gm.get_prev_area(cid)])

		# Enter & exit every RoomDoor in chapter
		var bp_cls := load("res://WorldScenesAndScripts/Chapters/chapter_blueprints.gd")
		var cfg: Dictionary = bp_cls.get_blueprint(cid)
		var doors_ok := true
		for r in cfg.get("rooms", []):
			var rid: String = r["id"]
			var entry := inst.get_node_or_null("Door_" + rid)
			var exit_d := inst.get_node_or_null("Exit_" + rid)
			if entry == null or exit_d == null:
				doors_ok = false
				break
			if not entry.use_door(p) or p.global_position.distance_to(exit_d.global_position) > 2.0 or not sm.has_unlock_flag("visited_" + rid):
				doors_ok = false
				break
			if not exit_d.use_door(p) or p.global_position.distance_to(entry.global_position) > 2.0:
				doors_ok = false
				break
		_check(doors_ok, "%s all %d RoomDoors enter/exit and set visited_ flags" % [cid, cfg.get("rooms", []).size()])

		# Checkpoint
		var cps := get_nodes_in_group("checkpoints")
		var benches := get_nodes_in_group("crafting_benches")
		var locks := get_nodes_in_group("wave_lockdowns")
		_check(cps.size() >= 1 and benches.size() >= 1 and locks.size() >= 1, "%s has Checkpoints, Bench, and WaveLockdown" % cid)
		if not cps.is_empty():
			p.hp = 40
			p.stamina = 10.0
			cps[0].activate_checkpoint(p)
			_check(p.hp > 40 and is_equal_approx(p.stamina, p.max_stamina) and gm.recall("checkpoint_" + cid, null) is Vector2, "%s Checkpoint restores HP/Stamina and stores respawn" % cid)

		# WaveLockdown (step actual waves on Ch.2, fast-complete on Ch.3-Ch.8)
		if not locks.is_empty():
			var lk := locks[0]
			lk.start_lockdown(p)
			_check(lk._barriers.size() == 2 and lk.state == lk.State.ACTIVE, "%s WaveLockdown spawns 2 arena barriers" % cid)
			if cid == "ch_2":
				for e in lk._active_enemies:
					if is_instance_valid(e):
						e.queue_free()
				await _step_process(1)
				lk._process(0.016)
				_check(lk.current_wave == 1 and lk._wave_delay > 0.0, "ch_2 WaveLockdown advances from wave 0 -> wave 1 after clearing enemies")
				lk._process(lk.wave_interval + 0.05)
				_check(lk._active_enemies.size() == lk.wave_counts[1], "ch_2 WaveLockdown spawns wave 1 enemies after delay")
			var xp_pre: int = sm.get_xp()
			var scrap_pre: int = sm.get_scrap()
			lk.complete_lockdown()
			_check(lk._barriers.is_empty() and sm.get_xp() == xp_pre + 40 and sm.get_scrap() == scrap_pre + 4, "%s WaveLockdown clears barriers and grants +40 XP, +4 Scrap" % cid)

		# Chapter-specific puzzles & interactables
		match cid:
			"ch_3":
				var bully_found := false
				for e in get_nodes_in_group("enemies"):
					if e.get("enemy_id") == "enemy_gwinam_bully":
						bully_found = true
						break
				_check(bully_found, "ch_3 spawns enemy_gwinam_bully")
				var shakedown := _find_interactable(inst, "gwinam_shakedown")
				var key_item := _find_interactable(inst, "stairwell_key")
				var bag_item := _find_interactable(inst, "stolen_bag")
				_check(shakedown != null and shakedown.interact(p) and sm.has_unlock_flag("seen_gwinam_shakedown"), "ch_3 gwinam_shakedown sets seen_gwinam_shakedown")
				_check(key_item != null and key_item.interact(p) and sm.has_unlock_flag("found_stairwell_key"), "ch_3 stairwell_key sets found_stairwell_key")
				_check(bag_item != null and bag_item.interact(p) and sm.has_unlock_flag("recovered_stolen_bag"), "ch_3 stolen_bag sets recovered_stolen_bag")
			"ch_4":
				var treat := _find_interactable(inst, "treat_student")
				var closet := _find_interactable(inst, "clinic_student")
				var enemy_cnt_pre := get_nodes_in_group("enemies").size()
				_check(treat != null and treat.interact(p) and sm.has_unlock_flag("treated_injured_student"), "ch_4 treat_student sets treated_injured_student")
				_check(get_nodes_in_group("enemies").size() == enemy_cnt_pre + 2, "ch_4 treating injured student spawns 2 blood-scent zombies")
				_check(closet != null and closet.interact(p) and sm.has_unlock_flag("rescued_clinic_student"), "ch_4 clinic_student sets rescued_clinic_student")
			"ch_5":
				var rec1 := _find_interactable(inst, "rec_1")
				var rec2 := _find_interactable(inst, "rec_2")
				var rec3 := _find_interactable(inst, "rec_3")
				var breaker := _find_interactable(inst, "lab_breaker")
				_check(rec1 != null and not rec1.interact(p), "ch_5 Recording #1 blocked before Lab Power restored")
				_check(breaker != null and breaker.interact(p) and sm.has_unlock_flag("restored_lab_power"), "ch_5 lab_breaker restores Lab Power")
				_check(rec1.interact(p) and rec2.interact(p) and rec3.interact(p), "ch_5 Recordings 1-3 unlock after power restored")
				var lure_node := inst.get_children().filter(func(c): return c.has_method("activate_lure"))
				_check(not lure_node.is_empty(), "ch_5 has PA Speaker SoundLure")
				if not lure_node.is_empty():
					lure_node[0].activate_lure()
					_check(sm.has_unlock_flag("used_sound_lure"), "ch_5 SoundLure sets used_sound_lure")
			"ch_6":
				var console := _find_interactable(inst, "broadcast_console")
				var spk := _find_interactable(inst, "part_speaker")
				var cab := _find_interactable(inst, "part_cable")
				var bat := _find_interactable(inst, "part_battery")
				var mus := _find_interactable(inst, "music_student")
				_check(console != null and not console.interact(p), "ch_6 Broadcast Console blocked before Speaker, Cable, and Battery")
				_check(spk.interact(p) and cab.interact(p) and bat.interact(p), "ch_6 collects Speaker, Cable, and Battery")
				_check(console.interact(p) and sm.has_unlock_flag("broadcast_music_active"), "ch_6 Broadcast Console activates once all 3 parts found")
				_check(mus != null and mus.interact(p) and sm.has_unlock_flag("rescued_music_student"), "ch_6 frees Instrument Room student")
			"ch_7":
				var chase_found := false
				for e in get_nodes_in_group("enemies"):
					if e.get("enemy_id") == "enemy_gwinam_chase":
						chase_found = true
						break
				_check(chase_found, "ch_7 spawns unkillable enemy_gwinam_chase")
				var dmed := _find_interactable(inst, "dropped_medkit")
				var park := _find_interactable(inst, "park_sunhwa")
				_check(dmed != null and dmed.interact(p) and sm.has_unlock_flag("recovered_dropped_medkit"), "ch_7 recovers Dropped Medkit")
				_check(park != null and park.interact(p) and sm.has_unlock_flag("met_park_sunhwa"), "ch_7 regroups with Ms. Park Sun-hwa")
			"ch_8":
				var clist := _find_interactable(inst, "class_list")
				var c1 := _find_interactable(inst, "clue_1")
				var c2 := _find_interactable(inst, "clue_2")
				var c3 := _find_interactable(inst, "clue_3")
				_check(clist != null and clist.interact(p) and sm.has_unlock_flag("found_class_list"), "ch_8 collects Class 2-5 Roster")
				_check(c1.interact(p) and c2.interact(p) and c3.interact(p), "ch_8 collects all 3 keypad clues")
				inst.open_keypad()
				_check(inst._keypad_status.text == "Clues Found: 4-2-9", "ch_8 Rooftop Keypad displays 'Clues Found: 4-2-9'")
				_check(not inst.try_keypad_code("123"), "ch_8 Rooftop Keypad rejects wrong PIN")
				_check(inst.try_keypad_code("429") and sm.has_unlock_flag("keypad_429_unlocked"), "ch_8 Rooftop Keypad accepts 429")
				inst._close_keypad()

		# Goal gate check (should now pass since chapter objective was completed above)
		inst._on_goal_body_entered(p)
		var skill_id: String = ch["skill"]
		var skill_ok: bool = skill_id.is_empty() or sm.has_unlock_flag(skill_id)
		_check(inst.won and skill_ok, "%s Goal completes chapter and unlocks '%s'" % [cid, skill_id if not skill_id.is_empty() else "none"])

		inst.queue_free()
		await _step_process(2)

	# Verify locked Goal rejection on a fresh chapter (ch_4)
	sm.reset_state()
	gm.current_scene_id = "ch_4"
	var ch4_locked := (load("res://WorldScenesAndScripts/Chapters/Ch4FirstAid.tscn") as PackedScene).instantiate()
	root.add_child(ch4_locked)
	await _step_process(2)
	ch4_locked._on_goal_body_entered(ch4_locked.get_node("Player"))
	_check(not ch4_locked.won, "Chapter Goal rejects exit when exit_requires flags are missing")
	ch4_locked.queue_free()
	await _step_process(2)

	# Act 3: Crates, Boss Enrage, Reinforcements cap, Timer Siren, Boss-Kill Siren, VictoryPanel
	sm.reset_state()
	gm.current_scene_id = "act_3"
	im.set_context(im.InputContext.GAMEPLAY)
	# Advance main_story quests up to quest_ch9_prep to verify rooftop_crate_broken quest tracking
	for fl in [
		"equipped_first_weapon", "canteen_barricaded", "cleared_act_1",
		"visited_room_2_5", "visited_room_2_4", "visited_faculty_room",
		"seen_gwinam_shakedown", "found_stairwell_key", "cleared_act_2_hallways",
		"visited_infirmary", "treated_injured_student",
		"restored_lab_power", "found_recording_1", "found_recording_2", "seen_virus_recording", "used_sound_lure",
		"found_speaker", "found_cable", "found_battery", "broadcast_music_active", "cleared_act_2_labs",
		"met_park_sunhwa", "seen_clue_1", "seen_byeongchan_tape", "seen_clue_3", "cleared_act_2"
	]:
		sm.add_unlock_flag(fl)
	var qm := root.get_node("QuestManager")
	for _k in range(4):
		qm.report_enemy_killed("enemy_zombie", "ch_2")
	_check(qm.is_in_progress("quest_ch9_prep"), "QuestManager activates quest_ch9_prep when Ch.1-Ch.8 complete")

	for fl_res in ["rescued_canteen_student", "rescued_clinic_student", "rescued_music_student"]:
		sm.add_unlock_flag(fl_res)

	var act3 := (load("res://WorldScenesAndScripts/3_Act3/Act3.tscn") as PackedScene).instantiate()
	root.add_child(act3)
	await _step_process(2)
	var act3_player := act3.get_node("Player")
	var act3_hud := act3.get_node("CanvasLayer/GameHUD")

	# Break 2 rooftop crates -> completes quest_ch9_prep
	act3.get_node("Crate1").take_hit(50)
	act3.get_node("Crate2").take_hit(50)
	await _step_process(1)
	_check(qm.is_completed("quest_ch9_prep"), "Breaking 2 rooftop crates completes quest_ch9_prep")

	# Boss Gwi-nam 50% enrage
	var boss := act3.get_node("BossGwinam")
	var pre_enrage_speed: float = boss.chase_speed
	boss.hp = int(boss.max_hp * 0.5)
	act3._sync_boss_state()
	_check(act3._boss_enraged and boss.chase_speed > pre_enrage_speed and act3_hud.get_node("%BossBarContainer").visible, "Boss Gwi-nam enrages <=50% HP and updates BossBar HUD")

	# Reinforcement wave caps (6 active non-boss, 30 total)
	for _w in range(12):
		act3._spawn_rooftop_reinforcements()
	var non_boss_cnt := 0
	for e in get_nodes_in_group("enemies"):
		if is_instance_valid(e) and e.get("enemy_id") != "enemy_gwinam_boss":
			non_boss_cnt += 1
	_check(non_boss_cnt == 6, "Act3 caps simultaneous non-boss rooftop reinforcements at 6")
	for e in get_nodes_in_group("enemies"):
		if is_instance_valid(e) and e.get("enemy_id") != "enemy_gwinam_boss":
			e.queue_free()
	await _step_process(1)
	for _w in range(20):
		act3._spawn_rooftop_reinforcements()
		for e in get_nodes_in_group("enemies"):
			if is_instance_valid(e) and e.get("enemy_id") != "enemy_gwinam_boss":
				e.queue_free()
		await _step_process(1)
	_check(act3._reinforcements_spawned == 30, "Act3 caps total rooftop reinforcements at 30")

	# Siren unlock path A: timer expiry + VictoryPanel stats
	act3.rescue_timer = 0.01
	act3._process(0.05)
	_check(act3.siren_ready, "Act3 enables Emergency Siren when rescue_timer reaches 0")
	_check(act3.activate_emergency_siren() and act3.won and sm.has_unlock_flag("cleared_act_3"), "Act3 Siren wins game and sets cleared_act_3")
	_check(act3.victory_panel.visible and ("Students Rescued: 3/3" in act3.victory_stats_label.text), "Act3 VictoryPanel displays accurate 3/3 rescued students summary")
	act3.queue_free()
	await _step_process(2)

	# Siren unlock path B: Boss defeat
	var act3_b := (load("res://WorldScenesAndScripts/3_Act3/Act3.tscn") as PackedScene).instantiate()
	root.add_child(act3_b)
	await _step_process(2)
	act3_b.get_node("BossGwinam").take_hit(9999, 0.0, 0.0)
	await _step_process(1)
	_check(act3_b.siren_ready, "Act3 enables Emergency Siren immediately when Boss Gwi-nam is defeated")
	act3_b.queue_free()
	await _step_process(2)

	# Legacy Act2 scenes load cleanly
	for legacy_path in [
		"res://WorldScenesAndScripts/2_Act2_Hallways/Act2Hallways.tscn",
		"res://WorldScenesAndScripts/2_Act2_Labs/Act2Labs.tscn",
		"res://WorldScenesAndScripts/2_Act2/Act2.tscn",
	]:
		var lscene := load(legacy_path) as PackedScene
		_check(lscene != null, "Legacy %s loads" % legacy_path.get_file())
		if lscene != null:
			var linst := lscene.instantiate()
			root.add_child(linst)
			await _step_process(1)
			linst.queue_free()
			await _step_process(1)

	var stm := root.get_node("StoryManager")
	if stm.is_playing():
		stm.stop()
	stm.clear_queued_cutscenes()


# ---------------------------------------------------------------------------
# 6. Complete 12 Main + 9 Side Quests, QuestLog UI & Fast Travel Panel
# ---------------------------------------------------------------------------
func _test_quests_questlog_and_travel() -> void:
	var sm := root.get_node("SaveManager")
	var qm := root.get_node("QuestManager")
	var gm := root.get_node("GameManager")
	sm.reset_state()

	# Complete all 12 main quests & 9 side quests
	var all_flags := [
		"equipped_first_weapon", "canteen_barricaded", "cleared_act_1",
		"visited_room_2_5", "visited_room_2_4", "visited_faculty_room",
		"seen_gwinam_shakedown", "found_stairwell_key", "cleared_act_2_hallways",
		"visited_infirmary", "treated_injured_student",
		"restored_lab_power", "found_recording_1", "found_recording_2", "seen_virus_recording", "used_sound_lure",
		"found_speaker", "found_cable", "found_battery", "broadcast_music_active", "cleared_act_2_labs",
		"met_park_sunhwa", "seen_clue_1", "seen_byeongchan_tape", "seen_clue_3", "cleared_act_2",
		"rescued_canteen_student", "found_phone_charger", "checked_abandoned_phone",
		"recovered_stolen_bag", "rescued_clinic_student", "used_hambie_serum",
		"rescued_music_student", "recovered_dropped_medkit", "found_class_list"
	]
	for fl in all_flags:
		sm.add_unlock_flag(fl)
		if fl == "visited_faculty_room":
			for _i in range(4):
				qm.report_enemy_killed("enemy_zombie", "ch_2")
	for _i in range(2):
		qm.report_event("rooftop_crate_broken")
	sm.add_unlock_flag("cleared_act_3")
	for _i in range(3):
		qm.report_parry()

	_check(qm.is_questline_complete("main_story"), "All 12 Main Story quests complete cleanly")
	_check(qm.is_questline_complete("side_quests"), "All 9 Side Quests complete cleanly")

	# QuestLog UI
	var ql := (load("res://UIScenesAndScript/QuestLog/QuestLog.tscn") as PackedScene).instantiate()
	root.add_child(ql)
	await _step_process(1)
	ql.open()
	_check(ql.visible and ql.get_node("%Tabs").get_tab_title(0) == "Active (0)" and ql.get_node("%Tabs").get_tab_title(1) == "Completed (21)", "QuestLog shows Active (0) and Completed (21) tabs")
	ql._step_tab(1)
	_check(ql.get_node("%Tabs").current_tab == 1, "QuestLog switches to Completed tab")
	ql.close()
	_check(not ql.visible, "QuestLog closes cleanly")
	ql.queue_free()
	await _step_process(1)

	# AreaTravelPanel locking & unlocking
	sm.reset_state()
	gm.current_scene_id = "act_1"
	var hud := (load("res://UIScenesAndScript/Shared/GameHUD.tscn") as PackedScene).instantiate()
	root.add_child(hud)
	await _step_process(1)
	hud.toggle_menu("travel")
	var tlist: VBoxContainer = hud._travel_list
	var act1_btn := tlist.get_child(0) as Button
	var ch5_btn := tlist.get_child(4) as Button
	_check(act1_btn.disabled and "(Current)" in act1_btn.text, "AreaTravelPanel marks current area disabled")
	_check(ch5_btn.disabled and "(Locked)" in ch5_btn.text, "AreaTravelPanel locks unvisited Ch.5")
	sm.add_unlock_flag("visited_area_ch_5")
	hud._refresh_travel_panel()
	await _step_process(1)
	ch5_btn = tlist.get_child(4) as Button
	_check(not ch5_btn.disabled, "AreaTravelPanel enables Ch.5 after visited_area_ch_5")
	hud.toggle_menu("travel")
	paused = false
	hud.queue_free()
	await _step_process(1)

	var stm := root.get_node("StoryManager")
	if stm.is_playing():
		stm.stop()
	stm.clear_queued_cutscenes()


# ---------------------------------------------------------------------------
# 7. StoryManager Cutscenes + Windowed-Only Checks
# ---------------------------------------------------------------------------
func _on_test_choices_shown(_opts: PackedStringArray) -> void:
	_saw_choices = true


func _drive_cutscene(choice_idx: int) -> void:
	var stm := root.get_node("StoryManager")
	for _i in range(40):
		if not stm.is_playing():
			break
		await _step_process(2)
		if not stm.is_playing():
			break
		if _saw_choices:
			_saw_choices = false
			stm.choose(choice_idx)
		else:
			stm.advance()


func _test_story_and_windowed_modals() -> void:
	var sm := root.get_node("SaveManager")
	var gm := root.get_node("GameManager")
	var im := root.get_node("InputManager")
	var stm := root.get_node("StoryManager")

	if not stm.choices_shown.is_connected(_on_test_choices_shown):
		stm.choices_shown.connect(_on_test_choices_shown)

	# Choice branch 0
	sm.reset_state()
	im.set_context(im.InputContext.GAMEPLAY)
	_saw_choices = false
	stm.play("ch3_shakedown")
	await _drive_cutscene(0)
	_check(not stm.is_playing() and sm.has_unlock_flag("hid_meds") and sm.has_unlock_flag("seen_gwinam_shakedown") and stm.has_seen("ch3_shakedown"), "ch3_shakedown choice 0 sets hid_meds, seen_gwinam_shakedown, and seen_ch3_shakedown")
	_check(im.is_gameplay_enabled(), "StoryManager restores GAMEPLAY input context after cutscene finishes")

	# Choice branch 1
	sm.reset_state()
	im.set_context(im.InputContext.GAMEPLAY)
	_saw_choices = false
	stm.play("ch3_shakedown")
	await _drive_cutscene(1)
	_check(not stm.is_playing() and sm.has_unlock_flag("hid_weapons"), "ch3_shakedown choice 1 sets hid_weapons")

	# Skip cutscene
	sm.reset_state()
	im.set_context(im.InputContext.GAMEPLAY)
	stm.play("ch1_lunch_break")
	await _step_process(1)
	stm.skip()
	await _step_process(3)
	_check(not stm.is_playing() and stm.has_seen("ch1_lunch_break") and im.is_gameplay_enabled(), "StoryManager.skip finishes ch1_lunch_break and restores input")

	if _is_headless():
		_skip("DialogueBox UI visibility during cutscene", "requires non-headless display")
		_skip("Ch.5 quest completion cutscene triggers in ch_5", "StoryManager._on_quest_completed returns early in headless")
		_skip("CraftingBench pause/modal isolation", "CraftingBench skips get_tree().paused in headless")
		_skip("RooftopKeypad pause/modal isolation", "RooftopKeypad skips get_tree().paused in headless")
		_skip("GameManager.hit_stop restores Engine.time_scale", "hit_stop returns early in headless")
		if stm.choices_shown.is_connected(_on_test_choices_shown):
			stm.choices_shown.disconnect(_on_test_choices_shown)
		return

	# --- Windowed-only checks ---
	# 1. DialogueBox live rendering
	sm.reset_state()
	im.set_context(im.InputContext.GAMEPLAY)
	var dlg := stm.get_node_or_null("DialogueBox")
	stm.play("ch1_lunch_break")
	await _step_process(2)
	_check(dlg != null and dlg.get_node("%Box").visible == true, "DialogueBox becomes visible during live cutscene")
	stm.skip()
	await _step_process(3)
	_check(dlg != null and dlg.get_node("%Box").visible == false, "DialogueBox hides cleanly after cutscene skip")

	# 2. Real bug probe: Ch.5 quest completion cutscene plays immediately in ch_5
	sm.reset_state()
	gm.current_scene_id = "ch_5"
	im.set_context(im.InputContext.GAMEPLAY)
	stm._on_quest_completed("quest_ch5_recordings")
	await _step_process(2)
	_check(stm.is_playing() and stm.get_running_id() == "ch5_recordings", "Ch.5 completion cutscene ch5_recordings plays immediately while in ch_5")
	if stm.is_playing():
		stm.stop()
	stm.clear_queued_cutscenes()
	gm.current_scene_id = ""

	# 3. Real bug probe: CraftingBench pause & Esc/OptionsMenu modal isolation
	sm.reset_state()
	gm.current_scene_id = "ch_2"
	im.set_context(im.InputContext.GAMEPLAY)
	var ch2 := (load("res://WorldScenesAndScripts/Chapters/Ch2LockedIn.tscn") as PackedScene).instantiate()
	root.add_child(ch2)
	await _step_process(2)
	var ch2_bench := get_nodes_in_group("crafting_benches")[0]
	var ch2_hud := ch2.get_node("CanvasLayer/GameHUD")
	ch2_bench.open_bench(ch2.get_node("Player"))
	await _step_process(1)
	_check(paused and not im.is_gameplay_enabled(), "Opening CraftingBench pauses tree and disables gameplay input")
	# Simulate Esc while bench is open: GameManager._input runs on the root tree unless bench is in pause_submodal
	var esc_ev := InputEventAction.new()
	esc_ev.action = "ui_cancel"
	esc_ev.pressed = true
	Input.parse_input_event(esc_ev)
	await _step_process(2)
	var esc_clean: bool = not ch2_hud.get_node("%OptionsMenu").visible and (not ch2_bench.is_bench_open() or paused)
	_check(esc_clean, "Pressing Esc while CraftingBench is open closes bench or keeps pause consistent without popping OptionsMenu")
	ch2_bench.close_bench()
	paused = false
	ch2.queue_free()
	await _step_process(2)

	# 4. Real bug probe: RooftopKeypad pause & Esc/OptionsMenu modal isolation
	sm.reset_state()
	gm.current_scene_id = "ch_8"
	im.set_context(im.InputContext.GAMEPLAY)
	var ch8 := (load("res://WorldScenesAndScripts/Chapters/Ch8Combination.tscn") as PackedScene).instantiate()
	root.add_child(ch8)
	await _step_process(2)
	var ch8_hud := ch8.get_node("CanvasLayer/GameHUD")
	ch8.open_keypad()
	await _step_process(1)
	_check(paused and not im.is_gameplay_enabled(), "Opening RooftopKeypad pauses tree and disables gameplay input")
	if ch8._keypad_overlay != null:
		ch8._keypad_overlay.grab_focus()
	Input.parse_input_event(esc_ev)
	await _step_process(2)
	_check(not ch8_hud.get_node("%OptionsMenu").visible and not ch8._keypad_panel.visible and not paused and im.is_gameplay_enabled(), "Pressing Esc after outside-click focus loss closes RooftopKeypad cleanly and restores GAMEPLAY")
	ch8._close_keypad()
	paused = false
	ch8.queue_free()
	await _step_process(2)

	# 5. hit_stop restores Engine.time_scale
	await gm.hit_stop(0.02)
	_check(is_equal_approx(Engine.time_scale, 1.0), "GameManager.hit_stop restores Engine.time_scale to 1.0")

	if stm.choices_shown.is_connected(_on_test_choices_shown):
		stm.choices_shown.disconnect(_on_test_choices_shown)
