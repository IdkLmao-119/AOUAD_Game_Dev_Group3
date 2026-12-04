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

		var terrain := act1.get_node_or_null("Terrain") as StaticBody2D
		if terrain == null:
			for child in act1.get_children():
				if child is StaticBody2D and child.name.begins_with("Terrain"):
					terrain = child
					break
		_check(terrain != null and terrain.scale == Vector2.ONE and terrain.collision_layer == 1,
			"Terrain is StaticBody2D with scale (1,1) and layer 1")

		var player := act1.get_node_or_null("Player")
		var hud := act1.get_node_or_null("CanvasLayer/GameHUD")
		_check(player != null and player.is_in_group("player"), "Player exists in group 'player'")
		_check(hud != null, "CanvasLayer/GameHUD exists")

		if player != null and hud != null:
			_check(player.hp == 3 and player.has_double_jump == false, "Player starts with 3 HP and no double jump")
			if sm != null:
				sm.unlock_powerup("powerup_double_jump")
				sm.add_unlock_flag("unlock_double_jump")
			player.grant_double_jump()
			_check(player.has_double_jump == true, "grant_double_jump enables double jump")
			var status_label := hud.get_node_or_null("%StatusLabel") as Label
			_check(status_label != null and "Double Jump" in status_label.text, "GameHUD StatusLabel reflects Double Jump")
			_check(hud.get_active_toast_text() != "", "GameHUD shows unlock toast")

			player.take_damage(1)
			_check(player.hp == 2, "take_damage(1) reduces HP to 2")
			player.take_damage(1)
			_check(player.hp == 2, "invuln_timer blocks immediate second hit")

			player.bounce()
			_check(player.velocity.y < 0.0, "bounce() applies upward velocity")

		_check(act1.has_method("get_scene_state") and act1.get_scene_state().has("player_pos"),
			"Act1 implements get_scene_state() with player_pos")

		act1.queue_free()
		await process_frame

	if sm != null:
		sm.reset_state()

	print("=== Platformer Integration Tests Summary: %d passed, %d failed ===" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)
