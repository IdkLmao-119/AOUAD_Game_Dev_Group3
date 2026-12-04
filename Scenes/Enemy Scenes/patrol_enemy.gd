extends CharacterBody2D

const SPEED := 90.0
const GRAVITY := 1200.0

var dir := 1.0


func _ready() -> void:
	$Hitbox.body_entered.connect(_on_hitbox_body_entered)


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y += GRAVITY * delta
	if is_on_wall() or (is_on_floor() and not $LedgeCheck.is_colliding()):
		dir = -dir
		$LedgeCheck.target_position.x = 14.0 * dir
	velocity.x = dir * SPEED
	move_and_slide()


func _on_hitbox_body_entered(body: Node2D) -> void:
	if not body.is_in_group("player"):
		return
	if body.velocity.y > 0.0 and body.global_position.y < global_position.y - 6.0:
		body.bounce()
		queue_free()
	else:
		body.take_damage(1)
