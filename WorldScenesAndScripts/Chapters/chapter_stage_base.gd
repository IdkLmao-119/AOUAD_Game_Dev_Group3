extends Node2D

const AREA_PORTAL_SCENE := preload("res://WorldScenesAndScripts/Interactables/AreaPortal.tscn")

@export var chapter_id: String = "ch_2"

var won: bool = false
var _cfg: Dictionary = {}
var _keypad_overlay: ColorRect = null
var _keypad_panel: PanelContainer = null
var _keypad_input: LineEdit = null
var _keypad_status: Label = null
var _keypad_area: Area2D = null
var _keypad_in_range: bool = false


func _ready() -> void:
	_cfg = ChapterBlueprints.get_blueprint(chapter_id)
	var exit_x: float = float(_cfg.get("corridor_length", 6400.0)) - 140.0
	if not _cfg.is_empty():
		ChapterBlueprints.populate_stage(self, _cfg, false)
		if has_node("Goal"):
			$Goal.position = Vector2(exit_x, 460.0)
			$Goal.body_entered.connect(_on_goal_body_entered)
		if bool(_cfg.get("has_keypad", false)):
			_spawn_keypad(Vector2(float(_cfg.get("keypad_x", exit_x - 160.0)), 460.0))

	var prev_id := GameManager.get_prev_area(chapter_id)
	if not prev_id.is_empty():
		var portal := AREA_PORTAL_SCENE.instantiate()
		portal.name = "WestAreaPortal"
		portal.position = Vector2(44.0, 460.0)
		portal.set("target_scene_id", prev_id)
		portal.set("spawn_side", "east")
		portal.set("prompt_label", "<- " + GameManager.get_scene_display_name(prev_id))
		add_child(portal)

	if has_node("Player"):
		var spawn_side := GameManager.consume_spawn_side()
		var state: Dictionary = GameManager.recall(chapter_id, {})
		var cp: Variant = GameManager.recall("checkpoint_" + chapter_id, null)
		if spawn_side == "east":
			$Player.global_position = Vector2(exit_x - 140.0, 460.0)
			$Player.last_safe_position = $Player.global_position
		elif spawn_side == "west":
			$Player.global_position = Vector2(120.0, 460.0)
			$Player.last_safe_position = $Player.global_position
		elif not (cp is Vector2) and state.has("player_pos"):
			$Player.global_position = state["player_pos"]
			$Player.last_safe_position = state["player_pos"]
		var cam := $Player.get_node_or_null("Camera2D") as Camera2D
		if cam != null:
			cam.reset_smoothing()
		$Player.stats_changed.connect($CanvasLayer/GameHUD.update_player_stats)
		if $Player.has_signal("hud_state_changed") and $CanvasLayer/GameHUD.has_method("update_hud_state"):
			$Player.hud_state_changed.connect($CanvasLayer/GameHUD.update_hud_state)
		$Player.hint_requested.connect(_on_hint_requested)

	if has_node("CanvasLayer/GameHUD"):
		$CanvasLayer/GameHUD.set_objective_text(String(_cfg.get("objective", chapter_id)))


func _process(_delta: float) -> void:
	if _keypad_in_range and not get_tree().paused and InputManager.is_interact_just_pressed():
		if _keypad_panel != null and _keypad_panel.visible:
			_close_keypad()
		else:
			open_keypad()


func get_scene_state() -> Dictionary:
	if has_node("Player"):
		return {"player_pos": $Player.get_safe_return_position()}
	return {}


func _on_hint_requested() -> void:
	if SaveManager.use_hint():
		$CanvasLayer/GameHUD.show_toast(String(_cfg.get("hint_text", "Explore all rooms and survive the lockdown!")))
	else:
		$CanvasLayer/GameHUD.show_toast("No hints remaining!")


func _on_goal_body_entered(body: Node) -> void:
	if won or not body.is_in_group("player"):
		return
	var next_scene := String(_cfg.get("next_scene", ""))
	var already_visited_next := not next_scene.is_empty() and SaveManager.has_unlock_flag("visited_area_" + next_scene)
	if not already_visited_next:
		for req in _cfg.get("exit_requires", []):
			if not SaveManager.has_unlock_flag(String(req)):
				SFXManager.play("keypad_error")
				$CanvasLayer/GameHUD.show_toast(String(_cfg.get("exit_missing_toast", "Complete the chapter objective first!")))
				return
	won = true
	SFXManager.play("goal")
	for fl in _cfg.get("clear_flags", []):
		SaveManager.add_unlock_flag(String(fl))
	var skill := String(_cfg.get("unlock_skill", ""))
	var had_skill := not skill.is_empty() and SaveManager.has_unlock_flag(skill)
	if not skill.is_empty():
		SaveManager.add_unlock_flag(skill)
	if not skill.is_empty() and not had_skill:
		$CanvasLayer/GameHUD.show_toast("SKILL UNLOCKED: %s" % String(_cfg.get("unlock_skill_name", skill)))
	else:
		$CanvasLayer/GameHUD.show_toast("%s ->" % GameManager.get_scene_display_name(next_scene) if not next_scene.is_empty() else "%s Complete!" % String(_cfg.get("title", chapter_id)))
	GameManager.forget("checkpoint_" + chapter_id)
	SaveManager.clear_checkpoint()
	SaveManager.save_game()
	if get_tree().current_scene != null and not next_scene.is_empty():
		GameManager.travel_to_area(next_scene, "west")


func _spawn_keypad(pos: Vector2) -> void:
	_keypad_area = Area2D.new()
	_keypad_area.name = "RooftopKeypad"
	_keypad_area.collision_layer = 0
	_keypad_area.collision_mask = 2
	_keypad_area.position = pos
	var col := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = Vector2(56, 56)
	col.shape = shape
	_keypad_area.add_child(col)
	var box := ColorRect.new()
	box.color = Color(0.22, 0.78, 0.94, 0.9)
	box.position = Vector2(-12, -20)
	box.size = Vector2(24, 34)
	_keypad_area.add_child(box)
	_keypad_area.body_entered.connect(func(b):
		if b.is_in_group("player"):
			_keypad_in_range = true
	)
	_keypad_area.body_exited.connect(func(b):
		if b.is_in_group("player"):
			_keypad_in_range = false
	)
	add_child(_keypad_area)

	var layer := CanvasLayer.new()
	layer.layer = 62
	add_child(layer)

	_keypad_overlay = ColorRect.new()
	_keypad_overlay.visible = false
	_keypad_overlay.color = Color(0.0, 0.0, 0.0, 0.45)
	_keypad_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_keypad_overlay.focus_mode = Control.FOCUS_ALL
	_keypad_overlay.process_mode = Node.PROCESS_MODE_ALWAYS
	_keypad_overlay.add_to_group("pause_submodal")
	_keypad_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_keypad_overlay.gui_input.connect(_on_keypad_gui_input)
	layer.add_child(_keypad_overlay)

	_keypad_panel = PanelContainer.new()
	_keypad_panel.visible = false
	_keypad_panel.process_mode = Node.PROCESS_MODE_ALWAYS
	_keypad_panel.add_to_group("pause_submodal")
	_keypad_panel.gui_input.connect(_on_keypad_gui_input)
	_keypad_panel.set_anchors_preset(Control.PRESET_CENTER)
	_keypad_panel.offset_left = -160
	_keypad_panel.offset_right = 160
	_keypad_panel.offset_top = -95
	_keypad_panel.offset_bottom = 95
	_keypad_overlay.add_child(_keypad_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	_keypad_panel.add_child(vbox)

	var lbl := Label.new()
	lbl.text = "ROOFTOP KEYPAD (3 DIGITS)"
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(lbl)

	_keypad_input = LineEdit.new()
	_keypad_input.placeholder_text = "Enter 3-digit PIN..."
	_keypad_input.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_keypad_input.text_submitted.connect(func(txt: String): try_keypad_code(txt))
	_keypad_input.gui_input.connect(_on_keypad_gui_input)
	vbox.add_child(_keypad_input)

	_keypad_status = Label.new()
	_keypad_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(_keypad_status)

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_child(btn_row)

	var ok_btn := Button.new()
	ok_btn.text = "Unlock"
	ok_btn.pressed.connect(func(): try_keypad_code(_keypad_input.text if _keypad_input != null else ""))
	ok_btn.gui_input.connect(_on_keypad_gui_input)
	btn_row.add_child(ok_btn)

	var close_btn := Button.new()
	close_btn.text = "Close"
	close_btn.pressed.connect(_close_keypad)
	close_btn.gui_input.connect(_on_keypad_gui_input)
	btn_row.add_child(close_btn)


func open_keypad() -> void:
	if _keypad_panel == null:
		return
	var clues := "%s-%s-%s" % [
		"4" if SaveManager.has_unlock_flag("seen_clue_1") else "?",
		"2" if SaveManager.has_unlock_flag("seen_byeongchan_tape") else "?",
		"9" if SaveManager.has_unlock_flag("seen_clue_3") else "?",
	]
	if _keypad_status != null:
		_keypad_status.text = "Clues Found: " + clues
	if _keypad_overlay != null:
		_keypad_overlay.visible = true
	_keypad_panel.visible = true
	InputManager.set_context(InputManager.InputContext.MENU)
	if _keypad_input != null:
		_keypad_input.grab_focus()
	if DisplayServer.get_name() != "headless":
		get_tree().paused = true


func _close_keypad() -> void:
	if _keypad_overlay != null:
		_keypad_overlay.visible = false
	if _keypad_panel != null:
		_keypad_panel.visible = false
	InputManager.set_context(InputManager.InputContext.GAMEPLAY)
	if DisplayServer.get_name() != "headless":
		get_tree().paused = false


func _on_keypad_gui_input(event: InputEvent) -> void:
	if _keypad_panel != null and _keypad_panel.visible and event.is_action_pressed("ui_cancel") and not event.is_echo():
		get_viewport().set_input_as_handled()
		_close_keypad()


func try_keypad_code(raw_code: String) -> bool:
	var cleaned := raw_code.replace("-", "").strip_edges()
	if cleaned == "429":
		SaveManager.add_unlock_flag("keypad_429_unlocked")
		SFXManager.play("level_up")
		if has_node("CanvasLayer/GameHUD"):
			$CanvasLayer/GameHUD.show_toast("Keypad Unlocked (4-2-9)! Exit to the Rooftop!")
		_close_keypad()
		return true
	SFXManager.play("keypad_error")
	if _keypad_status != null:
		_keypad_status.text = "Wrong PIN! Check room clues."
	return false
