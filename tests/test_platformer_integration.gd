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
					enemy_for_parry.global_position = player.global_position + Vector2(30, 0)
					player.invuln_timer = 0.0
					var hp_pre_parry: int = player.hp
					var enemy_hp_pre_parry: int = enemy_for_parry.hp
					_check(player.parry_stance(), "Player enters parry stance")
					player.take_damage(15, enemy_for_parry.global_position.x)
					_check(player.hp == hp_pre_parry and enemy_for_parry.hp < enemy_hp_pre_parry, "Parry negates damage and counter-hits nearby enemy")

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

	if sm != null:
		sm.reset_state()

	print("=== Platformer Integration Tests Summary: %d passed, %d failed ===" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)
