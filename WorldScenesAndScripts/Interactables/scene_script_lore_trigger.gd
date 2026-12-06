extends Area2D

signal lore_triggered(lore_id: String, title: String, text: String)

@export var lore_id: String = ""
@export var title: String = "Log"
@export var text: String = ""
@export var one_shot: bool = true
@export var seen_flag: String = ""
@export var message: String = ""

var triggered: bool = false


func _ready() -> void:
	var flag := _resolve_flag()
	if not flag.is_empty() and SaveManager.has_unlock_flag(flag):
		queue_free()
		return
	if has_node("Visual"):
		$Visual.color.a = 0.0
	body_entered.connect(_on_body_entered)


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	var t: float = Time.get_ticks_msec() * 0.004
	var bob: float = sin(t) * 3.0
	var glow_a: float = 0.18 + 0.08 * sin(t * 1.5)
	draw_circle(Vector2(0.0, bob), 16.0, Color(1.0, 0.85, 0.32, glow_a))
	# Cassette / clipboard silhouette
	var base := Rect2(-10.0, -7.0 + bob, 20.0, 14.0)
	draw_rect(base, Color(0.22, 0.24, 0.30))
	draw_rect(base, Color(0.95, 0.82, 0.35), false, 1.5)
	draw_rect(Rect2(-7.0, -4.0 + bob, 14.0, 5.0), Color(0.95, 0.86, 0.50))
	draw_circle(Vector2(-4.5, 3.0 + bob), 2.0, Color(0.12, 0.12, 0.15))
	draw_circle(Vector2(4.5, 3.0 + bob), 2.0, Color(0.12, 0.12, 0.15))


func _resolve_flag() -> String:
	return seen_flag if not seen_flag.is_empty() else lore_id


func _on_body_entered(body: Node) -> void:
	if triggered and one_shot:
		return
	if not body.is_in_group("player"):
		return
	triggered = true
	var flag := _resolve_flag()
	var msg := message if not message.is_empty() else text
	if not flag.is_empty():
		SaveManager.add_unlock_flag(flag)
	var hud := get_tree().get_first_node_in_group("game_hud")
	if hud != null and hud.has_method("show_toast") and not msg.is_empty():
		hud.show_toast(msg)
	SFXManager.play("ui_click")
	lore_triggered.emit(flag, title, msg)
	if one_shot:
		queue_free()
