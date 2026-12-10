extends Node2D

const CEILING_Y := 160.0
const DADO_Y := 372.0
const FLOOR_Y := 490.0
const ABYSS_Y := 760.0

@export var room_width: float = 680.0
@export var room_title: String = "CLASSROOM"
@export var theme: String = "classroom"


func _init() -> void:
	z_index = -10


func _ready() -> void:
	var lbl := Label.new()
	lbl.position = Vector2(room_width * 0.5 - 120.0, 174.0)
	lbl.size = Vector2(240.0, 24.0)
	lbl.text = room_title
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 14)
	lbl.add_theme_color_override("font_color", Color(0.88, 0.94, 0.98, 0.95))
	add_child(lbl)
	queue_redraw()


func _draw() -> void:
	# Dark exterior surround & below-floor fill
	draw_rect(Rect2(-260.0, -120.0, room_width + 520.0, ABYSS_Y + 120.0), Color(0.05, 0.06, 0.09, 1.0))

	var upper_col := Color(0.17, 0.19, 0.22, 1.0)
	var lower_col := Color(0.12, 0.19, 0.16, 1.0)
	if theme == "lab":
		upper_col = Color(0.13, 0.18, 0.20, 1.0)
		lower_col = Color(0.10, 0.16, 0.18, 1.0)
	elif theme == "infirmary":
		upper_col = Color(0.20, 0.21, 0.23, 1.0)
		lower_col = Color(0.14, 0.19, 0.21, 1.0)
	elif theme == "broadcast":
		upper_col = Color(0.16, 0.14, 0.20, 1.0)
		lower_col = Color(0.12, 0.11, 0.16, 1.0)
	elif theme == "pantry":
		upper_col = Color(0.15, 0.16, 0.19, 1.0)
		lower_col = Color(0.11, 0.13, 0.15, 1.0)

	# Interior wall, dado rail & side wall trim
	draw_rect(Rect2(0.0, CEILING_Y, room_width, DADO_Y - CEILING_Y), upper_col)
	draw_rect(Rect2(0.0, DADO_Y, room_width, FLOOR_Y - DADO_Y), lower_col)
	draw_rect(Rect2(0.0, DADO_Y - 4.0, room_width, 6.0), Color(0.24, 0.28, 0.31, 1.0))
	draw_rect(Rect2(0.0, CEILING_Y, room_width, 10.0), Color(0.08, 0.09, 0.12, 1.0))
	draw_rect(Rect2(0.0, CEILING_Y, 10.0, FLOOR_Y - CEILING_Y), Color(0.09, 0.10, 0.13, 1.0))
	draw_rect(Rect2(room_width - 10.0, CEILING_Y, 10.0, FLOOR_Y - CEILING_Y), Color(0.09, 0.10, 0.13, 1.0))

	# Overhead ceiling fixtures
	for lx in [room_width * 0.28, room_width * 0.72]:
		draw_rect(Rect2(lx - 42.0, CEILING_Y + 8.0, 84.0, 7.0), Color(0.28, 0.30, 0.36, 1.0))
		draw_rect(Rect2(lx - 34.0, CEILING_Y + 14.0, 68.0, 4.0), Color(0.86, 0.92, 0.98, 0.85))
		draw_colored_polygon(PackedVector2Array([
			Vector2(lx - 30.0, CEILING_Y + 18.0),
			Vector2(lx + 30.0, CEILING_Y + 18.0),
			Vector2(lx + 96.0, FLOOR_Y),
			Vector2(lx - 96.0, FLOOR_Y),
		]), Color(0.68, 0.82, 0.95, 0.07))

	# Title plaque
	draw_rect(Rect2(room_width * 0.5 - 120.0, 170.0, 240.0, 28.0), Color(0.09, 0.12, 0.17, 0.95))
	draw_rect(Rect2(room_width * 0.5 - 120.0, 170.0, 240.0, 28.0), Color(0.40, 0.58, 0.75, 0.75), false, 1.5)

	match theme:
		"classroom":
			draw_rect(Rect2(205.0, 224.0, 240.0, 114.0), Color(0.30, 0.21, 0.13, 1.0))
			draw_rect(Rect2(213.0, 232.0, 224.0, 98.0), Color(0.09, 0.20, 0.15, 1.0))
			draw_rect(Rect2(490.0, 218.0, 130.0, 118.0), Color(0.11, 0.15, 0.24, 1.0))
			draw_rect(Rect2(490.0, 218.0, 130.0, 118.0), Color(0.22, 0.25, 0.31, 1.0), false, 4.0)
			draw_line(Vector2(555.0, 218.0), Vector2(555.0, 336.0), Color(0.22, 0.25, 0.31, 1.0), 3.0)
		"lab":
			draw_rect(Rect2(190.0, 222.0, 190.0, 118.0), Color(0.07, 0.22, 0.17, 1.0))
			draw_rect(Rect2(190.0, 222.0, 190.0, 118.0), Color(0.22, 0.28, 0.30, 1.0), false, 3.0)
			for jx in [218.0, 260.0, 304.0, 340.0]:
				draw_rect(Rect2(jx, 276.0, 16.0, 34.0), Color(0.26, 0.80, 0.54, 0.55))
			draw_rect(Rect2(430.0, 444.0, 140.0, 46.0), Color(0.25, 0.28, 0.33, 1.0))
			draw_rect(Rect2(454.0, 428.0, 46.0, 16.0), Color(0.14, 0.16, 0.20, 1.0))
			draw_circle(Vector2(492.0, 434.0), 3.0, Color(0.95, 0.25, 0.20, 1.0))
		"infirmary":
			draw_rect(Rect2(250.0, 228.0, 180.0, 110.0), Color(0.84, 0.87, 0.90, 0.90))
			draw_rect(Rect2(332.0, 248.0, 16.0, 70.0), Color(0.84, 0.15, 0.18, 1.0))
			draw_rect(Rect2(305.0, 275.0, 70.0, 16.0), Color(0.84, 0.15, 0.18, 1.0))
			draw_rect(Rect2(465.0, 448.0, 150.0, 16.0), Color(0.76, 0.82, 0.88, 1.0))
			draw_rect(Rect2(465.0, 464.0, 150.0, 26.0), Color(0.28, 0.32, 0.38, 1.0))
		"broadcast":
			draw_rect(Rect2(210.0, 226.0, 260.0, 120.0), Color(0.09, 0.13, 0.18, 1.0))
			draw_rect(Rect2(210.0, 226.0, 260.0, 120.0), Color(0.32, 0.72, 0.88, 0.7), false, 3.0)
			draw_rect(Rect2(250.0, 438.0, 180.0, 52.0), Color(0.22, 0.24, 0.29, 1.0))
			for fx in [275.0, 315.0, 355.0, 395.0]:
				draw_rect(Rect2(fx, 446.0, 10.0, 22.0), Color(0.35, 0.88, 1.0, 0.8))
		"pantry":
			for rx in [210.0, 410.0]:
				draw_rect(Rect2(rx, 310.0, 140.0, 180.0), Color(0.18, 0.20, 0.24, 0.95))
				draw_rect(Rect2(rx, 310.0, 140.0, 180.0), Color(0.34, 0.38, 0.44, 1.0), false, 2.0)
				for sy in [355.0, 405.0, 450.0]:
					draw_line(Vector2(rx, sy), Vector2(rx + 140.0, sy), Color(0.38, 0.42, 0.48, 1.0), 3.0)
