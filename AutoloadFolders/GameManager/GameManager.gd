extends Node

const SCENES := {
	"main_menu": {
		"path": "res://UIScenesAndScript/MainMenu/MainMenu.tscn",
		"input": "menu",
		"pausable": false,
		"display_name": "Main Menu",
	},
	"save_slots": {
		"path": "res://UIScenesAndScript/SaveSlots/SaveSlots.tscn",
		"input": "menu",
		"pausable": false,
		"display_name": "Save Slots",
	},
	"act_1": {
		"path": "res://WorldScenesAndScripts/1_Act1/Act1.tscn",
		"input": "gameplay",
		"pausable": true,
		"display_name": "Act 1 - Outskirts",
	},
}

const INPUT_CONTEXTS := {"none": 0, "menu": 1, "gameplay": 2}
const FADE_TIME := 0.25
const MUSIC_CROSSFADE_TIME := 1.0
const LOADING_BAR_DELAY_MS := 250
const SILENT_DB := -60.0
const UI_THEME_PATH := "res://Assets/Themes/ui_theme.tres"

var current_scene_id: String = ""
var _scene_history: Array[String] = []
var _transition_context: Dictionary = {}
var _memory: Dictionary = {}
var _is_transitioning: bool = false
var _music_suppressed: bool = false

var _overlay_layer: CanvasLayer
var _fade_rect: ColorRect
var _title_label: Label
var _music_a: AudioStreamPlayer
var _music_b: AudioStreamPlayer
var _active_music: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_buses()
	_build_overlay()
	_setup_music_players()
	_connect_input_manager()
	_sync_initial_scene.call_deferred()


func change_scene(scene_id: String, context: Dictionary = {}) -> void:
	if _is_transitioning or not SCENES.has(scene_id):
		return
	_is_transitioning = true
	set_paused(false)
	_save_leaving_scene_state()
	if not current_scene_id.is_empty() and current_scene_id != scene_id:
		_scene_history.append(current_scene_id)
	_transition_context = context.duplicate()

	var tw := create_tween()
	tw.tween_property(_fade_rect, "modulate:a", 1.0, FADE_TIME)
	await tw.finished

	var cfg: Dictionary = SCENES[scene_id]
	var err := get_tree().change_scene_to_file(cfg["path"])
	if err == OK:
		current_scene_id = scene_id
		_apply_scene_input(cfg.get("input", "none"))
		var display := str(cfg.get("display_name", ""))
		if cfg.get("pausable", false) and not display.is_empty():
			flash_scene_title(display)

	var tw_in := create_tween()
	tw_in.tween_property(_fade_rect, "modulate:a", 0.0, FADE_TIME)
	await tw_in.finished
	_is_transitioning = false


func reload_current_scene(context: Dictionary = {}) -> void:
	if current_scene_id.is_empty():
		return
	change_scene(current_scene_id, context)


func go_back(fallback: String = "main_menu") -> void:
	var target := fallback
	if not _scene_history.is_empty():
		target = _scene_history.pop_back()
	change_scene(target)


func consume_context() -> Dictionary:
	var ctx := _transition_context.duplicate()
	_transition_context.clear()
	return ctx


func flash_scene_title(title: String) -> void:
	if _title_label == null:
		return
	_title_label.text = title
	_title_label.modulate.a = 0.0
	_title_label.visible = true
	var tw := create_tween()
	tw.tween_property(_title_label, "modulate:a", 1.0, 0.3)
	tw.tween_interval(1.5)
	tw.tween_property(_title_label, "modulate:a", 0.0, 0.4)
	tw.tween_callback(func() -> void: _title_label.visible = false)


func remember(key: String, value: Variant) -> void:
	_memory[key] = value


func recall(key: String, default_value: Variant = null) -> Variant:
	return _memory.get(key, default_value)


func get_scene_display_name(scene_id: String) -> String:
	if SCENES.has(scene_id):
		return str(SCENES[scene_id].get("display_name", scene_id))
	return scene_id


func _save_leaving_scene_state() -> void:
	var sm := get_node_or_null("/root/SaveManager")
	if sm == null:
		return
	if current_scene_id.is_empty() or current_scene_id in sm.NON_SAVABLE_SCENES:
		return
	sm.save_game()


func _sync_initial_scene() -> void:
	var cur := get_tree().current_scene
	if cur == null:
		return
	var path := cur.scene_file_path
	for sid in SCENES:
		if SCENES[sid]["path"] == path:
			current_scene_id = sid
			_apply_scene_input(SCENES[sid].get("input", "none"))
			return


func _apply_scene_input(input_name: String) -> void:
	var im := get_node_or_null("/root/InputManager")
	if im != null and im.has_method("set_context"):
		im.set_context(INPUT_CONTEXTS.get(input_name, 0))


func play_music(stream: AudioStream, volume_db: float = 0.0) -> void:
	if _music_suppressed or stream == null:
		return
	var incoming := _music_b if _active_music == 0 else _music_a
	var outgoing := _music_a if _active_music == 0 else _music_b
	_active_music = 1 - _active_music
	incoming.stream = stream
	incoming.volume_db = SILENT_DB
	incoming.play()
	var tw := create_tween().set_parallel(true)
	tw.tween_property(incoming, "volume_db", volume_db, MUSIC_CROSSFADE_TIME)
	if outgoing.playing:
		tw.tween_property(outgoing, "volume_db", SILENT_DB, MUSIC_CROSSFADE_TIME)
		tw.chain().tween_callback(outgoing.stop)


func stop_music() -> void:
	for p in [_music_a, _music_b]:
		if p != null and p.playing:
			p.stop()


func set_music_suppressed(suppressed: bool) -> void:
	_music_suppressed = suppressed
	if suppressed:
		stop_music()


func is_paused() -> bool:
	return get_tree().paused


func set_paused(paused: bool) -> void:
	if paused and not _is_current_scene_pausable():
		return
	get_tree().paused = paused


func toggle_pause() -> void:
	set_paused(not is_paused())


func _is_current_scene_pausable() -> bool:
	return SCENES.has(current_scene_id) and bool(SCENES[current_scene_id].get("pausable", false))


func _input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_cancel"):
		return
	if get_tree().get_nodes_in_group("pause_submodal").size() > 0:
		return
	if current_scene_id == "save_slots":
		return
	if is_paused():
		set_paused(false)
		get_viewport().set_input_as_handled()


func _ensure_buses() -> void:
	for bus_name in ["Music", "SFX"]:
		if AudioServer.get_bus_index(bus_name) == -1:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, bus_name)


func set_bus_volume(bus_key: String, linear: float) -> void:
	var bus_name := _key_to_bus_name(bus_key)
	var idx := AudioServer.get_bus_index(bus_name)
	if idx == -1:
		return
	var clamped := clampf(linear, 0.0, 1.0)
	AudioServer.set_bus_mute(idx, clamped <= 0.001)
	AudioServer.set_bus_volume_db(idx, SILENT_DB if clamped <= 0.001 else linear_to_db(clamped))


func get_bus_volume(bus_key: String) -> float:
	var bus_name := _key_to_bus_name(bus_key)
	var idx := AudioServer.get_bus_index(bus_name)
	if idx == -1 or AudioServer.is_bus_mute(idx):
		return 0.0
	return clampf(db_to_linear(AudioServer.get_bus_volume_db(idx)), 0.0, 1.0)


func get_volume_settings() -> Dictionary:
	return {
		"master": get_bus_volume("master"),
		"music": get_bus_volume("music"),
		"sfx": get_bus_volume("sfx"),
	}


func apply_volume_settings(volumes: Dictionary) -> void:
	for key in volumes:
		set_bus_volume(str(key), float(volumes[key]))


func _key_to_bus_name(bus_key: String) -> String:
	match bus_key.to_lower():
		"music":
			return "Music"
		"sfx":
			return "SFX"
		_:
			return "Master"


func _build_overlay() -> void:
	_overlay_layer = CanvasLayer.new()
	_overlay_layer.layer = 100
	add_child(_overlay_layer)

	_fade_rect = ColorRect.new()
	_fade_rect.color = Color.BLACK
	_fade_rect.modulate.a = 0.0
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay_layer.add_child(_fade_rect)

	_title_label = Label.new()
	_title_label.visible = false
	_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_title_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_title_label.position.y = 48.0
	var theme: Theme = load(UI_THEME_PATH) if ResourceLoader.exists(UI_THEME_PATH) else null
	if theme != null:
		_title_label.theme = theme
	_overlay_layer.add_child(_title_label)


func _setup_music_players() -> void:
	_music_a = AudioStreamPlayer.new()
	_music_a.bus = "Music"
	add_child(_music_a)

	_music_b = AudioStreamPlayer.new()
	_music_b.bus = "Music"
	add_child(_music_b)


func _connect_input_manager() -> void:
	var im := get_node_or_null("/root/InputManager")
	if im != null and im.has_signal("pause_pressed"):
		im.pause_pressed.connect(func(_player_id: int) -> void: toggle_pause())
