extends Node

enum InputContext { NONE, MENU, GAMEPLAY }

signal context_changed(new_context: InputContext)
signal pause_pressed(player_id: int)

const KEYBOARD_PLAYER_ID := 1

@export var debug_log := false

var context: InputContext = InputContext.NONE


func _ready() -> void:
	_register_default_actions()


func set_context(new_context: InputContext) -> void:
	if context == new_context:
		return
	context = new_context
	if debug_log:
		print("[InputManager] context -> ", context)
	context_changed.emit(context)


func is_gameplay_enabled() -> bool:
	return context == InputContext.GAMEPLAY and (get_tree() == null or not get_tree().paused)


func get_move_axis() -> float:
	if not is_gameplay_enabled():
		return 0.0
	return Input.get_axis("move_left", "move_right")


func is_jump_pressed() -> bool:
	return is_gameplay_enabled() and Input.is_action_pressed("jump")


func is_jump_just_pressed() -> bool:
	return is_gameplay_enabled() and Input.is_action_just_pressed("jump")


func is_jump_just_released() -> bool:
	return is_gameplay_enabled() and Input.is_action_just_released("jump")


func is_attack_just_pressed() -> bool:
	return is_gameplay_enabled() and Input.is_action_just_pressed("attack")


func is_dodge_just_pressed() -> bool:
	return is_gameplay_enabled() and Input.is_action_just_pressed("dodge")


func is_interact_just_pressed() -> bool:
	return is_gameplay_enabled() and Input.is_action_just_pressed("interact")


func is_hint_just_pressed() -> bool:
	return is_gameplay_enabled() and Input.is_action_just_pressed("mentor_hint")


func is_parry_just_pressed() -> bool:
	return is_gameplay_enabled() and Input.is_action_just_pressed("parry")


func is_quest_log_just_pressed() -> bool:
	return is_gameplay_enabled() and Input.is_action_just_pressed("quest_log")


func is_use_medkit_just_pressed() -> bool:
	return is_gameplay_enabled() and Input.is_action_just_pressed("use_medkit")


func is_throw_lure_just_pressed() -> bool:
	return is_gameplay_enabled() and Input.is_action_just_pressed("throw_lure")


func is_heavy_attack_just_pressed() -> bool:
	return is_gameplay_enabled() and Input.is_action_just_pressed("heavy_attack")


func _unhandled_input(event: InputEvent) -> void:
	if context != InputContext.GAMEPLAY:
		return
	if event.is_action_pressed("tl_pause"):
		pause_pressed.emit(KEYBOARD_PLAYER_ID)


func _register_default_actions() -> void:
	var actions := {
		"move_left": [KEY_A, KEY_LEFT],
		"move_right": [KEY_D, KEY_RIGHT],
		"jump": [KEY_SPACE, KEY_W, KEY_UP],
		"tl_pause": [KEY_ESCAPE],
		"attack": [KEY_J, KEY_Z, KEY_ENTER],
		"dodge": [KEY_SHIFT, KEY_K, KEY_C],
		"interact": [KEY_E, KEY_F],
		"mentor_hint": [KEY_H],
		"parry": [KEY_L, KEY_X],
		"quest_log": [KEY_Q, KEY_TAB],
		"use_medkit": [KEY_1],
		"throw_lure": [KEY_2],
		"heavy_attack": [KEY_U, KEY_V],
		"area_map": [KEY_M],
	}
	for action_name in actions:
		if InputMap.has_action(action_name):
			continue
		InputMap.add_action(action_name)
		for keycode in actions[action_name]:
			var ev := InputEventKey.new()
			ev.keycode = keycode
			InputMap.action_add_event(action_name, ev)
		if action_name == "tl_pause":
			var joy_ev := InputEventJoypadButton.new()
			joy_ev.button_index = JOY_BUTTON_START
			InputMap.action_add_event(action_name, joy_ev)
		elif action_name == "attack":
			var joy_ev := InputEventJoypadButton.new()
			joy_ev.button_index = JOY_BUTTON_X
			InputMap.action_add_event(action_name, joy_ev)
		elif action_name == "dodge":
			var joy_ev := InputEventJoypadButton.new()
			joy_ev.button_index = JOY_BUTTON_B
			InputMap.action_add_event(action_name, joy_ev)
		elif action_name == "interact":
			var joy_ev := InputEventJoypadButton.new()
			joy_ev.button_index = JOY_BUTTON_Y
			InputMap.action_add_event(action_name, joy_ev)
		elif action_name == "mentor_hint":
			var joy_ev := InputEventJoypadButton.new()
			joy_ev.button_index = JOY_BUTTON_BACK
			InputMap.action_add_event(action_name, joy_ev)
		elif action_name == "parry":
			var joy_ev := InputEventJoypadButton.new()
			joy_ev.button_index = JOY_BUTTON_LEFT_SHOULDER
			InputMap.action_add_event(action_name, joy_ev)
		elif action_name == "heavy_attack":
			var joy_ev := InputEventJoypadButton.new()
			joy_ev.button_index = JOY_BUTTON_RIGHT_SHOULDER
			InputMap.action_add_event(action_name, joy_ev)
		elif action_name == "use_medkit":
			var joy_ev := InputEventJoypadButton.new()
			joy_ev.button_index = JOY_BUTTON_DPAD_UP
			InputMap.action_add_event(action_name, joy_ev)
		elif action_name == "throw_lure":
			var joy_ev := InputEventJoypadButton.new()
			joy_ev.button_index = JOY_BUTTON_DPAD_DOWN
			InputMap.action_add_event(action_name, joy_ev)
		elif action_name == "quest_log":
			var joy_ev := InputEventJoypadButton.new()
			joy_ev.button_index = JOY_BUTTON_LEFT_STICK
			InputMap.action_add_event(action_name, joy_ev)
		elif action_name == "area_map":
			var joy_ev := InputEventJoypadButton.new()
			joy_ev.button_index = JOY_BUTTON_RIGHT_STICK
			InputMap.action_add_event(action_name, joy_ev)
