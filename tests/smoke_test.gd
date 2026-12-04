extends SceneTree

func _init() -> void:
	assert(
		ProjectSettings.get_setting("application/run/main_scene") == "res://World Scenes/Act 1 World Scene/act_1.tscn",
		"main_scene should point to Act 1"
	)

	for action in ["move_left", "move_right", "jump"]:
		assert(InputMap.has_action(action), "Missing input action: " + action)
		assert(InputMap.action_get_events(action).size() >= 2, "Expected >=2 events for " + action)

	var act1_scene := load("res://World Scenes/Act 1 World Scene/act_1.tscn") as PackedScene
	assert(act1_scene != null, "Failed to load act_1.tscn")
	var act1 := act1_scene.instantiate()
	root.add_child(act1)
	await process_frame

	var terrain := act1.get_node_or_null("Terrain") as StaticBody2D
	if terrain == null:
		for child in act1.get_children():
			if child is StaticBody2D and child.name.begins_with("Terrain"):
				terrain = child
				break
	assert(terrain != null, "Expected a StaticBody2D Terrain instance")
	assert(terrain.scale == Vector2.ONE, "Terrain scale must be (1, 1)")
	assert(terrain.collision_layer == 1, "Terrain collision_layer must be 1")

	var player := act1.get_node("Player")
	assert(player.is_in_group("player"), "Player must be in group 'player'")
	assert(player.hp == 3, "Initial HP should be 3")
	assert(player.has_double_jump == false, "Initial has_double_jump should be false")

	player.grant_double_jump()
	assert(player.has_double_jump == true, "grant_double_jump should enable double jump")
	var status_label := act1.get_node("HUD/StatusLabel") as Label
	assert("Double Jump" in status_label.text, "HUD should reflect Double Jump power-up")

	player.take_damage(1)
	assert(player.hp == 2, "take_damage(1) should reduce HP to 2")
	player.take_damage(1)
	assert(player.hp == 2, "invuln_timer should block immediate second hit")

	player.bounce()
	assert(player.velocity.y < 0.0, "bounce() should apply upward velocity")

	print("SMOKE_TEST_PASSED")
	quit(0)
