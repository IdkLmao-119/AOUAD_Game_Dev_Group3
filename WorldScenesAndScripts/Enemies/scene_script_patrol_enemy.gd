extends CharacterBody2D

signal died(enemy_id: String)

enum AttackState { IDLE, WINDUP, LUNGE, RECOVER }

const GRAVITY := 1200.0
const CELL_SIZE := Vector2(88.0, 96.0)
const SPRITE_SCALE := 0.62
const FEET_ANCHOR_Y := 90.0
const SPRITE_PATHS := {
	"zombie": "res://Assets/2D/sprites/enemy_zombie.png",
	"hambie": "res://Assets/2D/sprites/enemy_hambie.png",
	"gwinam": "res://Assets/2D/sprites/enemy_gwinam.png",
}

static var _sprite_textures: Dictionary = {}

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
var _attack_state: AttackState = AttackState.IDLE
var _attack_timer: float = 0.0
var _attack_cooldown: float = 0.0
var _poise_timer: float = 0.0
var _vulnerable_timer: float = 0.0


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


func is_telegraphing_or_lunging() -> bool:
	return _attack_state == AttackState.WINDUP or _attack_state == AttackState.LUNGE


func apply_stun(duration: float, guard_break: bool = false) -> void:
	_attack_state = AttackState.IDLE
	_attack_timer = 0.0
	_poise_timer = 0.0
	stagger_timer = maxf(stagger_timer, duration)
	_hit_flash = 0.85
	var parent := get_parent()
	if guard_break:
		_vulnerable_timer = maxf(_vulnerable_timer, duration)
		GameManager.spawn_floating_text(parent, global_position + Vector2(0.0, -14.0), "PARRY STUN!", Color(1.0, 0.88, 0.25), 15)
	else:
		GameManager.spawn_floating_text(parent, global_position + Vector2(0.0, -14.0), "STUNNED!", Color(0.95, 0.85, 0.35), 14)
	queue_redraw()


func _physics_process(delta: float) -> void:
	if GameManager.is_changing_scene:
		return

	if _hit_flash > 0.0:
		_hit_flash = maxf(0.0, _hit_flash - delta * 7.0)
	if stagger_timer > 0.0:
		stagger_timer = maxf(0.0, stagger_timer - delta)
	if _attack_cooldown > 0.0:
		_attack_cooldown = maxf(0.0, _attack_cooldown - delta)
	if _poise_timer > 0.0:
		_poise_timer = maxf(0.0, _poise_timer - delta)
	if _vulnerable_timer > 0.0:
		_vulnerable_timer = maxf(0.0, _vulnerable_timer - delta)

	if not is_on_floor():
		velocity.y += GRAVITY * delta

	if stagger_timer > 0.0:
		velocity.x = move_toward(velocity.x, 0.0, 600.0 * delta)
		move_and_slide()
		queue_redraw()
		return

	if _attack_state != AttackState.IDLE:
		_process_attack_state(delta)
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
			var effective_aggro := aggro_range
			if SaveManager.has_skill("skill_silent_step") and player is CharacterBody2D and absf((player as CharacterBody2D).velocity.x) < 160.0:
				effective_aggro *= 0.65
			if absf(dx) <= effective_aggro and absf(dy) < 90.0:
				is_chasing = true
				direction = signf(dx) if absf(dx) > 4.0 else direction
				speed = chase_speed
				if absf(dx) <= 115.0 and absf(dy) < 55.0 and _attack_cooldown <= 0.0 and is_on_floor():
					var is_elite := enemy_id == "enemy_hambie" or enemy_id.begins_with("enemy_gwinam")
					_attack_state = AttackState.WINDUP
					_attack_timer = 0.30 if is_elite else 0.38
					velocity.x = 0.0
					move_and_slide()
					queue_redraw()
					return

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


func _process_attack_state(delta: float) -> void:
	_attack_timer = maxf(0.0, _attack_timer - delta)
	match _attack_state:
		AttackState.WINDUP:
			velocity.x = 0.0
			if _attack_timer <= 0.0:
				_attack_state = AttackState.LUNGE
				_attack_timer = 0.26
		AttackState.LUNGE:
			$LedgeCheck.target_position.x = 14.0 * direction
			$LedgeCheck.force_raycast_update()
			if is_on_floor() and not $LedgeCheck.is_colliding():
				velocity.x = 0.0
			else:
				velocity.x = direction * chase_speed * 1.85
			if _attack_timer <= 0.0:
				var is_elite := enemy_id == "enemy_hambie" or enemy_id.begins_with("enemy_gwinam")
				_attack_state = AttackState.RECOVER
				_attack_timer = 0.42
				_attack_cooldown = 1.0 if is_elite else 1.4
		AttackState.RECOVER:
			velocity.x = move_toward(velocity.x, 0.0, 900.0 * delta)
			if _attack_timer <= 0.0:
				_attack_state = AttackState.IDLE
	move_and_slide()
	queue_redraw()


func _draw() -> void:
	var f: float = direction
	var is_gwinam := enemy_id.begins_with("enemy_gwinam")
	var is_hambie := enemy_id == "enemy_hambie"
	var crouch_y: float = 3.0 if _attack_state == AttackState.WINDUP else 0.0
	if _attack_state == AttackState.LUNGE:
		draw_line(Vector2(-f * 10.0, -4.0), Vector2(-f * 26.0, -4.0), Color(1.0, 0.25, 0.25, 0.7), 3.0)
		draw_line(Vector2(-f * 8.0, 4.0), Vector2(-f * 22.0, 4.0), Color(1.0, 0.25, 0.25, 0.55), 2.5)

	var tex := _get_sprite_texture()
	if tex != null:
		var frame_idx := 0
		if _attack_state == AttackState.LUNGE:
			frame_idx = 3
		elif absf(velocity.x) > 5.0:
			frame_idx = 1 if int(_walk_phase * 0.6) % 2 == 0 else 2
		var src := Rect2(Vector2(float(frame_idx) * CELL_SIZE.x, 0.0), CELL_SIZE)
		var dst_size := CELL_SIZE * SPRITE_SCALE
		var dst_pos := Vector2(-dst_size.x * 0.5, 13.0 - FEET_ANCHOR_Y * SPRITE_SCALE + crouch_y)
		var tint := Color.WHITE
		if enemy_id == "enemy_gwinam_boss" and base_color.g < 0.2:
			tint = Color(1.0, 0.75, 0.75, 1.0)
		if _hit_flash > 0.0:
			tint = tint.lerp(Color(1.8, 1.8, 1.8, 1.0), _hit_flash * 0.85)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(f, 1.0))
		draw_texture_rect_region(tex, Rect2(dst_pos, dst_size), src, tint)
		draw_set_transform(Vector2.ZERO)
	else:
		_draw_procedural_body(f, is_gwinam, is_hambie, crouch_y)

	# Stun or lunge telegraph overhead indicators
	if stagger_timer > 0.0:
		var stun_col := Color(1.0, 0.88, 0.25) if _vulnerable_timer > 0.0 else Color(0.95, 0.85, 0.45)
		draw_string(ThemeDB.fallback_font, Vector2(-22.0, -32.0), "STUN", HORIZONTAL_ALIGNMENT_CENTER, 44, 10, stun_col)
	elif _attack_state == AttackState.WINDUP:
		draw_string(ThemeDB.fallback_font, Vector2(-12.0, -32.0), "!", HORIZONTAL_ALIGNMENT_CENTER, 24, 15, Color(1.0, 0.22, 0.22))
		draw_line(Vector2(f * 8.0, -12.0), Vector2(f * 22.0, -12.0), Color(1.0, 0.30, 0.25, 0.9), 2.5)
		draw_line(Vector2(f * 17.0, -16.0), Vector2(f * 22.0, -12.0), Color(1.0, 0.30, 0.25, 0.9), 2.0)
		draw_line(Vector2(f * 17.0, -8.0), Vector2(f * 22.0, -12.0), Color(1.0, 0.30, 0.25, 0.9), 2.0)

	# Overhead HP bar or IMMORTAL tag
	if unkillable:
		draw_string(ThemeDB.fallback_font, Vector2(-28.0, -24.0), "IMMORTAL", HORIZONTAL_ALIGNMENT_CENTER, 56, 9, Color(1.0, 0.35, 0.35))
	elif hp < max_hp:
		var ratio := clampf(float(hp) / float(maxi(1, max_hp)), 0.0, 1.0)
		draw_rect(Rect2(-14.0, -26.0, 28.0, 4.0), Color(0.1, 0.1, 0.12, 0.85))
		draw_rect(Rect2(-14.0, -26.0, 28.0 * ratio, 4.0), Color(0.95, 0.25, 0.3))


func get_sprite_key() -> String:
	if enemy_id.begins_with("enemy_gwinam"):
		return "gwinam"
	if enemy_id == "enemy_hambie":
		return "hambie"
	return "zombie"


func _get_sprite_texture() -> Texture2D:
	var key := get_sprite_key()
	if _sprite_textures.has(key):
		return _sprite_textures[key] as Texture2D
	var path: String = SPRITE_PATHS.get(key, SPRITE_PATHS["zombie"])
	var tex: Texture2D = ResourceLoader.load(path) as Texture2D
	if tex == null:
		var img := Image.load_from_file(ProjectSettings.globalize_path(path))
		if img != null and not img.is_empty():
			tex = ImageTexture.create_from_image(img)
	_sprite_textures[key] = tex
	return tex


func _draw_procedural_body(f: float, is_gwinam: bool, is_hambie: bool, crouch_y: float) -> void:
	var stride: float = sin(_walk_phase) * 3.5 if absf(velocity.x) > 5.0 else 0.0
	var body_col := Color(0.24, 0.26, 0.30) if not is_gwinam else Color(0.18, 0.14, 0.18)
	var coat_col := base_color.darkened(0.25)
	if _hit_flash > 0.0:
		body_col = body_col.lerp(Color.WHITE, _hit_flash * 0.85)
		coat_col = coat_col.lerp(Color.WHITE, _hit_flash * 0.85)

	draw_line(Vector2(-4.0, 5.0 + crouch_y), Vector2(-5.0 - stride, 13.0), body_col, 3.0)
	draw_line(Vector2(4.0, 5.0 + crouch_y), Vector2(5.0 + stride, 13.0), body_col, 3.0)
	draw_rect(Rect2(-8.0, -7.0 + crouch_y, 16.0, 13.0 - crouch_y * 0.5), coat_col)
	draw_rect(Rect2(-8.0, -7.0 + crouch_y, 16.0, 13.0 - crouch_y * 0.5), Color(0.1, 0.1, 0.12), false, 1.2)
	draw_line(Vector2(f * 5.0, -4.0 + crouch_y), Vector2(f * 13.0, -2.0 + stride * 0.3 + crouch_y), body_col.lightened(0.2), 2.5)
	draw_line(Vector2(f * 5.0, 0.0 + crouch_y), Vector2(f * 12.0, 3.0 - stride * 0.3 + crouch_y), body_col.lightened(0.2), 2.5)

	var skin_col := Color(0.62, 0.72, 0.58) if not is_gwinam else Color(0.84, 0.68, 0.60)
	if is_hambie:
		skin_col = Color(0.75, 0.54, 0.62)
	if _hit_flash > 0.0:
		skin_col = skin_col.lerp(Color.WHITE, _hit_flash * 0.85)
	draw_circle(Vector2(f * 1.5, -12.0 + crouch_y), 6.5, skin_col)
	draw_rect(Rect2(-5.5 + f * 1.5, -18.5 + crouch_y, 11.0, 4.0), Color(0.12, 0.10, 0.12))

	var eye_col := Color(1.0, 0.9, 0.25)
	if is_hambie or is_gwinam or _attack_state == AttackState.WINDUP or _attack_state == AttackState.LUNGE:
		eye_col = Color(1.0, 0.18, 0.28)
	draw_circle(Vector2(f * 4.0, -12.0 + crouch_y), 1.8, eye_col)
	if is_gwinam:
		draw_line(Vector2(f * 1.5, -15.0 + crouch_y), Vector2(f * 6.0, -9.0 + crouch_y), Color(0.75, 0.12, 0.18), 1.5)


func take_hit(dmg: int, attacker_x: float, knockback_force: float = 220.0) -> void:
	var kb_dir: float = 1.0 if global_position.x >= attacker_x else -1.0
	var eff_dmg: int = int(round(float(dmg) * 1.5)) if _vulnerable_timer > 0.0 else dmg
	var eff_kb: float = knockback_force

	if is_telegraphing_or_lunging():
		# Super-armor during windup/lunge: half damage, minimal knockback, no stagger.
		eff_dmg = maxi(1, int(round(float(eff_dmg) * 0.5)))
		eff_kb *= 0.25
	elif _poise_timer <= 0.0:
		stagger_timer = maxf(stagger_timer, 0.16)
		_poise_timer = 1.1
		velocity.y = -140.0
	else:
		eff_kb *= 0.5

	velocity.x = kb_dir * eff_kb
	_hit_flash = 1.0
	SFXManager.play("hurt")
	var parent := get_parent()
	GameManager.spawn_burst(parent, global_position, base_color, 7, 36.0)
	if eff_dmg >= 18:
		GameManager.hit_stop(0.03)
	if unkillable:
		stagger_timer = maxf(stagger_timer, 0.25)
		GameManager.spawn_floating_text(parent, global_position, "STAGGER!", Color(1.0, 0.45, 0.45), 14)
		queue_redraw()
		return
	hp -= eff_dmg
	var txt_col := Color(1.0, 0.88, 0.25) if _vulnerable_timer > 0.0 else Color(1.0, 0.95, 0.85)
	GameManager.spawn_floating_text(parent, global_position, "-%d" % eff_dmg, txt_col, 15)
	queue_redraw()
	if hp <= 0:
		GameManager.spawn_floating_text(parent, global_position + Vector2(0.0, -14.0), "+%d XP" % xp_reward, Color(1.0, 0.88, 0.4), 16)
		GameManager.spawn_burst(parent, global_position, base_color, 12, 50.0)
		SaveManager.add_xp(xp_reward)
		var scrap_gain := 3 if (enemy_id.contains("hambie") or enemy_id.contains("gwinam")) else 1
		SaveManager.add_scrap(scrap_gain)
		var qm := get_node_or_null("/root/QuestManager")
		if qm != null and qm.has_method("report_enemy_killed"):
			qm.report_enemy_killed(enemy_id, GameManager.current_scene_id)
		died.emit(enemy_id)
		queue_free()


func _on_hitbox_body_entered(body: Node) -> void:
	if not body.is_in_group("player"):
		return
	if body.global_position.y < global_position.y - 8.0 and body.velocity.y >= 0.0:
		body.bounce(stomp_bounce_velocity)
		SFXManager.play("stomp")
		if stagger_timer <= 0.0:
			apply_stun(0.75, false)
	else:
		var dmg: int = contact_damage
		if _attack_state == AttackState.LUNGE:
			dmg = int(round(float(dmg) * 1.5))
		if SaveManager.get_difficulty() == "hard":
			dmg = int(round(float(dmg) * 1.25))
		body.take_damage(dmg, global_position.x)
