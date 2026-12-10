extends Control

signal close_requested

const STATE_IN_PROGRESS := "in_progress"
const STATE_COMPLETED := "completed"
const TAB_STATES := [STATE_IN_PROGRESS, STATE_COMPLETED]
const TAB_NAMES := ["Active", "Completed"]

@export var close_on_cancel := true

@onready var _tabs: TabBar = %Tabs
@onready var _tree: Tree = %QuestTree
@onready var _name_label: Label = %NameLabel
@onready var _state_label: Label = %StateLabel
@onready var _story_label: Label = %StoryLabel
@onready var _description_label: Label = %DescriptionLabel
@onready var _progress_bar: ProgressBar = %ProgressBar
@onready var _progress_label: Label = %ProgressLabel
@onready var _rewards_label: Label = %RewardsLabel
@onready var _close_button: Button = %CloseButton

var _selected_id := ""
var _refresh_queued := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for tname in TAB_NAMES:
		_tabs.add_tab(tname)
	_tabs.tab_changed.connect(_on_tab_changed)

	_tree.hide_root = true
	_tree.select_mode = Tree.SELECT_SINGLE
	_tree.item_selected.connect(_on_item_selected)
	_tree.gui_input.connect(_on_tree_gui_input)

	_close_button.pressed.connect(close)

	var qm := get_node_or_null("/root/QuestManager")
	if qm != null and qm.has_signal("quests_changed"):
		qm.connect("quests_changed", _queue_refresh)
	visibility_changed.connect(_on_visibility_changed)

	_refresh()
	if visible:
		_tree.grab_focus()


func open() -> void:
	var was_visible := visible
	show()
	if was_visible:
		_refresh()
		_tree.grab_focus()


func close() -> void:
	hide()
	close_requested.emit()


func toggle() -> void:
	if visible:
		close()
	else:
		open()


func _on_visibility_changed() -> void:
	if visible:
		_refresh()
		_tree.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if visible and close_on_cancel and (event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"quest_log")) and not event.is_echo():
		get_viewport().set_input_as_handled()
		close()


func _on_tree_gui_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_left"):
		_tree.accept_event()
		_step_tab(-1)
	elif event.is_action_pressed(&"ui_right"):
		_tree.accept_event()
		_step_tab(1)


func _step_tab(direction: int) -> void:
	_tabs.current_tab = clampi(_tabs.current_tab + direction, 0, _tabs.tab_count - 1)


func _on_tab_changed(_tab: int) -> void:
	_selected_id = ""
	_refresh()


func _on_item_selected() -> void:
	var item := _tree.get_selected()
	if item != null and item.get_metadata(0) != null:
		_show_details(String(item.get_metadata(0)))


func _queue_refresh() -> void:
	if _refresh_queued:
		return
	_refresh_queued = true
	_refresh.call_deferred()


func _refresh() -> void:
	_refresh_queued = false
	var qm := get_node_or_null("/root/QuestManager")
	if qm == null:
		return
	for i in TAB_STATES.size():
		var count: int = qm.call("get_quest_ids", TAB_STATES[i]).size()
		_tabs.set_tab_title(i, "%s (%d)" % [TAB_NAMES[i], count])
	_populate(qm)


func _populate(qm: Node) -> void:
	_tree.clear()
	var root := _tree.create_item()
	var wanted: String = TAB_STATES[_tabs.current_tab]
	var first: TreeItem = null
	var keep: TreeItem = null

	for line in qm.call("get_questline_ids"):
		var header: TreeItem = null
		for id in qm.call("get_questline_quests", line):
			if String(qm.call("get_state", id)) != wanted:
				continue
			if header == null:
				header = _tree.create_item(root)
				header.set_text(0, _pretty(String(line)).to_upper())
				header.set_selectable(0, false)
			var info: Dictionary = qm.call("get_quest_info", id)
			var label: String = info["title"]
			if wanted == STATE_IN_PROGRESS:
				label += "    %d/%d" % [info["current"], info["target"]]
			var item := _tree.create_item(header)
			item.set_text(0, label)
			item.set_metadata(0, id)
			if first == null:
				first = item
			if id == _selected_id:
				keep = item

	var pick: TreeItem = keep if keep != null else first
	if pick != null:
		pick.select(0)
		_show_details(String(pick.get_metadata(0)))
	else:
		_show_details("")


func _show_details(quest_id: String) -> void:
	_selected_id = quest_id
	var qm := get_node_or_null("/root/QuestManager")
	if quest_id == "" or qm == null or not bool(qm.call("has_quest", quest_id)):
		_selected_id = ""
		var completed_tab: bool = TAB_STATES[_tabs.current_tab] == STATE_COMPLETED
		_name_label.text = "Nothing completed yet." if completed_tab else "No active quests right now."
		_state_label.text = ""
		_story_label.text = ""
		_description_label.text = ""
		_progress_bar.visible = false
		_progress_label.text = ""
		_rewards_label.text = ""
		return

	var info: Dictionary = qm.call("get_quest_info", quest_id)
	var done: bool = info["state"] == STATE_COMPLETED

	_name_label.text = info["title"]
	_state_label.text = "Completed" if done else "In progress"
	_story_label.text = info["complete_text"] if done else info["start_text"]
	_description_label.text = info["description"]

	_progress_bar.visible = true
	_progress_bar.max_value = maxf(float(info["target"]), 1.0)
	_progress_bar.value = float(info["current"])
	_progress_label.text = "%d / %d" % [info["current"], info["target"]]

	var rewards_text := _rewards_text(info["rewards"], info.get("unlock_flags", []))
	_rewards_label.text = "" if rewards_text == "" else (("Rewards received:\n" if done else "Rewards:\n") + rewards_text)


func _rewards_text(rewards: Dictionary, unlock_flags: Array) -> String:
	var lines := PackedStringArray()
	var xp := int(rewards.get("xp", 0))
	if xp > 0:
		lines.append("- +%d XP" % xp)
	for pid in rewards.get("powerups", []):
		var pu := GameDB.get_powerup(String(pid))
		lines.append("- %s" % (pu.display_name if pu != null else String(pid)))
	for flag in unlock_flags:
		lines.append("- Unlock: %s" % String(flag).replace("_", " ").capitalize())
	return "\n".join(lines)


func _pretty(snake_case: String) -> String:
	return snake_case.replace("_", " ").capitalize()
