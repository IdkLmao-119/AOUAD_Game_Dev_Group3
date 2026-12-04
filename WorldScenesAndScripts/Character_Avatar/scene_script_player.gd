extends CharacterBody2D

signal stats_changed(hp: int, max_hp: int, powerup_name: String)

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
var second_jump_scale: float = 0.9
var last_safe_position: Vector2 = Vector2.ZERO
var coyote_timer: float = 0.0
var jump_buffer_timer: float = 0.0
var invuln_timer: float = 0.0
var powerup_name: String = "None"


func _ready() -> void:
	add_to_group("player")
	last_safe_position = global_position
	if SaveManager.has_powerup("powerup_double_jump"):
		grant_double_jump()
	call_deferred("emit_signal", "stats_changed", hp, MAX_HP, powerup_name)


func _physics_process(delta: float) -> void:
	if invuln_timer > 0.0:
		invuln_timer = maxf(0.0, invuln_timer - delta)

	if GameManager.is_changing_scene or not InputManager.is_gameplay_enabled():
		velocity.x = move_toward(velocity.x, 0.0, FRICTION * delta)
		return

	if is_on_floor():
		last_safe_position = global_position
		coyote_timer = COYOTE_TIME
		double_jump_ready = has_double_jump
	else:
		coyote_timer = maxf(0.0, coyote_timer - delta)
		velocity.y += GRAVITY * delta

	if InputManager.is_jump_just_pressed():
		jump_buffer_timer = JUMP_BUFFER
	else:
		jump_buffer_timer = maxf(0.0, jump_buffer_timer - delta)

	if jump_buffer_timer > 0.0:
		if coyote_timer > 0.0:
			velocity.y = JUMP_VELOCITY
			coyote_timer = 0.0
			jump_buffer_timer = 0.0
			SFXManager.play("jump")
		elif double_jump_ready:
			velocity.y = JUMP_VELOCITY * second_jump_scale
			double_jump_ready = false
			jump_buffer_timer = 0.0
			SFXManager.play("double_jump")

	if InputManager.is_jump_just_released() and velocity.y < 0.0:
		velocity.y *= 0.5

	var axis: float = InputManager.get_move_axis()
	if axis != 0.0:
		velocity.x = move_toward(velocity.x, axis * SPEED, ACCEL * delta)
	else:
		velocity.x = move_toward(velocity.x, 0.0, FRICTION * delta)

	move_and_slide()

	if global_position.y > KILL_Y:
		_die()


func get_safe_return_position() -> Vector2:
	return last_safe_position


func bounce(impulse: float = -360.0) -> void:
	velocity.y = impulse
	double_jump_ready = has_double_jump


func take_damage(amount: int = 1) -> void:
	if invuln_timer > 0.0:
		return
	hp = maxi(0, hp - amount)
	invuln_timer = 0.4 if SaveManager.get_difficulty() == "hard" else 0.8
	SFXManager.play("hurt")
	if hp <= 0:
		_die()
	else:
		stats_changed.emit(hp, MAX_HP, powerup_name)


func grant_double_jump() -> void:
	var data: Dictionary = GameDB.get_powerup("powerup_double_jump")
	has_double_jump = true
	double_jump_ready = true
	second_jump_scale = float(data.get("second_jump_scale", 0.9))
	powerup_name = String(data.get("name", "Double Jump"))
	if has_node("Visual"):
		$Visual.color = Color(0.35, 0.85, 1.0, 1.0)
	stats_changed.emit(hp, MAX_HP, powerup_name)


func _die() -> void:
	GameManager.scene_memory.erase("act_1")
	if GameManager.current_scene_id != "":
		GameManager.reload_current_scene()
	else:
		get_tree().call_deferred("reload_current_scene")
