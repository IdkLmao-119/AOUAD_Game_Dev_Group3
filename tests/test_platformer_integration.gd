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
	print("=== Platformer Integration Tests ===")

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

	# 2. Act1 scene
	var im := root.get_node_or_null("InputManager")
	var sm := root.get_node_or_null("SaveManager")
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
			gm.set_paused(false)
			_check(hud.get_node("%OptionsMenu").visible == false, "GameManager.set_paused(false) hides %OptionsMenu")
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
		if not locks.is_empty() and ch2_player != null:
			locks[0].start_lockdown(ch2_player)
			locks[0].complete_lockdown()
			_check(sm != null and sm.has_unlock_flag("lockdown_ch2_cleared"), "WaveLockdown completion sets lockdown_ch2_cleared")
		ch2.queue_free()
		await process_frame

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
		var ch8 := ch8_scene.instantiate()
		root.add_child(ch8)
		await process_frame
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
		_check(act3.get_node_or_null("BossGwinam") != null, "Act3 has BossGwinam")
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

	if sm != null:
		sm.reset_state()

	print("=== Platformer Integration Tests Summary: %d passed, %d failed ===" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)
