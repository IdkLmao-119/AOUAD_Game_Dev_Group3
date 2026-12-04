extends Node2D

var won := false


func _ready() -> void:
	$HUD/StatusLabel.text = "HP: 3/3 | Power-Up: None | Reach the green goal!"
	$Player.stats_changed.connect(_update_hud)
	$Goal.body_entered.connect(_on_goal_body_entered)


func _update_hud(hp: int, powerup: String) -> void:
	if won:
		return
	var p := powerup if powerup != "" else "None"
	$HUD/StatusLabel.text = "HP: %d/3 | Power-Up: %s | Reach the green goal!" % [hp, p]


func _on_goal_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		won = true
		$HUD/StatusLabel.text = "ACT 1 COMPLETE! Press Jump to Replay"


func _unhandled_input(event: InputEvent) -> void:
	if won and event.is_action_pressed("jump"):
		get_tree().call_deferred("reload_current_scene")
