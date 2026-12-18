extends CharacterBody2D

signal stats_changed(hp: int, max_hp: int, powerup_name: String)
signal hud_state_changed(state: Dictionary)
signal hint_requested

const SPEED := 260.0
const ACCEL := 1800.0
const FRICTION := 2200.0
const JUMP_VELOCITY := -480.0
const GRAVITY := 1200.0
const COYOTE_TIME := 0.1
const JUMP_BUFFER := 0.1
const KILL_Y := 800.0

var max_hp: int = 100
var hp: int = 100
var max_stamina: float = 100.0
var stamina: float = 100.0
var base_damage: int = 10
var infection: int = 0

var has_double_jump: bool = false
var double_jump_ready: bool = false
var second_jump_scale: float = 0.9
var last_safe_position: Vector2 = Vector2.ZERO
var coyote_timer: float = 0.0
var jump_buffer_timer: float = 0.0
var invuln_timer: float = 0.0
var dodge_timer: float = 0.0
var attack_cooldown_timer: float = 0.0
var parry_timer: float = 0.0
var parry_cooldown: float = 0.0
var slash_timer: float = 0.0
var wall_sliding: bool = false
var facing_dir: float = 1.0

var weapon_id: String = ""
var weapon_name: String = "Fists"
var weapon_damage: int = 0
var weapon_range: float = 36.0
var weapon_knockback: float = 200.0
var weapon_cooldown: float = 0.35
var weapon_durability: int = -1
var weapon_max_durability: int = -1

var speed_buff_mult: float = 1.0
var speed_buff_timer: float = 0.0
var defense_buff_mult: float = 1.0
var defense_buff_timer: float = 0.0
var attack_buff_mult: float = 1.0
var attack_buff_timer: float = 0.0

var _was_on_floor: bool = false
var _shake_strength: float = 0.0
var _shake_timer: float = 0.0
var _hud_tick_timer: float = 0.0
var _dying: bool = false


func _ready() -> void:
	add_to_group("player")
	var cp: Variant = GameManager.recall("checkpoint_" + GameManager.current_scene_id, null)
	if cp is Vector2 and cp != Vector2.ZERO:
		global_position = cp
	last_safe_position = global_position
	max_hp = SaveManager.get_max_hp()
	hp = clampi(SaveManager.get_saved_hp(), 1, max_hp) if SaveManager.get_saved_hp() > 0 else max_hp
	max_stamina = SaveManager.get_max_stamina()
	stamina = max_stamina
	base_damage = SaveManager.get_base_damage()
	infection = clampi(SaveManager.get_saved_infection(), 0, 99)
	SaveManager.progression_changed.connect(_on_progression_changed)
	if SaveManager.has_powerup("powerup_double_jump"):
		grant_double_jump()
	var saved_wid := SaveManager.get_equipped_weapon_id()
	var saved_dur := SaveManager.get_equipped_weapon_durability()
	if not saved_wid.is_empty() and equip_weapon(saved_wid):
		if saved_dur > 0:
			weapon_durability = mini(weapon_max_durability + 4, saved_dur)
			SaveManager.set_equipped_weapon(weapon_id, weapon_durability)
	call_deferred("_emit_stats")


func _on_progression_changed(_level: int, _xp: int, _class_id: String) -> void:
	var old_max: int = max_hp
	max_hp = SaveManager.get_max_hp()
	max_stamina = SaveManager.get_max_stamina()
	base_damage = SaveManager.get_base_damage()
	if max_hp > old_max:
		hp = mini(max_hp, hp + 10)
	_emit_stats()


func _physics_process(delta: float) -> void:
	if invuln_timer > 0.0:
		invuln_timer = maxf(0.0, invuln_timer - delta)
		if has_node("Visual"):
			$Visual.modulate.a = 0.45 if int(invuln_timer * 18.0) % 2 == 0 else 1.0
	elif has_node("Visual"):
		$Visual.modulate.a = 1.0

	if dodge_timer > 0.0:
		dodge_timer = maxf(0.0, dodge_timer - delta)
	if attack_cooldown_timer > 0.0:
		attack_cooldown_timer = maxf(0.0, attack_cooldown_timer - delta)
	if parry_timer > 0.0:
		parry_timer = maxf(0.0, parry_timer - delta)
	if parry_cooldown > 0.0:
		parry_cooldown = maxf(0.0, parry_cooldown - delta)
	if slash_timer > 0.0:
		slash_timer = maxf(0.0, slash_timer - delta)

	if has_node("Visual"):
		$Visual.scale = $Visual.scale.lerp(Vector2.ONE, minf(1.0, 14.0 * delta))

	_update_camera(delta)
	_tick_buffs(delta)
	var prev_stamina := stamina
	var stam_regen := 36.0 if SaveManager.has_skill("skill_iron_lungs") else 24.0
	stamina = minf(max_stamina, stamina + stam_regen * delta)
	_tick_hud_throttle(delta, prev_stamina != stamina)

	if GameManager.is_changing_scene or not InputManager.is_gameplay_enabled():
		velocity.x = move_toward(velocity.x, 0.0, FRICTION * delta)
		return

	if InputManager.is_hint_just_pressed():
		hint_requested.emit()
	if InputManager.is_use_medkit_just_pressed():
		use_crafted_medkit()
	if InputManager.is_throw_lure_just_pressed():
		throw_crafted_lure()
	if InputManager.is_heavy_attack_just_pressed() and attack_cooldown_timer <= 0.0:
		attack_heavy()
	if InputManager.is_attack_just_pressed() and attack_cooldown_timer <= 0.0:
		attack_melee()
	if InputManager.is_dodge_just_pressed() and dodge_timer <= 0.0:
		dodge_roll()
	if InputManager.is_parry_just_pressed() and parry_cooldown <= 0.0 and dodge_timer <= 0.0:
		parry_stance()

	if is_on_floor():
		last_safe_position = global_position
		coyote_timer = COYOTE_TIME
		double_jump_ready = has_double_jump
		wall_sliding = false
	else:
		coyote_timer = maxf(0.0, coyote_timer - delta)
		velocity.y += GRAVITY * delta
		wall_sliding = is_on_wall_only() and velocity.y > 0.0
		if wall_sliding:
			velocity.y = minf(velocity.y, 130.0)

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
			_squash(Vector2(0.82, 1.22))
		elif is_on_wall_only():
			var wall_n := get_wall_normal()
			velocity.x = wall_n.x * SPEED * 1.15
			velocity.y = JUMP_VELOCITY * 0.95
			if wall_n.x != 0.0:
				facing_dir = signf(wall_n.x)
			double_jump_ready = has_double_jump
			wall_sliding = false
			jump_buffer_timer = 0.0
			SFXManager.play("jump")
			_squash(Vector2(0.82, 1.22))
			GameManager.spawn_burst(get_parent(), global_position, Color(0.85, 0.90, 0.96), 5, 24.0)
		elif double_jump_ready:
			velocity.y = JUMP_VELOCITY * second_jump_scale
			double_jump_ready = false
			jump_buffer_timer = 0.0
			SFXManager.play("double_jump")
			_squash(Vector2(0.82, 1.22))
			GameManager.spawn_burst(get_parent(), global_position + Vector2(0.0, 14.0), Color(0.35, 0.90, 1.0), 6, 28.0)

	if InputManager.is_jump_just_released() and velocity.y < 0.0:
		velocity.y *= 0.5

	if dodge_timer <= 0.0:
		var axis: float = InputManager.get_move_axis()
		if axis != 0.0:
			facing_dir = signf(axis)
			velocity.x = move_toward(velocity.x, axis * SPEED * get_speed_mult(), ACCEL * delta)
		else:
			velocity.x = move_toward(velocity.x, 0.0, FRICTION * delta)

	var pre_move_vy := velocity.y
	move_and_slide()

	if not _was_on_floor and is_on_floor() and pre_move_vy > 60.0:
		SFXManager.play("land")
		_squash(Vector2(1.22, 0.78))
	_was_on_floor = is_on_floor()

	if global_position.y > KILL_Y:
		if SaveManager.get_difficulty() == "casual" and hp > 20:
			invuln_timer = 0.0
			take_damage(20)
			global_position = last_safe_position
			velocity = Vector2.ZERO
		else:
			_die()


func _tick_buffs(delta: float) -> void:
	if speed_buff_timer > 0.0:
		speed_buff_timer = maxf(0.0, speed_buff_timer - delta)
		if speed_buff_timer <= 0.0:
			speed_buff_mult = 1.0
	if defense_buff_timer > 0.0:
		defense_buff_timer = maxf(0.0, defense_buff_timer - delta)
		if defense_buff_timer <= 0.0:
			defense_buff_mult = 1.0
	if attack_buff_timer > 0.0:
		attack_buff_timer = maxf(0.0, attack_buff_timer - delta)
		if attack_buff_timer <= 0.0:
			attack_buff_mult = 1.0


func _tick_hud_throttle(delta: float, stamina_changed: bool) -> void:
	var any_active := stamina_changed or speed_buff_timer > 0.0 or defense_buff_timer > 0.0 or attack_buff_timer > 0.0 or parry_cooldown > 0.0
	if not any_active:
		_hud_tick_timer = 0.0
		return
	_hud_tick_timer += delta
	if _hud_tick_timer >= 0.1:
		_hud_tick_timer = 0.0
		_emit_hud_state()


func _update_camera(delta: float) -> void:
	if not has_node("Camera2D"):
		return
	var cam := $Camera2D as Camera2D
	var target_x: float = facing_dir * 48.0
	cam.offset.x = lerpf(cam.offset.x, target_x, minf(1.0, 6.0 * delta))
	if _shake_timer > 0.0:
		_shake_timer = maxf(0.0, _shake_timer - delta)
		cam.offset += Vector2(randf_range(-_shake_strength, _shake_strength), randf_range(-_shake_strength, _shake_strength))
		if _shake_timer <= 0.0:
			_shake_strength = 0.0
			cam.offset.y = 0.0
	else:
		cam.offset.y = 0.0


func shake_camera(strength: float = 4.0, duration: float = 0.15) -> void:
	_shake_strength = maxf(_shake_strength, strength)
	_shake_timer = maxf(_shake_timer, duration)


func _squash(s: Vector2) -> void:
	if has_node("Visual"):
		$Visual.scale = s


func is_adrenaline_active() -> bool:
	var threshold := 0.40 if SaveManager.has_skill("skill_adrenaline") else 0.30
	return hp > 0 and hp <= int(max_hp * threshold)


func get_speed_mult() -> float:
	var base := speed_buff_mult if speed_buff_timer > 0.0 else 1.0
	return base * (1.12 if is_adrenaline_active() else 1.0)


func get_attack_mult() -> float:
	var base := attack_buff_mult if attack_buff_timer > 0.0 else 1.0
	var adr_mult := 1.35 if SaveManager.has_skill("skill_adrenaline") else 1.20
	return base * (adr_mult if is_adrenaline_active() else 1.0)


func get_safe_return_position() -> Vector2:
	return last_safe_position


func bounce(impulse: float = -360.0) -> void:
	velocity.y = impulse
	double_jump_ready = has_double_jump


func equip_weapon(new_weapon_id: String) -> bool:
	var w: WeaponData = GameDB.get_weapon(new_weapon_id)
	if w == null:
		return false
	weapon_id = new_weapon_id
	weapon_name = w.display_name
	weapon_damage = w.damage
	weapon_range = w.attack_range
	weapon_knockback = w.knockback
	weapon_cooldown = w.cooldown
	weapon_durability = w.max_durability * 2 if SaveManager.get_class_id() == "brawler" else w.max_durability
	weapon_max_durability = weapon_durability
	SaveManager.set_equipped_weapon(weapon_id, weapon_durability)
	SaveManager.add_unlock_flag("equipped_first_weapon")
	_emit_stats()
	return true


func attack_melee(dmg_mult: float = 1.0, kb_mult: float = 1.0, stun_dur: float = 0.0) -> int:
	attack_cooldown_timer = weapon_cooldown
	slash_timer = 0.14
	SFXManager.play("swing")
	var dmg: int = int(round((base_damage + weapon_damage) * get_attack_mult() * dmg_mult))
	var hits: int = 0
	var targets: Array[Node] = []
	targets.append_array(get_tree().get_nodes_in_group("enemies"))
	targets.append_array(get_tree().get_nodes_in_group("breakable"))
	for node in targets:
		if not is_instance_valid(node) or not (node is Node2D):
			continue
		var target := node as Node2D
		var dx: float = target.global_position.x - global_position.x
		var dy: float = target.global_position.y - global_position.y
		if dx * facing_dir >= -14.0 and dx * facing_dir <= weapon_range + 20.0 and absf(dy) <= 44.0:
			if stun_dur > 0.0 and target.has_method("apply_stun"):
				target.apply_stun(stun_dur, false)
			if target.has_method("take_hit"):
				target.take_hit(dmg, global_position.x, weapon_knockback * kb_mult)
				hits += 1
	if hits > 0:
		shake_camera(2.5, 0.08)
		GameManager.hit_stop(0.03)
		if weapon_durability > 0:
			weapon_durability -= 1
			if weapon_durability <= 0:
				weapon_id = ""
				weapon_name = "Fists"
				weapon_damage = 0
				weapon_range = 36.0
				weapon_knockback = 200.0
				weapon_cooldown = 0.35
				weapon_durability = -1
				weapon_max_durability = -1
				SFXManager.play("weapon_break")
				GameManager.spawn_floating_text(get_parent(), global_position + Vector2(0.0, -16.0), "WEAPON BROKE!", Color(1.0, 0.45, 0.3), 15)
			SaveManager.set_equipped_weapon(weapon_id, weapon_durability)
			_emit_stats()
	return hits


func attack_heavy() -> int:
	if not SaveManager.has_skill("skill_heavy_swing"):
		return attack_melee()
	if stamina < 20.0:
		return 0
	stamina -= 20.0
	var hits := attack_melee(1.65, 1.5, 1.2)
	attack_cooldown_timer = maxf(weapon_cooldown * 1.4, 0.55)
	_squash(Vector2(1.22, 0.84))
	_emit_stats()
	return hits


func use_crafted_medkit() -> bool:
	if hp >= max_hp or not SaveManager.consume_medkit():
		return false
	var base_heal := 55 if SaveManager.has_skill("skill_med_kit_plus") else 45
	var heal: int = int(round(float(base_heal) * (1.35 if SaveManager.get_class_id() == "medic" else 1.0)))
	hp = mini(max_hp, hp + heal)
	SFXManager.play("pickup")
	GameManager.spawn_floating_text(get_parent(), global_position + Vector2(0.0, -18.0), "+%d HP (KIT)" % heal, Color(0.35, 0.95, 0.55), 15)
	_emit_stats()
	return true


func throw_crafted_lure() -> bool:
	if not SaveManager.consume_lure():
		return false
	var dur: float = 7.5 if SaveManager.has_skill("skill_noise_lure") else 4.5
	var lure_pos := global_position + Vector2(facing_dir * 64.0, 0.0)
	GameManager.set_sound_lure(lure_pos, dur)
	SaveManager.add_unlock_flag("used_sound_lure")
	SFXManager.play("lure")
	GameManager.spawn_burst(get_parent(), lure_pos, Color(0.35, 0.88, 1.0), 10, 48.0)
	GameManager.spawn_floating_text(get_parent(), lure_pos + Vector2(0.0, -16.0), "LURE!", Color(1.0, 0.9, 0.35), 14)
	_emit_stats()
	return true


func repair_weapon(bonus_uses: int = 10) -> bool:
	if weapon_max_durability <= 0 or weapon_id.is_empty():
		return false
	weapon_durability = mini(weapon_max_durability + 4, maxi(weapon_durability, 0) + bonus_uses)
	SaveManager.set_equipped_weapon(weapon_id, weapon_durability)
	SFXManager.play("pickup")
	_emit_stats()
	return true


func dodge_roll() -> bool:
	var cost: float = 18.0 if SaveManager.has_skill("skill_iron_lungs") else 25.0
	if stamina < cost:
		return false
	stamina -= cost
	dodge_timer = 0.22
	invuln_timer = maxf(invuln_timer, 0.26)
	velocity.x = facing_dir * 430.0
	SFXManager.play("dodge")
	_squash(Vector2(1.18, 0.85))
	for node in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(node) and node is Node2D:
			var enemy := node as Node2D
			if global_position.distance_to(enemy.global_position) <= 130.0 and enemy.has_method("is_telegraphing_or_lunging") and enemy.is_telegraphing_or_lunging():
				stamina = minf(max_stamina, stamina + 10.0)
				GameManager.spawn_floating_text(get_parent(), global_position + Vector2(0.0, -18.0), "PERFECT DODGE!", Color(0.35, 0.92, 1.0), 15)
				break
	_emit_stats()
	return true


func parry_stance() -> bool:
	if stamina < 10.0 or parry_cooldown > 0.0:
		return false
	stamina -= 10.0
	var mastered := SaveManager.has_skill("skill_parry")
	parry_timer = 0.36 if mastered else 0.28
	parry_cooldown = 0.42 if mastered else 0.55
	_emit_hud_state()
	return true


func apply_powerup(powerup_id: String) -> void:
	if powerup_id == "powerup_double_jump":
		grant_double_jump()
		return
	var data: PowerUpData = GameDB.get_powerup(powerup_id)
	if data == null:
		return
	if data.heal_amount > 0:
		var heal: int = data.heal_amount * 2 if SaveManager.get_class_id() == "medic" else data.heal_amount
		if SaveManager.has_skill("skill_med_kit_plus"):
			heal = int(round(float(heal) * 1.5))
		hp = mini(max_hp, hp + heal)
	if data.speed_mult != 1.0:
		speed_buff_mult = data.speed_mult
		speed_buff_timer = data.buff_duration
	if data.damage_taken_mult != 1.0:
		defense_buff_mult = data.damage_taken_mult
		defense_buff_timer = data.buff_duration
	if data.attack_damage_mult != 1.0:
		attack_buff_mult = data.attack_damage_mult
		attack_buff_timer = data.buff_duration
	if data.infection_gain > 0:
		var gain: int = maxi(1, data.infection_gain / 2) if SaveManager.get_class_id() == "namra" else data.infection_gain
		infection += gain
		if powerup_id == "powerup_hambie_serum":
			SaveManager.add_unlock_flag("used_hambie_serum")
		if infection >= 100:
			_die()
			return
	_emit_stats()


func take_damage(amount: int = 1, source_x: float = NAN) -> void:
	if invuln_timer > 0.0:
		return
	if parry_timer > 0.0:
		parry_timer = 0.0
		invuln_timer = 0.35
		stamina = minf(max_stamina, stamina + 15.0)
		SFXManager.play("parry")
		var parent := get_parent()
		GameManager.spawn_floating_text(parent, global_position, "PARRIED!", Color(1.0, 0.88, 0.25), 18)
		GameManager.spawn_burst(parent, global_position, Color(1.0, 0.88, 0.25), 12, 56.0)
		shake_camera(5.0, 0.14)
		GameManager.hit_stop(0.05)
		for node in get_tree().get_nodes_in_group("enemies"):
			if is_instance_valid(node) and node is Node2D:
				var enemy := node as Node2D
				if global_position.distance_to(enemy.global_position) <= 110.0:
					if enemy.has_method("apply_stun"):
						enemy.apply_stun(1.6, true)
					if enemy.has_method("take_hit"):
						var counter_dmg := (30 if SaveManager.has_skill("skill_parry") else 20) + base_damage * 2
						enemy.take_hit(counter_dmg, global_position.x, 260.0)
		var qm := get_node_or_null("/root/QuestManager")
		if qm != null and qm.has_method("report_parry"):
			qm.report_parry()
		_emit_stats()
		return
	var dmg: int = amount
	if defense_buff_timer > 0.0:
		dmg = maxi(1, int(round(float(amount) * defense_buff_mult)))
	hp = maxi(0, hp - dmg)
	invuln_timer = 0.4 if SaveManager.get_difficulty() == "hard" else 0.8
	if not is_nan(source_x):
		var kb_dir: float = 1.0 if global_position.x >= source_x else -1.0
		velocity.x = kb_dir * 220.0
		velocity.y = -180.0
	SFXManager.play("hurt")
	shake_camera(4.5, 0.15)
	GameManager.hit_stop(0.04)
	GameManager.spawn_floating_text(get_parent(), global_position, "-%d" % dmg, Color(1.0, 0.35, 0.35), 16)
	GameManager.spawn_burst(get_parent(), global_position, Color(0.95, 0.25, 0.25), 8)
	_emit_stats()
	if hp <= 0:
		_die()


func grant_double_jump() -> void:
	var data: PowerUpData = GameDB.get_powerup("powerup_double_jump")
	has_double_jump = true
	double_jump_ready = true
	second_jump_scale = data.second_jump_scale if data != null else 0.9
	if has_node("Visual"):
		var c: Color = data.tint_color if data != null else Color(0.35, 0.85, 1.0, 1.0)
		$Visual.color = Color(c.r, c.g, c.b, 0.0)
	_emit_stats()


func _emit_stats() -> void:
	if hp > 0 and infection < 100:
		SaveManager.set_player_vitals(hp, infection)
	stats_changed.emit(hp, max_hp, _status_summary())
	_emit_hud_state()


func _emit_hud_state() -> void:
	hud_state_changed.emit({
		"hp": hp,
		"max_hp": max_hp,
		"stamina": stamina,
		"max_stamina": max_stamina,
		"infection": infection,
		"weapon_name": weapon_name,
		"weapon_durability": weapon_durability,
		"weapon_max_durability": weapon_max_durability,
		"has_double_jump": has_double_jump,
		"speed_timer": speed_buff_timer,
		"defense_timer": defense_buff_timer,
		"attack_timer": attack_buff_timer,
		"adrenaline": is_adrenaline_active(),
		"parry_ready": parry_cooldown <= 0.0 and stamina >= 10.0,
	})


func _status_summary() -> String:
	var parts: PackedStringArray = []
	if has_double_jump:
		parts.append("Double Jump")
	parts.append("%s (%d)" % [weapon_name, weapon_durability] if weapon_durability > 0 else weapon_name)
	parts.append("Stam %d" % int(round(stamina)))
	if infection > 0:
		parts.append("Inf %d%%" % infection)
	return " | ".join(parts)


func _die() -> void:
	if _dying:
		return
	_dying = true
	var death_msg := "DEFEATED — Restarting Stage..."
	if infection >= 100:
		death_msg = "OVERWHELMED BY INFECTION — Respawning..."
	elif global_position.y > KILL_Y:
		death_msg = "FELL — Respawning..."
	elif GameManager.recall("checkpoint_" + GameManager.current_scene_id, null) is Vector2:
		death_msg = "DEFEATED — Respawning at Checkpoint..."
	SFXManager.play("alarm")
	GameManager.flash_scene_title(death_msg)
	SaveManager.clear_player_vitals()
	if GameManager.current_scene_id != "":
		GameManager.forget(GameManager.current_scene_id)
		GameManager.reload_current_scene()
	elif get_tree().current_scene != null:
		get_tree().call_deferred("reload_current_scene")
