extends Node

enum InputContext { NONE, MENU, GAMEPLAY }

signal context_changed(new_context: InputContext)
signal device_changed(player_id: int, device: StringName)
signal interact_pressed(player_id: int)
signal cancel_pressed(player_id: int)
signal pause_pressed(player_id: int)

const KEYBOARD_PLAYER_ID := 1
const DEVICE_KEYBOARD := &"keyboard"
const DEVICE_GAMEPAD := &"gamepad"

@export var debug_log := false

var context: InputContext = InputContext.NONE
var _last_device: Dictionary = { KEYBOARD_PLAYER_ID: DEVICE_KEYBOARD }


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


func get_last_device(player_id: int = KEYBOARD_PLAYER_ID) -> StringName:
	return _last_device.get(player_id, DEVICE_KEYBOARD)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		_set_device(KEYBOARD_PLAYER_ID, DEVICE_KEYBOARD)
	elif event is InputEventJoypadButton and event.pressed:
		_set_device(KEYBOARD_PLAYER_ID, DEVICE_GAMEPAD)

	if context != InputContext.GAMEPLAY:
		return
	if event.is_action_pressed("tl_interact"):
		interact_pressed.emit(KEYBOARD_PLAYER_ID)
	elif event.is_action_pressed("tl_cancel"):
		cancel_pressed.emit(KEYBOARD_PLAYER_ID)
	elif event.is_action_pressed("tl_pause"):
		pause_pressed.emit(KEYBOARD_PLAYER_ID)


func _set_device(player_id: int, device: StringName) -> void:
	if _last_device.get(player_id) == device:
		return
	_last_device[player_id] = device
	device_changed.emit(player_id, device)


func _register_default_actions() -> void:
	var actions := {
		"move_left": [KEY_A, KEY_LEFT],
		"move_right": [KEY_D, KEY_RIGHT],
		"jump": [KEY_SPACE, KEY_W, KEY_UP],
		"tl_interact": [KEY_E],
		"tl_cancel": [KEY_BACKSPACE, KEY_X],
		"tl_pause": [KEY_ESCAPE],
	}
	for action_name in actions:
		if not InputMap.has_action(action_name):
			InputMap.add_action(action_name)
		for keycode in actions[action_name]:
			var ev := InputEventKey.new()
			ev.keycode = keycode
			if not InputMap.action_has_event(action_name, ev):
				InputMap.action_add_event(action_name, ev)
