class_name GameHUD
extends Control

@onready var _status_label: Label = %StatusLabel
@onready var _pause_button: Button = %PauseButton
@onready var _overlays: CanvasLayer = $Overlays
@onready var _options_menu: Control = %OptionsMenu

var _toast_panel: PanelContainer = null
var _toast_label: Label = null
var _toast_tween: Tween = null
var _active_toast_text: String = ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

	_pause_button.pressed.connect(toggle_menu.bind("options"))
	_options_menu.close_requested.connect(_on_options_closed)

	GameManager.paused_changed.connect(_on_paused_changed)
	SaveManager.unlock_flag_added.connect(_on_unlock_flag_added)

	_build_toast_banner()
	_sync_input_context()


func update_player_stats(hp: int, max_hp: int, powerup_name: String) -> void:
	var p_name := powerup_name if not powerup_name.is_empty() else "None"
	_status_label.text = "HP: %d/%d  •  Power-Up: %s" % [hp, max_hp, p_name]


func toggle_menu(menu_name: String) -> void:
	if menu_name != "options":
		return
	var should_open := not _options_menu.visible
	GameManager.set_paused(should_open)


func show_toast(message: String) -> void:
	_active_toast_text = message
	_toast_label.text = message
	_toast_panel.visible = true
	_toast_panel.modulate = Color(1, 1, 1, 1)

	if _toast_tween != null and _toast_tween.is_valid():
		_toast_tween.kill()

	_toast_tween = create_tween()
	_toast_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_toast_tween.tween_interval(2.5)
	_toast_tween.tween_property(_toast_panel, "modulate:a", 0.0, 0.5)
	_toast_tween.tween_callback(func() -> void:
		_toast_panel.visible = false
		_active_toast_text = ""
	)


func get_active_toast_text() -> String:
	return _active_toast_text


func _on_paused_changed(paused: bool) -> void:
	if paused:
		_options_menu.call(&"open")
	else:
		_options_menu.visible = false
	_sync_input_context()


func _on_options_closed() -> void:
	GameManager.set_paused(false)


func _on_unlock_flag_added(flag: String) -> void:
	if flag.begins_with("seen_"):
		return
	var display := flag.replace("_", " ").capitalize()
	show_toast("Unlocked: %s!" % display)


func _sync_input_context() -> void:
	if _options_menu.visible:
		InputManager.set_context(InputManager.InputContext.MENU)
	else:
		InputManager.set_context(InputManager.InputContext.GAMEPLAY)


func _build_toast_banner() -> void:
	_toast_panel = PanelContainer.new()
	_toast_panel.name = "ToastBanner"
	_toast_panel.visible = false
	_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_panel.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_toast_panel.offset_left = 240.0
	_toast_panel.offset_right = -240.0
	_toast_panel.offset_top = 16.0
	_toast_panel.offset_bottom = 58.0

	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.14, 0.12, 0.1, 0.92)
	style.border_color = Color(0.95, 0.82, 0.48, 1.0)
	style.set_border_width_all(2)
	style.set_corner_radius_all(8)
	style.content_margin_left = 16.0
	style.content_margin_right = 16.0
	style.content_margin_top = 8.0
	style.content_margin_bottom = 8.0
	_toast_panel.add_theme_stylebox_override("panel", style)

	_toast_label = Label.new()
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_toast_panel.add_child(_toast_label)

	_overlays.add_child(_toast_panel)
