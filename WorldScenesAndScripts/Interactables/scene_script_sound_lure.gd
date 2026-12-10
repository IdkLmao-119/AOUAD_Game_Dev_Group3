extends Area2D

@export var lure_duration: float = 4.5

var player_in_range: bool = false


func _ready() -> void:
	if has_node("Visual"):
		$Visual.color.a = 0.0
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	queue_redraw()


func _process(_delta: float) -> void:
	if player_in_range and InputManager.is_interact_just_pressed():
		activate_lure()
	queue_redraw()


func _draw() -> void:
	var rem := GameManager.get_active_lure_remaining()
	var lure_pos: Variant = GameManager.get_active_lure_position()
	var is_active := rem > 0.0 and lure_pos is Vector2 and (lure_pos as Vector2).distance_to(global_position) < 16.0
	if is_active:
		var phase: float = fmod(Time.get_ticks_msec() * 0.003, 1.0)
		for i in 3:
			var p: float = fmod(phase + float(i) / 3.0, 1.0)
			draw_arc(Vector2.ZERO, 16.0 + p * 34.0, 0.0, TAU, 28, Color(0.3, 0.9, 1.0, (1.0 - p) * 0.8), 2.0)

	# School PA Speaker box
	var box_col := Color(0.28, 0.34, 0.42)
	var trim_col := Color(0.35, 0.9, 1.0) if is_active else Color(0.65, 0.72, 0.80)
	draw_rect(Rect2(-12.0, -11.0, 24.0, 22.0), box_col)
	draw_rect(Rect2(-12.0, -11.0, 24.0, 22.0), trim_col, false, 2.0)
	draw_circle(Vector2(0.0, 0.0), 6.5, Color(0.14, 0.17, 0.22))
	draw_circle(Vector2(0.0, 0.0), 2.5, trim_col)

	if player_in_range:
		draw_rect(Rect2(-46.0, -34.0, 92.0, 16.0), Color(0.08, 0.1, 0.14, 0.85))
		draw_string(ThemeDB.fallback_font, Vector2(-44.0, -22.0), "[E] PA Speaker", HORIZONTAL_ALIGNMENT_CENTER, 88, 11, Color(0.95, 0.98, 1.0))


func activate_lure() -> void:
	var dur: float = lure_duration + (3.0 if SaveManager.has_skill("skill_noise_lure") else 0.0)
	GameManager.set_sound_lure(global_position, dur)
	SaveManager.add_unlock_flag("used_sound_lure")
	SFXManager.play("lure")
	GameManager.spawn_burst(get_parent(), global_position, Color(0.35, 0.88, 1.0), 10, 52.0)
	var hud := get_tree().get_first_node_in_group("game_hud")
	if hud != null and hud.has_method("show_toast"):
		hud.show_toast("PA Speaker Blaring! Zombies lured!")
	queue_redraw()


func _on_body_entered(body: Node) -> void:
	if body.is_in_group("player"):
		player_in_range = true


func _on_body_exited(body: Node) -> void:
	if body.is_in_group("player"):
		player_in_range = false
