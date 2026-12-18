extends Node2D

var won: bool = false


func _ready() -> void:
	ChapterBlueprints.build_extension(self, "act_1_ext")
	if has_node("Goal"):
		$Goal.position = Vector2(5460.0, 460.0)
	var spawn_side := GameManager.consume_spawn_side()
	var state: Dictionary = GameManager.recall("act_1", {})
	var cp: Variant = GameManager.recall("checkpoint_act_1", null)
	if spawn_side == "east":
		$Player.global_position = Vector2(5320.0, 460.0)
		$Player.last_safe_position = $Player.global_position
	elif spawn_side == "west":
		$Player.global_position = Vector2(120.0, 460.0)
		$Player.last_safe_position = $Player.global_position
	elif not (cp is Vector2) and state.has("player_pos"):
		$Player.global_position = state["player_pos"]
		$Player.last_safe_position = state["player_pos"]
	var cam := $Player.get_node_or_null("Camera2D") as Camera2D
	if cam != null:
		cam.reset_smoothing()

	$Player.stats_changed.connect($CanvasLayer/GameHUD.update_player_stats)
	if $Player.has_signal("hud_state_changed") and $CanvasLayer/GameHUD.has_method("update_hud_state"):
		$Player.hud_state_changed.connect($CanvasLayer/GameHUD.update_hud_state)
	$Player.hint_requested.connect(_on_hint_requested)
	$Goal.body_entered.connect(_on_goal_body_entered)
	$CanvasLayer/GameHUD.set_objective_text("Ch.1 Lunch Break: Escape the Canteen")


func get_scene_state() -> Dictionary:
	return {"player_pos": $Player.get_safe_return_position()}


func _on_hint_requested() -> void:
	if SaveManager.use_hint():
		$CanvasLayer/GameHUD.show_toast("Lee Byeong-chan's Note: Grab a weapon, barricade the east doors [E], and dodge/parry red [!] lunges!")
	else:
		$CanvasLayer/GameHUD.show_toast("No hints remaining!")


func _on_goal_body_entered(body: Node) -> void:
	if won or not body.is_in_group("player"):
		return
	if not SaveManager.has_unlock_flag("canteen_barricaded") and not SaveManager.has_unlock_flag("visited_area_ch_2"):
		SFXManager.play("keypad_error")
		$CanvasLayer/GameHUD.show_toast("Barricade the east canteen doors [E] before leaving!")
		return
	won = true
	SFXManager.play("goal")
	SaveManager.add_unlock_flag("cleared_act_1")
	var had_skill := SaveManager.has_unlock_flag("skill_silent_step")
	SaveManager.add_unlock_flag("skill_silent_step")
	GameManager.forget("checkpoint_act_1")
	SaveManager.clear_checkpoint()
	SaveManager.save_game()
	$CanvasLayer/GameHUD.show_toast("Ch.2 - Locked In ->" if had_skill else "Escaped the Canteen! SKILL UNLOCKED: Silent Step")
	if get_tree().current_scene != null:
		GameManager.travel_to_area("ch_2", "west")
