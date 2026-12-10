extends Node2D

const WALL_LEFT := -200.0
const WALL_RIGHT := 5750.0
const CEILING_Y := 140.0
const DADO_Y := 372.0
const FLOOR_Y := 490.0
const ABYSS_Y := 760.0

const LIGHT_XS := [120.0, 460.0, 820.0, 1180.0, 1520.0, 1860.0, 2240.0, 2600.0, 2960.0, 3300.0, 3660.0, 4040.0, 4420.0, 4800.0, 5180.0, 5460.0]
const WINDOW_XS := [200.0, 620.0, 1040.0, 1460.0, 1900.0, 2940.0, 3340.0, 3960.0, 4440.0, 4960.0]


func _init() -> void:
	z_index = -10


func _ready() -> void:
	_build_labels()
	queue_redraw()


func _draw() -> void:
	# Exterior night sky above ceiling and foundation below floor
	draw_rect(Rect2(WALL_LEFT, -120.0, WALL_RIGHT - WALL_LEFT, CEILING_Y + 120.0), Color(0.05, 0.06, 0.11, 1.0))
	draw_rect(Rect2(WALL_LEFT, FLOOR_Y, WALL_RIGHT - WALL_LEFT, ABYSS_Y - FLOOR_Y), Color(0.07, 0.08, 0.11, 1.0))

	# Upper plaster wall & tiled wainscoting
	draw_rect(Rect2(WALL_LEFT, CEILING_Y, WALL_RIGHT - WALL_LEFT, DADO_Y - CEILING_Y), Color(0.16, 0.18, 0.22, 1.0))
	draw_rect(Rect2(WALL_LEFT, DADO_Y, WALL_RIGHT - WALL_LEFT, FLOOR_Y - DADO_Y), Color(0.13, 0.16, 0.17, 1.0))
	draw_rect(Rect2(WALL_LEFT, DADO_Y - 4.0, WALL_RIGHT - WALL_LEFT, 6.0), Color(0.24, 0.27, 0.30, 1.0))
	draw_rect(Rect2(WALL_LEFT, CEILING_Y, WALL_RIGHT - WALL_LEFT, 10.0), Color(0.09, 0.10, 0.14, 1.0))

	# Subtle wainscoting tile grid
	var tile_color := Color(0.19, 0.23, 0.24, 0.55)
	var x := WALL_LEFT
	while x <= WALL_RIGHT:
		draw_line(Vector2(x, DADO_Y + 2.0), Vector2(x, FLOOR_Y), tile_color, 1.0)
		x += 32.0
	for row_y in [DADO_Y + 30.0, DADO_Y + 60.0, DADO_Y + 90.0]:
		draw_line(Vector2(WALL_LEFT, row_y), Vector2(WALL_RIGHT, row_y), tile_color, 1.0)

	# Twilight windows
	for wx in WINDOW_XS:
		_draw_twilight_window(wx, 185.0, 220.0, 132.0)

	# Diegetic chalkboard near spawn for wall-chalk control hints
	var board := Rect2(20.0, 210.0, 260.0, 130.0)
	draw_rect(Rect2(board.position - Vector2(6, 6), board.size + Vector2(12, 12)), Color(0.30, 0.21, 0.13, 1.0))
	draw_rect(board, Color(0.09, 0.18, 0.14, 1.0))

	# Cafeteria service counter & back kitchen prep counter
	_draw_service_counter(560.0, 880.0)
	_draw_service_counter(2320.0, 2820.0)

	# "HYOSAN HIGH CANTEEN" header signboard
	draw_rect(Rect2(590.0, 168.0, 260.0, 34.0), Color(0.10, 0.14, 0.22, 0.95))
	draw_rect(Rect2(590.0, 168.0, 260.0, 34.0), Color(0.45, 0.60, 0.80, 0.8), false, 2.0)

	# "EXIT ->" illuminated sign above $Goal (x = 5460)
	draw_rect(Rect2(5408.0, 348.0, 104.0, 32.0), Color(0.07, 0.24, 0.12, 0.95))
	draw_rect(Rect2(5408.0, 348.0, 104.0, 32.0), Color(0.32, 0.92, 0.45, 0.95), false, 2.0)

	# Overhead ceiling fixtures + light cones
	for lx in LIGHT_XS:
		draw_rect(Rect2(lx - 42.0, CEILING_Y + 8.0, 84.0, 8.0), Color(0.28, 0.30, 0.36, 1.0))
		draw_rect(Rect2(lx - 34.0, CEILING_Y + 14.0, 68.0, 5.0), Color(0.88, 0.93, 0.98, 0.9))
		var cone_color := Color(0.68, 0.82, 0.95, 0.08)
		var cone := PackedVector2Array([
			Vector2(lx - 32.0, CEILING_Y + 19.0),
			Vector2(lx + 32.0, CEILING_Y + 19.0),
			Vector2(lx + 110.0, FLOOR_Y),
			Vector2(lx - 110.0, FLOOR_Y),
		])
		draw_colored_polygon(cone, cone_color)


func _draw_twilight_window(wx: float, wy: float, w: float, h: float) -> void:
	draw_rect(Rect2(wx - 5.0, wy - 5.0, w + 10.0, h + 10.0), Color(0.22, 0.25, 0.31, 1.0))
	draw_rect(Rect2(wx, wy, w, h * 0.55), Color(0.11, 0.13, 0.28, 1.0))
	draw_rect(Rect2(wx, wy + h * 0.55, w, h * 0.45), Color(0.28, 0.19, 0.32, 1.0))
	# Distant rooftop / mountain silhouette
	draw_rect(Rect2(wx + 12.0, wy + h * 0.62, 48.0, h * 0.38), Color(0.08, 0.08, 0.14, 0.85))
	draw_rect(Rect2(wx + 90.0, wy + h * 0.52, 62.0, h * 0.48), Color(0.07, 0.07, 0.13, 0.85))
	# Mullions
	for i in [1, 2]:
		var mx := wx + (w / 3.0) * float(i)
		draw_line(Vector2(mx, wy), Vector2(mx, wy + h), Color(0.20, 0.23, 0.28, 1.0), 3.0)
	draw_line(Vector2(wx, wy + h * 0.5), Vector2(wx + w, wy + h * 0.5), Color(0.20, 0.23, 0.28, 1.0), 3.0)


func _draw_service_counter(x_start: float, x_end: float) -> void:
	var width := x_end - x_start
	# Counter base
	draw_rect(Rect2(x_start, 434.0, width, FLOOR_Y - 434.0), Color(0.26, 0.29, 0.34, 1.0))
	draw_rect(Rect2(x_start, 426.0, width, 10.0), Color(0.55, 0.60, 0.66, 1.0))
	# Sneeze guard posts & glass
	draw_rect(Rect2(x_start + 8.0, 392.0, width - 16.0, 34.0), Color(0.55, 0.78, 0.88, 0.16))
	draw_line(Vector2(x_start + 8.0, 392.0), Vector2(x_end - 8.0, 392.0), Color(0.65, 0.72, 0.78, 0.7), 2.0)
	var px := x_start + 12.0
	while px <= x_end - 12.0:
		draw_line(Vector2(px, 392.0), Vector2(px, 426.0), Color(0.52, 0.57, 0.64, 0.8), 2.0)
		px += 74.0


func _build_labels() -> void:
	_add_label(Vector2(590.0, 173.0), Vector2(260.0, 24.0), "HYOSAN HIGH CANTEEN", 15, Color(0.88, 0.94, 1.0, 0.95), HORIZONTAL_ALIGNMENT_CENTER)
	_add_label(Vector2(5408.0, 353.0), Vector2(104.0, 24.0), "EXIT ->", 15, Color(0.45, 1.0, 0.58, 1.0), HORIZONTAL_ALIGNMENT_CENTER)

	var hints := [
		"A/D Move",
		"Space Jump",
		"J/Z Attack",
		"Shift Dodge",
		"L Parry",
		"H Hint",
	]
	for i in hints.size():
		var col := i % 2
		var row := i / 2
		var pos := Vector2(34.0 + col * 122.0, 224.0 + row * 34.0)
		_add_label(pos, Vector2(118.0, 26.0), hints[i], 13, Color(0.86, 0.92, 0.84, 0.88))


func _add_label(pos: Vector2, sz: Vector2, text: String, font_size: int, color: Color, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> void:
	var lbl := Label.new()
	lbl.position = pos
	lbl.size = sz
	lbl.text = text
	lbl.horizontal_alignment = align
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", color)
	add_child(lbl)
