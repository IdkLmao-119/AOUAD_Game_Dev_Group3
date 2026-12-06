extends Control

const ASH_COUNT := 38

var _time: float = 0.0
var _ash: Array[Dictionary] = []
var _windows: Array[Dictionary] = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var rng := RandomNumberGenerator.new()
	rng.seed = 20220128
	for i in ASH_COUNT:
		_ash.append({
			"x": rng.randf(),
			"y": rng.randf(),
			"vx": rng.randf_range(0.012, 0.032),
			"vy": rng.randf_range(0.025, 0.065),
			"sz": rng.randf_range(1.5, 3.5),
			"alpha": rng.randf_range(0.25, 0.72),
			"ember": rng.randf() < 0.22,
		})
	# Deterministic lit windows across the Hyosan High facade (normalized to school block).
	for row in 4:
		for col in 12:
			if rng.randf() < 0.48:
				_windows.append({
					"row": row,
					"col": col,
					"crimson": rng.randf() < 0.42,
					"phase": rng.randf() * TAU,
					"speed": rng.randf_range(1.4, 4.2),
				})


func _process(delta: float) -> void:
	_time += delta
	for p in _ash:
		p["x"] = fposmod(float(p["x"]) + float(p["vx"]) * delta, 1.0)
		p["y"] = fposmod(float(p["y"]) + float(p["vy"]) * delta, 1.0)
	queue_redraw()


func _draw() -> void:
	var w: float = size.x
	var h: float = size.y
	if w <= 0.0 or h <= 0.0:
		return

	# Night sky with faint crimson horizon glow.
	draw_rect(Rect2(0.0, 0.0, w, h), Color(0.05, 0.06, 0.10, 1.0))
	draw_rect(Rect2(0.0, h * 0.45, w, h * 0.55), Color(0.18, 0.05, 0.07, 0.35))
	draw_rect(Rect2(0.0, h * 0.68, w, h * 0.32), Color(0.26, 0.07, 0.08, 0.35))

	# Distant hill & city silhouettes.
	var hill := PackedVector2Array([
		Vector2(0.0, h),
		Vector2(0.0, h * 0.76),
		Vector2(w * 0.18, h * 0.69),
		Vector2(w * 0.42, h * 0.74),
		Vector2(w * 0.70, h * 0.66),
		Vector2(w, h * 0.72),
		Vector2(w, h),
	])
	draw_colored_polygon(hill, Color(0.07, 0.08, 0.12, 1.0))

	# Hyosan High main silhouette + science wing + rooftop structures.
	var sil := Color(0.03, 0.035, 0.055, 1.0)
	var bldg_x: float = w * 0.12
	var bldg_w: float = w * 0.76
	var bldg_top: float = h * 0.56
	var bldg_h: float = h - bldg_top
	draw_rect(Rect2(bldg_x, bldg_top, bldg_w, bldg_h), sil)
	# Science wing (left tower) & stairwell/water tower on roof.
	draw_rect(Rect2(w * 0.06, h * 0.62, w * 0.10, h * 0.38), sil)
	draw_rect(Rect2(w * 0.84, h * 0.64, w * 0.11, h * 0.36), sil)
	draw_rect(Rect2(w * 0.22, h * 0.51, w * 0.09, h * 0.06), sil)
	draw_rect(Rect2(w * 0.66, h * 0.50, w * 0.07, h * 0.07), sil)
	draw_line(Vector2(w * 0.695, h * 0.44), Vector2(w * 0.695, h * 0.50), sil, 3.0)
	# Blinking rooftop beacon.
	var beacon_alpha := 0.35 + 0.65 * maxf(0.0, sin(_time * 3.2))
	draw_circle(Vector2(w * 0.695, h * 0.44), 3.2, Color(0.96, 0.18, 0.20, beacon_alpha))

	# Lit crimson / amber school windows.
	var cell_w: float = bldg_w / 13.0
	var row_h: float = (bldg_h * 0.72) / 4.5
	for win in _windows:
		var col: int = int(win["col"])
		var row: int = int(win["row"])
		var wx: float = bldg_x + cell_w * (float(col) + 0.65)
		var wy: float = bldg_top + 18.0 + row_h * float(row)
		var flicker: float = 0.68 + 0.32 * sin(_time * float(win["speed"]) + float(win["phase"]))
		var col_win: Color = Color(0.92, 0.20, 0.18, 0.78 * flicker) if bool(win["crimson"]) else Color(0.98, 0.68, 0.24, 0.72 * flicker)
		draw_rect(Rect2(wx, wy, cell_w * 0.52, row_h * 0.46), col_win)

	# Sweeping helicopter searchlight.
	var heli_pos := Vector2(w * 0.80 + sin(_time * 0.45) * w * 0.06, h * 0.16 + cos(_time * 0.9) * 10.0)
	var sweep_x: float = w * 0.50 + sin(_time * 0.68) * w * 0.36
	var beam := PackedVector2Array([
		heli_pos,
		Vector2(sweep_x - w * 0.09, h),
		Vector2(sweep_x + w * 0.09, h),
	])
	draw_colored_polygon(beam, Color(0.86, 0.92, 1.0, 0.08))
	draw_rect(Rect2(heli_pos - Vector2(12.0, 4.0), Vector2(24.0, 8.0)), Color(0.14, 0.16, 0.22, 0.9))
	draw_line(heli_pos + Vector2(-20.0, -6.0), heli_pos + Vector2(20.0, -6.0), Color(0.45, 0.50, 0.60, 0.7), 2.0)

	# Drifting ash & embers.
	for p in _ash:
		var pos := Vector2(float(p["x"]) * w, float(p["y"]) * h)
		var a := float(p["alpha"])
		var c := Color(0.96, 0.38, 0.18, a) if bool(p["ember"]) else Color(0.75, 0.77, 0.82, a * 0.75)
		draw_circle(pos, float(p["sz"]), c)
