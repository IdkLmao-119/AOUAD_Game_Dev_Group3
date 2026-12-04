extends CharacterBody2D

signal stats_changed(hp: int, powerup_name: String)

const SPEED := 260.0
const ACCEL := 1800.0
const FRICTION := 2200.0
const JUMP_VELOCITY := -480.0
const GRAVITY := 1200.0
const COYOTE_TIME := 0.1
const JUMP_BUFFER := 0.1
const MAX_HP := 3
const KILL_Y := 800.0

var hp: int = MAX_HP
var has_double_jump: bool = false
var double_jump_ready: bool = false
var coyote_timer: float = 0.0
var jump_buffer_timer: float = 0.0
var invuln_timer: float = 0.0


func _ready() -> void:
	add_to_group("player")


func _physics_process(delta: float) -> void:
	if invuln_timer > 0.0:
		invuln_timer = maxf(0.0, invuln_timer - delta)

	if is_on_floor():
		coyote_timer = COYOTE_TIME
		if has_double_jump:
			double_jump_ready = true
	else:
		coyote_timer = maxf(0.0, coyote_timer - delta)
		velocity.y += GRAVITY * delta

	if Input.is_action_just_pressed("jump"):
		jump_buffer_timer = JUMP_BUFFER
	else:
		jump_buffer_timer = maxf(0.0, jump_buffer_timer - delta)

	if jump_buffer_timer > 0.0:
		if coyote_timer > 0.0:
			velocity.y = JUMP_VELOCITY
			coyote_timer = 0.0
			jump_buffer_timer = 0.0
		elif double_jump_ready:
			velocity.y = JUMP_VELOCITY * 0.9
			double_jump_ready = false
			jump_buffer_timer = 0.0

	if Input.is_action_just_released("jump") and velocity.y < 0.0:
		velocity.y *= 0.5

	var direction := Input.get_axis("move_left", "move_right")
	if direction != 0.0:
		velocity.x = move_toward(velocity.x, direction * SPEED, ACCEL * delta)
	else:
		velocity.x = move_toward(velocity.x, 0.0, FRICTION * delta)

	move_and_slide()

	if global_position.y > KILL_Y:
		_die()


func bounce(impulse: float = -360.0) -> void:
	velocity.y = impulse


func take_damage(amount: int = 1) -> void:
	if invuln_timer > 0.0:
		return
	hp -= amount
	invuln_timer = 0.8
	if hp <= 0:
		_die()
	else:
		stats_changed.emit(hp, _powerup_label())


func grant_double_jump() -> void:
	has_double_jump = true
	double_jump_ready = true
	$Visual.color = Color(0.2, 0.95, 0.9, 1)
	stats_changed.emit(hp, _powerup_label())


func _powerup_label() -> String:
	return "Double Jump" if has_double_jump else "None"


func _die() -> void:
	# shortcut: full scene reload on death, add checkpoints when multi-room levels exist
	get_tree().call_deferred("reload_current_scene")
