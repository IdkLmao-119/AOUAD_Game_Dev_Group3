extends Node2D

const BOSS_BAR_TITLE := "YOON GWI-NAM — Strongest Hambie"

@export var rescue_timer: float = 40.0
var siren_ready: bool = false
var won: bool = false

var _initial_rescue_timer: float = 40.0
var _boss_enraged: bool = false
var _player_near_siren: bool = false
var _elapsed: float = 0.0

@onready var hud = $CanvasLayer/GameHUD
@onready var backdrop = get_node_or_null("RooftopBackdrop")
@onready var siren: Area2D = $EmergencySiren
@onready var siren_visual: ColorRect = $EmergencySiren/Visual
@onready var boss = get_node_or_null("BossGwinam")
@onready var victory_panel: Control = get_node_or_null("CanvasLayer/VictoryPanel")
@onready var victory_stats_label: Label = get_node_or_null("CanvasLayer/VictoryPanel/Margin/VBox/StatsLabel")
@onready var menu_button: Button = get_node_or_null("CanvasLayer/VictoryPanel/Margin/VBox/MenuButton")


func _ready() -> void:
	_initial_rescue_timer = maxf(1.0, rescue_timer)
	var state: Dictionary = GameManager.recall("act_3", {})
	if state.has("player_pos") and has_node("Player"):
		$Player.global_position = state["player_pos"]
		$Player.last_safe_position = state["player_pos"]

	if has_node("Player") and hud:
		$Player.stats_changed.connect(hud.update_player_stats)
		if $Player.has_signal("hud_state_changed") and hud.has_method("update_hud_state"):
			$Player.hud_state_changed.connect(hud.update_hud_state)
		if $Player.has_signal("hint_requested"):
			$Player.hint_requested.connect(_on_hint_requested)

	if siren:
		siren.body_entered.connect(_on_siren_body_entered)
		siren.body_exited.connect(_on_siren_body_exited)
	if siren_visual:
		siren_visual.pivot_offset = siren_visual.size * 0.5
	if is_instance_valid(boss) and boss.has_signal("died"):
		boss.died.connect(_on_boss_died)
	if menu_button:
		menu_button.pressed.connect(_return_to_main_menu)

	_sync_boss_state()
	_update_hud()


func _process(delta: float) -> void:
	_elapsed += delta
	if won:
		if Input.is_action_just_pressed("jump"):
			_return_to_main_menu()
		return

	_sync_boss_state()

	if not siren_ready:
		rescue_timer = maxf(0.0, rescue_timer - delta)
		if rescue_timer <= 0.0 or not _is_boss_alive():
			_enable_siren()
		_update_hud()
	else:
		_pulse_siren()
		if _player_near_siren and InputManager.is_interact_just_pressed():
			activate_emergency_siren()

	if backdrop:
		backdrop.rescue_progress = 1.0 if siren_ready else (1.0 - clampf(rescue_timer / _initial_rescue_timer, 0.0, 1.0))


func _is_boss_alive() -> bool:
	return is_instance_valid(boss) and not boss.is_queued_for_deletion() and boss.hp > 0


func _sync_boss_state() -> void:
	if not _is_boss_alive():
		if hud and hud.has_method("hide_boss_bar"):
			hud.hide_boss_bar()
		return

	if hud and hud.has_method("set_boss_bar"):
		hud.set_boss_bar(BOSS_BAR_TITLE, boss.hp, boss.max_hp)

	if not _boss_enraged and boss.hp <= int(boss.max_hp * 0.5):
		_boss_enraged = true
		boss.chase_speed *= 1.2
		if boss.has_node("Visual"):
			boss.base_color = Color(1.0, 0.08, 0.18, 1.0)
			boss.get_node("Visual").color = boss.base_color
		SFXManager.play("alarm")
		if has_node("Player") and $Player.has_method("shake_camera"):
			$Player.shake_camera(7.0, 0.35)
		if hud:
			hud.show_toast("Gwi-nam is ENRAGED! Break crates for weapons!")


func _on_boss_died(_enemy_id: String) -> void:
	if hud and hud.has_method("hide_boss_bar"):
		hud.hide_boss_bar()
	_enable_siren()


func _pulse_siren() -> void:
	if not siren_visual:
		return
	var pulse := 0.5 + 0.5 * sin(_elapsed * 8.0)
	siren_visual.color = Color(0.85, 0.15, 0.15, 1.0).lerp(Color(1.0, 0.48, 0.25, 1.0), pulse)
	siren_visual.scale = Vector2.ONE * (1.0 + 0.08 * pulse)


func _enable_siren() -> void:
	if siren_ready:
		return
	siren_ready = true
	if backdrop:
		backdrop.rescue_progress = 1.0
	if siren_visual:
		siren_visual.color = Color(1.0, 0.2, 0.2, 1.0)
	if hud:
		hud.show_toast("SIREN READY! Touch or press Interact at the Emergency Siren!")
		hud.set_objective_text("Activate Emergency Siren!")


func activate_emergency_siren() -> bool:
	if not siren_ready or won:
		return false
	won = true
	SFXManager.play("alarm")
	SFXManager.play("goal")

	if backdrop:
		backdrop.rescue_progress = 1.0
	if hud and hud.has_method("hide_boss_bar"):
		hud.hide_boss_bar()

	_spawn_zombie_swarm()
	SaveManager.add_unlock_flag("cleared_act_3")
	SaveManager.save_game()
	_show_victory_panel()

	if hud:
		hud.set_objective_text("SCHOOL ESCAPED!")
		hud.show_toast("SCHOOL ESCAPED! Helicopter inbound!")
	return true


func _spawn_zombie_swarm() -> void:
	var target: Vector2 = boss.global_position if is_instance_valid(boss) else Vector2(700.0, 560.0)
	for i in 6:
		var from_left := i % 2 == 0
		var start_x := 30.0 + float(i) * 28.0 if from_left else 1370.0 - float(i) * 28.0
		var silhouette := ColorRect.new()
		silhouette.size = Vector2(22, 42)
		silhouette.color = Color(0.14, 0.20, 0.15, 0.95)
		silhouette.position = Vector2(start_x, 548.0)
		silhouette.z_index = 5
		var eye := ColorRect.new()
		eye.size = Vector2(5, 4)
		eye.color = Color(0.95, 0.22, 0.22, 1.0)
		eye.position = Vector2(14.0 if from_left else 3.0, 8.0)
		silhouette.add_child(eye)
		add_child(silhouette)

		var dest_x: float = target.x + randf_range(-42.0, 42.0)
		var move_tw := silhouette.create_tween()
		move_tw.tween_property(silhouette, "position:x", dest_x, 1.1 + float(i) * 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		var bob_tw := silhouette.create_tween()
		bob_tw.set_loops(4)
		bob_tw.tween_property(silhouette, "position:y", 542.0, 0.13)
		bob_tw.tween_property(silhouette, "position:y", 548.0, 0.13)


func _show_victory_panel() -> void:
	if victory_stats_label:
		var class_name_str := String(SaveManager.get_class_config().get("display_name", "Survivor"))
		var hp_val: int = $Player.hp if has_node("Player") else 0
		var max_hp_val: int = $Player.max_hp if has_node("Player") else 100
		var boss_status := "Held Off" if _is_boss_alive() else "Defeated"
		var survived := maxf(0.0, _initial_rescue_timer - rescue_timer)
		victory_stats_label.text = "%s  •  Lv.%d %s\nHP Remaining: %d/%d  •  Gwi-nam: %s\nRooftop Survival Time: %.1fs" % [
			SaveManager.get_player_name(),
			SaveManager.get_level(),
			class_name_str,
			hp_val,
			max_hp_val,
			boss_status,
			survived,
		]
	if victory_panel:
		victory_panel.visible = true
	if menu_button:
		menu_button.grab_focus()


func _return_to_main_menu() -> void:
	if get_tree().current_scene != null:
		GameManager.change_scene("main_menu")


func _on_siren_body_entered(body: Node2D) -> void:
	if body.is_in_group("player") or body.name == "Player":
		_player_near_siren = true
		activate_emergency_siren()


func _on_siren_body_exited(body: Node2D) -> void:
	if body.is_in_group("player") or body.name == "Player":
		_player_near_siren = false


func _on_hint_requested() -> void:
	if not hud:
		return
	if SaveManager.use_hint():
		var msg := "Survive %.0fs or defeat Gwi-nam, then touch the Emergency Siren!" % rescue_timer
		if siren_ready:
			msg = "Siren is READY! Touch it or press Interact (E/F) at the right end of the roof!"
		hud.show_toast(msg)
	else:
		hud.show_toast("No Mentor hints remaining (0/5)!")


func _update_hud() -> void:
	if not hud or siren_ready:
		return
	hud.set_objective_text("Survive Rooftop: %.1fs | Defeat Gwi-nam" % rescue_timer)


func get_scene_state() -> Dictionary:
	var player_pos: Vector2 = $Player.get_safe_return_position() if has_node("Player") else Vector2.ZERO
	return {
		"player_pos": player_pos,
		"rescue_timer": rescue_timer,
		"siren_ready": siren_ready,
		"won": won,
		"boss_alive": _is_boss_alive(),
	}
