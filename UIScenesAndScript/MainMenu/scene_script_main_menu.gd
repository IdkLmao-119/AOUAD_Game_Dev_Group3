extends Control

@onready var _menu_content: Control = %MenuContent
@onready var _continue_button: Button = %ContinueButton
@onready var _start_button: Button = %StartButton
@onready var _quick_play_button: Button = %QuickPlayButton
@onready var _act1_button: Button = %Act1Button
@onready var _act2_button: Button = %Act2Button
@onready var _ch3_button: Button = %Ch3Button
@onready var _ch4_button: Button = %Ch4Button
@onready var _ch5_button: Button = %Ch5Button
@onready var _ch6_button: Button = %Ch6Button
@onready var _ch7_button: Button = %Ch7Button
@onready var _ch8_button: Button = %Ch8Button
@onready var _act3_button: Button = %Act3Button
@onready var _controls_button: Button = %ControlsButton
@onready var _options_button: Button = %OptionsButton
@onready var _exit_button: Button = %ExitButton
@onready var _controls_overlay: ColorRect = %ControlsOverlay
@onready var _close_controls_button: Button = %CloseControlsButton
@onready var _options_menu: Control = %OptionsMenu

var _recent_slot: int = 0


func _ready() -> void:
	_continue_button.pressed.connect(_on_continue_pressed)
	_start_button.pressed.connect(_on_start_button_pressed)
	_quick_play_button.pressed.connect(_on_quick_play_button_pressed)
	_act1_button.pressed.connect(_start_stage.bind("act_1"))
	_act2_button.pressed.connect(_start_stage.bind("ch_2"))
	_ch3_button.pressed.connect(_start_stage.bind("ch_3"))
	_ch4_button.pressed.connect(_start_stage.bind("ch_4"))
	_ch5_button.pressed.connect(_start_stage.bind("ch_5"))
	_ch6_button.pressed.connect(_start_stage.bind("ch_6"))
	_ch7_button.pressed.connect(_start_stage.bind("ch_7"))
	_ch8_button.pressed.connect(_start_stage.bind("ch_8"))
	_act3_button.pressed.connect(_start_stage.bind("act_3"))
	_controls_button.pressed.connect(_on_controls_pressed)
	_close_controls_button.pressed.connect(_close_controls)
	_options_button.pressed.connect(_on_options_button_pressed)
	_exit_button.pressed.connect(_on_exit_button_pressed)
	_options_menu.close_requested.connect(_on_options_closed)

	_menu_content.visible = true
	_controls_overlay.visible = false
	_options_menu.visible = false
	_refresh_continue_button()
	(_continue_button if _continue_button.visible else _start_button).grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if not (event.is_action_pressed(&"ui_cancel") and not event.is_echo()):
		return
	if _controls_overlay.visible:
		get_viewport().set_input_as_handled()
		_close_controls()
	elif _options_menu.visible:
		get_viewport().set_input_as_handled()
		_options_menu.call(&"close")


func _refresh_continue_button() -> void:
	_recent_slot = SaveManager.get_most_recent_slot()
	_continue_button.visible = _recent_slot > 0
	if _recent_slot > 0:
		var info := SaveManager.get_slot_info(_recent_slot)
		var pname := String(info.get("player_name", "Runner"))
		var sname := String(info.get("scene_name", info.get("scene_id", "Act 1")))
		_continue_button.text = "Continue — %s (%s)" % [pname, sname]


func _on_continue_pressed() -> void:
	if _recent_slot > 0 and SaveManager.load_slot(_recent_slot):
		GameManager.change_scene(SaveManager.get_saved_scene())


func _on_start_button_pressed() -> void:
	GameManager.change_scene("save_slots")


func _on_quick_play_button_pressed() -> void:
	_start_stage("act_1")


func _start_stage(scene_id: String) -> void:
	SaveManager.new_game()
	SaveManager.apply_chapter_select_loadout(scene_id)
	GameManager.change_scene(scene_id)


func _on_controls_pressed() -> void:
	_controls_overlay.visible = true
	_close_controls_button.grab_focus()


func _close_controls() -> void:
	_controls_overlay.visible = false
	_controls_button.grab_focus()


func _on_options_button_pressed() -> void:
	_menu_content.visible = false
	_options_menu.call(&"open")


func _on_options_closed() -> void:
	_options_menu.visible = false
	_menu_content.visible = true
	_start_button.grab_focus()


func _on_exit_button_pressed() -> void:
	get_tree().quit()
