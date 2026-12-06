extends Area2D

@export var powerup_id: String = "powerup_double_jump"


func _ready() -> void:
	var data: PowerUpData = GameDB.get_powerup(powerup_id)
	if data != null and not data.is_consumable and SaveManager.has_powerup(powerup_id):
		queue_free()
		return
	if has_node("Visual"):
		$Visual.color.a = 0.0
	body_entered.connect(_on_body_entered)
	queue_redraw()


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	var t: float = Time.get_ticks_msec() * 0.005
	var bob: float = sin(t) * 2.5
	if SaveManager.get_class_id() == "scavenger":
		var pulse_r: float = 15.0 + sin(t * 2.0) * 2.5
		draw_arc(Vector2(0.0, bob), pulse_r, 0.0, TAU, 24, Color(1.0, 0.84, 0.25, 0.8), 2.0)

	match powerup_id:
		"powerup_first_aid":
			draw_rect(Rect2(-9.0, -7.0 + bob, 18.0, 14.0), Color(0.96, 0.97, 0.99))
			draw_rect(Rect2(-9.0, -7.0 + bob, 18.0, 14.0), Color(0.75, 0.78, 0.84), false, 1.2)
			draw_rect(Rect2(-2.0, -4.5 + bob, 4.0, 9.0), Color(0.92, 0.2, 0.24))
			draw_rect(Rect2(-4.5, -2.0 + bob, 9.0, 4.0), Color(0.92, 0.2, 0.24))
		"powerup_energy_drink":
			draw_rect(Rect2(-5.5, -8.5 + bob, 11.0, 17.0), Color(0.18, 0.78, 0.96))
			draw_rect(Rect2(-5.5, -8.5 + bob, 11.0, 3.0), Color(0.85, 0.9, 0.95))
			draw_polyline(PackedVector2Array([Vector2(1.0, -4.0 + bob), Vector2(-2.5, 0.5 + bob), Vector2(1.5, 0.5 + bob), Vector2(-1.5, 5.5 + bob)]), Color(1.0, 0.95, 0.35), 1.8)
		"powerup_painkillers":
			draw_circle(Vector2(-3.5, bob), 5.0, Color(0.96, 0.82, 0.22))
			draw_circle(Vector2(3.5, bob), 5.0, Color(0.96, 0.96, 0.96))
			draw_rect(Rect2(-3.5, -5.0 + bob, 3.5, 10.0), Color(0.96, 0.82, 0.22))
			draw_rect(Rect2(0.0, -5.0 + bob, 3.5, 10.0), Color(0.96, 0.96, 0.96))
		"powerup_hambie_serum":
			var glow: float = 0.22 + 0.1 * sin(t * 2.2)
			draw_circle(Vector2(0.0, bob), 13.0, Color(0.72, 0.2, 0.95, glow))
			draw_rect(Rect2(-4.0, -5.0 + bob, 8.0, 13.0), Color(0.68, 0.22, 0.94))
			draw_rect(Rect2(-4.0, -5.0 + bob, 8.0, 13.0), Color(0.9, 0.72, 1.0), false, 1.2)
			draw_rect(Rect2(-2.5, -9.0 + bob, 5.0, 4.0), Color(0.78, 0.82, 0.88))
		_:
			# powerup_double_jump: winged chevron boots
			draw_circle(Vector2(0.0, bob), 12.0, Color(0.25, 0.85, 1.0, 0.18))
			draw_polyline(PackedVector2Array([Vector2(-7.0, 3.0 + bob), Vector2(0.0, -4.0 + bob), Vector2(7.0, 3.0 + bob)]), Color(0.3, 0.92, 1.0), 2.5)
			draw_polyline(PackedVector2Array([Vector2(-6.0, 8.0 + bob), Vector2(0.0, 1.0 + bob), Vector2(6.0, 8.0 + bob)]), Color(1.0, 0.86, 0.28), 2.5)
			draw_line(Vector2(-9.0, -2.0 + bob), Vector2(-4.0, -5.0 + bob), Color(1.0, 0.96, 0.7), 1.8)
			draw_line(Vector2(9.0, -2.0 + bob), Vector2(4.0, -5.0 + bob), Color(1.0, 0.96, 0.7), 1.8)


func _on_body_entered(body: Node) -> void:
	if not body.is_in_group("player"):
		return
	var data: PowerUpData = GameDB.get_powerup(powerup_id)
	if data == null or not data.is_consumable:
		SaveManager.unlock_powerup(powerup_id)
		if powerup_id == "powerup_double_jump":
			SaveManager.add_unlock_flag("unlock_double_jump")
	if body.has_method("apply_powerup"):
		body.apply_powerup(powerup_id)
	elif powerup_id == "powerup_double_jump" and body.has_method("grant_double_jump"):
		body.grant_double_jump()

	SFXManager.play("heal" if powerup_id == "powerup_first_aid" else "pickup")
	var col: Color = data.tint_color if data != null else Color(0.3, 0.9, 1.0)
	var label: String = data.display_name if data != null else powerup_id
	var parent := get_parent()
	GameManager.spawn_burst(parent, global_position, col, 8)
	GameManager.spawn_floating_text(parent, global_position, label, col)
	var hud := get_tree().get_first_node_in_group("game_hud")
	if hud != null and hud.has_method("show_toast"):
		hud.show_toast("Picked up: %s!" % label)
	queue_free()
