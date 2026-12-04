extends Control

signal close_requested

@export var allow_saving: bool = false:
	set(value):
		allow_saving = value
		if is_node_ready():
			_update_action_buttons()

@onready var _slot_list: VBoxContainer = %SlotList
@onready var _back_button: Button = %BackButton
@onready var _make_save_button: Button = %MakeSaveButton
@onready var _load_save_button: Button = %LoadSaveButton
@onready var _delete_save_button: Button = %DeleteSaveButton
@onready var _name_prompt_overlay: ColorRect = %NamePromptOverlay
@onready var _player_name_input: LineEdit = %PlayerNameInput
@onready var _cancel_name_button: Button = %CancelNameButton
@onready var _confirm_name_button: Button = %ConfirmNameButton

var _slot_buttons: Array[Button] = []
var _selected_slot: int = -1


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

	for child in _slot_list.get_children():
		if child is Button:
			var btn := child as Button
			var slot_idx := _slot_buttons.size() + 1
			btn.pressed.connect(_select_slot.bind(slot_idx))
			_slot_buttons.append(btn)

	_back_button.pressed.connect(close)
	_make_save_button.pressed.connect(_on_make_save_button_pressed)
	_load_save_button.pressed.connect(_on_load_save_button_pressed)
	_delete_save_button.pressed.connect(_on_delete_save_button_pressed)
	_cancel_name_button.pressed.connect(_close_name_prompt)
	_confirm_name_button.pressed.connect(_confirm_new_game)
	_player_name_input.text_submitted.connect(_on_name_submitted)
	_player_name_input.max_length = 20
	_player_name_input.placeholder_text = "Player"
	_name_prompt_overlay.visible = false
	visibility_changed.connect(_on_visibility_changed)

	refresh_slot_labels()
	_update_action_buttons()

	if visible and not _slot_buttons.is_empty():
		_slot_buttons[0].grab_focus()


func open() -> void:
	_name_prompt_overlay.visible = false
	var was_visible := visible
	visible = true
	if was_visible:
		refresh_slot_labels()
		_update_action_buttons()
	if not _slot_buttons.is_empty():
		_slot_buttons[0].grab_focus()


func close() -> void:
	_name_prompt_overlay.visible = false
	if not get_signal_connection_list(&"close_requested").is_empty():
		visible = false
		close_requested.emit()
	else:
		GameManager.change_scene("main_menu")


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed(&"ui_cancel") and not event.is_echo():
		get_viewport().set_input_as_handled()
		if _name_prompt_overlay.visible:
			_close_name_prompt()
		else:
			close()


func _on_visibility_changed() -> void:
	if visible:
		_name_prompt_overlay.visible = false
		refresh_slot_labels()
		_update_action_buttons()


func refresh_slot_labels() -> void:
	for i in range(_slot_buttons.size()):
		var slot := i + 1
		var info: Dictionary = SaveManager.get_slot_info(slot)
		if info.get("exists", false):
			var player_name := String(info.get("player_name", "Player"))
			var scene_name := String(info.get("saved_scene", "act_1"))
			var difficulty := String(info.get("difficulty", "casual")).capitalize()
			var powerups := int(info.get("powerup_count", 0))
			_slot_buttons[i].text = "Slot %d: %s — %s (%s, %d Power-Ups)" % [
				slot,
				player_name,
				scene_name,
				difficulty,
				powerups,
			]
		else:
			_slot_buttons[i].text = "Slot %d: Empty" % slot


func _select_slot(slot: int) -> void:
	_selected_slot = slot
	_update_action_buttons()


func _update_action_buttons() -> void:
	var has_selection := _selected_slot >= 1 and _selected_slot <= _slot_buttons.size()
	var slot_exists := false
	if has_selection:
		var info: Dictionary = SaveManager.get_slot_info(_selected_slot)
		slot_exists = bool(info.get("exists", false))

	_make_save_button.text = "Save" if allow_saving else "New Game"
	_make_save_button.disabled = not has_selection
	_load_save_button.disabled = not (has_selection and slot_exists)
	_delete_save_button.disabled = not (has_selection and slot_exists)


func _on_make_save_button_pressed() -> void:
	if _selected_slot < 1:
		return
	if allow_saving:
		SaveManager.save_slot(_selected_slot)
		refresh_slot_labels()
		_update_action_buttons()
	else:
		_open_name_prompt()


func _on_load_save_button_pressed() -> void:
	if _selected_slot < 1:
		return
	if SaveManager.load_slot(_selected_slot):
		GameManager.change_scene(SaveManager.get_saved_scene())


func _on_delete_save_button_pressed() -> void:
	if _selected_slot < 1:
		return
	SaveManager.delete_save(_selected_slot)
	refresh_slot_labels()
	_update_action_buttons()


func _open_name_prompt() -> void:
	_player_name_input.text = ""
	_name_prompt_overlay.visible = true
	_player_name_input.grab_focus()


func _close_name_prompt() -> void:
	_name_prompt_overlay.visible = false
	_make_save_button.grab_focus()


func _on_name_submitted(_text: String) -> void:
	_confirm_new_game()


func _confirm_new_game() -> void:
	if _selected_slot < 1:
		return
	var name_text := _player_name_input.text.strip_edges()
	_name_prompt_overlay.visible = false
	SaveManager.new_game(name_text)
	SaveManager.save_slot(_selected_slot)
	GameManager.change_scene(SaveManager.get_saved_scene())
