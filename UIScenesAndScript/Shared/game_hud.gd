class_name GameHUD
extends Control

const HP_COLOR_EMERALD := Color(0.18, 0.80, 0.48, 1.0)
const HP_COLOR_AMBER := Color(0.95, 0.72, 0.20, 1.0)
const HP_COLOR_CRIMSON := Color(0.92, 0.22, 0.24, 1.0)
const STAMINA_COLOR_CYAN := Color(0.22, 0.78, 0.94, 1.0)
const XP_COLOR_GOLD := Color(0.96, 0.78, 0.28, 1.0)
const INFECTION_COLOR_PURPLE := Color(0.70, 0.28, 0.92, 1.0)
const BOSS_COLOR_CRIMSON := Color(0.86, 0.16, 0.22, 1.0)

@onready var _status_label: Label = %StatusLabel
@onready var _objective_label: Label = %ObjectiveLabel
@onready var _pause_button: Button = %PauseButton
@onready var _overlays: CanvasLayer = $Overlays
@onready var _options_menu: Control = %OptionsMenu
@onready var _hp_bar: ProgressBar = %HpBar
@onready var _hp_text: Label = %HpText
@onready var _stamina_bar: ProgressBar = %StaminaBar
@onready var _xp_bar: ProgressBar = %XpBar
@onready var _xp_text: Label = %XpText
@onready var _infection_bar: ProgressBar = %InfectionBar
@onready var _infection_text: Label = %InfectionText
@onready var _spd_label: Label = %SpdLabel
@onready var _def_label: Label = %DefLabel
@onready var _dmg_label: Label = %DmgLabel
@onready var _boss_bar_container: Control = %BossBarContainer
@onready var _boss_title_label: Label = %BossTitleLabel
@onready var _boss_hp_bar: ProgressBar = %BossHpBar
@onready var _adrenaline_vignette: Control = %AdrenalineVignette

var _hp_fill_style: StyleBoxFlat
var _toast_panel: PanelContainer = null
var _toast_label: Label = null
var _toast_tween: Tween = null
var _active_toast_text: String = ""
var _last_hp: int = 3
var _last_max_hp: int = 3
var _last_powerup_name: String = ""
var _last_level: int = 1
var _adrenaline_active: bool = false
var _adrenaline_pulse: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("game_hud")

	_pause_button.pressed.connect(toggle_menu.bind("options"))
	_options_menu.close_requested.connect(_on_options_closed)

	GameManager.paused_changed.connect(_on_paused_changed)
	SaveManager.unlock_flag_added.connect(_on_unlock_flag_added)
	SaveManager.progression_changed.connect(_on_progression_changed)
	SaveManager.hints_changed.connect(_on_hints_changed)
	SaveManager.slot_saved.connect(_on_slot_saved)

	_adrenaline_vignette.draw.connect(_draw_adrenaline_vignette)
	_init_bar_styles()
	_last_level = SaveManager.get_level()
	_build_toast_banner()
	_refresh_status_label()
	_update_xp_bar(SaveManager.get_xp_into_level())
	_sync_input_context()


func _process(delta: float) -> void:
	if not _adrenaline_active:
		if _adrenaline_vignette.visible:
			_adrenaline_vignette.modulate.a = move_toward(_adrenaline_vignette.modulate.a, 0.0, delta * 3.0)
			if _adrenaline_vignette.modulate.a <= 0.01:
				_adrenaline_vignette.visible = false
		return
	_adrenaline_pulse += delta * 5.0
	_adrenaline_vignette.visible = true
	_adrenaline_vignette.modulate.a = 0.55 + 0.35 * sin(_adrenaline_pulse)


func update_player_stats(hp: int, max_hp: int, powerup_name: String) -> void:
	_last_hp = hp
	_last_max_hp = max_hp
	_last_powerup_name = powerup_name
	_refresh_status_label()
	_update_hp_bar(hp, max_hp)
	_update_xp_bar(SaveManager.get_xp_into_level())


func update_hud_state(state: Dictionary) -> void:
	var hp: int = int(state.get("hp", _last_hp))
	var max_hp: int = maxi(1, int(state.get("max_hp", _last_max_hp)))
	_last_hp = hp
	_last_max_hp = max_hp
	_update_hp_bar(hp, max_hp)

	var max_stam: float = maxf(1.0, float(state.get("max_stamina", SaveManager.get_max_stamina())))
	var stam: float = clampf(float(state.get("stamina", max_stam)), 0.0, max_stam)
	_stamina_bar.max_value = max_stam
	_stamina_bar.value = stam

	var xp_val: int = int(state.get("xp_into_level", state.get("xp", SaveManager.get_xp_into_level())))
	if xp_val > 100:
		xp_val = xp_val % 100
	_update_xp_bar(xp_val)

	var infection: int = clampi(int(state.get("infection", 0)), 0, 100)
	_infection_bar.visible = infection > 0
	_infection_bar.value = infection
	_infection_text.text = "INF %d%%" % infection

	_spd_label.visible = _has_active_buff(state, ["speed_buff", "speed_buff_timer", "spd"])
	_def_label.visible = _has_active_buff(state, ["defense_buff", "defense_buff_timer", "def"])
	_dmg_label.visible = _has_active_buff(state, ["damage_buff", "attack_buff_timer", "damage_buff_timer", "dmg"])

	var was_adrenaline := _adrenaline_active
	_adrenaline_active = bool(state.get("adrenaline", false))
	if _adrenaline_active and not was_adrenaline:
		_adrenaline_pulse = 0.0
		_adrenaline_vignette.visible = true
		_adrenaline_vignette.queue_redraw()


func set_boss_bar(title: String, hp: int, max_hp: int) -> void:
	var safe_max: int = maxi(1, max_hp)
	_boss_title_label.text = "%s (%d/%d)" % [title, clampi(hp, 0, safe_max), safe_max]
	_boss_hp_bar.max_value = safe_max
	_boss_hp_bar.value = clampi(hp, 0, safe_max)
	_boss_bar_container.visible = true


func hide_boss_bar() -> void:
	_boss_bar_container.visible = false


func set_objective_text(text: String) -> void:
	_objective_label.text = text
	_objective_label.visible = not text.is_empty()


func _refresh_status_label() -> void:
	var p_name := _last_powerup_name if not _last_powerup_name.is_empty() else "None"
	var level := SaveManager.get_level()
	var class_short := String(SaveManager.get_class_config().get("short_name", "Brawler"))
	var hints_left := SaveManager.get_hints_left()
	_status_label.text = "Lv.%d %s  •  HP: %d/%d  •  Hints: %d/5  •  %s" % [
		level,
		class_short,
		_last_hp,
		_last_max_hp,
		hints_left,
		p_name,
	]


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


func _init_bar_styles() -> void:
	_hp_fill_style = _make_fill_style(HP_COLOR_EMERALD)
	_hp_bar.add_theme_stylebox_override("fill", _hp_fill_style)
	_stamina_bar.add_theme_stylebox_override("fill", _make_fill_style(STAMINA_COLOR_CYAN))
	_xp_bar.add_theme_stylebox_override("fill", _make_fill_style(XP_COLOR_GOLD))
	_infection_bar.add_theme_stylebox_override("fill", _make_fill_style(INFECTION_COLOR_PURPLE))
	_boss_hp_bar.add_theme_stylebox_override("fill", _make_fill_style(BOSS_COLOR_CRIMSON))


func _make_fill_style(color: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(4)
	return sb


func _update_hp_bar(hp: int, max_hp: int) -> void:
	var safe_max: int = maxi(1, max_hp)
	var clamped_hp: int = clampi(hp, 0, safe_max)
	_hp_bar.max_value = safe_max
	_hp_bar.value = clamped_hp
	_hp_text.text = "HP %d/%d" % [clamped_hp, safe_max]
	var ratio: float = float(clamped_hp) / float(safe_max)
	if ratio > 0.60:
		_hp_fill_style.bg_color = HP_COLOR_EMERALD
	elif ratio > 0.30:
		_hp_fill_style.bg_color = HP_COLOR_AMBER
	else:
		_hp_fill_style.bg_color = HP_COLOR_CRIMSON


func _update_xp_bar(xp_val: int) -> void:
	var clamped := clampi(xp_val, 0, 100)
	_xp_bar.value = clamped
	_xp_text.text = "XP %d%%" % clamped


func _has_active_buff(state: Dictionary, keys: Array[String]) -> bool:
	for k in keys:
		if state.has(k):
			var v: Variant = state[k]
			if v is bool:
				return v
			return float(v) > 0.0
	return false


func _draw_adrenaline_vignette() -> void:
	var sz := _adrenaline_vignette.size
	if sz.x <= 0.0 or sz.y <= 0.0:
		return
	var edge := 34.0
	var bands := 4
	for i in bands:
		var t := float(bands - i) / float(bands)
		var inset := (edge / float(bands)) * float(i)
		var thickness := edge / float(bands)
		var col := Color(0.85, 0.08, 0.12, 0.16 * t)
		_adrenaline_vignette.draw_rect(Rect2(0.0, inset, sz.x, thickness), col)
		_adrenaline_vignette.draw_rect(Rect2(0.0, sz.y - inset - thickness, sz.x, thickness), col)
		_adrenaline_vignette.draw_rect(Rect2(inset, 0.0, thickness, sz.y), col)
		_adrenaline_vignette.draw_rect(Rect2(sz.x - inset - thickness, 0.0, thickness, sz.y), col)


func _on_paused_changed(paused: bool) -> void:
	if paused:
		_options_menu.call(&"open")
	elif _options_menu.visible:
		_options_menu.call(&"close")
	_sync_input_context()


func _on_options_closed() -> void:
	GameManager.set_paused(false)


func _on_unlock_flag_added(flag: String) -> void:
	if flag.begins_with("seen_"):
		return
	var display := flag.replace("_", " ").capitalize()
	show_toast("Unlocked: %s!" % display)


func _on_progression_changed(level: int, _xp: int, _class_id: String) -> void:
	if level > _last_level:
		show_toast("Level Up! Lv.%d" % level)
	_last_level = level
	_refresh_status_label()
	_update_xp_bar(SaveManager.get_xp_into_level())


func _on_hints_changed(_hints_left: int) -> void:
	_refresh_status_label()


func _on_slot_saved(slot: int) -> void:
	show_toast("Saved Slot %d" % slot)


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
	_toast_panel.offset_top = 92.0
	_toast_panel.offset_bottom = 134.0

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
