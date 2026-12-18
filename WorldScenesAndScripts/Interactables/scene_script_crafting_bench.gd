extends Area2D

const RECIPES := {
	"first_aid_kit": {"label": "First-Aid Kit (+HP via [1])", "cost": 3},
	"noise_lure": {"label": "Pocket Noise Lure ([2])", "cost": 2},
	"repair_weapon": {"label": "Repair Current Weapon (+10 uses)", "cost": 3},
	"makeshift_mop": {"label": "Craft Reinforced Mop Bat", "cost": 4},
}

var player_in_range: bool = false
var _player_ref: Node = null
var _ui_layer: CanvasLayer = null
var _panel: PanelContainer = null
var _scrap_label: Label = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("crafting_benches")
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	_build_ui()
	queue_redraw()


func _process(_delta: float) -> void:
	if _panel != null and _panel.visible:
		if Input.is_action_just_pressed("ui_cancel") or Input.is_action_just_pressed("interact"):
			close_bench()
		return
	if player_in_range and not get_tree().paused and InputManager.is_interact_just_pressed():
		open_bench(_player_ref)


func open_bench(player: Node = null) -> void:
	if player != null:
		_player_ref = player
	elif _player_ref == null:
		_player_ref = get_tree().get_first_node_in_group("player")
	if _panel == null:
		return
	_refresh_ui()
	_panel.visible = true
	InputManager.set_context(InputManager.InputContext.MENU)
	if DisplayServer.get_name() != "headless":
		get_tree().paused = true


func close_bench() -> void:
	if _panel != null:
		_panel.visible = false
	InputManager.set_context(InputManager.InputContext.GAMEPLAY)
	if DisplayServer.get_name() != "headless":
		get_tree().paused = false


func is_bench_open() -> bool:
	return _panel != null and _panel.visible


func craft_recipe(recipe_id: String, player: Node = null) -> bool:
	if not RECIPES.has(recipe_id):
		return false
	var target: Node = player if player != null else (_player_ref if _player_ref != null else get_tree().get_first_node_in_group("player"))
	var cost: int = int(RECIPES[recipe_id].get("cost", 0))
	if SaveManager.get_scrap() < cost:
		_toast("Need %d Scrap to craft!" % cost)
		return false
	if recipe_id == "repair_weapon":
		if target == null or not target.has_method("repair_weapon") or not target.call("repair_weapon", 10):
			_toast("Equip a melee weapon with durability first!")
			return false
		SaveManager.spend_scrap(cost)
		_toast("Weapon reinforced (+10 durability)!")
	elif recipe_id == "makeshift_mop":
		if target == null or not target.has_method("equip_weapon") or not target.call("equip_weapon", "weapon_mop"):
			return false
		SaveManager.spend_scrap(cost)
		_toast("Crafted Reinforced Mop Bat!")
	elif recipe_id == "first_aid_kit":
		SaveManager.spend_scrap(cost)
		SaveManager.add_medkit(1)
		_toast("Crafted First-Aid Kit! Press [1] to heal.")
	elif recipe_id == "noise_lure":
		SaveManager.spend_scrap(cost)
		SaveManager.add_lure(1)
		_toast("Crafted Pocket Lure! Press [2] to distract.")
	SFXManager.play("pickup")
	_refresh_ui()
	return true


func _build_ui() -> void:
	_ui_layer = CanvasLayer.new()
	_ui_layer.layer = 60
	add_child(_ui_layer)

	_panel = PanelContainer.new()
	_panel.visible = false
	_panel.add_to_group("pause_submodal")
	_panel.custom_minimum_size = Vector2(360, 0)
	_panel.set_anchors_preset(Control.PRESET_CENTER)
	_panel.offset_left = -180
	_panel.offset_right = 180
	_panel.offset_top = -120
	_panel.offset_bottom = 120
	_ui_layer.add_child(_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	_panel.add_child(vbox)

	var title := Label.new()
	title.text = "SCHOOL WORKBENCH"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(title)

	_scrap_label = Label.new()
	_scrap_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(_scrap_label)

	for rid in RECIPES.keys():
		var info: Dictionary = RECIPES[rid]
		var btn := Button.new()
		btn.text = "%s — %d Scrap" % [info["label"], info["cost"]]
		btn.pressed.connect(craft_recipe.bind(rid))
		vbox.add_child(btn)

	var close_btn := Button.new()
	close_btn.text = "Close [Esc / E]"
	close_btn.pressed.connect(close_bench)
	vbox.add_child(close_btn)


func _refresh_ui() -> void:
	if _scrap_label != null:
		_scrap_label.text = "Scrap: %d  |  Medkits: %d  |  Lures: %d" % [
			SaveManager.get_scrap(),
			SaveManager.get_medkit_count(),
			SaveManager.get_lure_count(),
		]


func _toast(msg: String) -> void:
	var hud := get_tree().get_first_node_in_group("game_hud")
	if hud != null and hud.has_method("show_toast"):
		hud.call("show_toast", msg)


func _draw() -> void:
	draw_rect(Rect2(-22.0, -4.0, 44.0, 20.0), Color(0.32, 0.22, 0.14))
	draw_rect(Rect2(-24.0, -8.0, 48.0, 7.0), Color(0.48, 0.34, 0.20))
	draw_rect(Rect2(-14.0, -16.0, 10.0, 8.0), Color(0.65, 0.72, 0.80))
	draw_rect(Rect2(4.0, -15.0, 12.0, 7.0), Color(0.28, 0.72, 0.90))
	if player_in_range:
		draw_rect(Rect2(-58.0, -36.0, 116.0, 16.0), Color(0.08, 0.1, 0.14, 0.88))
		draw_string(ThemeDB.fallback_font, Vector2(-56.0, -24.0), "[E] Workbench", HORIZONTAL_ALIGNMENT_CENTER, 112, 11, Color(0.95, 0.95, 1.0))


func _on_body_entered(body: Node) -> void:
	if body.is_in_group("player"):
		player_in_range = true
		_player_ref = body
		queue_redraw()


func _on_body_exited(body: Node) -> void:
	if body.is_in_group("player"):
		player_in_range = false
		_player_ref = null
		queue_redraw()
