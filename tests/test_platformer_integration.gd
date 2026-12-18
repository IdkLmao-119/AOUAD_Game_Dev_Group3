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


func _tap_joypad(btn_idx: int) -> void:
	var ev_down := InputEventJoypadButton.new()
	ev_down.button_index = btn_idx
	ev_down.pressed = true
	Input.parse_input_event(ev_down)
	await physics_frame
	await process_frame
	var ev_up := InputEventJoypadButton.new()
	ev_up.button_index = btn_idx
	ev_up.pressed = false
	Input.parse_input_event(ev_up)
	await process_frame


func _run() -> void:
	print("=== Platformer Integration Tests ===")
	var im := root.get_node_or_null("InputManager")
	var sm := root.get_node_or_null("SaveManager")

	# 1. MainMenu scene
	var menu_scene := load("res://UIScenesAndScript/MainMenu/MainMenu.tscn") as PackedScene
	_check(menu_scene != null, "MainMenu.tscn loads")
	if menu_scene != null:
		var menu := menu_scene.instantiate()
		root.add_child(menu)
		await process_frame
		_check(menu.get_node_or_null("%StartButton") != null, "MainMenu has %StartButton")
		_check(menu.get_node_or_null("%QuickPlayButton") != null, "MainMenu has %QuickPlayButton")
		_check(menu.get_node_or_null("%OptionsButton") != null, "MainMenu has %OptionsButton")
		_check(menu.get_node_or_null("%OptionsMenu") != null, "MainMenu has %OptionsMenu")
		menu.queue_free()
		await process_frame

	# 1b. MainMenu Options, Controls & Volume/Fullscreen integration
	if menu_scene != null and sm != null:
		var gm_opt := root.get_node_or_null("GameManager")
		var orig_master: float = gm_opt.get_bus_volume("Master") if gm_opt != null else 1.0
		var orig_fs: bool = sm.is_fullscreen()
		var menu2 := menu_scene.instantiate()
		root.add_child(menu2)
		await process_frame
		menu2._on_options_button_pressed()
		var m_opt := menu2.get_node_or_null("%OptionsMenu")
		_check(m_opt != null and m_opt.visible == true, "MainMenu opens %OptionsMenu")
		if m_opt != null and gm_opt != null:
			var m_slider := m_opt.get_node_or_null("%MasterSlider") as HSlider
			if m_slider != null:
				m_slider.value = 0.4
			_check(is_equal_approx(gm_opt.get_bus_volume("Master"), 0.4), "Options %MasterSlider updates Master audio bus")
			var fs_btn := m_opt.get_node_or_null("%FullscreenButton") as Button
			m_opt._on_fullscreen_button_pressed()
			_check(sm.is_fullscreen() == (not orig_fs) and fs_btn != null and fs_btn.text == ("Fullscreen" if not orig_fs else "Windowed"), "Options %FullscreenButton toggles fullscreen state")
			m_opt._on_fullscreen_button_pressed()
			_check(sm.is_fullscreen() == orig_fs, "Options %FullscreenButton toggles back to original state")
			m_opt.call(&"close")
			gm_opt.set_bus_volume("Master", orig_master)
			sm.save_settings()
		menu2._on_controls_pressed()
		var m_ctrl := menu2.get_node_or_null("%ControlsOverlay") as Control
		_check(m_ctrl != null and m_ctrl.visible == true, "MainMenu opens %ControlsOverlay")
		var esc_menu_ev := InputEventAction.new()
		esc_menu_ev.action = "ui_cancel"
		esc_menu_ev.pressed = true
		menu2._unhandled_input(esc_menu_ev)
		_check(m_ctrl != null and m_ctrl.visible == false, "MainMenu %ControlsOverlay closes on ui_cancel")
		menu2.queue_free()
		await process_frame

	# 2. Act1 scene
	if sm != null:
		sm.reset_state()
	if im != null:
		im.set_context(im.InputContext.GAMEPLAY)

	var act1_scene := load("res://WorldScenesAndScripts/1_Act1/Act1.tscn") as PackedScene
	_check(act1_scene != null, "Act1.tscn loads")
	if act1_scene != null:
		var act1 := act1_scene.instantiate()
		root.add_child(act1)
		await process_frame
		await process_frame
		await physics_frame
		await physics_frame

		var terrain := act1.get_node_or_null("TerrainGroup/Terrain1") as StaticBody2D
		_check(terrain != null and terrain.scale == Vector2.ONE and terrain.collision_layer == 1,
			"TerrainGroup/Terrain1 is StaticBody2D with scale (1,1) and layer 1")

		var patrol_enemy := act1.get_node_or_null("PatrolEnemy")
		_check(patrol_enemy != null and is_equal_approx(patrol_enemy.move_speed, 90.0),
			"PatrolEnemy loads move_speed 90.0 from GameDB")
		if patrol_enemy != null:
			var ztex: Texture2D = patrol_enemy._get_sprite_texture()
			_check(patrol_enemy.get_sprite_key() == "zombie" and ztex != null and ztex.get_size() == Vector2(352, 96),
				"PatrolEnemy loads zombie 352x96 sprite sheet")
		var enemy_scene := load("res://WorldScenesAndScripts/Enemies/PatrolEnemy.tscn") as PackedScene
		if enemy_scene != null:
			var hambie := enemy_scene.instantiate()
			hambie.enemy_id = "enemy_hambie"
			act1.add_child(hambie)
			await process_frame
			var htex: Texture2D = hambie._get_sprite_texture()
			_check(hambie.get_sprite_key() == "hambie" and htex != null and htex.get_size() == Vector2(352, 96),
				"PatrolEnemy loads hambie 352x96 sprite sheet")
			hambie.queue_free()
			await process_frame

		var player := act1.get_node_or_null("Player")
		var hud := act1.get_node_or_null("CanvasLayer/GameHUD")
		_check(player != null and player.is_in_group("player"), "Player exists in group 'player'")
		_check(hud != null, "CanvasLayer/GameHUD exists")

		if player != null and hud != null:
			var art_rig := player.get_node_or_null("Visual/ArtRig")
			var sprites_ok := art_rig != null
			if sprites_ok:
				sprites_ok = art_rig.get_sprite_key("scavenger", "weapon_mop") == "scavenger_mop"
				for cid in ["scavenger", "brawler", "medic", "namra"]:
					var skey: String = art_rig.get_sprite_key(cid, "")
					sprites_ok = sprites_ok and art_rig._get_texture(skey) != null
				sprites_ok = sprites_ok and art_rig._get_texture("scavenger_mop") != null
			_check(sprites_ok, "Player ArtRig loads sprite sheets for all classes and Cheong-san mop")
			_check(player.hp == 100 and player.has_double_jump == false, "Player starts with 100 HP (Scavenger) and no double jump")
			if sm != null:
				sm.unlock_powerup("powerup_double_jump")
				sm.add_unlock_flag("unlock_double_jump")
			player.grant_double_jump()
			_check(player.has_double_jump == true, "grant_double_jump enables double jump")
			var status_label := hud.get_node_or_null("%StatusLabel") as Label
			_check(status_label != null and "Double Jump" in status_label.text, "GameHUD StatusLabel reflects Double Jump")
			_check(hud.get_active_toast_text() != "", "GameHUD shows unlock toast")

			player.take_damage(10)
			_check(player.hp == 90, "take_damage(10) reduces HP to 90")
			player.take_damage(10)
			_check(player.hp == 90, "invuln_timer blocks immediate second hit")

			player.bounce()
			_check(player.velocity.y < 0.0, "bounce() applies upward velocity")

			if sm != null:
				sm.set_class_id("brawler")
				_check(player.equip_weapon("weapon_chair") and player.weapon_durability == 10, "Brawler Iron Grip doubles weapon_chair durability to 10")
				sm.set_class_id("medic")
				player.invuln_timer = 0.0
				player.take_damage(70)
				var hp_before_heal: int = player.hp
				player.apply_powerup("powerup_first_aid")
				_check(player.hp > hp_before_heal, "Medic Field Dressing heals with First Aid Kit")
				player.apply_powerup("powerup_hambie_serum")
				_check(player.infection == 20, "Hambie Serum adds 20% infection")
				sm.set_class_id("namra")
				player.apply_powerup("powerup_hambie_serum")
				_check(player.infection == 30, "Nam-ra Halfbie Blood halves Hambie Serum infection (+10%)")

				var enemy_for_parry := act1.get_node_or_null("PatrolEnemy")
				if enemy_for_parry != null:
					var stomp_hp: int = enemy_for_parry.hp
					player.global_position = enemy_for_parry.global_position + Vector2(0, -16)
					player.velocity.y = 120.0
					enemy_for_parry._on_hitbox_body_entered(player)
					_check(player.velocity.y < 0.0 and enemy_for_parry.hp == stomp_hp and enemy_for_parry.stagger_timer > 0.5, "Stomping enemy bounces player and stuns without dealing damage")
					enemy_for_parry.stagger_timer = 0.0
					enemy_for_parry.global_position = player.global_position + Vector2(30, 0)
					player.invuln_timer = 0.0
					var hp_pre_parry: int = player.hp
					var enemy_hp_pre_parry: int = enemy_for_parry.hp
					_check(player.parry_stance(), "Player enters parry stance")
					player.take_damage(15, enemy_for_parry.global_position.x)
					_check(player.hp == hp_pre_parry and enemy_for_parry.hp < enemy_hp_pre_parry and enemy_for_parry.stagger_timer > 1.0, "Parry negates damage, counter-hits, and triggers parry stun")

			player.apply_powerup("powerup_energy_drink")
			player.apply_powerup("powerup_painkillers")
			player.apply_powerup("powerup_hambie_serum")
			await process_frame
			_check(hud.get_node("%SpdLabel").visible == true, "GameHUD shows SPD badge on speed buff")
			_check(hud.get_node("%DefLabel").visible == true, "GameHUD shows DEF badge on defense buff")
			_check(hud.get_node("%DmgLabel").visible == true, "GameHUD shows DMG badge on attack buff")
			_check(hud.get_node("%InfectionBar").visible == true, "GameHUD shows InfectionBar when infected")

			var crate := act1.get_node_or_null("BreakableCrate")
			if crate != null and player != null:
				player.global_position = crate.global_position + Vector2(-24, 0)
				player.facing_dir = 1.0
				var hits: int = player.attack_melee()
				await process_frame
				_check(hits >= 1 and not is_instance_valid(crate), "Player melee breaks BreakableCrate")
				var spawned_weapon := false
				for child in act1.get_children():
					if child.get("weapon_id") == "weapon_knife":
						spawned_weapon = true
						break
				_check(spawned_weapon, "BreakableCrate spawns weapon_knife WeaponPickup drop")

			var lore := act1.get_node_or_null("LoreCanteen")
			if lore != null and player != null:
				lore._on_body_entered(player)
				_check(sm != null and sm.has_unlock_flag("seen_canteen_outbreak"), "LoreTrigger sets seen_canteen_outbreak flag")
				_check("canteen" in hud.get_active_toast_text().to_lower(), "LoreTrigger shows message on GameHUD")

			var trapped := act1.get_node_or_null("TrappedStudent")
			if trapped != null and player != null:
				_check(trapped.interact(player) and sm != null and sm.has_unlock_flag("rescued_canteen_student"), "TrappedStudent sets rescued_canteen_student flag")

			var lure_node := act1.get_node_or_null("SoundLure")
			if lure_node == null:
				var lure_scene := load("res://WorldScenesAndScripts/Interactables/SoundLure.tscn") as PackedScene
				lure_node = lure_scene.instantiate()
				act1.add_child(lure_node)
			lure_node.activate_lure()
			_check(root.get_node("GameManager").get_active_lure_position() != null, "SoundLure sets active lure position in GameManager")

		_check(act1.has_method("get_scene_state") and act1.get_scene_state().has("player_pos"),
			"Act1 implements get_scene_state() with player_pos")

		var gm := root.get_node_or_null("GameManager")
		if gm != null and hud != null:
			gm.current_scene_id = "act_1"
			gm.set_paused(true)
			_check(hud.get_node("%OptionsMenu").visible == true, "GameManager.set_paused(true) shows %OptionsMenu")
			var pause_opt := hud.get_node("%OptionsMenu")
			_check(pause_opt.get_node("%ControlsButton").visible == true, "Pause %OptionsMenu shows %ControlsButton")
			pause_opt._on_controls_button_pressed()
			var pause_ctrl := pause_opt.get_node("%ControlsOverlay") as Control
			_check(pause_ctrl.visible == true and pause_ctrl.is_in_group("pause_submodal"), "Pause %ControlsOverlay opens as pause_submodal")
			var esc_pause_ev := InputEventAction.new()
			esc_pause_ev.action = "ui_cancel"
			esc_pause_ev.pressed = true
			gm._input(esc_pause_ev)
			pause_opt._unhandled_input(esc_pause_ev)
			_check(gm.is_paused() == true and pause_ctrl.visible == false, "ui_cancel closes pause %ControlsOverlay without unpausing game")
			gm.set_paused(false)
			_check(hud.get_node("%OptionsMenu").visible == false, "GameManager.set_paused(false) hides %OptionsMenu")

			# Live Joypad button dispatch verification (all newly wired gamepad actions)
			if im != null and player != null and sm != null:
				im.set_context(im.InputContext.GAMEPLAY)
				await _tap_joypad(JOY_BUTTON_LEFT_STICK)
				_check(hud.get_node("%QuestLog").visible == true and paused == true,
					"Joypad L3 (quest_log) opens QuestLog")
				await _tap_joypad(JOY_BUTTON_LEFT_STICK)
				_check(hud.get_node("%QuestLog").visible == false and paused == false and im.is_gameplay_enabled(),
					"Joypad L3 (quest_log) closes QuestLog and restores GAMEPLAY")

				await _tap_joypad(JOY_BUTTON_RIGHT_STICK)
				_check(hud.get_node("Overlays/AreaTravelPanel").visible == true and paused == true,
					"Joypad R3 (area_map) opens AreaTravelPanel")
				await _tap_joypad(JOY_BUTTON_RIGHT_STICK)
				_check(hud.get_node("Overlays/AreaTravelPanel").visible == false and paused == false and im.is_gameplay_enabled(),
					"Joypad R3 (area_map) closes AreaTravelPanel and restores GAMEPLAY")

				await _tap_joypad(JOY_BUTTON_START)
				_check(gm.is_paused() == true and hud.get_node("%OptionsMenu").visible == true,
					"Joypad Start (tl_pause) opens pause menu")
				await _tap_joypad(JOY_BUTTON_START)
				_check(gm.is_paused() == false and hud.get_node("%OptionsMenu").visible == false,
					"Joypad Start (tl_pause) resumes gameplay")

				sm.add_medkit(1)
				player.hp = 40
				await _tap_joypad(JOY_BUTTON_DPAD_UP)
				_check(player.hp > 40 and sm.get_medkit_count() == 0,
					"Joypad D-Up (use_medkit) heals player and consumes kit")

				sm.add_lure(1)
				gm.clear_sound_lure()
				await _tap_joypad(JOY_BUTTON_DPAD_DOWN)
				_check(gm.get_active_lure_position() != null and sm.get_lure_count() == 0,
					"Joypad D-Down (throw_lure) deploys active lure and consumes lure")
				gm.clear_sound_lure()

				sm.add_unlock_flag("skill_heavy_swing")
				player.stamina = player.max_stamina
				player.attack_cooldown_timer = 0.0
				player.slash_timer = 0.0
				var stam_pre_heavy: float = player.stamina
				await _tap_joypad(JOY_BUTTON_RIGHT_SHOULDER)
				_check(player.stamina < stam_pre_heavy and player.slash_timer > 0.0,
					"Joypad RB (heavy_attack) triggers heavy attack")

				player.attack_cooldown_timer = 0.0
				player.slash_timer = 0.0
				await _tap_joypad(JOY_BUTTON_X)
				_check(player.slash_timer > 0.0, "Joypad X (attack) triggers melee swing")

				player.dodge_timer = 0.0
				player.stamina = player.max_stamina
				await _tap_joypad(JOY_BUTTON_B)
				_check(player.dodge_timer > 0.0, "Joypad B (dodge) triggers dodge roll")

				player.dodge_timer = 0.0
				player.parry_cooldown = 0.0
				player.parry_timer = 0.0
				player.stamina = player.max_stamina
				await _tap_joypad(JOY_BUTTON_LEFT_SHOULDER)
				_check(player.parry_timer > 0.0, "Joypad LB (parry) activates parry stance")

				var hints_pre_joy: int = sm.get_hints_left()
				await _tap_joypad(JOY_BUTTON_BACK)
				_check(sm.get_hints_left() == hints_pre_joy - 1, "Joypad Back (mentor_hint) uses a mentor hint")

			gm.current_scene_id = ""
			gm.forget("act_1")

		act1.queue_free()
		await process_frame

	# 2b. Act2Hallways scene & Accessible Classrooms
	var hall_scene := load("res://WorldScenesAndScripts/2_Act2_Hallways/Act2Hallways.tscn") as PackedScene
	_check(hall_scene != null, "Act2Hallways.tscn loads")
	if hall_scene != null:
		if sm != null:
			sm.reset_state()
		var hall := hall_scene.instantiate()
		root.add_child(hall)
		await process_frame
		var hp := hall.get_node_or_null("Player")
		var d25 := hall.get_node_or_null("Door25")
		var e25 := hall.get_node_or_null("Exit25")
		_check(hp != null and d25 != null and e25 != null, "Act2Hallways has Player and Room 2-5 doors")
		if hp != null and d25 != null and e25 != null:
			_check(d25.use_door(hp) and hp.global_position.distance_to(e25.global_position) < 2.0, "Door25 teleports Player inside Room 2-5")
			_check(e25.use_door(hp) and hp.global_position.distance_to(d25.global_position) < 2.0, "Exit25 returns Player to hallway")
		_check(hall.try_exit_stage() == false, "Act2Hallways exit blocked while GwinamBully is alive")
		hall._on_bully_died("enemy_gwinam_bully")
		_check(hall.try_exit_stage() == true and sm != null and sm.has_unlock_flag("cleared_act_2_hallways"), "Act2Hallways exit unlocks cleared_act_2_hallways after bully defeat")
		hall.queue_free()
		await process_frame

	# 2c. Act2Labs scene & Science Lab Recording
	var labs_scene := load("res://WorldScenesAndScripts/2_Act2_Labs/Act2Labs.tscn") as PackedScene
	_check(labs_scene != null, "Act2Labs.tscn loads")
	if labs_scene != null:
		if sm != null:
			sm.reset_state()
		var labs := labs_scene.instantiate()
		root.add_child(labs)
		await process_frame
		var lp := labs.get_node_or_null("Player")
		var d_bio := labs.get_node_or_null("DoorBioLab")
		var e_bio := labs.get_node_or_null("ExitBioLab")
		if lp != null and d_bio != null and e_bio != null:
			_check(d_bio.use_door(lp) and lp.global_position.distance_to(e_bio.global_position) < 2.0, "DoorBioLab teleports Player inside Science Lab")
		var clinic_cab := labs.get_node_or_null("ClinicMedCabinet")
		if clinic_cab != null and lp != null:
			_check(clinic_cab.interact(lp) and sm != null and sm.has_unlock_flag("treated_injured_student"), "ClinicMedCabinet treats wound and sets flag")
		var music_con := labs.get_node_or_null("MusicConsole")
		if music_con != null and lp != null:
			_check(music_con.interact(lp) == false, "MusicConsole requires Speaker, Cable, and Battery first")
			if sm != null:
				sm.add_unlock_flag("found_speaker")
				sm.add_unlock_flag("found_cable")
				sm.add_unlock_flag("found_battery")
			_check(music_con.interact(lp) and sm != null and sm.has_unlock_flag("broadcast_music_active"), "MusicConsole activates after collecting all 3 parts")
		_check(labs.try_exit_stage() == false, "Act2Labs exit blocked before finding virus recording")
		if sm != null:
			sm.add_unlock_flag("seen_virus_recording")
		_check(labs.try_exit_stage() == true and sm != null and sm.has_unlock_flag("cleared_act_2_labs"), "Act2Labs exit unlocks cleared_act_2_labs after virus recording")
		labs.queue_free()
		await process_frame

	# 3. Act2 scene & Rooftop Keypad
	var act2_scene := load("res://WorldScenesAndScripts/2_Act2/Act2.tscn") as PackedScene
	_check(act2_scene != null, "Act2.tscn loads")
	if act2_scene != null:
		var act2 := act2_scene.instantiate()
		root.add_child(act2)
		await process_frame
		_check(act2.get_node_or_null("LoreClue1") != null and act2.get_node_or_null("LoreByeongchanTape") != null and act2.get_node_or_null("LoreClue3") != null, "Act2 has all 3 keypad clues")
		_check(act2.get_node_or_null("ParkSunHwa") is Area2D, "Act2 ParkSunHwa is an Area2D NPC")
		for _f in range(10):
			await physics_frame
		_check(act2.submit_keypad_code("000") == false, "Act2 wrong keypad code triggers alarm")
		_check(act2.submit_keypad_code("429") == true and sm != null and sm.has_unlock_flag("cleared_act_2"), "Act2 code 429 unlocks cleared_act_2")
		act2.queue_free()
		await process_frame

	# 3b. Dedicated Chapters Ch.2, Ch.4, Ch.6, Ch.8 + Checkpoints, Bench & WaveLockdown
	var ch2_scene := load("res://WorldScenesAndScripts/Chapters/Ch2LockedIn.tscn") as PackedScene
	_check(ch2_scene != null, "Ch2LockedIn.tscn loads")
	if ch2_scene != null:
		if sm != null:
			sm.reset_state()
		var ch2 := ch2_scene.instantiate()
		root.add_child(ch2)
		await process_frame
		var ch2_player := ch2.get_node_or_null("Player")
		var d_25 := ch2.get_node_or_null("Door_room_2_5")
		var ch2_west := ch2.get_node_or_null("WestAreaPortal")
		_check(ch2_west != null and ch2_west.get("target_scene_id") == "act_1" and ch2_west.get("spawn_side") == "east", "Ch2 spawns WestAreaPortal targeting act_1 east side")
		var ch2_hud := ch2.get_node_or_null("CanvasLayer/GameHUD")
		_check(ch2_hud != null and ch2_hud.get_node_or_null("%AreasButton") != null, "GameHUD has %AreasButton")
		if ch2_hud != null:
			ch2_hud.toggle_menu("travel")
			var tp := ch2_hud.get_node_or_null("Overlays/AreaTravelPanel")
			_check(tp != null and tp.visible == true, "GameHUD toggle_menu('travel') opens AreaTravelPanel")
			ch2_hud.toggle_menu("travel")
			_check(tp != null and tp.visible == false, "GameHUD toggle_menu('travel') closes AreaTravelPanel")
		_check(ch2_player != null and d_25 != null, "Ch2 builds Door_room_2_5 from ChapterBlueprints")
		if ch2_player != null and d_25 != null:
			_check(d_25.use_door(ch2_player) and sm != null and sm.has_unlock_flag("visited_room_2_5"), "Ch2 Door_room_2_5 sets visited_room_2_5")
		var cps := root.get_tree().get_nodes_in_group("checkpoints")
		var benches := root.get_tree().get_nodes_in_group("crafting_benches")
		var locks := root.get_tree().get_nodes_in_group("wave_lockdowns")
		_check(cps.size() >= 2 and benches.size() >= 1 and locks.size() >= 1, "Ch2 spawns Checkpoints, CraftingBench, and WaveLockdown")
		if not cps.is_empty() and ch2_player != null:
			var gm_ch2 := root.get_node_or_null("GameManager")
			if gm_ch2 != null:
				gm_ch2.current_scene_id = "ch_2"
			cps[0].activate_checkpoint(ch2_player)
			_check(gm_ch2 != null and gm_ch2.recall("checkpoint_ch_2", null) is Vector2, "CheckpointStation stores respawn position in GameManager")
		if not benches.is_empty() and sm != null and ch2_player != null:
			sm.add_scrap(5)
			_check(benches[0].craft_recipe("first_aid_kit", ch2_player) and sm.get_medkit_count() == 1, "CraftingBench crafts First-Aid Kit from Scrap")
			_check(benches[0].craft_recipe("noise_lure", ch2_player) and sm.get_lure_count() == 1, "CraftingBench crafts Pocket Noise Lure from Scrap")
			benches[0].open_bench(ch2_player)
			_check(benches[0].is_bench_open() == true and im != null and im.context == im.InputContext.MENU and benches[0]._panel.is_in_group("pause_submodal"),
				"CraftingBench opens as pause_submodal in MENU context")
			benches[0].close_bench()
			_check(benches[0].is_bench_open() == false and im != null and im.context == im.InputContext.GAMEPLAY,
				"CraftingBench restores GAMEPLAY context on close")
		if not locks.is_empty() and ch2_player != null:
			locks[0].start_lockdown(ch2_player)
			locks[0].complete_lockdown()
			_check(sm != null and sm.has_unlock_flag("lockdown_ch2_cleared"), "WaveLockdown completion sets lockdown_ch2_cleared")

		# Checkpoint + weapon durability + vitals + Continue persistence round-trip
		var gm_persist := root.get_node_or_null("GameManager")
		var expected_cp_pos := Vector2.ZERO
		var expected_hp: int = 0
		if not cps.is_empty() and sm != null and gm_persist != null and ch2_player != null:
			gm_persist.current_scene_id = "ch_2"
			ch2_player.equip_weapon("weapon_chair")
			ch2_player.weapon_durability = 3
			sm.set_equipped_weapon("weapon_chair", 3)
			ch2_player.hp = 62
			ch2_player.infection = 25
			ch2_player._emit_stats()
			cps[0].activate_checkpoint(ch2_player)
			expected_cp_pos = cps[0].global_position
			expected_hp = ch2_player.hp
			_check(sm.save_slot(98), "SaveManager saves slot 98 at Ch2 checkpoint")

		ch2.queue_free()
		await process_frame

		if not cps.is_empty() and sm != null and gm_persist != null:
			sm.reset_state()
			_check(gm_persist.recall("checkpoint_ch_2", null) == null, "SaveManager.reset_state clears checkpoint memory")
			_check(sm.load_slot(98), "SaveManager loads slot 98 for Continue")
			_check(sm.save_game() == true, "SaveManager.save_game succeeds after load_slot (active slot preserved)")
			_check(sm.get_saved_scene() == "ch_2" and sm.get_checkpoint_scene() == "ch_2", "Loaded slot 98 restores saved_scene and checkpoint_scene")
			var ch2_loaded := ch2_scene.instantiate()
			root.add_child(ch2_loaded)
			await process_frame
			await process_frame
			var lp2 := ch2_loaded.get_node_or_null("Player")
			_check(lp2 != null and absf(lp2.global_position.x - expected_cp_pos.x) < 2.0 and lp2.global_position.distance_to(expected_cp_pos) <= 8.0, "Continued player spawns at saved checkpoint position")
			_check(lp2 != null and lp2.weapon_id == "weapon_chair" and lp2.weapon_durability == 3, "Continued player restores weapon_chair and durability 3")
			_check(lp2 != null and lp2.hp == expected_hp and lp2.infection == 25, "Continued player restores saved HP and infection")
			if lp2 != null:
				gm_persist.current_scene_id = ""
				lp2._die()
				_check(lp2._dying == true and sm.get_saved_hp() == -1 and sm.get_saved_infection() == 0, "Player._die() guards re-entry and clears saved vitals")
			ch2_loaded.queue_free()
			await process_frame
			sm.delete_save(98)
			gm_persist.forget("checkpoint_ch_2")
			gm_persist.current_scene_id = ""

	for ch_path in [
		"res://WorldScenesAndScripts/Chapters/Ch4FirstAid.tscn",
		"res://WorldScenesAndScripts/Chapters/Ch6Volume.tscn",
	]:
		var sc := load(ch_path) as PackedScene
		_check(sc != null, "%s loads" % ch_path.get_file())
		if sc != null:
			var inst := sc.instantiate()
			root.add_child(inst)
			await process_frame
			inst.queue_free()
			await process_frame

	var ch8_scene := load("res://WorldScenesAndScripts/Chapters/Ch8Combination.tscn") as PackedScene
	_check(ch8_scene != null, "Ch8Combination.tscn loads")
	if ch8_scene != null:
		if sm != null:
			sm.reset_state()
			sm.apply_chapter_select_loadout("ch_8")
			_check(sm.has_powerup("powerup_double_jump") and sm.has_skill("skill_heavy_swing") and sm.get_medkit_count() >= 1 and sm.get_lure_count() >= 1,
				"Chapter Select ch_8 loadout grants Double Jump, skills, medkit, and lure")
		var ch8 := ch8_scene.instantiate()
		root.add_child(ch8)
		await process_frame
		var ch8_player := ch8.get_node_or_null("Player")
		_check(ch8_player != null and ch8_player.has_double_jump == true and ch8_player.max_hp > 100,
			"Ch8 Player receives Chapter Select Double Jump and boosted max_hp")
		ch8.open_keypad()
		_check(ch8._keypad_overlay != null and ch8._keypad_overlay.visible == true and ch8._keypad_panel.visible == true and ch8._keypad_overlay.is_in_group("pause_submodal") and im != null and im.context == im.InputContext.MENU,
			"Ch8 RooftopKeypad opens as pause_submodal in MENU context")
		var unlock_btn: Button = null
		if ch8._keypad_panel != null:
			for bnode in ch8._keypad_panel.find_children("", "Button", true, false):
				if bnode is Button and bnode.text == "Unlock":
					unlock_btn = bnode
					break
		if unlock_btn != null:
			unlock_btn.grab_focus()
			var esc_kp_ev := InputEventAction.new()
			esc_kp_ev.action = "ui_cancel"
			esc_kp_ev.pressed = true
			unlock_btn.gui_input.emit(esc_kp_ev)
		_check(ch8._keypad_panel != null and ch8._keypad_panel.visible == false and im != null and im.context == im.InputContext.GAMEPLAY,
			"Ch8 RooftopKeypad closes on ui_cancel even when Unlock button is focused")
		_check(ch8.try_keypad_code("000") == false, "Ch8 keypad rejects invalid code")
		_check(ch8.try_keypad_code("429") == true and sm != null and sm.has_unlock_flag("keypad_429_unlocked"), "Ch8 keypad 429 sets keypad_429_unlocked")
		ch8.queue_free()
		await process_frame

	# 4. Act3 scene & Rooftop Siren
	var act3_scene := load("res://WorldScenesAndScripts/3_Act3/Act3.tscn") as PackedScene
	_check(act3_scene != null, "Act3.tscn loads")
	if act3_scene != null:
		if sm != null:
			sm.reset_state()
		var act3 := act3_scene.instantiate()
		root.add_child(act3)
		await process_frame
		await process_frame
		var act3_status := act3.get_node_or_null("CanvasLayer/GameHUD/%StatusLabel") as Label
		_check(act3_status != null and "100/100" in act3_status.text, "Act3 wires Player stats to GameHUD")
		var act3_west := act3.get_node_or_null("WestAreaPortal")
		_check(act3_west != null and act3_west.get("target_scene_id") == "ch_8" and act3_west.get("spawn_side") == "east", "Act3 spawns WestAreaPortal targeting ch_8 east side")
		var act3_boss := act3.get_node_or_null("BossGwinam")
		_check(act3_boss != null, "Act3 has BossGwinam")
		if act3_boss != null:
			var gtex: Texture2D = act3_boss._get_sprite_texture()
			_check(act3_boss.get_sprite_key() == "gwinam" and gtex != null and gtex.get_size() == Vector2(352, 96),
				"BossGwinam loads gwinam 352x96 sprite sheet")
		for _f in range(10):
			await physics_frame
		if sm != null:
			while sm.get_hints_left() > 0:
				sm.use_hint()
			act3._on_hint_requested()
			var act3_hud := act3.get_node_or_null("CanvasLayer/GameHUD")
			_check(act3_hud != null and "No Mentor hints" in act3_hud.get_active_toast_text(), "Act3 respects 0-hint cap")
		act3._enable_siren()
		_check(act3.activate_emergency_siren() == true and sm != null and sm.has_unlock_flag("cleared_act_3"), "Act3 Emergency Siren unlocks cleared_act_3")
		act3.queue_free()
		await process_frame

	# 4b. Side-accurate east spawn check on Act1
	if act1_scene != null:
		var gm_spawn := root.get_node_or_null("GameManager")
		if gm_spawn != null:
			gm_spawn.set_pending_spawn_side("east")
		var act1_east := act1_scene.instantiate()
		root.add_child(act1_east)
		await process_frame
		var p_east := act1_east.get_node_or_null("Player")
		_check(p_east != null and is_equal_approx(p_east.global_position.x, 5320.0), "Act1 places Player at east return position (x=5320) when spawn_side == 'east'")
		act1_east.queue_free()
		await process_frame

	# 5. StoryManager quest cutscenes, gwinam portrait, external SFX/Music, Joypad InputMap
	var stm := root.get_node_or_null("StoryManager")
	if stm != null and sm != null and im != null:
		sm.reset_state()
		var gwinam_info: Dictionary = stm.get_speaker_info("gwinam", "neutral")
		var g_portrait: Variant = gwinam_info.get("portrait")
		_check(g_portrait is AtlasTexture and (g_portrait as AtlasTexture).atlas != null,
			"StoryManager provides AtlasTexture fallback portrait for gwinam")
		_check(stm.QUEST_COMPLETION_CUTSCENES.get("quest_ch5_recordings", "") == "ch5_recordings" and stm.QUEST_COMPLETION_CUTSCENES.get("quest_ch6_broadcast", "") == "ch6_volume",
			"StoryManager maps quest_ch5_recordings and quest_ch6_broadcast to completion cutscenes")
		im.set_context(im.InputContext.GAMEPLAY)
		stm.play("ch5_recordings")
		await process_frame
		_check(stm.is_playing() and im.context == im.InputContext.MENU, "StoryManager.play('ch5_recordings') locks input to MENU")
		stm.stop()
		_check(not stm.is_playing() and im.context == im.InputContext.GAMEPLAY, "StoryManager.stop() restores GAMEPLAY input context")
		sm.reset_state()

	var sfx := root.get_node_or_null("SFXManager")
	if sfx != null:
		_check(sfx._overrides.size() >= 20, "SFXManager loaded external .wav overrides for >= 20 clips")
		var all_wav_ok := true
		for cname in sfx._overrides.keys():
			if not sfx.play(String(cname)):
				all_wav_ok = false
		_check(all_wav_ok, "SFXManager.play() succeeds for all external .wav overrides")
		var loops_ok := true
		for tname in ["menu", "tension", "boss"]:
			var stream: Variant = sfx._music_tracks.get(tname)
			if not (stream is AudioStreamWAV and (stream as AudioStreamWAV).loop_mode == AudioStreamWAV.LOOP_FORWARD):
				loops_ok = false
		_check(loops_ok, "SFXManager music tracks are looping AudioStreamWAV streams")

	var expected_joy := {
		"heavy_attack": JOY_BUTTON_RIGHT_SHOULDER,
		"use_medkit": JOY_BUTTON_DPAD_UP,
		"throw_lure": JOY_BUTTON_DPAD_DOWN,
		"quest_log": JOY_BUTTON_LEFT_STICK,
		"area_map": JOY_BUTTON_RIGHT_STICK,
	}
	for act_name in expected_joy.keys():
		var found_btn := false
		for ev in InputMap.action_get_events(act_name):
			if ev is InputEventJoypadButton and (ev as InputEventJoypadButton).button_index == int(expected_joy[act_name]):
				found_btn = true
				break
		_check(found_btn, "InputMap binds joypad button for '%s'" % act_name)

	if sm != null:
		sm.reset_state()

	print("=== Platformer Integration Tests Summary: %d passed, %d failed ===" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)
