extends Node2D

const WALL_LEFT := -200.0
const CEILING_Y := 140.0
const DADO_Y := 372.0
const FLOOR_Y := 490.0
const ABYSS_Y := 760.0

@export var wall_right: float = 4200.0
@export var wing_style: String = "hallways"
@export var custom_labels: Array = []


func _init() -> void:
	z_index = -10


func _ready() -> void:
	_build_labels()
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(WALL_LEFT, -120.0, wall_right - WALL_LEFT, CEILING_Y + 120.0), Color(0.05, 0.06, 0.09, 1.0))
	draw_rect(Rect2(WALL_LEFT, FLOOR_Y, wall_right - WALL_LEFT, ABYSS_Y - FLOOR_Y), Color(0.07, 0.08, 0.10, 1.0))

	var upper_col := Color(0.18, 0.20, 0.22, 1.0)
	var lower_col := Color(0.12, 0.21, 0.16, 1.0)
	var trim_col := Color(0.24, 0.34, 0.28, 1.0)
	match wing_style:
		"clinic":
			upper_col = Color(0.18, 0.22, 0.23, 1.0)
			lower_col = Color(0.12, 0.20, 0.22, 1.0)
			trim_col = Color(0.32, 0.62, 0.56, 1.0)
		"labs":
			upper_col = Color(0.14, 0.18, 0.20, 1.0)
			lower_col = Color(0.11, 0.16, 0.18, 1.0)
			trim_col = Color(0.22, 0.31, 0.34, 1.0)
		"music":
			upper_col = Color(0.19, 0.16, 0.22, 1.0)
			lower_col = Color(0.13, 0.11, 0.16, 1.0)
			trim_col = Color(0.42, 0.32, 0.50, 1.0)
		"chase":
			upper_col = Color(0.17, 0.14, 0.15, 1.0)
			lower_col = Color(0.12, 0.10, 0.11, 1.0)
			trim_col = Color(0.58, 0.20, 0.22, 1.0)
		"stairwell":
			upper_col = Color(0.16, 0.18, 0.21, 1.0)
			lower_col = Color(0.12, 0.14, 0.17, 1.0)
			trim_col = Color(0.38, 0.48, 0.58, 1.0)

	draw_rect(Rect2(WALL_LEFT, CEILING_Y, wall_right - WALL_LEFT, DADO_Y - CEILING_Y), upper_col)
	draw_rect(Rect2(WALL_LEFT, DADO_Y, wall_right - WALL_LEFT, FLOOR_Y - DADO_Y), lower_col)
	draw_rect(Rect2(WALL_LEFT, DADO_Y - 4.0, wall_right - WALL_LEFT, 6.0), trim_col)

	if wing_style == "hallways" or wing_style == "chase" or wing_style == "stairwell":
		var lx := 140.0
		while lx < wall_right - 400.0:
			_draw_locker_bank(lx, 6)
			lx += 880.0
	elif wing_style == "clinic":
		var cx := 260.0
		while cx < wall_right - 360.0:
			draw_rect(Rect2(cx, 200.0, 140.0, 150.0), Color(0.22, 0.34, 0.36, 0.55))
			draw_rect(Rect2(cx, 200.0, 140.0, 150.0), Color(0.42, 0.72, 0.68, 0.5), false, 3.0)
			draw_rect(Rect2(cx + 60.0, 218.0, 20.0, 54.0), Color(0.84, 0.24, 0.24, 0.6))
			draw_rect(Rect2(cx + 43.0, 235.0, 54.0, 20.0), Color(0.84, 0.24, 0.24, 0.6))
			cx += 820.0
	elif wing_style == "music":
		var mx := 200.0
		while mx < wall_right - 360.0:
			draw_rect(Rect2(mx, 196.0, 180.0, 130.0), Color(0.26, 0.20, 0.30, 0.85))
			for bar in 5:
				draw_rect(Rect2(mx + 18.0 + float(bar) * 32.0, 212.0, 14.0, 98.0), Color(0.45, 0.35, 0.52, 0.7))
			mx += 760.0
	else:
		var wx := 220.0
		while wx < wall_right - 360.0:
			draw_rect(Rect2(wx, 198.0, 190.0, 126.0), Color(0.06, 0.20, 0.16, 1.0))
			draw_rect(Rect2(wx, 198.0, 190.0, 126.0), Color(0.20, 0.26, 0.29, 1.0), false, 4.0)
			draw_rect(Rect2(wx + 24.0, 250.0, 14.0, 26.0), Color(0.24, 0.78, 0.52, 0.45))
			draw_rect(Rect2(wx + 92.0, 242.0, 16.0, 34.0), Color(0.24, 0.78, 0.52, 0.45))
			wx += 680.0

	if not custom_labels.is_empty():
		for item in custom_labels:
			if item is Dictionary:
				var sx := float(item.get("x", 0.0))
				var sy := float(item.get("y", 286.0))
				_draw_sign_plate(sx - 68.0, sy, 136.0, 24.0, Color(0.10, 0.16, 0.22, 0.95), Color(0.42, 0.74, 0.90, 0.9))
	elif wing_style == "hallways":
		for dx in [480.0, 1320.0, 2380.0]:
			_draw_sign_plate(dx - 55.0, 286.0, 110.0, 24.0, Color(0.11, 0.22, 0.17, 0.95), Color(0.42, 0.68, 0.54, 0.85))
		_draw_sign_plate(3680.0, 336.0, 150.0, 28.0, Color(0.12, 0.16, 0.22, 0.95), Color(0.40, 0.72, 0.95, 0.9))
	else:
		for dx in [620.0, 1940.0, 3180.0]:
			_draw_sign_plate(dx - 64.0, 286.0, 128.0, 24.0, Color(0.10, 0.18, 0.22, 0.95), Color(0.38, 0.74, 0.86, 0.85))
		_draw_sign_plate(3860.0, 336.0, 160.0, 28.0, Color(0.12, 0.16, 0.22, 0.95), Color(0.40, 0.72, 0.95, 0.9))

	draw_rect(Rect2(WALL_LEFT, CEILING_Y, wall_right - WALL_LEFT, 10.0), Color(0.08, 0.09, 0.12, 1.0))
	var fx := 180.0
	while fx < wall_right - 180.0:
		draw_rect(Rect2(fx - 38.0, CEILING_Y + 10.0, 76.0, 6.0), Color(0.26, 0.29, 0.34, 1.0))
		draw_rect(Rect2(fx - 30.0, CEILING_Y + 15.0, 60.0, 4.0), Color(0.84, 0.91, 0.96, 0.85))
		fx += 440.0


func _draw_locker_bank(x0: float, count: int) -> void:
	var w := 30.0
	var h := 134.0
	var top := FLOOR_Y - h
	draw_rect(Rect2(x0 - 4.0, top - 4.0, count * w + 8.0, h + 4.0), Color(0.16, 0.19, 0.22, 1.0))
	for i in count:
		var lx := x0 + float(i) * w
		draw_rect(Rect2(lx + 1.0, top, w - 2.0, h), Color(0.24, 0.29, 0.34, 1.0))
		draw_rect(Rect2(lx + w - 8.0, top + 60.0, 3.0, 12.0), Color(0.65, 0.70, 0.75, 1.0))


func _draw_sign_plate(x0: float, y0: float, w: float, h: float, bg: Color, border: Color) -> void:
	draw_rect(Rect2(x0, y0, w, h), bg)
	draw_rect(Rect2(x0, y0, w, h), border, false, 2.0)


func _build_labels() -> void:
	if not custom_labels.is_empty():
		for item in custom_labels:
			if item is Dictionary:
				var sx := float(item.get("x", 0.0))
				var sy := float(item.get("y", 286.0))
				_add_label(Vector2(sx - 66.0, sy + 3.0), Vector2(132.0, 20.0), String(item.get("text", "")), 11)
		return
	if wing_style == "hallways":
		_add_label(Vector2(425.0, 289.0), Vector2(110.0, 20.0), "ROOM 2-5", 13)
		_add_label(Vector2(1265.0, 289.0), Vector2(110.0, 20.0), "ROOM 2-4", 13)
		_add_label(Vector2(2325.0, 289.0), Vector2(110.0, 20.0), "FACULTY ROOM", 12)
		_add_label(Vector2(3680.0, 340.0), Vector2(150.0, 22.0), "2F LABS STAIRS ->", 12)
	else:
		_add_label(Vector2(556.0, 289.0), Vector2(128.0, 20.0), "INFIRMARY", 13)
		_add_label(Vector2(1876.0, 289.0), Vector2(128.0, 20.0), "SCIENCE LAB", 13)
		_add_label(Vector2(3116.0, 289.0), Vector2(128.0, 20.0), "BROADCAST ROOM", 12)
		_add_label(Vector2(3860.0, 340.0), Vector2(160.0, 22.0), "3F STAIRWELL ->", 12)


func _add_label(pos: Vector2, sz: Vector2, text: String, font_size: int) -> void:
	var lbl := Label.new()
	lbl.position = pos
	lbl.size = sz
	lbl.text = text
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", Color(0.88, 0.95, 1.0, 0.95))
	add_child(lbl)
