class_name PowerUpData
extends DatabaseEntry

@export var description: String = ""
@export var tint_color: Color = Color(0.2, 0.95, 0.9, 1.0)
@export_range(0.5, 2.0, 0.05) var second_jump_scale: float = 0.9
@export var is_consumable: bool = false
@export var heal_amount: int = 0
@export var speed_mult: float = 1.0
@export var damage_taken_mult: float = 1.0
@export var attack_damage_mult: float = 1.0
@export var buff_duration: float = 0.0
@export var infection_gain: int = 0


func get_id_prefix() -> String:
	return "powerup_"
