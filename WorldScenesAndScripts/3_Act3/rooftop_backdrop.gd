extends Node2D

var rescue_progress: float = 0.0

var _time: float = 0.0
var _buildings: Array[Dictionary] = []
var _embers: Array[Dictionary] = []


func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20220128

	# Two skyline depth layers with deterministic lit windows
	var x := -140.0
	while x < 3900.0:
		var w := rng.randf_range(58.0, 118.0)
		var h := rng.randf_range(160.0, 340.0)
		var windows: Array[Dictionary] = []
		var cols := int(w / 18.0)
		var rows := int(h / 24.0)
		for r in range(1, rows):
			for c in range(cols):
				if rng.randf() < 0.24:
					var warm := rng.randf() < 0.82
					windows.append({
						"pos": Vector2(8.0 + c * 16.0, 12.0 + r * 22.0),
						"color": Color(0.96, 0.80, 0.40, 0.65) if warm else Color(0.92, 0.28, 0.18, 0.72),
					})
		_buildings.append({
			"rect": Rect2(x, 590.0 - h, w, h),
			"color": Color(0.07, 0.09, 0.15, 1.0) if rng.randf() < 0.5 else Color(0.10, 0.12, 0.19, 1.0),
			"windows": windows,
		})
		x += w - rng.randf_range(4.0, 14.0)

	for _i in 48:
		_embers.append({
			"pos": Vector2(rng.randf_range(-80.0, 3680.0), rng.randf_range(-20.0, 610.0)),
			"vx": rng.randf_range(-26.0, -8.0),
			"vy": rng.randf_range(-38.0, -14.0),
			"size": rng.randf_range(2.0, 4.5),
			"phase": rng.randf_range(0.0, TAU),
			"is_ember": rng.randf() < 0.55,
		})


func _process(delta: float) -> void:
	_time += delta
	for e in _embers:
		var pos: Vector2 = e["pos"]
		pos.x += (e["vx"] + sin(_time * 1.8 + e["phase"]) * 10.0) * delta
		pos.y += e["vy"] * delta
		if pos.y < -30.0:
			pos.y = 610.0
		if pos.x < -100.0:
			pos.x = 3680.0
		e["pos"] = pos
	queue_redraw()


func _draw() -> void:
	# Deep night sky & distant city fire horizon glow
	draw_rect(Rect2(-240.0, -320.0, 4200.0, 1060.0), Color(0.035, 0.045, 0.095, 1.0))
	draw_rect(Rect2(-240.0, 360.0, 4200.0, 240.0), Color(0.16, 0.06, 0.08, 0.28))

	# Distant Hyosan skyline silhouettes + lit windows
	for b in _buildings:
		var rect: Rect2 = b["rect"]
		draw_rect(rect, b["color"])
		for win in b["windows"]:
			draw_rect(Rect2(rect.position + win["pos"], Vector2(7.0, 11.0)), win["color"])

	# Rooftop parapet & chain-link fence
	draw_rect(Rect2(-40.0, 584.0, 3720.0, 28.0), Color(0.18, 0.20, 0.25, 1.0))
	_draw_chain_link_fence()

	# Water towers & AC units
	_draw_water_tower(Vector2(140.0, 590.0))
	_draw_water_tower(Vector2(2120.0, 590.0))
	_draw_water_tower(Vector2(3320.0, 590.0))
	_draw_ac_unit(Vector2(460.0, 590.0))
	_draw_ac_unit(Vector2(1040.0, 590.0))
	_draw_ac_unit(Vector2(1560.0, 590.0))
	_draw_ac_unit(Vector2(1940.0, 590.0))

	# Rescue helicopter descending with rescue_progress (0.0 -> 1.0)
	_draw_helicopter()

	# Drifting ash & glowing embers
	for e in _embers:
		var alpha := 0.45 + 0.35 * sin(_time * 4.0 + e["phase"])
		var col := Color(1.0, 0.46, 0.16, alpha) if e["is_ember"] else Color(0.68, 0.72, 0.78, alpha * 0.55)
		draw_rect(Rect2(e["pos"], Vector2(e["size"], e["size"])), col)


func _draw_chain_link_fence() -> void:
	var fence_col := Color(0.30, 0.34, 0.40, 0.55)
	var post_col := Color(0.24, 0.27, 0.33, 0.85)
	draw_line(Vector2(0.0, 526.0), Vector2(3600.0, 526.0), post_col, 2.0)
	draw_line(Vector2(0.0, 584.0), Vector2(3600.0, 584.0), post_col, 2.0)
	for px in range(0, 3601, 80):
		draw_line(Vector2(px, 524.0), Vector2(px, 588.0), post_col, 3.0)
	for mx in range(0, 3580, 20):
		draw_line(Vector2(mx, 526.0), Vector2(mx + 20.0, 584.0), fence_col, 1.0)
		draw_line(Vector2(mx + 20.0, 526.0), Vector2(mx, 584.0), fence_col, 1.0)


func _draw_water_tower(base: Vector2) -> void:
	var leg_col := Color(0.16, 0.18, 0.23, 1.0)
	draw_line(base + Vector2(-24, 0), base + Vector2(-18, -86), leg_col, 4.0)
	draw_line(base + Vector2(24, 0), base + Vector2(18, -86), leg_col, 4.0)
	draw_line(base + Vector2(-21, -40), base + Vector2(21, -40), leg_col, 3.0)
	draw_rect(Rect2(base + Vector2(-26, -152), Vector2(52, 66)), Color(0.24, 0.27, 0.33, 1.0))
	draw_rect(Rect2(base + Vector2(-26, -132), Vector2(52, 4)), Color(0.15, 0.17, 0.21, 1.0))
	draw_rect(Rect2(base + Vector2(-26, -104), Vector2(52, 4)), Color(0.15, 0.17, 0.21, 1.0))
	draw_colored_polygon(PackedVector2Array([
		base + Vector2(-30, -152),
		base + Vector2(0, -172),
		base + Vector2(30, -152),
	]), Color(0.19, 0.22, 0.28, 1.0))


func _draw_ac_unit(base: Vector2) -> void:
	draw_rect(Rect2(base + Vector2(-28, -36), Vector2(56, 36)), Color(0.23, 0.26, 0.31, 1.0))
	draw_rect(Rect2(base + Vector2(-22, -30), Vector2(24, 24)), Color(0.13, 0.15, 0.19, 1.0))
	draw_circle(base + Vector2(-10, -18), 9.0, Color(0.18, 0.21, 0.26, 1.0))
	for i in 3:
		draw_line(base + Vector2(8, -26 + i * 7), base + Vector2(22, -26 + i * 7), Color(0.14, 0.16, 0.20, 1.0), 2.0)


func _draw_helicopter() -> void:
	var progress := clampf(rescue_progress, 0.0, 1.0)
	var center := Vector2(
		1220.0 + sin(_time * 0.55) * 140.0,
		lerpf(90.0, 290.0, progress) + sin(_time * 2.2) * 5.0
	)

	# Sweeping spotlight beam
	var sweep := sin(_time * 1.35) * 140.0
	var ground_y := 590.0
	var beam := PackedVector2Array([
		center + Vector2(-22, 14),
		center + Vector2(-4, 14),
		Vector2(center.x + sweep + 65.0, ground_y),
		Vector2(center.x + sweep - 95.0, ground_y),
	])
	draw_colored_polygon(beam, Color(0.96, 0.94, 0.72, 0.13))

	# Landing skids
	var skid_col := Color(0.18, 0.20, 0.24, 1.0)
	draw_line(center + Vector2(-22, 16), center + Vector2(-26, 26), skid_col, 3.0)
	draw_line(center + Vector2(18, 16), center + Vector2(22, 26), skid_col, 3.0)
	draw_line(center + Vector2(-36, 26), center + Vector2(32, 26), skid_col, 3.0)

	# Tail boom & tail rotor
	draw_rect(Rect2(center + Vector2(22, -8), Vector2(56, 10)), Color(0.20, 0.25, 0.23, 1.0))
	draw_rect(Rect2(center + Vector2(72, -20), Vector2(8, 22)), Color(0.24, 0.29, 0.27, 1.0))
	var tail_spin := cos(_time * 32.0) * 12.0
	draw_line(center + Vector2(76, -14 - tail_spin), center + Vector2(76, -14 + tail_spin), Color(0.75, 0.80, 0.85, 0.8), 2.5)

	# Fuselage & cockpit windshield
	draw_rect(Rect2(center + Vector2(-44, -14), Vector2(74, 30)), Color(0.23, 0.29, 0.26, 1.0))
	draw_colored_polygon(PackedVector2Array([
		center + Vector2(-44, -14),
		center + Vector2(-58, 2),
		center + Vector2(-44, 14),
	]), Color(0.23, 0.29, 0.26, 1.0))
	draw_colored_polygon(PackedVector2Array([
		center + Vector2(-42, -10),
		center + Vector2(-52, 0),
		center + Vector2(-24, 0),
		center + Vector2(-24, -10),
	]), Color(0.42, 0.70, 0.88, 0.85))

	# Navigation beacon
	var blink := 0.5 + 0.5 * sin(_time * 6.5)
	draw_circle(center + Vector2(0, 16), 3.5, Color(1.0, 0.2, 0.2, 0.35 + 0.65 * blink))

	# Main rotor mast & spinning blades
	draw_line(center + Vector2(-4, -14), center + Vector2(-4, -26), skid_col, 4.0)
	var span := maxf(10.0, absf(cos(_time * 26.0)) * 78.0)
	draw_line(center + Vector2(-4 - span, -26), center + Vector2(-4 + span, -26), Color(0.82, 0.86, 0.90, 0.88), 3.0)
