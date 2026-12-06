extends Control

signal close_requested

@export var show_save_button: bool = true:
	set(value):
		show_save_button = value
		if is_node_ready():
			_apply_button_visibility()

@export var show_main_menu_button: bool = true:
	set(value):
		show_main_menu_button = value
		if is_node_ready():
			_apply_button_visibility()

@onready var _title_label: Label = %TitleLabel
@onready var _music_slider: HSlider = %MusicSlider
@onready var _sfx_slider: HSlider = %SfxSlider
@onready var _difficulty_button: Button = %DifficultyButton
@onready var _save_button: Button = %SaveButton
@onready var _restart_button: Button = %RestartButton
@onready var _back_button: Button = %BackButton
@onready var _menu_button: Button = %MenuButton
@onready var _save_slot_menu: Control = %SaveSlotMenu


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

	_music_slider.value_changed.connect(_on_music_slider_changed)
	_music_slider.drag_ended.connect(_on_slider_drag_ended.bind(false))

	_sfx_slider.value_changed.connect(_on_sfx_slider_changed)
	_sfx_slider.drag_ended.connect(_on_slider_drag_ended.bind(true))

	_difficulty_button.pressed.connect(_on_difficulty_button_pressed)
	_save_button.pressed.connect(_on_save_button_pressed)
	_restart_button.pressed.connect(_on_restart_button_pressed)
	_back_button.pressed.connect(close)
	_menu_button.pressed.connect(_on_menu_button_pressed)
	_save_slot_menu.add_to_group(&"pause_submodal")
	_save_slot_menu.close_requested.connect(_on_save_slot_menu_closed)
	visibility_changed.connect(_on_visibility_changed)

	_apply_button_visibility()
	_sync_values()


func open() -> void:
	var was_visible := visible
	_save_slot_menu.visible = false
	visible = true
	if was_visible:
		_apply_button_visibility()
		_sync_values()
	_back_button.grab_focus()


func close() -> void:
	_save_slot_menu.visible = false
	_save_settings()
	visible = false
	close_requested.emit()


func _on_visibility_changed() -> void:
	if visible:
		_save_slot_menu.visible = false
		_apply_button_visibility()
		_sync_values()


func _apply_button_visibility() -> void:
	_save_button.visible = show_save_button
	_menu_button.visible = show_main_menu_button
	_restart_button.visible = show_main_menu_button
	_title_label.text = "Paused" if show_main_menu_button else "Options"
	_back_button.text = "Resume" if show_main_menu_button else "Back"


func _sync_values() -> void:
	_music_slider.set_value_no_signal(GameManager.get_bus_volume("Music"))
	_sfx_slider.set_value_no_signal(GameManager.get_bus_volume("SFX"))
	var diff := String(SaveManager.get_difficulty())
	_difficulty_button.text = "Hard" if diff == "hard" else "Casual"


func _on_music_slider_changed(value: float) -> void:
	GameManager.set_bus_volume("Music", value)


func _on_sfx_slider_changed(value: float) -> void:
	GameManager.set_bus_volume("SFX", value)


func _on_slider_drag_ended(_value_changed: bool, is_sfx: bool = false) -> void:
	_save_settings()
	if is_sfx:
		SFXManager.play("ui_click")


func _on_difficulty_button_pressed() -> void:
	var current := String(SaveManager.get_difficulty())
	var next := "hard" if current != "hard" else "casual"
	SaveManager.set_difficulty(next)
	_difficulty_button.text = "Hard" if next == "hard" else "Casual"
	_save_settings()


func _on_save_button_pressed() -> void:
	_save_slot_menu.call(&"open")


func _on_save_slot_menu_closed() -> void:
	_save_slot_menu.visible = false
	_save_button.grab_focus()


func _on_menu_button_pressed() -> void:
	_save_settings()
	visible = false
	GameManager.change_scene("main_menu")


func _on_restart_button_pressed() -> void:
	_save_settings()
	visible = false
	GameManager.set_paused(false)
	GameManager.forget(GameManager.current_scene_id)
	GameManager.reload_current_scene()


func _save_settings() -> void:
	SaveManager.save_settings()
