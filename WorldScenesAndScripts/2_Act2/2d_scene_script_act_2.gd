extends Node2D

const PATROL_ENEMY_SCENE := preload("res://WorldScenesAndScripts/Enemies/PatrolEnemy.tscn")
const CLUE_FLAGS := [
	["seen_clue_1", "4"],
	["seen_byeongchan_tape", "2"],
	["seen_clue_3", "9"],
]
const FALLBACK_CLUES := {
	"LoreClue1": ["seen_clue_1", "Clue 1: First digit of the rooftop keypad is 4."],
	"LoreByeongchanTape": ["seen_byeongchan_tape", "Lee Byeong-chan's Tape: Second digit is 2. Distract them with sound."],
	"LoreClue3": ["seen_clue_3", "Clue 3: Emergency Bell 9! Full Rooftop Code: 4-2-9"],
}

var unlocked: bool = false


func _ready() -> void:
	var state: Dictionary = GameManager.recall("act_2", {})
	if state.has("player_pos"):
		$Player.global_position = state["player_pos"]
		$Player.last_safe_position = state["player_pos"]

	$Player.stats_changed.connect($CanvasLayer/GameHUD.update_player_stats)
	if $Player.has_signal("hud_state_changed") and $CanvasLayer/GameHUD.has_method("update_hud_state"):
		$Player.hud_state_changed.connect($CanvasLayer/GameHUD.update_hud_state)
	$Player.hint_requested.connect(_on_hint_requested)
	$RooftopDoor.body_entered.connect(_on_rooftop_door_entered)
	$ParkSunHwa.body_entered.connect(_on_park_sun_hwa_entered)
	SaveManager.unlock_flag_added.connect(_on_unlock_flag_added)

	_setup_keypad()
	_setup_fallback_clues()
	_refresh_clue_ui()


func _input(event: InputEvent) -> void:
	if $CanvasLayer/KeypadPanel.visible and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		_close_keypad()
		get_viewport().set_input_as_handled()


func get_scene_state() -> Dictionary:
	return {"player_pos": $Player.get_safe_return_position()}


func _setup_keypad() -> void:
	var vbox := $CanvasLayer/KeypadPanel/VBox
	vbox.get_node("SubmitButton").pressed.connect(_on_keypad_submit_pressed)
	vbox.get_node("CodeInput").text_submitted.connect(func(txt: String) -> void: submit_keypad_code(txt))
	for btn in vbox.get_node("KeypadGrid").get_children():
		if not (btn is Button):
			continue
		var label: String = btn.text
		if label == "CLR":
			btn.pressed.connect(_on_keypad_clear_pressed)
		elif label == "Close":
			btn.pressed.connect(_close_keypad)
		else:
			btn.pressed.connect(_on_keypad_digit_pressed.bind(label))


func _setup_fallback_clues() -> void:
	for node_name in FALLBACK_CLUES:
		var clue := get_node_or_null(node_name)
		if clue == null or "seen_flag" in clue:
			continue
		var info: Array = FALLBACK_CLUES[node_name]
		clue.body_entered.connect(func(body: Node) -> void:
			if body.is_in_group("player") and not SaveManager.has_unlock_flag(info[0]):
				SaveManager.add_unlock_flag(info[0])
				$CanvasLayer/GameHUD.show_toast(info[1])
		)


func _discovered_digits() -> Array[String]:
	var digits: Array[String] = []
	for entry in CLUE_FLAGS:
		digits.append(entry[1] if SaveManager.has_unlock_flag(entry[0]) else "?")
	return digits


func _refresh_clue_ui() -> void:
	var digits := _discovered_digits()
	var code_str := "".join(digits)
	var hint_str := " - ".join(digits)
	$CanvasLayer/GameHUD.set_objective_text("Reach the Rooftop Door (Code: %s)" % code_str)
	$CanvasLayer/KeypadPanel/VBox/ClueHintLabel.text = "Clues: %s" % hint_str


func _on_unlock_flag_added(_flag: String) -> void:
	_refresh_clue_ui()


func _on_hint_requested() -> void:
	if SaveManager.use_hint():
		$CanvasLayer/GameHUD.show_toast("Lee Byeong-chan's Recording: The rooftop keypad code is 429.")
	else:
		$CanvasLayer/GameHUD.show_toast("No hints remaining!")


func _on_park_sun_hwa_entered(body: Node) -> void:
	if unlocked or not body.is_in_group("player"):
		return
	var first_meet := SaveManager.add_unlock_flag("met_park_sunhwa")
	if first_meet and DisplayServer.get_name() != "headless":
		var stm := get_node_or_null("/root/StoryManager")
		if stm != null and stm.has_method("has_cutscene") and bool(stm.call("has_cutscene", "ch8_combination")):
			if not bool(stm.call("has_seen", "ch8_combination")) and not bool(stm.call("is_playing")):
				stm.call("play", "ch8_combination")
	var digits := _discovered_digits()
	var hint_str := "-".join(digits)
	if "?" in digits:
		$CanvasLayer/GameHUD.show_toast("Ms. Park Sun-hwa: Code clues [%s]. Check rooms/bell, then head to the Rooftop Door!" % hint_str)
	else:
		$CanvasLayer/GameHUD.show_toast("Ms. Park Sun-hwa: You found [%s]! Unlock the Rooftop Door ahead!" % hint_str)


func _on_rooftop_door_entered(body: Node) -> void:
	if unlocked or not body.is_in_group("player"):
		return
	_open_keypad()


func _open_keypad() -> void:
	_refresh_clue_ui()
	$CanvasLayer/KeypadPanel.visible = true
	InputManager.set_context(InputManager.InputContext.MENU)
	$CanvasLayer/KeypadPanel/VBox/CodeInput.grab_focus()


func _close_keypad() -> void:
	$CanvasLayer/KeypadPanel.visible = false
	InputManager.set_context(InputManager.InputContext.GAMEPLAY)


func _on_keypad_digit_pressed(digit: String) -> void:
	SFXManager.play("keypad_beep")
	var code_input: LineEdit = $CanvasLayer/KeypadPanel/VBox/CodeInput
	if code_input.text.length() < 3:
		code_input.text += digit
		code_input.caret_column = code_input.text.length()


func _on_keypad_clear_pressed() -> void:
	SFXManager.play("keypad_beep")
	$CanvasLayer/KeypadPanel/VBox/CodeInput.text = ""


func _on_keypad_submit_pressed() -> void:
	submit_keypad_code($CanvasLayer/KeypadPanel/VBox/CodeInput.text)


func submit_keypad_code(code: String) -> bool:
	if code.strip_edges() == "429":
		unlocked = true
		$CanvasLayer/KeypadPanel.visible = false
		InputManager.set_context(InputManager.InputContext.GAMEPLAY)
		SFXManager.play("goal")
		SaveManager.add_unlock_flag("cleared_act_2")
		SaveManager.save_game()
		$CanvasLayer/GameHUD.show_toast("Rooftop unlocked! Gwi-nam just smashed through the stairwell door behind you!")
		if get_tree().current_scene != null:
			GameManager.change_scene("act_3")
		return true

	SFXManager.play("keypad_error")
	SFXManager.play("alarm")
	if $Player.has_method("shake_camera"):
		$Player.shake_camera(6.0, 0.25)
	$CanvasLayer/KeypadPanel/VBox/CodeInput.text = ""
	$CanvasLayer/GameHUD.show_toast("WRONG CODE! Security alarm attracted zombies!")
	for offset in [Vector2(-180, -10), Vector2(-240, -10)]:
		var zombie := PATROL_ENEMY_SCENE.instantiate()
		zombie.enemy_id = "enemy_zombie"
		zombie.global_position = $Player.global_position + offset
		add_child(zombie)
	return false
