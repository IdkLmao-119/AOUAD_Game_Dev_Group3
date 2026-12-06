class_name WeaponData
extends DatabaseEntry

@export_range(1, 200, 1) var damage: int = 15
@export_range(1, 100, 1) var max_durability: int = 6
@export_range(16.0, 160.0, 2.0) var attack_range: float = 48.0
@export var knockback: float = 260.0
@export_range(0.08, 1.5, 0.02) var cooldown: float = 0.28
@export var tint_color: Color = Color(0.85, 0.75, 0.5, 1.0)


func get_id_prefix() -> String:
	return "weapon_"
