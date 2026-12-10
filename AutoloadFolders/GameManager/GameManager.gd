extends Node

signal paused_changed(paused: bool)
signal scene_changed(scene_id: String)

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
	},
	"ch_2": {
		"path": "res://WorldScenesAndScripts/Chapters/Ch2LockedIn.tscn",
		"input": "gameplay",
		"pausable": true,
	},
	"ch_3": {
		"path": "res://WorldScenesAndScripts/Chapters/Ch3TheBully.tscn",
		"input": "gameplay",
		"pausable": true,
	},
	"ch_4": {
		"path": "res://WorldScenesAndScripts/Chapters/Ch4FirstAid.tscn",
		"input": "gameplay",
		"pausable": true,
	},
	"ch_5": {
		"path": "res://WorldScenesAndScripts/Chapters/Ch5Recordings.tscn",
		"input": "gameplay",
		"pausable": true,
	},
	"ch_6": {
		"path": "res://WorldScenesAndScripts/Chapters/Ch6Volume.tscn",
		"input": "gameplay",
		"pausable": true,
	},
	"ch_7": {
		"path": "res://WorldScenesAndScripts/Chapters/Ch7Hambie.tscn",
		"input": "gameplay",
		"pausable": true,
	},
	"ch_8": {
		"path": "res://WorldScenesAndScripts/Chapters/Ch8Combination.tscn",
		"input": "gameplay",
		"pausable": true,
	},
	"act_2_hallways": {
		"path": "res://WorldScenesAndScripts/2_Act2_Hallways/Act2Hallways.tscn",
		"input": "gameplay",
		"pausable": true,
	},
	"act_2_labs": {
		"path": "res://WorldScenesAndScripts/2_Act2_Labs/Act2Labs.tscn",
		"input": "gameplay",
		"pausable": true,
	},
	"act_2": {
		"path": "res://WorldScenesAndScripts/2_Act2/Act2.tscn",
		"input": "gameplay",
		"pausable": true,
	},
	"act_3": {
		"path": "res://WorldScenesAndScripts/3_Act3/Act3.tscn",
		"input": "gameplay",
		"pausable": true,
	},
}

const INPUT_CONTEXTS := {"none": 0, "menu": 1, "gameplay": 2}
const AREA_ORDER: Array[String] = ["act_1", "ch_2", "ch_3", "ch_4", "ch_5", "ch_6", "ch_7", "ch_8", "act_3"]
const FADE_TIME := 0.25
const SILENT_DB := -60.0

var current_scene_id: String = ""
var _memory: Dictionary = {}
var _pending_spawn_side: String = ""
var is_changing_scene: bool = false

var _overlay_layer: CanvasLayer
var _fade_rect: ColorRect
var _title_label: Label


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_buses()
	_build_overlay()
	_connect_input_manager()
	_sync_initial_scene.call_deferred()


func change_scene(scene_id: String) -> void:
	if is_changing_scene or not SCENES.has(scene_id):
		return
	is_changing_scene = true
	set_paused(false)
	_save_leaving_scene_state()

	var tw := create_tween()
	tw.tween_property(_fade_rect, "modulate:a", 1.0, FADE_TIME)
	await tw.finished

	var cfg: Dictionary = SCENES[scene_id]
	var err := get_tree().change_scene_to_file(cfg["path"])
	if err == OK:
		current_scene_id = scene_id
		_mark_area_visited(scene_id)
		_apply_scene_input(cfg.get("input", "none"))
		_sync_scene_music(scene_id)
		scene_changed.emit(scene_id)
		var display := get_scene_display_name(scene_id)
		if cfg.get("pausable", false) and not display.is_empty():
			flash_scene_title(display)

	var tw_in := create_tween()
	tw_in.tween_property(_fade_rect, "modulate:a", 0.0, FADE_TIME)
	await tw_in.finished
	is_changing_scene = false


func reload_current_scene() -> void:
	if current_scene_id.is_empty():
		return
	change_scene(current_scene_id)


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


func forget(key: String) -> void:
	_memory.erase(key)


func can_enter_scene(scene_id: String) -> bool:
	var sm := get_node_or_null("/root/SaveManager")
	if sm != null and sm.has_unlock_flag("visited_area_" + scene_id):
		return true
	var db := get_node_or_null("/root/GameDB")
	if db != null and sm != null and db.has_method("get_stage_by_scene_id"):
		var stage: StageData = db.get_stage_by_scene_id(scene_id)
		if stage != null and not stage.unlock_flag.is_empty():
			return sm.has_unlock_flag(stage.unlock_flag)
	return true


func travel_to_area(scene_id: String, spawn_side: String = "west") -> bool:
	if not SCENES.has(scene_id) or is_changing_scene:
		return false
	_pending_spawn_side = spawn_side
	if get_tree().current_scene != null:
		change_scene(scene_id)
	return true


func set_pending_spawn_side(spawn_side: String) -> void:
	_pending_spawn_side = spawn_side


func consume_spawn_side() -> String:
	var side := _pending_spawn_side
	_pending_spawn_side = ""
	return side


func get_prev_area(scene_id: String) -> String:
	var idx := AREA_ORDER.find(scene_id)
	return AREA_ORDER[idx - 1] if idx > 0 else ""


func get_next_area(scene_id: String) -> String:
	var idx := AREA_ORDER.find(scene_id)
	return AREA_ORDER[idx + 1] if idx >= 0 and idx + 1 < AREA_ORDER.size() else ""


func get_unlocked_areas() -> Array[String]:
	var out: Array[String] = []
	for sid in AREA_ORDER:
		if can_enter_scene(sid):
			out.append(sid)
	return out


func _mark_area_visited(scene_id: String) -> void:
	if not (scene_id in AREA_ORDER):
		return
	var sm := get_node_or_null("/root/SaveManager")
	if sm != null:
		sm.add_unlock_flag("visited_area_" + scene_id)


func set_sound_lure(pos: Vector2, duration: float = 6.0) -> void:
	remember("sound_lure", {"pos": pos, "until_ms": Time.get_ticks_msec() + int(duration * 1000.0)})


func get_active_lure_position() -> Variant:
	var lure: Dictionary = recall("sound_lure", {})
	if lure.is_empty() or Time.get_ticks_msec() > int(lure.get("until_ms", 0)):
		return null
	return lure.get("pos")


func clear_sound_lure() -> void:
	forget("sound_lure")


func get_active_lure_remaining() -> float:
	var lure: Dictionary = recall("sound_lure", {})
	if lure.is_empty():
		return 0.0
	var rem_ms: int = int(lure.get("until_ms", 0)) - Time.get_ticks_msec()
	return maxf(0.0, float(rem_ms) / 1000.0)


func hit_stop(duration: float = 0.04) -> void:
	if DisplayServer.get_name() == "headless" or Engine.time_scale < 0.99:
		return
	Engine.time_scale = 0.08
	await get_tree().create_timer(duration, true, false, true).timeout
	Engine.time_scale = 1.0


func spawn_floating_text(parent: Node, pos: Vector2, text: String, color: Color = Color.WHITE, font_size: int = 16) -> void:
	if parent == null or not is_instance_valid(parent):
		return
	var lbl := Label.new()
	lbl.text = text
	lbl.position = pos + Vector2(-48.0, -28.0)
	lbl.custom_minimum_size = Vector2(96.0, 0.0)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.z_index = 40
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", color)
	lbl.add_theme_color_override("font_outline_color", Color(0.05, 0.05, 0.08, 0.95))
	lbl.add_theme_constant_override("outline_size", 3)
	parent.add_child(lbl)
	var tw := lbl.create_tween()
	tw.set_parallel(true)
	tw.tween_property(lbl, "position:y", lbl.position.y - 34.0, 0.65).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.65)
	tw.chain().tween_callback(lbl.queue_free)


func spawn_burst(parent: Node, pos: Vector2, color: Color, count: int = 8, spread: float = 48.0) -> void:
	if parent == null or not is_instance_valid(parent):
		return
	for i in count:
		var rect := ColorRect.new()
		var sz: float = randf_range(4.0, 7.0)
		rect.size = Vector2(sz, sz)
		rect.position = pos - Vector2(sz * 0.5, sz * 0.5)
		rect.color = color
		rect.z_index = 35
		parent.add_child(rect)
		var angle: float = (TAU * float(i) / float(maxi(1, count))) + randf_range(-0.35, 0.35)
		var dist: float = randf_range(spread * 0.45, spread)
		var target_pos: Vector2 = rect.position + Vector2(cos(angle), sin(angle)) * dist
		var tw := rect.create_tween()
		tw.set_parallel(true)
		tw.tween_property(rect, "position", target_pos, 0.30).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(rect, "modulate:a", 0.0, 0.30)
		tw.tween_property(rect, "scale", Vector2(0.2, 0.2), 0.30)
		tw.chain().tween_callback(rect.queue_free)


func get_scene_display_name(scene_id: String) -> String:
	var db := get_node_or_null("/root/GameDB")
	if db != null and db.has_method("get_stage_by_scene_id"):
		var stage: StageData = db.get_stage_by_scene_id(scene_id)
		if stage != null:
			return stage.display_name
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
			_mark_area_visited(sid)
			_apply_scene_input(SCENES[sid].get("input", "none"))
			_sync_scene_music(sid)
			scene_changed.emit(sid)
			return


func _sync_scene_music(scene_id: String) -> void:
	var sfx := get_node_or_null("/root/SFXManager")
	if sfx == null or not sfx.has_method("play_music"):
		return
	match scene_id:
		"main_menu", "save_slots":
			sfx.play_music("menu")
		"act_1", "ch_2", "ch_3", "ch_4", "ch_5", "ch_6", "ch_7", "ch_8", "act_2_hallways", "act_2_labs", "act_2":
			sfx.play_music("tension")
		"act_3":
			sfx.play_music("boss")


func _apply_scene_input(input_name: String) -> void:
	var im := get_node_or_null("/root/InputManager")
	if im != null and im.has_method("set_context"):
		im.set_context(INPUT_CONTEXTS.get(input_name, 0))


func is_paused() -> bool:
	return get_tree().paused


func set_paused(paused: bool) -> void:
	if paused and not _is_current_scene_pausable():
		return
	if get_tree().paused == paused:
		return
	get_tree().paused = paused
	paused_changed.emit(paused)


func toggle_pause() -> void:
	set_paused(not is_paused())


func _is_current_scene_pausable() -> bool:
	return SCENES.has(current_scene_id) and bool(SCENES[current_scene_id].get("pausable", false))


func _input(event: InputEvent) -> void:
	if not (event.is_action_pressed("ui_cancel") or event.is_action_pressed("tl_pause")):
		return
	for node in get_tree().get_nodes_in_group("pause_submodal"):
		if node is CanvasItem and node.is_visible_in_tree():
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
	_title_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_title_label.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_title_label.offset_top = 48.0
	_title_label.offset_bottom = 88.0
	_overlay_layer.add_child(_title_label)


func _connect_input_manager() -> void:
	var im := get_node_or_null("/root/InputManager")
	if im != null and im.has_signal("pause_pressed"):
		im.pause_pressed.connect(func(_player_id: int) -> void: toggle_pause())
