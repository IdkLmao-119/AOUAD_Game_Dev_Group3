extends CharacterBody2D

signal died(enemy_id: String)

const GRAVITY := 1200.0

@export var enemy_id: String = "enemy_patrol"

var move_speed: float = 80.0
var chase_speed: float = 120.0
var aggro_range: float = 220.0
var contact_damage: int = 1
var stomp_bounce_velocity: float = -360.0
var max_hp: int = 30
var hp: int = 30
var xp_reward: int = 15
var unkillable: bool = false
var direction: float = 1.0
var stagger_timer: float = 0.0
var base_color: Color = Color(0.95, 0.25, 0.25, 1.0)
var _hit_flash: float = 0.0
var _walk_phase: float = 0.0


func _ready() -> void:
	add_to_group("enemies")
	var data: EnemyData = GameDB.get_enemy(enemy_id)
	if data != null:
		move_speed = data.move_speed
		chase_speed = data.chase_speed
		aggro_range = data.aggro_range
		contact_damage = data.contact_damage
		stomp_bounce_velocity = data.stomp_bounce_velocity
		max_hp = data.max_hp
		hp = max_hp
		xp_reward = data.xp_reward
		unkillable = data.unkillable
		if enemy_id != "enemy_patrol":
			base_color = data.tint_color
	if has_node("Visual"):
		$Visual.color.a = 0.0
	$Hitbox.body_entered.connect(_on_hitbox_body_entered)
	queue_redraw()


func _physics_process(delta: float) -> void:
	if GameManager.is_changing_scene:
		return

	if _hit_flash > 0.0:
		_hit_flash = maxf(0.0, _hit_flash - delta * 7.0)
	if stagger_timer > 0.0:
		stagger_timer = maxf(0.0, stagger_timer - delta)

	if not is_on_floor():
		velocity.y += GRAVITY * delta

	if stagger_timer > 0.0:
		velocity.x = move_toward(velocity.x, 0.0, 600.0 * delta)
		move_and_slide()
		queue_redraw()
		return

	var speed: float = move_speed
	var is_chasing: bool = false
	var lure_pos: Variant = GameManager.get_active_lure_position()
	if lure_pos is Vector2 and global_position.distance_to(lure_pos as Vector2) <= 420.0:
		is_chasing = true
		var dx_lure: float = (lure_pos as Vector2).x - global_position.x
		if absf(dx_lure) > 8.0:
			direction = signf(dx_lure)
			speed = chase_speed
		else:
			speed = 0.0
	else:
		var player: Node2D = get_tree().get_first_node_in_group("player") as Node2D
		if player != null:
			var dx: float = player.global_position.x - global_position.x
			var dy: float = player.global_position.y - global_position.y
			if absf(dx) <= aggro_range and absf(dy) < 90.0:
				is_chasing = true
				direction = signf(dx) if absf(dx) > 4.0 else direction
				speed = chase_speed

	$LedgeCheck.target_position.x = 14.0 * direction
	$LedgeCheck.force_raycast_update()
	if is_chasing and is_on_floor() and not $LedgeCheck.is_colliding():
		speed = 0.0

	velocity.x = direction * speed
	move_and_slide()

	if not is_chasing and (is_on_wall() or (is_on_floor() and not $LedgeCheck.is_colliding())):
		direction *= -1.0
		$LedgeCheck.target_position.x = 14.0 * direction
		$LedgeCheck.force_raycast_update()

	if absf(velocity.x) > 5.0:
		_walk_phase += delta * 10.0
	queue_redraw()


func _draw() -> void:
	var f: float = direction
	var is_gwinam := enemy_id.begins_with("enemy_gwinam")
	var is_hambie := enemy_id == "enemy_hambie"
	var stride: float = sin(_walk_phase) * 3.5 if absf(velocity.x) > 5.0 else 0.0

	var body_col := Color(0.24, 0.26, 0.30) if not is_gwinam else Color(0.18, 0.14, 0.18)
	var coat_col := base_color.darkened(0.25)
	if _hit_flash > 0.0:
		body_col = body_col.lerp(Color.WHITE, _hit_flash * 0.85)
		coat_col = coat_col.lerp(Color.WHITE, _hit_flash * 0.85)

	# Shambling legs
	draw_line(Vector2(-4.0, 5.0), Vector2(-5.0 - stride, 13.0), body_col, 3.0)
	draw_line(Vector2(4.0, 5.0), Vector2(5.0 + stride, 13.0), body_col, 3.0)

	# Tattered uniform / bully jacket torso
	draw_rect(Rect2(-8.0, -7.0, 16.0, 13.0), coat_col)
	draw_rect(Rect2(-8.0, -7.0, 16.0, 13.0), Color(0.1, 0.1, 0.12), false, 1.2)

	# Lurching claws reaching toward direction
	draw_line(Vector2(f * 5.0, -4.0), Vector2(f * 13.0, -2.0 + stride * 0.3), body_col.lightened(0.2), 2.5)
	draw_line(Vector2(f * 5.0, 0.0), Vector2(f * 12.0, 3.0 - stride * 0.3), body_col.lightened(0.2), 2.5)

	# Head + glowing eyes
	var skin_col := Color(0.62, 0.72, 0.58) if not is_gwinam else Color(0.84, 0.68, 0.60)
	if is_hambie:
		skin_col = Color(0.75, 0.54, 0.62)
	if _hit_flash > 0.0:
		skin_col = skin_col.lerp(Color.WHITE, _hit_flash * 0.85)
	draw_circle(Vector2(f * 1.5, -12.0), 6.5, skin_col)
	draw_rect(Rect2(-5.5 + f * 1.5, -18.5, 11.0, 4.0), Color(0.12, 0.10, 0.12))

	var eye_col := Color(1.0, 0.9, 0.25)
	if is_hambie or is_gwinam:
		eye_col = Color(1.0, 0.18, 0.28)
	draw_circle(Vector2(f * 4.0, -12.0), 1.8, eye_col)
	if is_gwinam:
		# Facial scar across eye
		draw_line(Vector2(f * 1.5, -15.0), Vector2(f * 6.0, -9.0), Color(0.75, 0.12, 0.18), 1.5)

	# Overhead HP bar or IMMORTAL tag
	if unkillable:
		draw_string(ThemeDB.fallback_font, Vector2(-28.0, -24.0), "IMMORTAL", HORIZONTAL_ALIGNMENT_CENTER, 56, 9, Color(1.0, 0.35, 0.35))
	elif hp < max_hp:
		var ratio := clampf(float(hp) / float(maxi(1, max_hp)), 0.0, 1.0)
		draw_rect(Rect2(-14.0, -26.0, 28.0, 4.0), Color(0.1, 0.1, 0.12, 0.85))
		draw_rect(Rect2(-14.0, -26.0, 28.0 * ratio, 4.0), Color(0.95, 0.25, 0.3))


func take_hit(dmg: int, attacker_x: float, knockback_force: float = 220.0) -> void:
	var kb_dir: float = 1.0 if global_position.x >= attacker_x else -1.0
	velocity.x = kb_dir * knockback_force
	velocity.y = -140.0
	_hit_flash = 1.0
	SFXManager.play("hurt")
	var parent := get_parent()
	GameManager.spawn_burst(parent, global_position, base_color, 7, 36.0)
	if dmg >= 18:
		GameManager.hit_stop(0.03)
	if unkillable:
		stagger_timer = 0.25
		GameManager.spawn_floating_text(parent, global_position, "STAGGER!", Color(1.0, 0.45, 0.45), 14)
		queue_redraw()
		return
	stagger_timer = 0.12
	hp -= dmg
	GameManager.spawn_floating_text(parent, global_position, "-%d" % dmg, Color(1.0, 0.95, 0.85), 15)
	queue_redraw()
	if hp <= 0:
		GameManager.spawn_floating_text(parent, global_position + Vector2(0.0, -14.0), "+%d XP" % xp_reward, Color(1.0, 0.88, 0.4), 16)
		GameManager.spawn_burst(parent, global_position, base_color, 12, 50.0)
		SaveManager.add_xp(xp_reward)
		died.emit(enemy_id)
		queue_free()


func _on_hitbox_body_entered(body: Node) -> void:
	if not body.is_in_group("player"):
		return
	if body.global_position.y < global_position.y - 8.0 and body.velocity.y >= 0.0:
		body.bounce(stomp_bounce_velocity)
		SFXManager.play("stomp")
		if not unkillable:
			take_hit(30, body.global_position.x, 120.0)
	else:
		var dmg: int = contact_damage
		if SaveManager.get_difficulty() == "hard":
			dmg = int(round(float(dmg) * 1.25))
		body.take_damage(dmg, global_position.x)
