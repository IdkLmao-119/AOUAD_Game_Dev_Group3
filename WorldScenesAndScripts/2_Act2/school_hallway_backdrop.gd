extends Node2D

const WALL_LEFT := -200.0
const WALL_RIGHT := 5200.0
const CEILING_Y := 140.0
const DADO_Y := 372.0
const FLOOR_Y := 490.0
const ABYSS_Y := 760.0

const ZONE_LAB_X := 1550.0
const ZONE_CHASE_X := 2750.0
const ZONE_STAIR_X := 4350.0
const STROBE_XS := [2900.0, 3240.0, 3580.0, 3920.0, 4220.0]

var _pulse_time: float = 0.0
var _strobes: Array[CanvasItem] = []


func _init() -> void:
	z_index = -10


func _ready() -> void:
	_build_strobes()
	_build_labels()
	queue_redraw()


func _process(delta: float) -> void:
	_pulse_time += delta
	var pulse := 0.25 + 0.75 * (0.5 + 0.5 * sin(_pulse_time * 5.2))
	for item in _strobes:
		if is_instance_valid(item):
			item.modulate.a = pulse


func _draw() -> void:
	# Exterior & below-floor void fill
	draw_rect(Rect2(WALL_LEFT, -120.0, WALL_RIGHT - WALL_LEFT, CEILING_Y + 120.0), Color(0.05, 0.06, 0.09, 1.0))
	draw_rect(Rect2(WALL_LEFT, FLOOR_Y, WALL_RIGHT - WALL_LEFT, ABYSS_Y - FLOOR_Y), Color(0.07, 0.08, 0.10, 1.0))

	# Zone 1: Hallways (-200..1550) - Hyosan green/slate dado walls
	_draw_wall_band(WALL_LEFT, ZONE_LAB_X, Color(0.18, 0.20, 0.22, 1.0), Color(0.12, 0.22, 0.17, 1.0), Color(0.24, 0.34, 0.28, 1.0))
	_draw_locker_bank(60.0, 6)
	_draw_classroom_door(330.0)
	_draw_classroom_door(620.0)
	_draw_locker_bank(740.0, 7)
	_draw_sign_plate(965.0, 286.0, 110.0, 24.0, Color(0.11, 0.22, 0.17, 0.95), Color(0.42, 0.68, 0.54, 0.85))

	# Zone 2: Science Lab & Infirmary (1550..2750)
	_draw_wall_band(ZONE_LAB_X, ZONE_CHASE_X, Color(0.14, 0.18, 0.20, 1.0), Color(0.11, 0.17, 0.19, 1.0), Color(0.22, 0.31, 0.34, 1.0))
	_draw_lab_window(1600.0, 196.0, 220.0, 130.0)
	_draw_lab_window(1920.0, 196.0, 190.0, 130.0)
	_draw_clinic_banner(1745.0, 344.0)
	_draw_byeongchan_desk(2310.0)

	# Zone 3: Chase Corridor (2750..4350)
	_draw_wall_band(ZONE_CHASE_X, ZONE_STAIR_X, Color(0.12, 0.11, 0.14, 1.0), Color(0.15, 0.11, 0.13, 1.0), Color(0.28, 0.17, 0.19, 1.0))
	for sx in STROBE_XS:
		draw_rect(Rect2(sx - 16.0, CEILING_Y + 8.0, 32.0, 10.0), Color(0.25, 0.25, 0.28, 1.0))
		draw_rect(Rect2(sx - 10.0, CEILING_Y + 18.0, 20.0, 8.0), Color(0.95, 0.20, 0.20, 0.95))
	# Emergency sign plates + Security Storage plaque + Bell 9 plaque near Clue 3 (x = 4220)
	_draw_sign_plate(2900.0, 215.0, 184.0, 30.0, Color(0.22, 0.08, 0.08, 0.95), Color(0.92, 0.28, 0.28, 0.9))
	_draw_sign_plate(3350.0, 286.0, 140.0, 24.0, Color(0.14, 0.16, 0.20, 0.95), Color(0.75, 0.65, 0.32, 0.9))
	_draw_sign_plate(4040.0, 215.0, 184.0, 30.0, Color(0.22, 0.08, 0.08, 0.95), Color(0.92, 0.28, 0.28, 0.9))
	draw_circle(Vector2(4220.0, 396.0), 14.0, Color(0.75, 0.16, 0.16, 1.0))
	draw_circle(Vector2(4220.0, 396.0), 5.0, Color(0.25, 0.25, 0.28, 1.0))

	# Zone 4: Stairwell Landing (4350..5200)
	_draw_wall_band(ZONE_STAIR_X, WALL_RIGHT, Color(0.17, 0.18, 0.20, 1.0), Color(0.14, 0.15, 0.17, 1.0), Color(0.26, 0.28, 0.30, 1.0))
	_draw_concrete_stairwell(4400.0, 4680.0)
	_draw_rooftop_door_frame(4780.0)

	# Ceiling beam & zone dividers
	draw_rect(Rect2(WALL_LEFT, CEILING_Y, WALL_RIGHT - WALL_LEFT, 10.0), Color(0.08, 0.09, 0.12, 1.0))
	for zx in [ZONE_LAB_X, ZONE_CHASE_X, ZONE_STAIR_X]:
		draw_rect(Rect2(zx - 6.0, CEILING_Y, 12.0, FLOOR_Y - CEILING_Y), Color(0.10, 0.11, 0.14, 1.0))


func _draw_wall_band(x0: float, x1: float, upper: Color, lower: Color, rail: Color) -> void:
	draw_rect(Rect2(x0, CEILING_Y, x1 - x0, DADO_Y - CEILING_Y), upper)
	draw_rect(Rect2(x0, DADO_Y, x1 - x0, FLOOR_Y - DADO_Y), lower)
	draw_rect(Rect2(x0, DADO_Y - 4.0, x1 - x0, 6.0), rail)


func _draw_locker_bank(x0: float, count: int) -> void:
	var w := 30.0
	var h := 134.0
	var top := FLOOR_Y - h
	draw_rect(Rect2(x0 - 4.0, top - 4.0, count * w + 8.0, h + 4.0), Color(0.16, 0.19, 0.22, 1.0))
	for i in count:
		var lx := x0 + float(i) * w
		draw_rect(Rect2(lx + 1.0, top, w - 2.0, h), Color(0.24, 0.29, 0.34, 1.0))
		draw_rect(Rect2(lx + 6.0, top + 10.0, w - 12.0, 4.0), Color(0.12, 0.15, 0.18, 1.0))
		draw_rect(Rect2(lx + 6.0, top + 18.0, w - 12.0, 4.0), Color(0.12, 0.15, 0.18, 1.0))
		draw_rect(Rect2(lx + w - 8.0, top + 60.0, 3.0, 12.0), Color(0.65, 0.70, 0.75, 1.0))


func _draw_classroom_door(x0: float) -> void:
	var w := 74.0
	var h := 152.0
	var top := FLOOR_Y - h
	draw_rect(Rect2(x0 - 4.0, top - 28.0, w + 8.0, h + 28.0), Color(0.22, 0.24, 0.27, 1.0))
	# Transom window
	draw_rect(Rect2(x0 + 4.0, top - 22.0, w - 8.0, 16.0), Color(0.10, 0.14, 0.16, 1.0))
	# Door leaf + narrow pane
	draw_rect(Rect2(x0, top, w, h), Color(0.32, 0.27, 0.22, 1.0))
	draw_rect(Rect2(x0 + 18.0, top + 16.0, w - 36.0, 46.0), Color(0.10, 0.14, 0.17, 1.0))
	draw_rect(Rect2(x0 + w - 14.0, top + 82.0, 7.0, 7.0), Color(0.78, 0.72, 0.45, 1.0))
	# Classroom plaque above door
	draw_rect(Rect2(x0 + 14.0, top - 52.0, 46.0, 20.0), Color(0.12, 0.24, 0.18, 1.0))


func _draw_lab_window(wx: float, wy: float, w: float, h: float) -> void:
	draw_rect(Rect2(wx - 5.0, wy - 5.0, w + 10.0, h + 10.0), Color(0.20, 0.25, 0.28, 1.0))
	draw_rect(Rect2(wx, wy, w, h), Color(0.06, 0.20, 0.16, 1.0))
	draw_rect(Rect2(wx + 6.0, wy + 6.0, w - 12.0, h - 12.0), Color(0.12, 0.56, 0.36, 0.24))
	# Lab shelf & specimen bottles inside
	draw_rect(Rect2(wx + 14.0, wy + h * 0.58, w - 28.0, 4.0), Color(0.18, 0.35, 0.28, 0.9))
	for bx in [wx + 28.0, wx + 66.0, wx + 114.0]:
		draw_rect(Rect2(bx, wy + h * 0.58 - 22.0, 14.0, 22.0), Color(0.24, 0.78, 0.52, 0.48))
	draw_line(Vector2(wx + w * 0.5, wy), Vector2(wx + w * 0.5, wy + h), Color(0.20, 0.25, 0.28, 1.0), 3.0)


func _draw_clinic_banner(cx: float, cy: float) -> void:
	draw_rect(Rect2(cx, cy, 136.0, 32.0), Color(0.86, 0.88, 0.90, 0.95))
	draw_rect(Rect2(cx, cy, 136.0, 32.0), Color(0.75, 0.18, 0.18, 0.9), false, 2.0)
	# Red cross icon
	draw_rect(Rect2(cx + 14.0, cy + 7.0, 6.0, 18.0), Color(0.82, 0.14, 0.16, 1.0))
	draw_rect(Rect2(cx + 8.0, cy + 13.0, 18.0, 6.0), Color(0.82, 0.14, 0.16, 1.0))


func _draw_byeongchan_desk(x0: float) -> void:
	# Desk + tape recorder + glowing indicator
	draw_rect(Rect2(x0, 444.0, 96.0, 8.0), Color(0.36, 0.25, 0.17, 1.0))
	draw_rect(Rect2(x0 + 8.0, 452.0, 10.0, FLOOR_Y - 452.0), Color(0.24, 0.17, 0.12, 1.0))
	draw_rect(Rect2(x0 + 78.0, 452.0, 10.0, FLOOR_Y - 452.0), Color(0.24, 0.17, 0.12, 1.0))
	# Tape deck
	draw_rect(Rect2(x0 + 22.0, 428.0, 42.0, 16.0), Color(0.16, 0.18, 0.21, 1.0))
	draw_circle(Vector2(x0 + 34.0, 436.0), 4.0, Color(0.72, 0.74, 0.78, 1.0))
	draw_circle(Vector2(x0 + 48.0, 436.0), 4.0, Color(0.72, 0.74, 0.78, 1.0))
	draw_rect(Rect2(x0 + 57.0, 431.0, 4.0, 4.0), Color(0.95, 0.25, 0.20, 1.0))


func _draw_sign_plate(x0: float, y0: float, w: float, h: float, bg: Color, border: Color) -> void:
	draw_rect(Rect2(x0, y0, w, h), bg)
	draw_rect(Rect2(x0, y0, w, h), border, false, 2.0)


func _draw_concrete_stairwell(x0: float, x1: float) -> void:
	var grid_col := Color(0.23, 0.24, 0.27, 0.5)
	var x := x0
	while x <= x1:
		draw_line(Vector2(x, CEILING_Y + 10.0), Vector2(x, FLOOR_Y), grid_col, 1.0)
		x += 48.0
	for i in 8:
		var sx := x0 + float(i) * 28.0
		var sy := FLOOR_Y - float(i + 1) * 18.0
		draw_rect(Rect2(sx, sy, 30.0, 18.0), Color(0.23, 0.25, 0.28, 0.75))
	draw_line(Vector2(x0, FLOOR_Y - 48.0), Vector2(x0 + 224.0, FLOOR_Y - 192.0), Color(0.45, 0.48, 0.52, 0.85), 4.0)


func _draw_rooftop_door_frame(door_x: float) -> void:
	# Steel doorframe around $RooftopDoor (centered at 3100, 460)
	draw_rect(Rect2(door_x - 34.0, 396.0, 68.0, FLOOR_Y - 396.0), Color(0.24, 0.27, 0.32, 1.0))
	draw_rect(Rect2(door_x - 38.0, 384.0, 76.0, 12.0), Color(0.75, 0.58, 0.12, 1.0))
	# Keypad wall box beside door
	draw_rect(Rect2(door_x - 56.0, 434.0, 14.0, 22.0), Color(0.22, 0.25, 0.30, 1.0))
	draw_rect(Rect2(door_x - 53.0, 438.0, 8.0, 6.0), Color(0.25, 0.78, 0.95, 0.9))
	_draw_sign_plate(door_x - 70.0, 344.0, 140.0, 28.0, Color(0.12, 0.16, 0.22, 0.95), Color(0.40, 0.70, 0.95, 0.9))


func _build_strobes() -> void:
	for sx in STROBE_XS:
		var beam := Polygon2D.new()
		beam.polygon = PackedVector2Array([
			Vector2(sx - 12.0, CEILING_Y + 26.0),
			Vector2(sx + 12.0, CEILING_Y + 26.0),
			Vector2(sx + 92.0, FLOOR_Y),
			Vector2(sx - 92.0, FLOOR_Y),
		])
		beam.color = Color(0.95, 0.14, 0.14, 0.18)
		add_child(beam)
		_strobes.append(beam)


func _build_labels() -> void:
	_add_label(Vector2(344.0, 288.0), Vector2(46.0, 20.0), "3-2", 13, Color(0.88, 0.96, 0.88, 0.95), HORIZONTAL_ALIGNMENT_CENTER)
	_add_label(Vector2(634.0, 288.0), Vector2(46.0, 20.0), "3-3", 13, Color(0.88, 0.96, 0.88, 0.95), HORIZONTAL_ALIGNMENT_CENTER)
	_add_label(Vector2(965.0, 289.0), Vector2(110.0, 20.0), "ROOM 3-1", 13, Color(0.88, 0.96, 0.88, 0.95), HORIZONTAL_ALIGNMENT_CENTER)
	_add_label(Vector2(1776.0, 349.0), Vector2(96.0, 22.0), "3F NURSE", 13, Color(0.65, 0.10, 0.12, 1.0), HORIZONTAL_ALIGNMENT_CENTER)
	_add_label(Vector2(2300.0, 404.0), Vector2(120.0, 20.0), "TAPE DESK", 11, Color(0.82, 0.90, 0.88, 0.8), HORIZONTAL_ALIGNMENT_CENTER)
	_add_label(Vector2(2900.0, 219.0), Vector2(184.0, 22.0), "ROOFTOP STAIRS ->", 14, Color(1.0, 0.45, 0.45, 0.95), HORIZONTAL_ALIGNMENT_CENTER)
	_add_label(Vector2(3350.0, 289.0), Vector2(140.0, 20.0), "SECURITY", 12, Color(0.95, 0.88, 0.65, 0.95), HORIZONTAL_ALIGNMENT_CENTER)
	_add_label(Vector2(4040.0, 219.0), Vector2(184.0, 22.0), "ROOFTOP STAIRS ->", 14, Color(1.0, 0.45, 0.45, 0.95), HORIZONTAL_ALIGNMENT_CENTER)
	_add_label(Vector2(4196.0, 366.0), Vector2(48.0, 18.0), "BELL 9", 11, Color(0.95, 0.65, 0.65, 0.9), HORIZONTAL_ALIGNMENT_CENTER)
	_add_label(Vector2(4710.0, 347.0), Vector2(140.0, 22.0), "ROOFTOP ACCESS", 13, Color(0.65, 0.88, 1.0, 0.95), HORIZONTAL_ALIGNMENT_CENTER)


func _add_label(pos: Vector2, sz: Vector2, text: String, font_size: int, color: Color, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> void:
	var lbl := Label.new()
	lbl.position = pos
	lbl.size = sz
	lbl.text = text
	lbl.horizontal_alignment = align
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", color)
	add_child(lbl)
