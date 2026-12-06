extends Node2D

var won: bool = false


func _ready() -> void:
	var state: Dictionary = GameManager.recall("act_1", {})
	if state.has("player_pos"):
		$Player.global_position = state["player_pos"]
		$Player.last_safe_position = state["player_pos"]

	$Player.stats_changed.connect($CanvasLayer/GameHUD.update_player_stats)
	if $Player.has_signal("hud_state_changed") and $CanvasLayer/GameHUD.has_method("update_hud_state"):
		$Player.hud_state_changed.connect($CanvasLayer/GameHUD.update_hud_state)
	$Player.hint_requested.connect(_on_hint_requested)
	$Goal.body_entered.connect(_on_goal_body_entered)
	$CanvasLayer/GameHUD.set_objective_text("Escape the Canteen")


func get_scene_state() -> Dictionary:
	return {"player_pos": $Player.get_safe_return_position()}


func _on_hint_requested() -> void:
	if SaveManager.use_hint():
		$CanvasLayer/GameHUD.show_toast("Lee Byeong-chan's Note: Grab a weapon, break crates, and head east to escape!")
	else:
		$CanvasLayer/GameHUD.show_toast("No hints remaining!")


func _on_goal_body_entered(body: Node) -> void:
	if won or not body.is_in_group("player"):
		return
	won = true
	SFXManager.play("goal")
	SaveManager.add_unlock_flag("cleared_act_1")
	SaveManager.save_game()
	$CanvasLayer/GameHUD.show_toast("Escaped the Canteen!")
	if get_tree().current_scene != null:
		GameManager.change_scene("act_2")
