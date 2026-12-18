extends Area2D

@export var checkpoint_id: String = "cp_1"
@export var checkpoint_label: String = "Safe Room"

var activated: bool = false
var player_in_range: bool = false
var _healed_once: bool = false
var _player_ref: Node = null


func _ready() -> void:
	add_to_group("checkpoints")
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	var saved_cp: Variant = GameManager.recall("checkpoint_" + GameManager.current_scene_id, null)
	if saved_cp is Vector2 and (saved_cp as Vector2).distance_to(global_position) < 24.0:
		activated = true
	elif SaveManager.has_unlock_flag("cp_" + checkpoint_id):
		activated = true
	queue_redraw()


func _process(_delta: float) -> void:
	if player_in_range and InputManager.is_interact_just_pressed():
		activate_checkpoint(_player_ref)


func activate_checkpoint(player: Node = null) -> void:
	var target: Node = player if player != null else get_tree().get_first_node_in_group("player")
	activated = true
	GameManager.remember("checkpoint_" + GameManager.current_scene_id, global_position)
	SaveManager.set_checkpoint(GameManager.current_scene_id, global_position)
	SaveManager.add_unlock_flag("cp_" + checkpoint_id)
	if target != null and "hp" in target and "max_hp" in target:
		if not _healed_once:
			_healed_once = true
			var heal_amt := maxi(20, int(round(float(target.max_hp) * 0.4)))
			target.hp = mini(target.max_hp, int(target.hp) + heal_amt)
		if "stamina" in target and "max_stamina" in target:
			target.stamina = float(target.max_stamina)
		if target.has_method("_emit_stats"):
			target.call("_emit_stats")
	SaveManager.save_game()
	SFXManager.play("pickup")
	GameManager.spawn_burst(get_parent(), global_position, Color(0.28, 0.92, 0.56), 12, 52.0)
	var qm := get_node_or_null("/root/QuestManager")
	if qm != null and qm.has_method("report_event"):
		qm.call("report_event", "checkpoint_" + checkpoint_id)
	var hud := get_tree().get_first_node_in_group("game_hud")
	if hud != null and hud.has_method("show_toast"):
		hud.call("show_toast", "Checkpoint Set: %s (HP & Stamina restored)" % checkpoint_label)
	queue_redraw()


func _draw() -> void:
	# Safe-room table + emergency beacon lantern
	draw_rect(Rect2(-20.0, 2.0, 40.0, 14.0), Color(0.28, 0.22, 0.16))
	draw_rect(Rect2(-18.0, 4.0, 36.0, 10.0), Color(0.38, 0.30, 0.22))
	draw_rect(Rect2(-10.0, -18.0, 20.0, 20.0), Color(0.18, 0.22, 0.28))
	var glow := Color(0.26, 0.95, 0.55) if activated else Color(0.95, 0.72, 0.24)
	draw_circle(Vector2(0.0, -8.0), 6.0, glow)
	draw_rect(Rect2(-10.0, -18.0, 20.0, 20.0), glow, false, 2.0)
	if player_in_range:
		draw_rect(Rect2(-56.0, -40.0, 112.0, 16.0), Color(0.08, 0.1, 0.14, 0.88))
		draw_string(ThemeDB.fallback_font, Vector2(-54.0, -28.0), "[E] Safe Point", HORIZONTAL_ALIGNMENT_CENTER, 108, 11, Color(0.92, 1.0, 0.94))


func _on_body_entered(body: Node) -> void:
	if body.is_in_group("player"):
		player_in_range = true
		_player_ref = body
		queue_redraw()


func _on_body_exited(body: Node) -> void:
	if body.is_in_group("player"):
		player_in_range = false
		_player_ref = null
		queue_redraw()
