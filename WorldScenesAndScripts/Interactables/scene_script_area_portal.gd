extends Area2D

@export var target_scene_id: String = ""
@export var spawn_side: String = "east"
@export var prompt_label: String = "Return to Previous Area"

var _player_in_range: Node2D = null


func _ready() -> void:
	add_to_group("area_portals")
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	queue_redraw()


func _process(_delta: float) -> void:
	if _player_in_range != null and not is_instance_valid(_player_in_range):
		_player_in_range = null
	if _player_in_range != null and InputManager.is_interact_just_pressed():
		use_portal(_player_in_range)


func use_portal(_player: Node = null) -> bool:
	if target_scene_id.is_empty() or not GameManager.SCENES.has(target_scene_id):
		return false
	SFXManager.play("ui_click")
	return GameManager.travel_to_area(target_scene_id, spawn_side)


func _draw() -> void:
	draw_rect(Rect2(-20.0, -30.0, 40.0, 60.0), Color(0.10, 0.14, 0.20, 0.92))
	draw_rect(Rect2(-20.0, -30.0, 40.0, 60.0), Color(0.38, 0.78, 0.96, 0.9), false, 2.0)
	var arrow := "<-" if spawn_side == "east" else "->"
	draw_string(ThemeDB.fallback_font, Vector2(-18.0, 4.0), arrow, HORIZONTAL_ALIGNMENT_CENTER, 36, 15, Color(0.75, 0.95, 1.0))
	if _player_in_range != null:
		draw_rect(Rect2(-96.0, -54.0, 192.0, 18.0), Color(0.06, 0.09, 0.14, 0.90))
		draw_string(ThemeDB.fallback_font, Vector2(-94.0, -41.0), "[E] " + prompt_label, HORIZONTAL_ALIGNMENT_CENTER, 188, 11, Color(0.95, 0.98, 1.0))


func _on_body_entered(body: Node) -> void:
	if body.is_in_group("player"):
		_player_in_range = body as Node2D
		queue_redraw()


func _on_body_exited(body: Node) -> void:
	if body == _player_in_range:
		_player_in_range = null
		queue_redraw()
