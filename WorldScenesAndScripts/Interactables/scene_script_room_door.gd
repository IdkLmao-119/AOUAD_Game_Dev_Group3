extends Area2D

@export var target_door_path: NodePath
@export var prompt_label: String = "Enter Room"
@export var enter_toast: String = ""
@export var is_exit_door: bool = false
@export var room_id: String = ""

var _player_in_range: Node2D = null


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	queue_redraw()


func _process(_delta: float) -> void:
	if _player_in_range != null and not is_instance_valid(_player_in_range):
		_player_in_range = null
	if _player_in_range != null and InputManager.is_interact_just_pressed():
		use_door(_player_in_range)
	queue_redraw()


func use_door(player: Node2D) -> bool:
	if player == null or not is_instance_valid(player):
		return false
	var target := get_node_or_null(target_door_path) as Node2D
	if target == null:
		return false
	player.global_position = target.global_position
	if "velocity" in player:
		player.velocity = Vector2.ZERO
	if "last_safe_position" in player:
		player.last_safe_position = target.global_position
	var cam := player.get_node_or_null("Camera2D") as Camera2D
	if cam != null:
		cam.reset_smoothing()
	SFXManager.play("ui_click")
	if not is_exit_door:
		var rid := room_id if not room_id.is_empty() else _derive_room_id()
		if not rid.is_empty():
			SaveManager.add_unlock_flag("visited_" + rid)
	if not enter_toast.is_empty():
		var hud := get_tree().get_first_node_in_group("game_hud")
		if hud != null and hud.has_method("show_toast"):
			hud.show_toast(enter_toast)
	return true


func _derive_room_id() -> String:
	var s := prompt_label.to_lower().strip_edges()
	if s.begins_with("enter "):
		s = s.substr(6)
	s = s.replace("-", "_").replace(" ", "_")
	return s


func _draw() -> void:
	var active := _player_in_range != null
	var trim_col := Color(1.0, 0.85, 0.35, 1.0) if (active and not is_exit_door) else (Color(0.4, 0.92, 1.0, 1.0) if active else Color(0.55, 0.62, 0.70, 0.85))
	var panel_col := Color(0.18, 0.24, 0.28, 1.0) if is_exit_door else Color(0.28, 0.23, 0.19, 1.0)
	draw_rect(Rect2(-22.0, -34.0, 44.0, 64.0), Color(0.14, 0.16, 0.20, 1.0))
	draw_rect(Rect2(-18.0, -30.0, 36.0, 60.0), panel_col)
	draw_rect(Rect2(-10.0, -24.0, 20.0, 20.0), Color(0.10, 0.15, 0.19, 1.0))
	draw_rect(Rect2(-22.0, -34.0, 44.0, 64.0), trim_col, false, 2.0)
	draw_circle(Vector2(11.0, 4.0), 2.8, Color(0.88, 0.78, 0.42, 1.0))

	if active:
		var badge_w := maxf(108.0, float(prompt_label.length()) * 7.5 + 34.0)
		draw_rect(Rect2(-badge_w * 0.5, -58.0, badge_w, 18.0), Color(0.06, 0.08, 0.12, 0.90))
		draw_rect(Rect2(-badge_w * 0.5, -58.0, badge_w, 18.0), trim_col, false, 1.5)
		draw_string(ThemeDB.fallback_font, Vector2(-badge_w * 0.5, -45.0), "[E] " + prompt_label, HORIZONTAL_ALIGNMENT_CENTER, int(badge_w), 11, Color(0.98, 0.98, 1.0))


func _on_body_entered(body: Node) -> void:
	if body.is_in_group("player") and body is Node2D:
		_player_in_range = body as Node2D


func _on_body_exited(body: Node) -> void:
	if body == _player_in_range:
		_player_in_range = null
