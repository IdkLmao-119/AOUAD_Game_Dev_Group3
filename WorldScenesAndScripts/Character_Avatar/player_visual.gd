extends Node2D

var _walk_phase: float = 0.0


func _process(delta: float) -> void:
	var p := _get_player()
	if p != null and p.is_on_floor() and absf(p.velocity.x) > 10.0:
		_walk_phase += delta * 14.0
	else:
		_walk_phase = 0.0
	queue_redraw()


func _get_player() -> Node2D:
	var visual := get_parent()
	if visual == null:
		return null
	return visual.get_parent() as Node2D


func _draw() -> void:
	var p := _get_player()
	var f: float = p.facing_dir if p != null and "facing_dir" in p else 1.0
	var on_floor: bool = p.is_on_floor() if p != null and p.has_method("is_on_floor") else true
	var moving: bool = p != null and absf(p.velocity.x) > 10.0
	var dodge_t: float = p.dodge_timer if p != null and "dodge_timer" in p else 0.0
	var wall_slide: bool = p.wall_sliding if p != null and "wall_sliding" in p else false
	var weapon_id: String = p.weapon_id if p != null and "weapon_id" in p else ""
	var slash_t: float = p.slash_timer if p != null and "slash_timer" in p else 0.0
	var parry_t: float = p.parry_timer if p != null and "parry_timer" in p else 0.0
	var adrenaline: bool = p.is_adrenaline_active() if p != null and p.has_method("is_adrenaline_active") else false
	var has_dj: bool = p.has_double_jump if p != null and "has_double_jump" in p else false
	var accent: Color = SaveManager.get_class_config().get("uniform_accent", Color(0.28, 0.62, 0.96, 1.0))

	var t: float = Time.get_ticks_msec() * 0.006
	if has_dj:
		draw_circle(Vector2(0.0, 10.0), 16.0 + sin(t) * 1.8, Color(0.25, 0.88, 1.0, 0.16))
		draw_arc(Vector2(0.0, 12.0), 14.0, 0.0, TAU, 24, Color(0.35, 0.92, 1.0, 0.45), 1.5)

	if adrenaline:
		var pulse := 0.45 + 0.25 * sin(t * 2.5)
		draw_rect(Rect2(-12.0, -21.0, 24.0, 41.0), Color(1.0, 0.18, 0.22, pulse), false, 2.2)

	if dodge_t > 0.0:
		draw_line(Vector2(-f * 14.0, -4.0), Vector2(-f * 24.0, -4.0), Color(accent.r, accent.g, accent.b, 0.55), 3.0)
		draw_line(Vector2(-f * 12.0, 6.0), Vector2(-f * 22.0, 6.0), Color(accent.r, accent.g, accent.b, 0.4), 2.5)

	# Legs
	var stride: float = sin(_walk_phase) * 5.0 if (on_floor and moving) else (3.0 if not on_floor else 0.0)
	var trouser := Color(0.14, 0.16, 0.22)
	var shoe := Color(0.92, 0.92, 0.95)
	draw_line(Vector2(-3.5, 6.0), Vector2(-4.5 - stride, 18.0), trouser, 4.0)
	draw_line(Vector2(3.5, 6.0), Vector2(4.5 + stride, 18.0), trouser, 4.0)
	draw_rect(Rect2(-6.5 - stride, 17.0, 5.0, 3.0), shoe)
	draw_rect(Rect2(2.5 + stride, 17.0, 5.0, 3.0), shoe)

	# Hyosan High uniform blazer + white collar + class accent tie/armband
	var blazer := Color(0.16, 0.20, 0.29)
	draw_rect(Rect2(-8.0, -7.0, 16.0, 14.0), blazer)
	draw_rect(Rect2(-8.0, -7.0, 16.0, 14.0), Color(0.08, 0.10, 0.15), false, 1.2)
	draw_colored_polygon(PackedVector2Array([Vector2(-3.0, -7.0), Vector2(3.0, -7.0), Vector2(0.0, -1.0)]), Color(0.95, 0.96, 0.98))
	draw_line(Vector2(0.0, -6.0), Vector2(0.0, 2.0), accent, 2.2)
	draw_rect(Rect2(f * 3.0 - 2.5, -3.0, 5.0, 3.0), accent)

	# Head, hair & eyes facing facing_dir
	draw_circle(Vector2(0.0, -13.0), 6.5, Color(0.95, 0.80, 0.68))
	draw_rect(Rect2(-6.5, -20.0, 13.0, 5.0), Color(0.12, 0.11, 0.15))
	draw_line(Vector2(-6.0, -16.0), Vector2(-6.0, -12.0), Color(0.12, 0.11, 0.15), 2.0)
	draw_circle(Vector2(f * 3.2, -13.0), 1.4, Color(0.10, 0.12, 0.16))

	# Held weapon
	var hand := Vector2(f * 7.0, 0.0) if not wall_slide else Vector2(f * 5.0, -6.0)
	_draw_weapon(hand, f, weapon_id)

	# Melee slash arc
	if slash_t > 0.0:
		var a_start: float = -0.85 if f > 0.0 else PI - 0.85
		var a_end: float = 0.85 if f > 0.0 else PI + 0.85
		var slash_col := Color(1.0, 0.94, 0.72, clampf(slash_t / 0.14, 0.0, 1.0))
		draw_arc(Vector2(f * 8.0, -2.0), 26.0, a_start, a_end, 14, slash_col, 4.0)
		draw_arc(Vector2(f * 8.0, -2.0), 20.0, a_start, a_end, 12, Color(1.0, 1.0, 1.0, slash_col.a * 0.7), 2.0)

	# Golden parry guard arc
	if parry_t > 0.0:
		var p_start: float = -1.05 if f > 0.0 else PI - 1.05
		var p_end: float = 1.05 if f > 0.0 else PI + 1.05
		draw_arc(Vector2(f * 4.0, -2.0), 21.0, p_start, p_end, 16, Color(1.0, 0.86, 0.25, 0.9), 3.5)
		draw_arc(Vector2(f * 4.0, -2.0), 17.0, p_start, p_end, 14, Color(1.0, 0.98, 0.75, 0.6), 1.8)


func _draw_weapon(hand: Vector2, f: float, weapon_id: String) -> void:
	match weapon_id:
		"weapon_chair":
			var wood := Color(0.76, 0.54, 0.32)
			draw_line(hand, hand + Vector2(f * 9.0, -7.0), Color(0.45, 0.48, 0.54), 2.0)
			draw_rect(Rect2(hand.x + f * 5.0 - 4.0, hand.y - 10.0, 8.0, 5.0), wood)
			draw_line(hand + Vector2(f * 3.0, -3.0), hand + Vector2(f * 11.0, -3.0), wood, 2.5)
		"weapon_mop":
			draw_line(hand + Vector2(-f * 4.0, 5.0), hand + Vector2(f * 14.0, -9.0), Color(0.75, 0.55, 0.32), 2.2)
			draw_rect(Rect2(hand.x + f * 11.0 - 3.0, hand.y - 12.0, 7.0, 5.0), Color(0.55, 0.85, 0.95))
		"weapon_knife":
			draw_line(hand, hand + Vector2(f * 4.0, -2.0), Color(0.22, 0.16, 0.12), 2.6)
			var tip := hand + Vector2(f * 13.0, -7.0)
			draw_colored_polygon(PackedVector2Array([hand + Vector2(f * 4.0, -3.0), tip, hand + Vector2(f * 5.0, 1.0)]), Color(0.90, 0.94, 0.98))
		_:
			draw_circle(hand, 2.8, Color(0.95, 0.80, 0.68))
