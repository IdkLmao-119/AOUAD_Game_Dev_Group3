extends CharacterBody2D

const GRAVITY := 1200.0

@export var enemy_id: String = "enemy_patrol"

var move_speed: float = 80.0
var contact_damage: int = 1
var stomp_bounce_velocity: float = -360.0
var direction: float = 1.0


func _ready() -> void:
	var data: Dictionary = GameDB.get_enemy(enemy_id)
	move_speed = float(data.get("move_speed", 80.0))
	contact_damage = int(data.get("contact_damage", 1))
	stomp_bounce_velocity = float(data.get("stomp_bounce_velocity", -360.0))
	$Hitbox.body_entered.connect(_on_hitbox_body_entered)


func _physics_process(delta: float) -> void:
	if GameManager.is_changing_scene:
		return

	if not is_on_floor():
		velocity.y += GRAVITY * delta

	velocity.x = direction * move_speed
	move_and_slide()

	if is_on_wall() or (is_on_floor() and not $LedgeCheck.is_colliding()):
		direction *= -1.0
		$LedgeCheck.target_position.x = 14.0 * direction


func _on_hitbox_body_entered(body: Node) -> void:
	if not body.is_in_group("player"):
		return
	if body.global_position.y < global_position.y - 8.0 and body.velocity.y >= 0.0:
		body.bounce(stomp_bounce_velocity)
		SFXManager.play("stomp")
		queue_free()
	else:
		body.take_damage(contact_damage)
