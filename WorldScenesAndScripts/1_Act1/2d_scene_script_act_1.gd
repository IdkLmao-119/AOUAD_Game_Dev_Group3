extends Node2D

var won: bool = false


func _ready() -> void:
	var state: Dictionary = GameManager.recall("act_1")
	if state.has("player_pos"):
		$Player.global_position = state["player_pos"]
		$Player.last_safe_position = state["player_pos"]

	$Player.stats_changed.connect($CanvasLayer/GameHUD.update_player_stats)
	$Goal.body_entered.connect(_on_goal_body_entered)


func get_scene_state() -> Dictionary:
	return {"player_pos": $Player.get_safe_return_position()}


func _on_goal_body_entered(body: Node) -> void:
	if won or not body.is_in_group("player"):
		return
	won = true
	SFXManager.play("goal")
	SaveManager.add_unlock_flag("cleared_act_1")
	$CanvasLayer/GameHUD.show_toast("Act 1 Complete! Press Jump to Replay")


func _unhandled_input(event: InputEvent) -> void:
	if won and event.is_action_pressed("jump"):
		GameManager.scene_memory.erase("act_1")
		GameManager.reload_current_scene()
