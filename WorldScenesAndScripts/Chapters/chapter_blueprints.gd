class_name ChapterBlueprints
extends RefCounted

const TERRAIN_SCENE := preload("res://WorldScenesAndScripts/Terrain/Terrain.tscn")
const ENEMY_SCENE := preload("res://WorldScenesAndScripts/Enemies/PatrolEnemy.tscn")
const DOOR_SCENE := preload("res://WorldScenesAndScripts/Interactables/RoomDoor.tscn")
const WEAPON_SCENE := preload("res://WorldScenesAndScripts/Interactables/WeaponPickup.tscn")
const CRATE_SCENE := preload("res://WorldScenesAndScripts/Interactables/BreakableCrate.tscn")
const PICKUP_SCENE := preload("res://WorldScenesAndScripts/PowerUps/DoubleJumpPickup.tscn")
const STORY_SCENE := preload("res://WorldScenesAndScripts/Interactables/StoryInteractable.tscn")
const LURE_SCENE := preload("res://WorldScenesAndScripts/Interactables/SoundLure.tscn")
const CHECKPOINT_SCENE := preload("res://WorldScenesAndScripts/Interactables/CheckpointStation.tscn")
const BENCH_SCENE := preload("res://WorldScenesAndScripts/Interactables/CraftingBench.tscn")
const LOCKDOWN_SCENE := preload("res://WorldScenesAndScripts/Interactables/WaveLockdown.tscn")
const WING_BG_SCRIPT := preload("res://WorldScenesAndScripts/2_Act2/school_wing_backdrop.gd")
const ROOM_BG_SCRIPT := preload("res://WorldScenesAndScripts/Interactables/room_interior_backdrop.gd")


static func get_blueprint(chapter_id: String) -> Dictionary:
	return _CHAPTERS.get(chapter_id, {})


static func get_extension(ext_id: String) -> Dictionary:
	return _EXTENSIONS.get(ext_id, {})


static func build_extension(stage_root: Node2D, ext_id: String) -> void:
	var cfg := get_extension(ext_id)
	if cfg.is_empty() or stage_root == null:
		return
	populate_stage(stage_root, cfg, true)


static func populate_stage(root: Node2D, cfg: Dictionary, is_extension: bool = false) -> void:
	var floor_y: float = float(cfg.get("floor_y", 500.0))
	var terrain_group := root.get_node_or_null("TerrainGroup")
	if terrain_group == null:
		terrain_group = Node2D.new()
		terrain_group.name = "TerrainGroup"
		root.add_child(terrain_group)

	if not is_extension:
		var corridor_len: float = float(cfg.get("corridor_length", 6400.0))
		var bg := root.get_node_or_null("SchoolWingBackdrop")
		if bg == null:
			bg = Node2D.new()
			bg.name = "SchoolWingBackdrop"
			bg.set_script(WING_BG_SCRIPT)
			root.add_child(bg)
		bg.set("wall_right", corridor_len + 320.0)
		bg.set("wing_style", String(cfg.get("wing_style", "hallways")))
		var labels: Array = []
		for r in cfg.get("rooms", []):
			labels.append({"x": float(r["door_x"]), "y": 286.0, "text": String(r["title"])})
		labels.append({"x": corridor_len - 180.0, "y": 336.0, "text": String(cfg.get("exit_sign", "EXIT ->"))})
		bg.set("custom_labels", labels)

		var fx := 100.0
		while fx <= corridor_len - 100.0:
			_add_terrain(terrain_group, Vector2(fx, floor_y))
			fx += 200.0
		_add_wall(terrain_group, Vector2(-20.0, floor_y - 240.0), Vector2(40.0, 520.0))
		_add_wall(terrain_group, Vector2(corridor_len + 20.0, floor_y - 240.0), Vector2(40.0, 520.0))
	else:
		var fstart: float = float(cfg.get("floor_start", 3800.0))
		var fend: float = float(cfg.get("floor_end", 6400.0))
		var fx := fstart
		while fx <= fend:
			_add_terrain(terrain_group, Vector2(fx, floor_y))
			fx += 200.0
		_add_wall(terrain_group, Vector2(fend + 120.0, floor_y - 240.0), Vector2(40.0, 520.0))

	for plat in cfg.get("platforms", []):
		_add_terrain(terrain_group, Vector2(float(plat[0]), float(plat[1])))

	# Build accessible side rooms cleanly separated along X at the same Y horizon
	var rx: float = float(cfg.get("room_start_x", 9200.0))
	for r in cfg.get("rooms", []):
		var rbg := Node2D.new()
		rbg.position = Vector2(rx, floor_y - 500.0)
		rbg.z_index = -10
		rbg.set_script(ROOM_BG_SCRIPT)
		rbg.set("room_width", 760.0)
		rbg.set("room_title", String(r["title"]))
		rbg.set("theme", String(r.get("theme", "classroom")))
		root.add_child(rbg)

		for tile_off in [100.0, 300.0, 500.0, 700.0]:
			_add_terrain(terrain_group, Vector2(rx + tile_off, floor_y))
		_add_terrain(terrain_group, Vector2(rx + 420.0, floor_y - 82.0))
		_add_wall(terrain_group, Vector2(rx - 10.0, floor_y - 160.0), Vector2(20.0, 340.0))
		_add_wall(terrain_group, Vector2(rx + 770.0, floor_y - 160.0), Vector2(20.0, 340.0))

		var entry := DOOR_SCENE.instantiate()
		entry.name = "Door_" + String(r["id"])
		entry.position = Vector2(float(r["door_x"]), floor_y - 40.0)
		entry.set("room_id", String(r["id"]))
		entry.set("prompt_label", "Enter " + String(r["title"]))
		entry.set("enter_toast", "Entered " + String(r["title"]))
		root.add_child(entry)

		var exit_door := DOOR_SCENE.instantiate()
		exit_door.name = "Exit_" + String(r["id"])
		exit_door.position = Vector2(rx + 90.0, floor_y - 40.0)
		exit_door.set("is_exit_door", true)
		exit_door.set("prompt_label", "Exit to Corridor")
		exit_door.set("enter_toast", "Returned to Wing")
		root.add_child(exit_door)

		entry.set("target_door_path", entry.get_path_to(exit_door))
		exit_door.set("target_door_path", exit_door.get_path_to(entry))

		for e in r.get("enemies", []):
			_spawn_enemy(root, String(e["id"]), Vector2(rx + float(e["x"]), floor_y - 30.0))
		for w in r.get("weapons", []):
			_spawn_weapon(root, String(w["id"]), Vector2(rx + float(w["x"]), floor_y - 30.0))
		for c in r.get("crates", []):
			_spawn_crate(root, c, Vector2(rx + float(c["x"]), floor_y - 30.0))
		for p in r.get("pickups", []):
			_spawn_pickup(root, String(p["id"]), Vector2(rx + float(p["x"]), floor_y - 30.0))
		for item in r.get("items", []):
			_spawn_story_item(root, item, Vector2(rx + float(item["x"]), floor_y - 34.0))

		rx += 1200.0

	# Corridor checkpoints, crafting benches, wave lockdowns, lures, enemies, props
	for cp in cfg.get("checkpoints", []):
		var node := CHECKPOINT_SCENE.instantiate()
		node.position = Vector2(float(cp["x"]), floor_y - 26.0)
		node.set("checkpoint_id", String(cp["id"]))
		node.set("checkpoint_label", String(cp["label"]))
		root.add_child(node)

	for bx in cfg.get("benches", []):
		var bench := BENCH_SCENE.instantiate()
		bench.position = Vector2(float(bx), floor_y - 26.0)
		root.add_child(bench)

	for wl in cfg.get("lockdowns", []):
		var lock := LOCKDOWN_SCENE.instantiate()
		lock.position = Vector2(float(wl["x"]), floor_y - 55.0)
		lock.set("lockdown_id", String(wl["id"]))
		lock.set("lockdown_title", String(wl["title"]))
		lock.set("trigger_flag", String(wl.get("flag", "")))
		lock.set("quest_event_id", String(wl.get("event", "")))
		var waves: Array[int] = []
		for cnt in wl.get("waves", [3, 4]):
			waves.append(int(cnt))
		lock.set("wave_counts", waves)
		root.add_child(lock)

	for lx in cfg.get("lures", []):
		var lure := LURE_SCENE.instantiate()
		lure.position = Vector2(float(lx), floor_y - 32.0)
		root.add_child(lure)

	for e in cfg.get("enemies", []):
		_spawn_enemy(root, String(e["id"]), Vector2(float(e["x"]), floor_y - 30.0))
	for w in cfg.get("weapons", []):
		_spawn_weapon(root, String(w["id"]), Vector2(float(w["x"]), floor_y - 30.0))
	for c in cfg.get("crates", []):
		_spawn_crate(root, c, Vector2(float(c["x"]), float(c.get("y", floor_y - 30.0))))
	for p in cfg.get("pickups", []):
		_spawn_pickup(root, String(p["id"]), Vector2(float(p["x"]), float(p.get("y", floor_y - 32.0))))
	for item in cfg.get("items", []):
		_spawn_story_item(root, item, Vector2(float(item["x"]), floor_y - 34.0))


static func _add_terrain(parent: Node, pos: Vector2) -> void:
	var t := TERRAIN_SCENE.instantiate()
	t.position = pos
	parent.add_child(t)


static func _add_wall(parent: Node, pos: Vector2, sz: Vector2) -> void:
	var wall := StaticBody2D.new()
	wall.collision_layer = 1
	wall.collision_mask = 0
	wall.position = pos
	var col := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = sz
	col.shape = shape
	wall.add_child(col)
	parent.add_child(wall)


static func _spawn_enemy(parent: Node, eid: String, pos: Vector2) -> void:
	var e := ENEMY_SCENE.instantiate()
	e.position = pos
	e.set("enemy_id", eid)
	parent.add_child(e)


static func _spawn_weapon(parent: Node, wid: String, pos: Vector2) -> void:
	var w := WEAPON_SCENE.instantiate()
	w.position = pos
	w.set("weapon_id", wid)
	parent.add_child(w)


static func _spawn_crate(parent: Node, c: Dictionary, pos: Vector2) -> void:
	var cr := CRATE_SCENE.instantiate()
	cr.position = pos
	if c.has("drop_weapon_id"):
		cr.set("drop_weapon_id", String(c["drop_weapon_id"]))
	if c.has("drop_powerup_id"):
		cr.set("drop_powerup_id", String(c["drop_powerup_id"]))
	parent.add_child(cr)


static func _spawn_pickup(parent: Node, pid: String, pos: Vector2) -> void:
	var p := PICKUP_SCENE.instantiate()
	p.position = pos
	p.set("powerup_id", pid)
	parent.add_child(p)


static func _spawn_story_item(parent: Node, item: Dictionary, pos: Vector2) -> void:
	var si := STORY_SCENE.instantiate()
	si.position = pos
	for k in item.keys():
		if k == "x":
			continue
		if k == "required_flags":
			si.set(k, PackedStringArray(item[k]))
		else:
			si.set(k, item[k])
	parent.add_child(si)


const _EXTENSIONS := {
	"act_1_ext": {
		"floor_y": 500.0,
		"floor_start": 3800.0,
		"floor_end": 5500.0,
		"room_start_x": 7400.0,
		"platforms": [[4120, 410], [4720, 400], [5200, 410]],
		"checkpoints": [
			{"id": "ch1_kitchen", "x": 4320, "label": "Kitchen Safe Corner"},
			{"id": "ch1_vestibule", "x": 5160, "label": "East Vestibule"},
		],
		"benches": [4390],
		"lockdowns": [
			{"id": "ch1_holdout", "x": 4820, "title": "Canteen Shutter Holdout", "flag": "lockdown_ch1_cleared", "waves": [3, 4]},
		],
		"lures": [4600],
		"enemies": [
			{"id": "enemy_patrol", "x": 3960}, {"id": "enemy_zombie", "x": 4280},
			{"id": "enemy_patrol", "x": 4680}, {"id": "enemy_zombie", "x": 5060},
			{"id": "enemy_patrol", "x": 5340},
		],
		"crates": [
			{"x": 4120, "y": 382, "drop_powerup_id": "powerup_painkillers"},
			{"x": 4720, "y": 372, "drop_weapon_id": "weapon_chair"},
			{"x": 5200, "y": 382, "drop_powerup_id": "powerup_first_aid"},
		],
		"weapons": [{"id": "weapon_mop", "x": 3880}],
		"items": [
			{"x": 5300, "interact_id": "east_barricade", "prompt_label": "Barricade East Doors", "flag_to_set": "canteen_barricaded", "toast_message": "Canteen East Doors Barricaded! Push to the Exit!", "icon_style": "barricade", "xp_reward": 30},
		],
		"rooms": [
			{"id": "kitchen_cold", "title": "COLD STORAGE", "door_x": 3920, "theme": "pantry", "enemies": [{"id": "enemy_patrol", "x": 380}], "pickups": [{"id": "powerup_energy_drink", "x": 540}], "crates": [{"x": 460}]},
			{"id": "dish_pit", "title": "DISHWASH BAY", "door_x": 4180, "theme": "pantry", "enemies": [{"id": "enemy_zombie", "x": 400}], "weapons": [{"id": "weapon_knife", "x": 560}], "crates": [{"x": 280, "drop_powerup_id": "powerup_painkillers"}]},
			{"id": "staff_break", "title": "STAFF BREAKROOM", "door_x": 4520, "theme": "classroom", "enemies": [{"id": "enemy_patrol", "x": 340}, {"id": "enemy_zombie", "x": 540}], "pickups": [{"id": "powerup_first_aid", "x": 620}]},
			{"id": "janitor_canteen", "title": "CANTEEN JANITOR", "door_x": 5020, "theme": "pantry", "weapons": [{"id": "weapon_mop", "x": 240}], "crates": [{"x": 440, "drop_powerup_id": "powerup_energy_drink"}]},
			{"id": "east_vestibule", "title": "EAST VESTIBULE", "door_x": 5360, "theme": "classroom", "enemies": [{"id": "enemy_zombie", "x": 460}], "crates": [{"x": 320, "drop_powerup_id": "powerup_first_aid"}]},
		],
	},
	"act_3_ext": {
		"floor_y": 600.0,
		"floor_start": 2500.0,
		"floor_end": 3600.0,
		"room_start_x": 4600.0,
		"platforms": [[2680, 505], [3120, 495]],
		"checkpoints": [
			{"id": "ch9_roof_west", "x": 1160, "label": "Rooftop Parapet"},
			{"id": "ch9_helipad_east", "x": 2740, "label": "East Helicopter Apron"},
		],
		"benches": [2660],
		"lures": [2980],
		"crates": [
			{"x": 2680, "y": 478, "drop_powerup_id": "powerup_first_aid"},
			{"x": 3120, "y": 468, "drop_weapon_id": "weapon_knife"},
			{"x": 3340, "y": 570, "drop_powerup_id": "powerup_energy_drink"},
		],
		"rooms": [
			{"id": "rooftop_shed_w", "title": "UTILITY SHED", "door_x": 2520, "theme": "pantry", "enemies": [{"id": "enemy_zombie", "x": 420}], "pickups": [{"id": "powerup_first_aid", "x": 580}], "weapons": [{"id": "weapon_chair", "x": 260}]},
			{"id": "water_tower_shed", "title": "WATER TOWER PUMP", "door_x": 3220, "theme": "lab", "enemies": [{"id": "enemy_hambie", "x": 460}], "crates": [{"x": 600, "drop_powerup_id": "powerup_painkillers"}]},
		],
	},
}


const _CHAPTERS := {
	"ch_2": {
		"title": "Ch.2 — Locked In",
		"objective": "Ch.2 Locked In: Search Classrooms, Clear Hallway Lockdown, Reach Stairs",
		"wing_style": "hallways",
		"corridor_length": 6400.0,
		"exit_sign": "CH.3 EAST WING ->",
		"next_scene": "ch_3",
		"clear_flags": ["cleared_ch_2"],
		"unlock_skill": "skill_parry",
		"unlock_skill_name": "Iron Parry (Wider Counter Window & Higher Riposte DMG)",
		"exit_requires": ["lockdown_ch2_cleared"],
		"exit_missing_toast": "Clear the 2F Corridor Lockdown before moving East!",
		"hint_text": "Search Room 2-5, 2-4, and the Faculty Room for supplies, then survive the corridor lockdown.",
		"platforms": [[920, 405], [1860, 405], [3120, 395], [5080, 405]],
		"checkpoints": [
			{"id": "ch2_mid", "x": 2240, "label": "2F Lockers Alcove"},
			{"id": "ch2_east", "x": 4760, "label": "Faculty Junction"},
		],
		"benches": [2310],
		"lockdowns": [
			{"id": "ch2_corridor", "x": 3880, "title": "2F Corridor Lockdown", "flag": "lockdown_ch2_cleared", "waves": [3, 4, 4]},
		],
		"lures": [3560],
		"weapons": [{"id": "weapon_mop", "x": 240}, {"id": "weapon_chair", "x": 2920}],
		"pickups": [{"id": "powerup_double_jump", "x": 1860, "y": 370}, {"id": "powerup_first_aid", "x": 5080, "y": 370}],
		"crates": [
			{"x": 920, "y": 376, "drop_powerup_id": "powerup_painkillers"},
			{"x": 3120, "y": 366, "drop_weapon_id": "weapon_knife"},
			{"x": 5640, "y": 470, "drop_powerup_id": "powerup_first_aid"},
		],
		"enemies": [
			{"id": "enemy_patrol", "x": 760}, {"id": "enemy_zombie", "x": 1460},
			{"id": "enemy_patrol", "x": 2680}, {"id": "enemy_zombie", "x": 3340},
			{"id": "enemy_zombie", "x": 4420}, {"id": "enemy_patrol", "x": 5400},
			{"id": "enemy_hambie", "x": 5920},
		],
		"rooms": [
			{"id": "room_2_5", "title": "CLASSROOM 2-5", "door_x": 520, "theme": "classroom", "enemies": [{"id": "enemy_zombie", "x": 320}], "weapons": [{"id": "weapon_chair", "x": 200}], "items": [{"x": 560, "interact_id": "phone_charger", "prompt_label": "Take Phone Charger", "flag_to_set": "found_phone_charger", "toast_message": "Took classmate's phone charger!", "icon_style": "phone", "xp_reward": 25}]},
			{"id": "room_2_4", "title": "CLASSROOM 2-4", "door_x": 1280, "theme": "classroom", "enemies": [{"id": "enemy_zombie", "x": 360}, {"id": "enemy_patrol", "x": 560}], "crates": [{"x": 460, "drop_powerup_id": "powerup_energy_drink"}], "items": [{"x": 620, "interact_id": "abandoned_phone", "prompt_label": "Inspect Abandoned Phone", "flag_to_set": "checked_abandoned_phone", "toast_message": "Checked messages: Gwi-nam took the East Stairwell key!", "icon_style": "phone", "xp_reward": 25}]},
			{"id": "room_2_3", "title": "CLASSROOM 2-3", "door_x": 1960, "theme": "classroom", "enemies": [{"id": "enemy_patrol", "x": 360}], "pickups": [{"id": "powerup_first_aid", "x": 560}]},
			{"id": "av_closet", "title": "AV STORAGE", "door_x": 2980, "theme": "pantry", "enemies": [{"id": "enemy_zombie", "x": 440}], "crates": [{"x": 300, "drop_powerup_id": "powerup_painkillers"}, {"x": 580}]},
			{"id": "counselor_office", "title": "COUNSELOR OFFICE", "door_x": 4960, "theme": "infirmary", "enemies": [{"id": "enemy_zombie", "x": 420}], "pickups": [{"id": "powerup_first_aid", "x": 600}]},
			{"id": "faculty_room", "title": "FACULTY ROOM", "door_x": 5720, "theme": "classroom", "enemies": [{"id": "enemy_hambie", "x": 480}], "weapons": [{"id": "weapon_knife", "x": 220}], "crates": [{"x": 620, "drop_powerup_id": "powerup_energy_drink"}]},
		],
	},
	"ch_3": {
		"title": "Ch.3 — The Bully",
		"objective": "Ch.3 The Bully: Confront Gwi-nam, Find Stairwell Key, Defeat Gwi-nam",
		"wing_style": "hallways",
		"corridor_length": 6800.0,
		"exit_sign": "INFIRMARY WING ->",
		"next_scene": "ch_4",
		"clear_flags": ["cleared_ch_3", "cleared_act_2_hallways"],
		"unlock_skill": "skill_med_kit_plus",
		"unlock_skill_name": "Field Triage (+50% Healing from Medkits & Pickups)",
		"exit_requires": ["seen_gwinam_shakedown", "found_stairwell_key"],
		"exit_missing_toast": "Face Gwi-nam and recover the Stairwell Key in Teachers Lounge first!",
		"hint_text": "Parry Gwi-nam's red lunge with [L], grab the Stairwell Key inside Teachers Lounge, and search Locker Annex.",
		"platforms": [[1080, 400], [2240, 395], [3240, 395], [5160, 405]],
		"checkpoints": [
			{"id": "ch3_mid", "x": 2440, "label": "East Locker Landing"},
			{"id": "ch3_preboss", "x": 5000, "label": "Stairwell Anteroom"},
		],
		"benches": [2520],
		"lockdowns": [
			{"id": "ch3_ambush", "x": 3880, "title": "Bully Gang Ambush", "flag": "lockdown_ch3_cleared", "waves": [3, 4]},
		],
		"lures": [3100],
		"weapons": [{"id": "weapon_chair", "x": 320}, {"id": "weapon_knife", "x": 4900}],
		"pickups": [{"id": "powerup_first_aid", "x": 1080, "y": 370}, {"id": "powerup_energy_drink", "x": 5160, "y": 370}],
		"crates": [{"x": 2240, "y": 368, "drop_powerup_id": "powerup_painkillers"}, {"x": 6200, "y": 470, "drop_powerup_id": "powerup_first_aid"}],
		"enemies": [
			{"id": "enemy_zombie", "x": 860}, {"id": "enemy_patrol", "x": 1680},
			{"id": "enemy_zombie", "x": 2920}, {"id": "enemy_zombie", "x": 4560},
			{"id": "enemy_gwinam_bully", "x": 5540}, {"id": "enemy_hambie", "x": 6120},
		],
		"items": [
			{"x": 1440, "interact_id": "gwinam_shakedown", "prompt_label": "Confront Gwi-nam", "flag_to_set": "seen_gwinam_shakedown", "toast_message": "Gwi-nam mocked your group and pocketed a spare key — press forward!", "cutscene_id": "ch3_shakedown", "icon_style": "barricade", "xp_reward": 35},
		],
		"rooms": [
			{"id": "student_council", "title": "STUDENT COUNCIL", "door_x": 560, "theme": "classroom", "enemies": [{"id": "enemy_patrol", "x": 360}], "crates": [{"x": 540, "drop_powerup_id": "powerup_painkillers"}]},
			{"id": "lockers_east", "title": "LOCKER ANNEX", "door_x": 1820, "theme": "pantry", "enemies": [{"id": "enemy_zombie", "x": 380}], "items": [{"x": 580, "interact_id": "stolen_bag", "prompt_label": "Recover Stolen Bag", "flag_to_set": "recovered_stolen_bag", "toast_message": "Recovered stolen medical bag!", "heal_amount": 35, "icon_style": "medkit", "xp_reward": 40}]},
			{"id": "discipline_office", "title": "DISCIPLINE OFFICE", "door_x": 2800, "theme": "classroom", "enemies": [{"id": "enemy_zombie", "x": 340}, {"id": "enemy_hambie", "x": 560}], "weapons": [{"id": "weapon_knife", "x": 220}]},
			{"id": "faculty_east", "title": "TEACHERS LOUNGE", "door_x": 4380, "theme": "classroom", "enemies": [{"id": "enemy_hambie", "x": 400}], "items": [{"x": 620, "interact_id": "stairwell_key", "prompt_label": "Take Stairwell Key", "flag_to_set": "found_stairwell_key", "toast_message": "Found the East Stairwell Key!", "icon_style": "key", "xp_reward": 45}]},
			{"id": "book_storage", "title": "BOOK STORAGE", "door_x": 5300, "theme": "pantry", "crates": [{"x": 340, "drop_powerup_id": "powerup_first_aid"}, {"x": 540}]},
			{"id": "stairwell_landing", "title": "STAIRWELL ROOM", "door_x": 6020, "theme": "classroom", "enemies": [{"id": "enemy_zombie", "x": 440}], "pickups": [{"id": "powerup_energy_drink", "x": 620}]},
		],
	},
	"ch_4": {
		"title": "Ch.4 — First Aid",
		"objective": "Ch.4 First Aid: Treat Injured Student in Infirmary & Survive Blood Scent",
		"wing_style": "clinic",
		"corridor_length": 6800.0,
		"exit_sign": "SCIENCE WING ->",
		"next_scene": "ch_5",
		"clear_flags": ["cleared_ch_4"],
		"unlock_skill": "skill_noise_lure",
		"unlock_skill_name": "Sonic Overdrive (+3s Lure Duration)",
		"exit_requires": ["visited_infirmary", "treated_injured_student"],
		"exit_missing_toast": "Visit the School Infirmary and treat the injured student first!",
		"hint_text": "Enter the School Infirmary, treat the bleeding student at the medicine cabinet, and clear the blood-scent lockdown.",
		"platforms": [[1020, 405], [2040, 395], [3520, 400], [5200, 405]],
		"checkpoints": [
			{"id": "ch4_clinic", "x": 2360, "label": "Clinic Reception"},
			{"id": "ch4_east", "x": 4880, "label": "East Triage Hall"},
		],
		"benches": [2440],
		"lockdowns": [
			{"id": "ch4_blood_wave", "x": 4140, "title": "Blood-Scent Siege", "flag": "lockdown_ch4_cleared", "waves": [3, 4, 4]},
		],
		"lures": [3920],
		"weapons": [{"id": "weapon_mop", "x": 260}, {"id": "weapon_chair", "x": 3340}],
		"pickups": [{"id": "powerup_first_aid", "x": 2040, "y": 366}],
		"crates": [{"x": 1020, "y": 376, "drop_powerup_id": "powerup_painkillers"}, {"x": 5200, "y": 376, "drop_weapon_id": "weapon_knife"}],
		"enemies": [
			{"id": "enemy_zombie", "x": 820}, {"id": "enemy_patrol", "x": 1640},
			{"id": "enemy_zombie", "x": 3040}, {"id": "enemy_hambie", "x": 4620},
			{"id": "enemy_zombie", "x": 5620}, {"id": "enemy_hambie", "x": 6180},
		],
		"rooms": [
			{"id": "infirmary", "title": "SCHOOL INFIRMARY", "door_x": 760, "theme": "infirmary", "enemies": [{"id": "enemy_zombie", "x": 420}], "items": [{"x": 580, "interact_id": "treat_student", "prompt_label": "Treat Injured Student", "flag_to_set": "treated_injured_student", "toast_message": "Bandaged wounds — infected swarm outside!", "heal_amount": 30, "spawn_wave_zombies": 2, "icon_style": "medkit", "xp_reward": 50}]},
			{"id": "triage_bay", "title": "TRIAGE BAY", "door_x": 1520, "theme": "infirmary", "enemies": [{"id": "enemy_patrol", "x": 340}], "crates": [{"x": 540, "drop_powerup_id": "powerup_first_aid"}]},
			{"id": "supply_closet", "title": "SUPPLY CLOSET", "door_x": 2740, "theme": "pantry", "items": [{"x": 480, "interact_id": "clinic_student", "prompt_label": "Rescue Hiding Student", "flag_to_set": "rescued_clinic_student", "toast_message": "Guided student to safety behind the desk!", "icon_style": "student", "xp_reward": 40}], "pickups": [{"id": "powerup_painkillers", "x": 640}]},
			{"id": "isolation_ward", "title": "ISOLATION WARD", "door_x": 3440, "theme": "infirmary", "enemies": [{"id": "enemy_hambie", "x": 460}], "weapons": [{"id": "weapon_knife", "x": 220}]},
			{"id": "records_office", "title": "HEALTH RECORDS", "door_x": 5120, "theme": "classroom", "enemies": [{"id": "enemy_zombie", "x": 360}], "crates": [{"x": 560, "drop_powerup_id": "powerup_energy_drink"}]},
			{"id": "nurse_pantry", "title": "NURSE STORAGE", "door_x": 5920, "theme": "pantry", "pickups": [{"id": "powerup_first_aid", "x": 500}], "crates": [{"x": 300}]},
		],
	},
	"ch_5": {
		"title": "Ch.5 — The Recordings",
		"objective": "Ch.5 Recordings: Restore Lab Power, Gather 3 Tapes, Use Sound Lure",
		"wing_style": "labs",
		"corridor_length": 7200.0,
		"exit_sign": "BROADCAST WING ->",
		"next_scene": "ch_6",
		"clear_flags": ["cleared_ch_5"],
		"unlock_skill": "skill_iron_lungs",
		"unlock_skill_name": "Iron Lungs (-28% Dodge Cost & Faster Stamina Regen)",
		"exit_requires": ["restored_lab_power", "found_recording_1", "found_recording_2", "seen_virus_recording", "used_sound_lure"],
		"exit_missing_toast": "Restore Power, gather all 3 Byeong-chan recordings, and trigger a Sound Lure!",
		"hint_text": "Flip the breaker in Power Breaker Room first, then collect Tapes 1–3 across the lab rooms and hit a PA Speaker [E].",
		"platforms": [[1120, 405], [2280, 395], [3740, 395], [5560, 405]],
		"checkpoints": [
			{"id": "ch5_lab_west", "x": 2500, "label": "Lab Corridor North"},
			{"id": "ch5_lab_east", "x": 5180, "label": "Specimen Airlock"},
		],
		"benches": [2580],
		"lockdowns": [
			{"id": "ch5_alarm", "x": 4520, "title": "Lab Security Lockdown", "flag": "lockdown_ch5_cleared", "waves": [3, 4, 5]},
		],
		"lures": [4220],
		"weapons": [{"id": "weapon_chair", "x": 280}, {"id": "weapon_knife", "x": 3740}],
		"pickups": [{"id": "powerup_energy_drink", "x": 1120, "y": 374}],
		"crates": [{"x": 2280, "y": 366, "drop_powerup_id": "powerup_painkillers"}, {"x": 5560, "y": 376, "drop_powerup_id": "powerup_first_aid"}],
		"enemies": [
			{"id": "enemy_patrol", "x": 900}, {"id": "enemy_zombie", "x": 1820},
			{"id": "enemy_hambie", "x": 3240}, {"id": "enemy_zombie", "x": 4960},
			{"id": "enemy_hambie", "x": 6020}, {"id": "enemy_zombie", "x": 6540},
		],
		"rooms": [
			{"id": "server_closet", "title": "POWER BREAKER ROOM", "door_x": 620, "theme": "lab", "enemies": [{"id": "enemy_patrol", "x": 360}], "items": [{"x": 580, "interact_id": "lab_breaker", "prompt_label": "Restore Lab Power", "flag_to_set": "restored_lab_power", "toast_message": "Lab backup power restored! Terminals online.", "icon_style": "console", "xp_reward": 35}]},
			{"id": "chem_prep", "title": "CHEM PREP", "door_x": 1460, "theme": "lab", "enemies": [{"id": "enemy_zombie", "x": 400}], "items": [{"x": 600, "interact_id": "rec_1", "prompt_label": "Play Recording #1", "flag_to_set": "found_recording_1", "required_flags": ["restored_lab_power"], "missing_req_toast": "Restore Lab Power first!", "toast_message": "Recording #1: The virus mutates adrenaline under extreme fear.", "icon_style": "tape", "xp_reward": 30}]},
			{"id": "bio_specimens", "title": "BIOLOGY SPECIMENS", "door_x": 2920, "theme": "lab", "enemies": [{"id": "enemy_hambie", "x": 440}], "items": [{"x": 620, "interact_id": "rec_2", "prompt_label": "Play Recording #2", "flag_to_set": "found_recording_2", "required_flags": ["restored_lab_power"], "missing_req_toast": "Restore Lab Power first!", "toast_message": "Recording #2: Mice followed ultrasonic speakers across the cage!", "icon_style": "tape", "xp_reward": 30}]},
			{"id": "science_lab", "title": "SCIENCE LAB", "door_x": 3920, "theme": "lab", "enemies": [{"id": "enemy_zombie", "x": 340}, {"id": "enemy_hambie", "x": 560}], "items": [{"x": 620, "interact_id": "rec_3", "prompt_label": "Inspect Jonas Terminal", "flag_to_set": "seen_virus_recording", "required_flags": ["restored_lab_power"], "missing_req_toast": "Restore Lab Power first!", "toast_message": "Recording #3: Asymptomatic 'Hambies' keep human cunning. Watch out for Gwi-nam!", "icon_style": "console", "xp_reward": 45}]},
			{"id": "darkroom", "title": "PHOTO DARKROOM", "door_x": 5000, "theme": "pantry", "crates": [{"x": 400, "drop_powerup_id": "powerup_first_aid"}]},
			{"id": "observation_deck", "title": "OBSERVATION BAY", "door_x": 5840, "theme": "lab", "enemies": [{"id": "enemy_zombie", "x": 420}], "weapons": [{"id": "weapon_knife", "x": 580}]},
			{"id": "archive_lab", "title": "RESEARCH ARCHIVE", "door_x": 6440, "theme": "lab", "pickups": [{"id": "powerup_hambie_serum", "x": 540}], "crates": [{"x": 320, "drop_powerup_id": "powerup_first_aid"}]},
		],
	},
	"ch_6": {
		"title": "Ch.6 — Turn Up the Volume",
		"objective": "Ch.6 Broadcast: Find Speaker, Cable, Battery -> Activate Broadcast Console",
		"wing_style": "music",
		"corridor_length": 7200.0,
		"exit_sign": "3F STAIRWELL ->",
		"next_scene": "ch_7",
		"clear_flags": ["cleared_ch_6", "cleared_act_2_labs"],
		"unlock_skill": "skill_adrenaline",
		"unlock_skill_name": "Desperate Grit (Adrenaline triggers <40% HP & +35% DMG)",
		"exit_requires": ["found_speaker", "found_cable", "found_battery", "broadcast_music_active"],
		"exit_missing_toast": "Assemble Speaker, Cable, & Battery in Broadcasting Room to draw the horde!",
		"hint_text": "Collect Speaker (Band Practice), Cable (Stage Props), and Battery (AV Booth), then activate Broadcasting Room!",
		"platforms": [[960, 405], [2180, 395], [3620, 400], [5460, 405]],
		"checkpoints": [
			{"id": "ch6_music_w", "x": 2440, "label": "Music Corridor"},
			{"id": "ch6_stage_e", "x": 5240, "label": "Auditorium Backstage"},
		],
		"benches": [2520],
		"lockdowns": [
			{"id": "ch6_auditorium", "x": 4360, "title": "Broadcast Holdout", "flag": "lockdown_ch6_cleared", "waves": [4, 4, 5]},
		],
		"lures": [6020],
		"weapons": [{"id": "weapon_mop", "x": 280}, {"id": "weapon_knife", "x": 4960}],
		"crates": [{"x": 960, "y": 376, "drop_powerup_id": "powerup_first_aid"}, {"x": 3620, "y": 372, "drop_weapon_id": "weapon_chair"}],
		"enemies": [
			{"id": "enemy_zombie", "x": 860}, {"id": "enemy_patrol", "x": 1680},
			{"id": "enemy_hambie", "x": 3040}, {"id": "enemy_zombie", "x": 4840},
			{"id": "enemy_hambie", "x": 5860}, {"id": "enemy_zombie", "x": 6440},
		],
		"rooms": [
			{"id": "band_practice", "title": "BAND PRACTICE", "door_x": 680, "theme": "broadcast", "enemies": [{"id": "enemy_zombie", "x": 380}], "items": [{"x": 580, "interact_id": "part_speaker", "prompt_label": "Take PA Speaker", "flag_to_set": "found_speaker", "toast_message": "Found a Heavy-Duty PA Speaker!", "icon_style": "console", "xp_reward": 30}]},
			{"id": "prop_storage", "title": "STAGE PROPS", "door_x": 1480, "theme": "pantry", "enemies": [{"id": "enemy_patrol", "x": 340}], "items": [{"x": 560, "interact_id": "part_cable", "prompt_label": "Take Audio Cable", "flag_to_set": "found_cable", "toast_message": "Found shielded audio cable!", "icon_style": "item", "xp_reward": 30}]},
			{"id": "av_booth", "title": "AV BOOTH", "door_x": 2860, "theme": "broadcast", "enemies": [{"id": "enemy_hambie", "x": 420}], "items": [{"x": 600, "interact_id": "part_battery", "prompt_label": "Take Car Battery", "flag_to_set": "found_battery", "toast_message": "Picked up a heavy 12V battery!", "icon_style": "item", "xp_reward": 30}]},
			{"id": "instrument_room", "title": "INSTRUMENT ROOM", "door_x": 3520, "theme": "classroom", "enemies": [{"id": "enemy_zombie", "x": 380}], "items": [{"x": 580, "interact_id": "music_student", "prompt_label": "Free Trapped Musician", "flag_to_set": "rescued_music_student", "toast_message": "Freed classmate hiding behind the drums!", "icon_style": "student", "xp_reward": 40}], "pickups": [{"id": "powerup_painkillers", "x": 220}]},
			{"id": "broadcast_room", "title": "BROADCASTING ROOM", "door_x": 5640, "theme": "broadcast", "enemies": [{"id": "enemy_hambie", "x": 400}], "items": [{"x": 600, "interact_id": "broadcast_console", "prompt_label": "Blast Music Broadcast", "flag_to_set": "broadcast_music_active", "required_flags": ["found_speaker", "found_cable", "found_battery"], "missing_req_toast": "Need Speaker, Cable, and Battery first!", "toast_message": "Music blasting through campus! The horde is rushing downstairs!", "trigger_lure": true, "cutscene_id": "ch6_volume", "icon_style": "console", "xp_reward": 60}]},
			{"id": "choir_room", "title": "CHOIR ROOM", "door_x": 6260, "theme": "classroom", "crates": [{"x": 420, "drop_powerup_id": "powerup_first_aid"}]},
			{"id": "roof_access_vest", "title": "3F STAIR ACCESS", "door_x": 6740, "theme": "pantry", "pickups": [{"id": "powerup_energy_drink", "x": 480}]},
		],
	},
	"ch_7": {
		"title": "Ch.7 — Hambie",
		"objective": "Ch.7 Hambie: Survive Gwi-nam's Pursuit & Reach Ms. Park Sun-hwa",
		"wing_style": "chase",
		"corridor_length": 7400.0,
		"exit_sign": "ROOFTOP KEYPAD HALL ->",
		"next_scene": "ch_8",
		"clear_flags": ["cleared_ch_7"],
		"unlock_skill": "skill_heavy_swing",
		"unlock_skill_name": "Heavy Break ([U] Heavy Swing Stuns & Deals 1.65x DMG)",
		"exit_requires": ["met_park_sunhwa"],
		"exit_missing_toast": "Reach Ms. Park Sun-hwa near the east stairwell!",
		"hint_text": "Use PA Speakers & Dodge [Shift] to slip past Gwi-nam, search Security Storage for medkits, and reach Ms. Park!",
		"platforms": [[1080, 400], [2340, 395], [3840, 395], [5680, 405]],
		"checkpoints": [
			{"id": "ch7_west", "x": 2620, "label": "3F Locker Shelter"},
			{"id": "ch7_east", "x": 5280, "label": "Stairwell Safe Landing"},
		],
		"benches": [2700],
		"lockdowns": [
			{"id": "ch7_pursuit", "x": 4420, "title": "Hambie Ambush", "flag": "lockdown_ch7_cleared", "waves": [4, 5]},
		],
		"lures": [1820, 4960],
		"weapons": [{"id": "weapon_knife", "x": 340}, {"id": "weapon_chair", "x": 3740}],
		"pickups": [{"id": "powerup_energy_drink", "x": 1080, "y": 370}, {"id": "powerup_first_aid", "x": 5680, "y": 374}],
		"crates": [{"x": 2340, "y": 366, "drop_powerup_id": "powerup_painkillers"}, {"x": 6220, "y": 470, "drop_powerup_id": "powerup_first_aid"}],
		"enemies": [
			{"id": "enemy_gwinam_chase", "x": 1240}, {"id": "enemy_hambie", "x": 2080},
			{"id": "enemy_zombie", "x": 3320}, {"id": "enemy_gwinam_chase", "x": 4780},
			{"id": "enemy_hambie", "x": 5920},
		],
		"items": [
			{"x": 6780, "interact_id": "park_sunhwa", "prompt_label": "Speak to Ms. Park Sun-hwa", "flag_to_set": "met_park_sunhwa", "toast_message": "Ms. Park holds the line so we can crack the Rooftop Keypad!", "icon_style": "student", "xp_reward": 60},
		],
		"rooms": [
			{"id": "security_storage", "title": "SECURITY STORAGE", "door_x": 740, "theme": "pantry", "enemies": [{"id": "enemy_hambie", "x": 420}], "items": [{"x": 580, "interact_id": "dropped_medkit", "prompt_label": "Grab Dropped Medkit", "flag_to_set": "recovered_dropped_medkit", "toast_message": "Recovered emergency medical pack!", "heal_amount": 40, "icon_style": "medkit", "xp_reward": 40}]},
			{"id": "room_3_3", "title": "CLASSROOM 3-3", "door_x": 1560, "theme": "classroom", "enemies": [{"id": "enemy_zombie", "x": 360}], "pickups": [{"id": "powerup_first_aid", "x": 560}]},
			{"id": "hallway_alcove", "title": "3F LOCKER BAY", "door_x": 2980, "theme": "pantry", "crates": [{"x": 360, "drop_powerup_id": "powerup_energy_drink"}]},
			{"id": "art_room", "title": "ART STUDIO", "door_x": 3920, "theme": "classroom", "enemies": [{"id": "enemy_hambie", "x": 460}], "weapons": [{"id": "weapon_knife", "x": 240}]},
			{"id": "janitor_3f", "title": "3F JANITOR", "door_x": 5060, "theme": "pantry", "weapons": [{"id": "weapon_mop", "x": 260}], "crates": [{"x": 520, "drop_powerup_id": "powerup_painkillers"}]},
			{"id": "stairwell_3f", "title": "ROOF STAIRWELL", "door_x": 6120, "theme": "classroom", "enemies": [{"id": "enemy_zombie", "x": 380}], "pickups": [{"id": "powerup_first_aid", "x": 580}]},
		],
	},
	"ch_8": {
		"title": "Ch.8 — The Combination",
		"objective": "Ch.8 Combination: Gather 3 Clues & Enter Keypad Code (4-2-9) for Rooftop",
		"wing_style": "stairwell",
		"corridor_length": 7600.0,
		"exit_sign": "ROOFTOP KEYPAD (4-2-9) ->",
		"next_scene": "act_3",
		"clear_flags": ["cleared_ch_8", "cleared_act_2"],
		"unlock_skill": "",
		"exit_requires": ["seen_clue_1", "seen_byeongchan_tape", "seen_clue_3", "keypad_429_unlocked"],
		"exit_missing_toast": "Gather all 3 Keypad Clues and unlock the Rooftop Keypad [E]!",
		"hint_text": "Check CCTV Office (Clue 1: 4), 3F Staff Room (Clue 2: 2), and Rooftop Landing (Clue 3: 9), then enter 4-2-9 at the keypad!",
		"has_keypad": true,
		"keypad_x": 7320.0,
		"platforms": [[1040, 405], [2280, 395], [3920, 395], [5840, 405]],
		"checkpoints": [
			{"id": "ch8_west", "x": 2540, "label": "3F Gallery Save Point"},
			{"id": "ch8_pre_roof", "x": 5460, "label": "Trophy Hall Shelter"},
		],
		"benches": [2620],
		"lockdowns": [
			{"id": "ch8_last_stand", "x": 4680, "title": "3F Stairwell Siege", "flag": "lockdown_ch8_cleared", "waves": [4, 5, 5]},
		],
		"lures": [4320],
		"weapons": [{"id": "weapon_knife", "x": 300}, {"id": "weapon_chair", "x": 5240}],
		"pickups": [{"id": "powerup_first_aid", "x": 2280, "y": 366}],
		"crates": [{"x": 1040, "y": 376, "drop_powerup_id": "powerup_painkillers"}, {"x": 5840, "y": 376, "drop_powerup_id": "powerup_energy_drink"}],
		"enemies": [
			{"id": "enemy_zombie", "x": 880}, {"id": "enemy_hambie", "x": 1760},
			{"id": "enemy_zombie", "x": 3160}, {"id": "enemy_hambie", "x": 5060},
			{"id": "enemy_gwinam_chase", "x": 6220}, {"id": "enemy_hambie", "x": 6740},
		],
		"rooms": [
			{"id": "room_3_1", "title": "CLASSROOM 3-1", "door_x": 620, "theme": "classroom", "enemies": [{"id": "enemy_zombie", "x": 380}], "items": [{"x": 580, "interact_id": "class_list", "prompt_label": "Take Class 2-5 Roster", "flag_to_set": "found_class_list", "toast_message": "Recovered Ms. Park Sun-hwa's class list.", "icon_style": "note", "xp_reward": 35}]},
			{"id": "camera_office", "title": "CCTV OFFICE", "door_x": 1460, "theme": "broadcast", "enemies": [{"id": "enemy_hambie", "x": 420}], "items": [{"x": 600, "interact_id": "clue_1", "prompt_label": "Read CCTV Note", "flag_to_set": "seen_clue_1", "toast_message": "Clue #1: First digit of the Rooftop Keypad is 4.", "icon_style": "note", "xp_reward": 35}]},
			{"id": "room_3_2", "title": "CLASSROOM 3-2", "door_x": 2920, "theme": "classroom", "crates": [{"x": 420, "drop_powerup_id": "powerup_first_aid"}]},
			{"id": "staff_3f", "title": "3F STAFF ROOM", "door_x": 3780, "theme": "classroom", "enemies": [{"id": "enemy_zombie", "x": 340}, {"id": "enemy_hambie", "x": 540}], "items": [{"x": 620, "interact_id": "clue_2", "prompt_label": "Inspect Teacher Tape", "flag_to_set": "seen_byeongchan_tape", "toast_message": "Clue #2: Second digit of the Rooftop Keypad is 2.", "icon_style": "tape", "xp_reward": 40}]},
			{"id": "trophy_hall", "title": "TROPHY HALL", "door_x": 5020, "theme": "classroom", "pickups": [{"id": "powerup_painkillers", "x": 480}], "weapons": [{"id": "weapon_knife", "x": 240}]},
			{"id": "rooftop_landing", "title": "ROOFTOP LANDING", "door_x": 6340, "theme": "classroom", "enemies": [{"id": "enemy_hambie", "x": 420}], "items": [{"x": 600, "interact_id": "clue_3", "prompt_label": "Check Maintenance Tag", "flag_to_set": "seen_clue_3", "toast_message": "Clue #3: Third digit is 9! Combination: 4-2-9.", "icon_style": "key", "xp_reward": 40}]},
			{"id": "water_tank_alc", "title": "TANK ACCESS", "door_x": 6900, "theme": "pantry", "crates": [{"x": 380, "drop_powerup_id": "powerup_first_aid"}]},
		],
	},
}
