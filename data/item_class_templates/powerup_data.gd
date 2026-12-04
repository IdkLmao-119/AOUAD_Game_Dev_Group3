class_name PowerUpData
extends DatabaseEntry

@export var description: String = ""
@export var tint_color: Color = Color(0.2, 0.95, 0.9, 1.0)
@export_range(0.5, 2.0, 0.05) var second_jump_scale: float = 0.9


func get_id_prefix() -> String:
	return "powerup_"
