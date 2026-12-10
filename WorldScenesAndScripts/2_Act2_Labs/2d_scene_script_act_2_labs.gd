extends Node2D

var won: bool = false

@onready var hud = $CanvasLayer/GameHUD
@onready var exit_area: Area2D = $LabWingExit


func _ready() -> void:
	var state: Dictionary = GameManager.recall("act_2_labs", {})
	if state.has("player_pos") and has_node("Player"):
		$Player.global_position = state["player_pos"]
		$Player.last_safe_position = state["player_pos"]

	if has_node("Player") and hud:
		$Player.stats_changed.connect(hud.update_player_stats)
		if $Player.has_signal("hud_state_changed") and hud.has_method("update_hud_state"):
			$Player.hud_state_changed.connect(hud.update_hud_state)
		if $Player.has_signal("hint_requested"):
			$Player.hint_requested.connect(_on_hint_requested)

	if exit_area:
		exit_area.body_entered.connect(_on_exit_body_entered)
	SaveManager.unlock_flag_added.connect(_on_unlock_flag_added)
	_update_objective()


func _on_unlock_flag_added(flag: String) -> void:
	if flag == "seen_virus_recording":
		_update_objective()


func _update_objective() -> void:
	if not hud:
		return
	if SaveManager.has_unlock_flag("seen_virus_recording"):
		hud.set_objective_text("Reach the 3F Stairwell ->")
	else:
		hud.set_objective_text("Find Lee Byeong-chan's Recording in Science Lab")


func try_exit_stage() -> bool:
	if won:
		return false
	if not SaveManager.has_unlock_flag("seen_virus_recording"):
		if hud:
			hud.show_toast("Search Lee Byeong-chan's Science Lab for the virus recording first!")
		return false
	won = true
	SFXManager.play("goal")
	SaveManager.add_unlock_flag("cleared_act_2_labs")
	SaveManager.save_game()
	if hud:
		hud.show_toast("Escaped to the 3rd Floor!")
	if get_tree().current_scene != null:
		GameManager.change_scene("act_2")
	return true


func _on_exit_body_entered(body: Node) -> void:
	if body.is_in_group("player"):
		try_exit_stage()


func _on_hint_requested() -> void:
	if not hud:
		return
	if SaveManager.use_hint():
		var prefix := "Lee Byeong-chan's Recording:" if SaveManager.has_unlock_flag("seen_virus_recording") else "Lee Byeong-chan's Note:"
		hud.show_toast("%s Restore Science Lab power, gather Speaker/Cable/Battery, and use the Broadcast Room [E] to lure the horde!" % prefix)
	else:
		hud.show_toast("No hints remaining!")


func get_scene_state() -> Dictionary:
	return {"player_pos": $Player.get_safe_return_position()}
