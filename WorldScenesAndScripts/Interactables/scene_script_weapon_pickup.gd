extends Area2D

@export var weapon_id: String = "weapon_chair"


func _ready() -> void:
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
		var pulse_r: float = 17.0 + sin(t * 2.0) * 2.5
		draw_arc(Vector2(0.0, bob), pulse_r, 0.0, TAU, 24, Color(1.0, 0.82, 0.25, 0.75), 2.0)
	match weapon_id:
		"weapon_mop":
			draw_line(Vector2(-8.0, 8.0 + bob), Vector2(6.0, -8.0 + bob), Color(0.75, 0.55, 0.32), 2.5)
			draw_rect(Rect2(2.0, -11.0 + bob, 9.0, 6.0), Color(0.55, 0.85, 0.95))
			draw_rect(Rect2(2.0, -11.0 + bob, 9.0, 6.0), Color(0.25, 0.45, 0.55), false, 1.0)
		"weapon_knife":
			draw_line(Vector2(-8.0, 7.0 + bob), Vector2(-2.0, 1.0 + bob), Color(0.22, 0.16, 0.12), 3.0)
			var blade := PackedVector2Array([Vector2(-2.0, 1.0 + bob), Vector2(9.0, -9.0 + bob), Vector2(5.0, 0.0 + bob)])
			draw_colored_polygon(blade, Color(0.88, 0.92, 0.98))
		_:
			# weapon_chair (and fallback)
			var wood := Color(0.76, 0.54, 0.32)
			var leg := Color(0.45, 0.48, 0.54)
			draw_line(Vector2(-6.0, -10.0 + bob), Vector2(-6.0, 10.0 + bob), leg, 2.0)
			draw_line(Vector2(6.0, 0.0 + bob), Vector2(6.0, 10.0 + bob), leg, 2.0)
			draw_rect(Rect2(-7.0, -10.0 + bob, 5.0, 6.0), wood)
			draw_rect(Rect2(-7.0, 0.0 + bob, 14.0, 3.5), wood)


func _on_body_entered(body: Node) -> void:
	if not body.is_in_group("player"):
		return
	if body.has_method("equip_weapon") and body.equip_weapon(weapon_id):
		var w: WeaponData = GameDB.get_weapon(weapon_id)
		var col: Color = w.tint_color if w != null else Color(0.95, 0.75, 0.3)
		var wname: String = w.display_name if w != null else weapon_id
		SFXManager.play("pickup")
		var parent := get_parent()
		GameManager.spawn_burst(parent, global_position, col, 8)
		GameManager.spawn_floating_text(parent, global_position, wname, col)
		var hud := get_tree().get_first_node_in_group("game_hud")
		if hud != null and hud.has_method("show_toast"):
			hud.show_toast("Equipped: %s!" % wname)
		queue_free()
