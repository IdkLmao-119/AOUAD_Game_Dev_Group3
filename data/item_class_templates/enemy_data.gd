class_name EnemyData
extends DatabaseEntry

@export_range(10.0, 600.0, 5.0) var move_speed: float = 90.0
@export_range(1, 100, 1) var contact_damage: int = 1
@export var stomp_bounce_velocity: float = -360.0
@export_range(1, 2000, 1) var max_hp: int = 30
@export_range(0, 2000, 5) var xp_reward: int = 10
@export_range(10.0, 600.0, 5.0) var chase_speed: float = 135.0
@export_range(0.0, 1000.0, 10.0) var aggro_range: float = 180.0
@export var unkillable: bool = false
@export var tint_color: Color = Color(0.9, 0.25, 0.25, 1.0)


func get_id_prefix() -> String:
	return "enemy_"
