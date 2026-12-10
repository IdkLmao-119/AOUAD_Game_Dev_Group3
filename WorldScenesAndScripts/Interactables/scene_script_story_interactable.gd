extends Area2D

const PATROL_ENEMY_SCENE := preload("res://WorldScenesAndScripts/Enemies/PatrolEnemy.tscn")

@export var interact_id: String = ""
@export var prompt_label: String = "Inspect"
@export var flag_to_set: String = ""
@export var required_flags: PackedStringArray = PackedStringArray()
@export var missing_req_toast: String = "You're missing something first."
@export var toast_message: String = ""
@export var cutscene_id: String = ""
@export var quest_event: String = ""
@export var xp_reward: int = 0
@export var heal_amount: int = 0
@export var spawn_wave_zombies: int = 0
@export var spawn_wave_hambie: bool = false
@export var trigger_lure: bool = false
@export var one_shot: bool = true
@export var icon_style: String = "item"

var _player_in_range: Node2D = null
var _used: bool = false


func _ready() -> void:
	if one_shot and not flag_to_set.is_empty() and SaveManager.has_unlock_flag(flag_to_set):
		queue_free()
		return
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	queue_redraw()


func _process(_delta: float) -> void:
	if _player_in_range != null and not is_instance_valid(_player_in_range):
		_player_in_range = null
	if _player_in_range != null and InputManager.is_interact_just_pressed():
		interact(_player_in_range)
	queue_redraw()


func interact(player: Node2D = null) -> bool:
	if _used and one_shot:
		return false
	for req in required_flags:
		if not SaveManager.has_unlock_flag(req):
			SFXManager.play("keypad_error")
			_show_toast(missing_req_toast)
			return false

	_used = true
	if not flag_to_set.is_empty():
		SaveManager.add_unlock_flag(flag_to_set)
	if not quest_event.is_empty():
		var qm := get_node_or_null("/root/QuestManager")
		if qm != null and qm.has_method("report_event"):
			qm.call("report_event", quest_event)
	if xp_reward > 0:
		SaveManager.add_xp(xp_reward)
		GameManager.spawn_floating_text(get_parent(), global_position + Vector2(0.0, -18.0), "+%d XP" % xp_reward, Color(1.0, 0.88, 0.4), 15)

	var target_player := player if player != null else (get_tree().get_first_node_in_group("player") as Node2D)
	if heal_amount > 0 and target_player != null and "hp" in target_player and "max_hp" in target_player:
		target_player.hp = mini(target_player.max_hp, target_player.hp + heal_amount)
		if target_player.has_method("_emit_stats"):
			target_player.call("_emit_stats")

	if trigger_lure:
		GameManager.set_sound_lure(global_position, 8.0)
		SFXManager.play("lure")
		GameManager.spawn_burst(get_parent(), global_position, Color(0.35, 0.88, 1.0), 12, 56.0)
	elif heal_amount > 0 or xp_reward > 0:
		SFXManager.play("pickup")
	else:
		SFXManager.play("ui_click")

	_spawn_wave()
	if not toast_message.is_empty():
		_show_toast(toast_message)

	if not cutscene_id.is_empty() and DisplayServer.get_name() != "headless":
		var stm := get_node_or_null("/root/StoryManager")
		if stm != null and stm.has_method("has_cutscene") and bool(stm.call("has_cutscene", cutscene_id)):
			if not bool(stm.call("has_seen", cutscene_id)) and not bool(stm.call("is_playing")):
				stm.call("play", cutscene_id)

	if one_shot:
		queue_free()
	return true


func _spawn_wave() -> void:
	var parent := get_parent()
	if parent == null:
		return
	for i in spawn_wave_zombies:
		var z := PATROL_ENEMY_SCENE.instantiate()
		z.enemy_id = "enemy_zombie"
		z.global_position = global_position + Vector2(-130.0 - float(i) * 50.0, 0.0)
		parent.add_child(z)
	if spawn_wave_hambie:
		var h := PATROL_ENEMY_SCENE.instantiate()
		h.enemy_id = "enemy_hambie"
		h.global_position = global_position + Vector2(-170.0, 0.0)
		parent.add_child(h)


func _show_toast(msg: String) -> void:
	if msg.is_empty():
		return
	var hud := get_tree().get_first_node_in_group("game_hud")
	if hud != null and hud.has_method("show_toast"):
		hud.call("show_toast", msg)


func _draw() -> void:
	var t: float = Time.get_ticks_msec() * 0.004
	var bob: float = sin(t) * 2.5
	var active := _player_in_range != null
	var col := _icon_color()
	draw_circle(Vector2(0.0, bob), 17.0, Color(col.r, col.g, col.b, 0.24 if active else 0.14))

	match icon_style:
		"student":
			draw_rect(Rect2(-8.0, -4.0 + bob, 16.0, 18.0), Color(0.24, 0.48, 0.78))
			draw_circle(Vector2(0.0, -10.0 + bob), 6.0, Color(0.95, 0.80, 0.68))
			draw_rect(Rect2(-6.0, -16.0 + bob, 12.0, 4.0), Color(0.14, 0.13, 0.16))
		"medkit":
			draw_rect(Rect2(-11.0, -8.0 + bob, 22.0, 16.0), Color(0.92, 0.94, 0.96))
			draw_rect(Rect2(-2.5, -5.0 + bob, 5.0, 10.0), Color(0.86, 0.16, 0.20))
			draw_rect(Rect2(-5.0, -2.5 + bob, 10.0, 5.0), Color(0.86, 0.16, 0.20))
		"speaker":
			draw_rect(Rect2(-11.0, -12.0 + bob, 22.0, 24.0), Color(0.20, 0.24, 0.30))
			draw_rect(Rect2(-11.0, -12.0 + bob, 22.0, 24.0), col, false, 1.8)
			draw_circle(Vector2(0.0, 2.0 + bob), 6.0, Color(0.12, 0.14, 0.18))
			draw_circle(Vector2(0.0, 2.0 + bob), 2.5, col)
		"power":
			draw_rect(Rect2(-9.0, -12.0 + bob, 18.0, 24.0), Color(0.26, 0.28, 0.34))
			draw_colored_polygon(PackedVector2Array([Vector2(2.0, -8.0 + bob), Vector2(-5.0, 1.0 + bob), Vector2(0.0, 1.0 + bob), Vector2(-2.0, 9.0 + bob), Vector2(5.0, -1.0 + bob), Vector2(0.0, -1.0 + bob)]), col)
		"key":
			draw_circle(Vector2(-5.0, bob), 5.5, col)
			draw_circle(Vector2(-5.0, bob), 2.2, Color(0.12, 0.12, 0.16))
			draw_rect(Rect2(0.0, -1.5 + bob, 12.0, 3.0), col)
			draw_rect(Rect2(7.0, 1.5 + bob, 3.0, 4.0), col)
		"barricade":
			draw_rect(Rect2(-14.0, -12.0 + bob, 28.0, 24.0), Color(0.46, 0.30, 0.16))
			draw_line(Vector2(-14.0, -4.0 + bob), Vector2(14.0, -4.0 + bob), Color(0.24, 0.15, 0.08), 2.5)
			draw_line(Vector2(-14.0, 5.0 + bob), Vector2(14.0, 5.0 + bob), Color(0.24, 0.15, 0.08), 2.5)
		"phone":
			draw_rect(Rect2(-7.0, -11.0 + bob, 14.0, 22.0), Color(0.14, 0.16, 0.22))
			draw_rect(Rect2(-5.0, -8.0 + bob, 10.0, 15.0), col)
		"tape":
			draw_rect(Rect2(-10.0, -7.0 + bob, 20.0, 14.0), Color(0.20, 0.22, 0.28))
			draw_rect(Rect2(-10.0, -7.0 + bob, 20.0, 14.0), col, false, 1.5)
			draw_circle(Vector2(-4.0, 1.0 + bob), 2.5, col)
			draw_circle(Vector2(4.0, 1.0 + bob), 2.5, col)
		_:
			draw_rect(Rect2(-9.0, -11.0 + bob, 18.0, 22.0), Color(0.88, 0.86, 0.78))
			draw_line(Vector2(-6.0, -5.0 + bob), Vector2(6.0, -5.0 + bob), col, 2.0)
			draw_line(Vector2(-6.0, 0.0 + bob), Vector2(6.0, 0.0 + bob), col, 2.0)
			draw_line(Vector2(-6.0, 5.0 + bob), Vector2(4.0, 5.0 + bob), col, 2.0)

	if active:
		var badge_w := maxf(112.0, float(prompt_label.length()) * 7.5 + 34.0)
		draw_rect(Rect2(-badge_w * 0.5, -42.0, badge_w, 18.0), Color(0.06, 0.08, 0.12, 0.92))
		draw_rect(Rect2(-badge_w * 0.5, -42.0, badge_w, 18.0), col, false, 1.5)
		draw_string(ThemeDB.fallback_font, Vector2(-badge_w * 0.5, -29.0), "[E] " + prompt_label, HORIZONTAL_ALIGNMENT_CENTER, int(badge_w), 11, Color(0.98, 0.98, 1.0))


func _icon_color() -> Color:
	match icon_style:
		"student":
			return Color(0.40, 0.86, 1.0)
		"medkit":
			return Color(0.32, 0.92, 0.58)
		"speaker", "phone":
			return Color(0.36, 0.88, 1.0)
		"power", "tape", "key":
			return Color(1.0, 0.84, 0.30)
		"barricade":
			return Color(0.96, 0.62, 0.28)
		_:
			return Color(0.94, 0.88, 0.62)


func _on_body_entered(body: Node) -> void:
	if body.is_in_group("player") and body is Node2D:
		_player_in_range = body as Node2D


func _on_body_exited(body: Node) -> void:
	if body == _player_in_range:
		_player_in_range = null
