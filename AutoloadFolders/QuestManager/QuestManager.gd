extends Node

# ============================================================================
# QUEST MANAGER (GODOT) - Appropriated from Tight Lines
# ============================================================================
# Autoload singleton named "QuestManager". Loads AFTER SaveManager & GameManager.
# Tracks quest lifecycle (inactive -> in_progress -> completed), progress,
# XP / power-up / flag rewards, and save/load state via SaveManager.
# ============================================================================

signal quest_activated(quest_id: String)
signal quest_progress_changed(quest_id: String, current: int, target: int)
signal quest_completed(quest_id: String)
signal questline_completed(questline_id: String)
signal rewards_granted(quest_id: String, summary: Dictionary)
signal quests_changed

const STATE_INACTIVE := "inactive"
const STATE_IN_PROGRESS := "in_progress"
const STATE_COMPLETED := "completed"

const TYPE_FLAG_SET := "flag_set"
const TYPE_KILL_COUNT := "kill_count"
const TYPE_PARRY_COUNT := "parry_count"
const TYPE_ROOM_VISIT := "room_visit"
const TYPE_CUSTOM_COUNT := "custom_count"
const QUEST_TYPES := [TYPE_FLAG_SET, TYPE_KILL_COUNT, TYPE_PARRY_COUNT, TYPE_ROOM_VISIT, TYPE_CUSTOM_COUNT]

const ID_PREFIX := "quest_"
const SAVE_VERSION := 1

# ============================================================================
# QUEST DATA - edit this array to add or customize story & side quests
# ============================================================================
const QUEST_DEFS: Array = [
	# --- Main Story: Act I - Outbreak (Ch. 1-3) ---
	{
		"id": "quest_ch1_weapon",
		"questline": "main_story",
		"title": "Ch.1 — Anything is a Weapon",
		"description": "Pick up a chair, mop, or knife in the canteen to defend yourself.",
		"start_text": "Students are turning table by table! Grab anything you can swing.",
		"complete_text": "You're armed — watch your weapon durability and enemy lunges.",
		"prerequisites": [],
		"goal": {"type": "flag_set", "flags": ["equipped_first_weapon"]},
		"rewards": {"xp": 40},
		"unlock_flags": [],
	},
	{
		"id": "quest_ch1_way_out",
		"questline": "main_story",
		"title": "Ch.1 — Way Out",
		"description": "Barricade the canteen side doors and escape east to the 2nd floor.",
		"start_text": "Barricade the east doors [E] and break through to the hallway.",
		"complete_text": "Escaped the canteen into the 2nd floor classrooms.",
		"prerequisites": ["quest_ch1_weapon"],
		"goal": {"type": "flag_set", "flags": ["canteen_barricaded", "cleared_act_1"]},
		"rewards": {"xp": 60},
		"unlock_flags": [],
	},
	{
		"id": "quest_ch2_supply_run",
		"questline": "main_story",
		"title": "Ch.2 — Supply Run",
		"description": "Search Classroom 2-5, Classroom 2-4, and the Faculty Room for supplies.",
		"start_text": "On-jo insists we check all 3 rooms before night falls.",
		"complete_text": "Rooms searched — hold the hallway against the infected.",
		"prerequisites": ["quest_ch1_way_out"],
		"goal": {"type": "room_visit", "room_ids": ["room_2_5", "room_2_4", "faculty_room"], "count": 3},
		"rewards": {"xp": 80},
		"unlock_flags": [],
	},
	{
		"id": "quest_ch2_hold_room",
		"questline": "main_story",
		"title": "Ch.2 — Hold the Corridor",
		"description": "Defeat 4 infected in the 2nd floor hallways and classrooms.",
		"start_text": "Clear the infected swarming outside the classroom doors.",
		"complete_text": "The hallway is clear enough to push east toward the stairs.",
		"prerequisites": ["quest_ch2_supply_run"],
		"goal": {"type": "kill_count", "enemy_ids": ["enemy_zombie", "enemy_patrol", "enemy_hambie"], "scene_id": "", "count": 4},
		"rewards": {"xp": 70},
		"unlock_flags": [],
	},
	{
		"id": "quest_ch3_bully",
		"questline": "main_story",
		"title": "Ch.3 — The Bully",
		"description": "Face Yoon Gwi-nam's shakedown, find the Stairwell Key in the Faculty Room, and defeat him.",
		"start_text": "Yoon Gwi-nam is blocking the East Stairwell. Get the key and break through!",
		"complete_text": "Gwi-nam retreated! Onward to the Infirmary and Science Wing.",
		"prerequisites": ["quest_ch2_hold_room"],
		"goal": {"type": "flag_set", "flags": ["seen_gwinam_shakedown", "found_stairwell_key", "cleared_act_2_hallways"]},
		"rewards": {"xp": 100},
		"unlock_flags": [],
	},
	# --- Main Story: Act II - Mastery (Ch. 4-6) ---
	{
		"id": "quest_ch4_first_aid",
		"questline": "main_story",
		"title": "Ch.4 — First Aid",
		"description": "Enter the School Infirmary and treat the injured student at the medicine cabinet.",
		"start_text": "Someone is bleeding badly. Search the Infirmary and brace for zombies drawn by the blood.",
		"complete_text": "Wound treated — now check Lee Byeong-chan's Science Lab.",
		"prerequisites": ["quest_ch3_bully"],
		"goal": {"type": "flag_set", "flags": ["visited_infirmary", "treated_injured_student"]},
		"rewards": {"xp": 90},
		"unlock_flags": [],
	},
	{
		"id": "quest_ch5_recordings",
		"questline": "main_story",
		"title": "Ch.5 — The Recordings",
		"description": "Collect 3 recordings, restore lab power, and test a PA Sound Lure.",
		"start_text": "Restore the breaker inside the Science Lab, gather all 3 recordings, and lure zombies with sound.",
		"complete_text": "Byeong-chan's recordings reveal the horde chases loud sound — and Gwi-nam is back!",
		"prerequisites": ["quest_ch4_first_aid"],
		"goal": {"type": "flag_set", "flags": ["restored_lab_power", "found_recording_1", "found_recording_2", "seen_virus_recording", "used_sound_lure"]},
		"rewards": {"xp": 100},
		"unlock_flags": [],
	},
	{
		"id": "quest_ch6_broadcast",
		"questline": "main_story",
		"title": "Ch.6 — Turn Up the Volume",
		"description": "Gather Speaker, Cable, and Battery, activate the Broadcast Room console, and reach 3F.",
		"start_text": "Assemble the speaker parts in the Broadcasting Room to draw the horde away.",
		"complete_text": "The corridor emptied! Slipped upstairs to the 3rd floor.",
		"prerequisites": ["quest_ch5_recordings"],
		"goal": {"type": "flag_set", "flags": ["found_speaker", "found_cable", "found_battery", "broadcast_music_active", "cleared_act_2_labs"]},
		"rewards": {"xp": 110},
		"unlock_flags": [],
	},
	# --- Main Story: Act III - Escape (Ch. 7-9) ---
	{
		"id": "quest_ch7_hambie",
		"questline": "main_story",
		"title": "Ch.7 — Hambie",
		"description": "Outrun the unkillable Hambie Gwi-nam and regroup with Ms. Park Sun-hwa.",
		"start_text": "Attacks won't stop Gwi-nam anymore. Dodge, lure, and reach Ms. Park Sun-hwa!",
		"complete_text": "Regrouped with Ms. Park Sun-hwa at the rooftop stairwell.",
		"prerequisites": ["quest_ch6_broadcast"],
		"goal": {"type": "flag_set", "flags": ["met_park_sunhwa"]},
		"rewards": {"xp": 80},
		"unlock_flags": [],
	},
	{
		"id": "quest_ch8_combination",
		"questline": "main_story",
		"title": "Ch.8 — The Combination",
		"description": "Find all 3 keypad clues and unlock the Rooftop Door (4-2-9).",
		"start_text": "Collect all 3 clues on the 3rd floor and enter the code before Gwi-nam catches up.",
		"complete_text": "Rooftop door unlocked as Gwi-nam smashed through behind you!",
		"prerequisites": ["quest_ch7_hambie"],
		"goal": {"type": "flag_set", "flags": ["seen_clue_1", "seen_byeongchan_tape", "seen_clue_3", "cleared_act_2"]},
		"rewards": {"xp": 110},
		"unlock_flags": [],
	},
	{
		"id": "quest_ch9_prep",
		"questline": "main_story",
		"title": "Ch.9 — Last Preparations",
		"description": "Break 2 supply crates on the rooftop to upgrade weapons and gear.",
		"start_text": "Smash the rooftop crates for weapons and medicine before Gwi-nam closes in.",
		"complete_text": "Armed and ready for the final stand.",
		"prerequisites": ["quest_ch8_combination"],
		"goal": {"type": "custom_count", "event_id": "rooftop_crate_broken", "count": 2},
		"rewards": {"xp": 60},
		"unlock_flags": [],
	},
	{
		"id": "quest_ch9_last_signal",
		"questline": "main_story",
		"title": "Ch.9 — Last Signal",
		"description": "Parry & dodge Gwi-nam until rescue arrives, then trigger the Emergency Siren.",
		"start_text": "Hold out for the rescue helicopter or weaken Gwi-nam, then hit the siren!",
		"complete_text": "Emergency siren trapped Gwi-nam in the horde — escaped Hyosan High!",
		"prerequisites": ["quest_ch9_prep"],
		"goal": {"type": "flag_set", "flags": ["cleared_act_3"]},
		"rewards": {"xp": 150},
		"unlock_flags": [],
	},

	# --- Side Quests (1 per chapter + Combat Mastery) ---
	{
		"id": "quest_side_ch1_student",
		"questline": "side_quests",
		"title": "Ch.1 Side — Under the Table",
		"description": "Help the trapped student out from under a canteen table.",
		"start_text": "Someone is pinned near the counter — check on them [E].",
		"complete_text": "Pulled the trapped student to safety.",
		"prerequisites": [],
		"goal": {"type": "flag_set", "flags": ["rescued_canteen_student"]},
		"rewards": {"xp": 40},
		"unlock_flags": [],
	},
	{
		"id": "quest_side_ch2_phone",
		"questline": "side_quests",
		"title": "Ch.2 Side — Dead Battery",
		"description": "Find a phone charger in Room 2-5 and check the abandoned phone in Room 2-4.",
		"start_text": "There might be useful messages on a classmate's phone.",
		"complete_text": "Read the warning about Gwi-nam locking the stairwell.",
		"prerequisites": ["quest_ch1_way_out"],
		"goal": {"type": "flag_set", "flags": ["found_phone_charger", "checked_abandoned_phone"]},
		"rewards": {"xp": 50},
		"unlock_flags": [],
	},
	{
		"id": "quest_side_ch3_bag",
		"questline": "side_quests",
		"title": "Ch.3 Side — Stolen Bag",
		"description": "Recover the stolen supply bag stashed on the upper lockers.",
		"start_text": "Gwi-nam stashed supplies on the high locker platform.",
		"complete_text": "Recovered the stolen bag and its medical supplies.",
		"prerequisites": ["quest_ch2_hold_room"],
		"goal": {"type": "flag_set", "flags": ["recovered_stolen_bag"]},
		"rewards": {"xp": 50},
		"unlock_flags": [],
	},
	{
		"id": "quest_side_ch4_closet",
		"questline": "side_quests",
		"title": "Ch.4 Side — Supply Closet",
		"description": "Rescue the student hiding in the Infirmary supply closet.",
		"start_text": "Listen for tapping inside the School Infirmary.",
		"complete_text": "Rescued the hiding student from the Infirmary closet.",
		"prerequisites": ["quest_ch3_bully"],
		"goal": {"type": "flag_set", "flags": ["rescued_clinic_student"]},
		"rewards": {"xp": 60},
		"unlock_flags": [],
	},
	{
		"id": "quest_side_ch5_serum",
		"questline": "side_quests",
		"title": "Ch.5 Side — Hambie Serum",
		"description": "Test a Hambie Serum sample: higher damage in exchange for infection risk.",
		"start_text": "High risk, high reward inside Lee Byeong-chan's lab.",
		"complete_text": "Survived the Hambie Serum spike.",
		"prerequisites": ["quest_ch4_first_aid"],
		"goal": {"type": "flag_set", "flags": ["used_hambie_serum"]},
		"rewards": {"xp": 60},
		"unlock_flags": [],
	},
	{
		"id": "quest_side_ch6_instrument",
		"questline": "side_quests",
		"title": "Ch.6 Side — Instrument Room",
		"description": "Free the student locked inside the Broadcasting / Instrument room.",
		"start_text": "Check the back of the Broadcasting Room before blasting the music.",
		"complete_text": "Freed the student trapped in the Instrument Room.",
		"prerequisites": ["quest_ch5_recordings"],
		"goal": {"type": "flag_set", "flags": ["rescued_music_student"]},
		"rewards": {"xp": 60},
		"unlock_flags": [],
	},
	{
		"id": "quest_side_ch7_medkit",
		"questline": "side_quests",
		"title": "Ch.7 Side — Dropped Med Kit",
		"description": "Detour into Security Storage on 3F to recover a dropped med kit.",
		"start_text": "Risky during the chase, but you'll need the healing for the rooftop.",
		"complete_text": "Recovered the emergency med kit from Security Storage.",
		"prerequisites": ["quest_ch6_broadcast"],
		"goal": {"type": "flag_set", "flags": ["recovered_dropped_medkit"]},
		"rewards": {"xp": 60},
		"unlock_flags": [],
	},
	{
		"id": "quest_side_ch8_classlist",
		"questline": "side_quests",
		"title": "Ch.8 Side — Class List",
		"description": "Collect Ms. Park Sun-hwa's class list inside Classroom 3-1.",
		"start_text": "Find out who from Class 2-5 is still unaccounted for.",
		"complete_text": "Recovered Ms. Park Sun-hwa's class roster.",
		"prerequisites": ["quest_ch7_hambie"],
		"goal": {"type": "flag_set", "flags": ["found_class_list"]},
		"rewards": {"xp": 60},
		"unlock_flags": [],
	},
	{
		"id": "quest_side_parry_master",
		"questline": "side_quests",
		"title": "Combat Mastery — Iron Guard",
		"description": "Successfully parry 3 enemy attacks using [L] / [X].",
		"start_text": "Wait for the red '!' lunge telegraph and parry to stun attackers.",
		"complete_text": "Your timing under pressure is razor sharp.",
		"prerequisites": [],
		"goal": {"type": "parry_count", "count": 3},
		"rewards": {"xp": 60},
		"unlock_flags": [],
	},
]

var _defs: Dictionary = {}
var _order: Array = []
var _states: Dictionary = {}
var _progress: Dictionary = {}
var _evaluating := false
var _reevaluate := false
var _slug_regex := RegEx.new()


func _ready() -> void:
	_slug_regex.compile("^[a-z][a-z0-9_]*$")
	_connect_modules()
	load_definitions(QUEST_DEFS)


func load_definitions(defs: Array) -> void:
	var candidates: Dictionary = {}
	var order: Array = []
	for raw in defs:
		var def := _normalize_def(raw)
		if def.is_empty():
			continue
		if candidates.has(def["id"]):
			push_error("QuestManager: duplicate quest id '%s'; ignored." % def["id"])
			continue
		candidates[def["id"]] = def
		order.append(def["id"])

	var resolved: Dictionary = {}
	var progressed := true
	while progressed:
		progressed = false
		for id in order:
			if resolved.has(id):
				continue
			var ok := true
			for pre in candidates[id]["prerequisites"]:
				if not resolved.has(pre):
					ok = false
					break
			if ok:
				resolved[id] = true
				progressed = true

	_defs.clear()
	_order.clear()
	for id in order:
		if resolved.has(id):
			_defs[id] = candidates[id]
			_order.append(id)
		else:
			push_error("QuestManager: quest '%s' dropped due to missing or cyclic prerequisite." % id)

	reset()


func _connect_modules() -> void:
	var sm := _autoload("SaveManager")
	if sm != null and sm.has_signal("unlock_flag_added"):
		sm.connect("unlock_flag_added", _on_unlock_flag_added)


func _on_unlock_flag_added(_flag: String) -> void:
	for id in _ids_in_state(STATE_IN_PROGRESS):
		if _states.get(id, STATE_INACTIVE) != STATE_IN_PROGRESS:
			continue
		var gtype := String(_defs[id]["goal"]["type"])
		if gtype == TYPE_FLAG_SET or gtype == TYPE_ROOM_VISIT:
			_check_progress(id)


func report_enemy_killed(enemy_id: String, scene_id: String = "") -> void:
	for id in _ids_in_state(STATE_IN_PROGRESS):
		if _states.get(id, STATE_INACTIVE) != STATE_IN_PROGRESS:
			continue
		var goal: Dictionary = _defs[id]["goal"]
		if goal["type"] != TYPE_KILL_COUNT:
			continue
		var req_scene := String(goal["scene_id"])
		if req_scene != "" and scene_id != req_scene:
			continue
		var wanted: Array = goal["enemy_ids"]
		if not wanted.is_empty() and not wanted.has(enemy_id):
			continue
		_add_progress(id, 1)


func report_parry(amount: int = 1) -> void:
	if amount <= 0:
		return
	for id in _ids_in_state(STATE_IN_PROGRESS):
		if _states.get(id, STATE_INACTIVE) != STATE_IN_PROGRESS:
			continue
		if _defs[id]["goal"]["type"] == TYPE_PARRY_COUNT:
			_add_progress(id, amount)


func report_event(event_id: String, amount: int = 1) -> void:
	if event_id.is_empty() or amount <= 0:
		return
	for id in _ids_in_state(STATE_IN_PROGRESS):
		if _states.get(id, STATE_INACTIVE) != STATE_IN_PROGRESS:
			continue
		var goal: Dictionary = _defs[id]["goal"]
		if goal["type"] == TYPE_CUSTOM_COUNT and String(goal["event_id"]) == event_id:
			_add_progress(id, amount)


func has_quest(quest_id: String) -> bool:
	return _defs.has(quest_id)


func get_state(quest_id: String) -> String:
	if not _defs.has(quest_id):
		return STATE_INACTIVE
	return String(_states.get(quest_id, STATE_INACTIVE))


func is_inactive(quest_id: String) -> bool:
	return get_state(quest_id) == STATE_INACTIVE


func is_in_progress(quest_id: String) -> bool:
	return get_state(quest_id) == STATE_IN_PROGRESS


func is_completed(quest_id: String) -> bool:
	return get_state(quest_id) == STATE_COMPLETED


func get_quest_ids(state: String = "") -> Array:
	if state == "":
		return _order.duplicate()
	return _ids_in_state(state)


func get_progress(quest_id: String) -> Dictionary:
	if not _defs.has(quest_id):
		return {"current": 0, "target": 0}
	var target := _target_of(quest_id)
	match get_state(quest_id):
		STATE_COMPLETED:
			return {"current": target, "target": target}
		STATE_IN_PROGRESS:
			return {"current": mini(_current_of(quest_id), target), "target": target}
	return {"current": 0, "target": target}


func get_quest_info(quest_id: String) -> Dictionary:
	if not _defs.has(quest_id):
		return {}
	var info: Dictionary = (_defs[quest_id] as Dictionary).duplicate(true)
	var p := get_progress(quest_id)
	info["state"] = get_state(quest_id)
	info["current"] = p["current"]
	info["target"] = p["target"]
	return info


func get_questline_ids() -> Array:
	var lines: Array = []
	for id in _order:
		var line: String = _defs[id]["questline"]
		if not lines.has(line):
			lines.append(line)
	return lines


func get_questline_quests(questline_id: String) -> Array:
	var result: Array = []
	for id in _order:
		if _defs[id]["questline"] == questline_id:
			result.append(id)
	return result


func is_questline_complete(questline_id: String) -> bool:
	var ids := get_questline_quests(questline_id)
	if ids.is_empty():
		return false
	for id in ids:
		if not is_completed(id):
			return false
	return true


func to_save_data() -> Dictionary:
	var states := {}
	var progress := {}
	for id in _order:
		var state := get_state(id)
		if state == STATE_INACTIVE:
			continue
		states[id] = state
		var gtype := String(_defs[id]["goal"]["type"])
		if state == STATE_IN_PROGRESS and gtype != TYPE_FLAG_SET and gtype != TYPE_ROOM_VISIT:
			progress[id] = int(_progress.get(id, 0))
	return {
		"version": SAVE_VERSION,
		"states": states,
		"progress": progress,
	}


func load_save_data(data: Dictionary) -> void:
	_states.clear()
	_progress.clear()

	var states: Variant = data.get("states", {})
	if states is Dictionary:
		for raw_id in states:
			var id := String(raw_id)
			var state := String(states[raw_id])
			if not _defs.has(id):
				continue
			if state == STATE_IN_PROGRESS or state == STATE_COMPLETED:
				_states[id] = state

	var progress: Variant = data.get("progress", {})
	if progress is Dictionary:
		for raw_id in progress:
			var id := String(raw_id)
			if _defs.has(id) and _states.get(id, "") == STATE_IN_PROGRESS:
				var gtype := String(_defs[id]["goal"]["type"])
				if gtype != TYPE_FLAG_SET and gtype != TYPE_ROOM_VISIT:
					_progress[id] = clampi(int(progress[raw_id]), 0, _target_of(id))

	for id in _order:
		if get_state(id) == STATE_IN_PROGRESS:
			_check_progress(id)
	_evaluate_unlocks()
	quests_changed.emit()


func reset() -> void:
	_states.clear()
	_progress.clear()
	_evaluate_unlocks()
	quests_changed.emit()


func debug_complete(quest_id: String) -> void:
	_complete(quest_id)


func _evaluate_unlocks() -> void:
	if _evaluating:
		_reevaluate = true
		return
	_evaluating = true
	var again := true
	while again:
		again = false
		_reevaluate = false
		for id in _order:
			if get_state(id) != STATE_INACTIVE:
				continue
			if _prerequisites_met(id):
				_activate(id)
				again = true
		if _reevaluate:
			again = true
	_evaluating = false


func _prerequisites_met(quest_id: String) -> bool:
	for pre in _defs[quest_id]["prerequisites"]:
		if get_state(pre) != STATE_COMPLETED:
			return false
	return true


func _activate(quest_id: String) -> void:
	_states[quest_id] = STATE_IN_PROGRESS
	_progress[quest_id] = 0
	quest_activated.emit(quest_id)
	quests_changed.emit()
	_check_progress(quest_id)


func _check_progress(quest_id: String) -> void:
	if get_state(quest_id) != STATE_IN_PROGRESS:
		return
	var gtype := String(_defs[quest_id]["goal"]["type"])
	var target := _target_of(quest_id)
	if gtype == TYPE_FLAG_SET or gtype == TYPE_ROOM_VISIT:
		var current := mini(_current_of(quest_id), target)
		if current != int(_progress.get(quest_id, -1)):
			_progress[quest_id] = current
			quest_progress_changed.emit(quest_id, current, target)
			quests_changed.emit()
	if target > 0 and _current_of(quest_id) >= target:
		_complete(quest_id)


func _add_progress(quest_id: String, amount: int) -> void:
	var target := _target_of(quest_id)
	var current := mini(int(_progress.get(quest_id, 0)) + amount, target)
	_progress[quest_id] = current
	quest_progress_changed.emit(quest_id, current, target)
	quests_changed.emit()
	if current >= target:
		_complete(quest_id)


func _complete(quest_id: String) -> void:
	if get_state(quest_id) != STATE_IN_PROGRESS:
		return
	_states[quest_id] = STATE_COMPLETED
	_progress[quest_id] = _target_of(quest_id)
	var def: Dictionary = _defs[quest_id]
	var summary := _grant_rewards(def)
	quest_completed.emit(quest_id)
	rewards_granted.emit(quest_id, summary)
	quests_changed.emit()
	if is_questline_complete(def["questline"]):
		questline_completed.emit(def["questline"])
	_evaluate_unlocks()


func _target_of(quest_id: String) -> int:
	var goal: Dictionary = _defs[quest_id]["goal"]
	var gtype := String(goal["type"])
	if gtype == TYPE_FLAG_SET:
		var total := (goal["flags"] as Array).size()
		var wanted := int(goal["count"])
		return mini(wanted, total) if wanted > 0 else total
	if gtype == TYPE_ROOM_VISIT:
		var total := (goal["room_ids"] as Array).size()
		var wanted := int(goal["count"])
		return mini(wanted, total) if wanted > 0 else total
	return int(goal["count"])


func _current_of(quest_id: String) -> int:
	var goal: Dictionary = _defs[quest_id]["goal"]
	var gtype := String(goal["type"])
	var sm := _autoload("SaveManager")
	if gtype == TYPE_FLAG_SET:
		if sm == null:
			return 0
		var n := 0
		for flag in goal["flags"]:
			if bool(sm.call("has_unlock_flag", String(flag))):
				n += 1
		return n
	if gtype == TYPE_ROOM_VISIT:
		if sm == null:
			return 0
		var n := 0
		for rid in goal["room_ids"]:
			if bool(sm.call("has_unlock_flag", "visited_" + String(rid))):
				n += 1
		return n
	return int(_progress.get(quest_id, 0))


func _grant_rewards(def: Dictionary) -> Dictionary:
	var summary := {"xp": 0, "powerups": [], "unlock_flags": []}
	var rewards: Dictionary = def["rewards"]
	var sm := _autoload("SaveManager")
	var xp := int(rewards.get("xp", 0))
	if xp > 0 and sm != null and sm.has_method("add_xp"):
		sm.call("add_xp", xp)
		summary["xp"] = xp
	for pid in rewards.get("powerups", []):
		if sm != null and bool(sm.call("unlock_powerup", String(pid))):
			summary["powerups"].append(String(pid))
	for flag in def["unlock_flags"]:
		if sm != null and bool(sm.call("add_unlock_flag", String(flag))):
			summary["unlock_flags"].append(String(flag))
	return summary


func _normalize_def(raw: Variant) -> Dictionary:
	if not (raw is Dictionary):
		return {}
	var id := String(raw.get("id", ""))
	if _slug_regex.search(id) == null or not id.begins_with(ID_PREFIX):
		push_error("QuestManager: invalid quest id '%s'." % id)
		return {}
	var title := String(raw.get("title", "")).strip_edges()
	var questline := String(raw.get("questline", "main_story"))
	if title.is_empty() or _slug_regex.search(questline) == null:
		return {}
	var prerequisites: Array = []
	for pre in _as_array(raw.get("prerequisites", [])):
		var pid := String(pre)
		if pid != id and not prerequisites.has(pid):
			prerequisites.append(pid)
	var goal := _normalize_goal(raw.get("goal"), id)
	if goal.is_empty():
		return {}
	var unlock_flags: Array = []
	for flag in _as_array(raw.get("unlock_flags", [])):
		var f := String(flag)
		if _slug_regex.search(f) != null and not unlock_flags.has(f):
			unlock_flags.append(f)
	var rraw: Dictionary = raw.get("rewards", {}) if raw.get("rewards") is Dictionary else {}
	return {
		"id": id,
		"questline": questline,
		"title": title,
		"description": String(raw.get("description", "")),
		"start_text": String(raw.get("start_text", "")),
		"complete_text": String(raw.get("complete_text", "")),
		"prerequisites": prerequisites,
		"goal": goal,
		"rewards": {
			"xp": maxi(0, int(rraw.get("xp", 0))),
			"powerups": _as_array(rraw.get("powerups", [])).duplicate(),
		},
		"unlock_flags": unlock_flags,
	}


func _normalize_goal(raw: Variant, ctx: String) -> Dictionary:
	if not (raw is Dictionary):
		return {}
	var gtype := String(raw.get("type", ""))
	if not QUEST_TYPES.has(gtype):
		push_error("QuestManager: '%s' invalid goal type '%s'." % [ctx, gtype])
		return {}
	var goal := {
		"type": gtype,
		"flags": _as_array(raw.get("flags", [])).duplicate(),
		"enemy_ids": _as_array(raw.get("enemy_ids", [])).duplicate(),
		"room_ids": _as_array(raw.get("room_ids", [])).duplicate(),
		"scene_id": String(raw.get("scene_id", "")),
		"event_id": String(raw.get("event_id", "")),
		"count": int(raw.get("count", 0)),
	}
	if (gtype == TYPE_KILL_COUNT or gtype == TYPE_PARRY_COUNT or gtype == TYPE_CUSTOM_COUNT) and int(goal["count"]) < 1:
		push_error("QuestManager: '%s' count must be >= 1." % ctx)
		return {}
	return goal


func _autoload(autoload_name: String) -> Node:
	return get_node_or_null("/root/" + autoload_name)


func _as_array(value: Variant) -> Array:
	return value if value is Array else []


func _ids_in_state(state: String) -> Array:
	var result: Array = []
	for id in _order:
		if get_state(id) == state:
			result.append(id)
	return result
