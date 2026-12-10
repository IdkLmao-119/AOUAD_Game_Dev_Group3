extends Area2D

signal lockdown_started
signal wave_cleared(wave_idx: int)
signal lockdown_completed(lockdown_id: String)

enum State { IDLE, ACTIVE, DONE }

const ENEMY_SCENE := preload("res://WorldScenesAndScripts/Enemies/PatrolEnemy.tscn")

@export var lockdown_id: String = "lockdown_1"
@export var lockdown_title: String = "Corridor Holdout"
@export var trigger_flag: String = ""
@export var quest_event_id: String = ""
@export var wave_counts: Array[int] = [3, 4]
@export var wave_interval: float = 2.0
@export var arena_half_width: float = 420.0

var state: State = State.IDLE
var current_wave: int = 0
var _wave_delay: float = 0.0
var _active_enemies: Array[Node] = []
var _barriers: Array[StaticBody2D] = []


func _ready() -> void:
	add_to_group("wave_lockdowns")
	body_entered.connect(_on_body_entered)
	if not trigger_flag.is_empty() and SaveManager.has_unlock_flag(trigger_flag):
		state = State.DONE
	queue_redraw()


func _process(delta: float) -> void:
	if state != State.ACTIVE:
		return
	_active_enemies = _active_enemies.filter(func(e): return is_instance_valid(e) and not e.is_queued_for_deletion())
	if not _active_enemies.is_empty():
		return
	if _wave_delay > 0.0:
		_wave_delay -= delta
		if _wave_delay <= 0.0:
			_spawn_wave(current_wave)
		return
	wave_cleared.emit(current_wave)
	current_wave += 1
	if current_wave >= wave_counts.size():
		complete_lockdown()
	else:
		_wave_delay = wave_interval
		var hud := get_tree().get_first_node_in_group("game_hud")
		if hud != null and hud.has_method("show_toast"):
			hud.call("show_toast", "%s: Wave %d incoming!" % [lockdown_title, current_wave + 1])


func start_lockdown(_player: Node = null) -> void:
	if state != State.IDLE:
		return
	state = State.ACTIVE
	current_wave = 0
	_wave_delay = 0.0
	_spawn_barriers()
	lockdown_started.emit()
	_spawn_wave(0)
	var hud := get_tree().get_first_node_in_group("game_hud")
	if hud != null and hud.has_method("show_toast"):
		hud.call("show_toast", "LOCKDOWN: %s (%d waves)!" % [lockdown_title, wave_counts.size()])
	queue_redraw()


func complete_lockdown() -> void:
	if state == State.DONE:
		return
	state = State.DONE
	for enemy in _active_enemies:
		if is_instance_valid(enemy):
			enemy.queue_free()
	_active_enemies.clear()
	_clear_barriers()
	SaveManager.add_xp(40)
	SaveManager.add_scrap(4)
	if not trigger_flag.is_empty():
		SaveManager.add_unlock_flag(trigger_flag)
	var qm := get_node_or_null("/root/QuestManager")
	if qm != null and qm.has_method("report_event") and not quest_event_id.is_empty():
		qm.call("report_event", quest_event_id)
	SFXManager.play("level_up")
	GameManager.spawn_burst(get_parent(), global_position, Color(0.35, 0.92, 1.0), 14, 56.0)
	var hud := get_tree().get_first_node_in_group("game_hud")
	if hud != null and hud.has_method("show_toast"):
		hud.call("show_toast", "%s Cleared! +40 XP, +4 Scrap" % lockdown_title)
	lockdown_completed.emit(lockdown_id)
	queue_redraw()


func _spawn_wave(wave_idx: int) -> void:
	if wave_idx >= wave_counts.size():
		complete_lockdown()
		return
	var count := maxi(1, wave_counts[wave_idx])
	var parent := get_parent()
	if parent == null:
		return
	var enemy_types := ["enemy_patrol", "enemy_zombie", "enemy_hambie"]
	for i in count:
		var side := -1.0 if i % 2 == 0 else 1.0
		var offset_x := side * (arena_half_width - 70.0 - float(i / 2) * 34.0)
		var e := ENEMY_SCENE.instantiate()
		e.position = Vector2(global_position.x + offset_x, global_position.y - 16.0)
		e.set("enemy_id", enemy_types[mini(wave_idx + (i % 2), enemy_types.size() - 1)])
		e.set("aggro_range", arena_half_width * 1.4)
		parent.add_child(e)
		_active_enemies.append(e)


func _spawn_barriers() -> void:
	_clear_barriers()
	var parent := get_parent()
	if parent == null:
		return
	for side in [-1.0, 1.0]:
		var wall := StaticBody2D.new()
		wall.collision_layer = 1
		wall.collision_mask = 0
		wall.position = Vector2(global_position.x + side * arena_half_width, global_position.y - 80.0)
		var col := CollisionShape2D.new()
		var shape := RectangleShape2D.new()
		shape.size = Vector2(24, 240)
		col.shape = shape
		wall.add_child(col)
		var bar := ColorRect.new()
		bar.color = Color(0.86, 0.20, 0.24, 0.72)
		bar.position = Vector2(-12, -120)
		bar.size = Vector2(24, 240)
		wall.add_child(bar)
		parent.add_child(wall)
		_barriers.append(wall)


func _clear_barriers() -> void:
	for b in _barriers:
		if is_instance_valid(b):
			b.queue_free()
	_barriers.clear()


func _draw() -> void:
	var col := Color(0.28, 0.88, 0.56) if state == State.DONE else (Color(0.95, 0.26, 0.26) if state == State.ACTIVE else Color(0.95, 0.68, 0.24))
	draw_rect(Rect2(-14.0, -36.0, 28.0, 10.0), Color(0.14, 0.16, 0.20))
	draw_circle(Vector2(0.0, -31.0), 4.0, col)


func _on_body_entered(body: Node) -> void:
	if body.is_in_group("player") and state == State.IDLE:
		start_lockdown(body)
