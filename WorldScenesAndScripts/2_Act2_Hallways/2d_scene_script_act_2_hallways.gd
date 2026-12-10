extends Node2D

const BULLY_BAR_TITLE := "YOON GWI-NAM — School Bully"

var bully_defeated: bool = false
var won: bool = false

@onready var hud = $CanvasLayer/GameHUD
@onready var bully = get_node_or_null("GwinamBully")
@onready var exit_area: Area2D = $StairwellExit


func _ready() -> void:
	var state: Dictionary = GameManager.recall("act_2_hallways", {})
	if state.has("player_pos") and has_node("Player"):
		$Player.global_position = state["player_pos"]
		$Player.last_safe_position = state["player_pos"]

	if has_node("Player") and hud:
		$Player.stats_changed.connect(hud.update_player_stats)
		if $Player.has_signal("hud_state_changed") and hud.has_method("update_hud_state"):
			$Player.hud_state_changed.connect(hud.update_hud_state)
		if $Player.has_signal("hint_requested"):
			$Player.hint_requested.connect(_on_hint_requested)

	if is_instance_valid(bully) and bully.has_signal("died"):
		bully.died.connect(_on_bully_died)
	if exit_area:
		exit_area.body_entered.connect(_on_exit_body_entered)

	_update_objective()


func _process(_delta: float) -> void:
	if not bully_defeated and is_instance_valid(bully) and not bully.is_queued_for_deletion() and bully.hp > 0:
		if has_node("Player") and $Player.global_position.x >= 2950.0 and hud and hud.has_method("set_boss_bar"):
			hud.set_boss_bar(BULLY_BAR_TITLE, bully.hp, bully.max_hp)
	elif not bully_defeated and (not is_instance_valid(bully) or bully.is_queued_for_deletion() or bully.hp <= 0):
		_on_bully_died("enemy_gwinam_bully")


func _on_bully_died(_enemy_id: String) -> void:
	if bully_defeated:
		return
	bully_defeated = true
	if hud and hud.has_method("hide_boss_bar"):
		hud.hide_boss_bar()
	if hud:
		hud.show_toast("Yoon Gwi-nam retreated! East Stairwell to the 2nd Floor Labs is open!")
	_update_objective()


func _update_objective() -> void:
	if not hud:
		return
	if bully_defeated:
		hud.set_objective_text("Reach the 2F Labs Stairwell ->")
	else:
		hud.set_objective_text("Ch.2-3: Search 3 Classrooms & Defeat Yoon Gwi-nam")


func try_exit_stage() -> bool:
	if won:
		return false
	if not bully_defeated:
		if hud:
			hud.show_toast("Yoon Gwi-nam blocks the stairwell! Defeat him to reach the 2nd floor.")
		return false
	won = true
	SFXManager.play("goal")
	SaveManager.add_unlock_flag("cleared_act_2_hallways")
	SaveManager.save_game()
	if hud:
		hud.show_toast("Reached the 2nd Floor Science Wing!")
	if get_tree().current_scene != null:
		GameManager.change_scene("act_2_labs")
	return true


func _on_exit_body_entered(body: Node) -> void:
	if body.is_in_group("player"):
		try_exit_stage()


func _on_hint_requested() -> void:
	if not hud:
		return
	if SaveManager.use_hint():
		hud.show_toast("Lee Byeong-chan's Note: Check Rooms 2-5, 2-4 & Faculty Room [E] for supplies, charger, and key before fighting Gwi-nam!")
	else:
		hud.show_toast("No hints remaining!")


func get_scene_state() -> Dictionary:
	return {"player_pos": $Player.get_safe_return_position()}
