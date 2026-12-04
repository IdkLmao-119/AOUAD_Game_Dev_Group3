class_name EnemyData
extends DatabaseEntry

@export_range(10.0, 600.0, 5.0) var move_speed: float = 90.0
@export_range(1, 10, 1) var contact_damage: int = 1
@export var stomp_bounce_velocity: float = -360.0


func get_id_prefix() -> String:
	return "enemy_"
