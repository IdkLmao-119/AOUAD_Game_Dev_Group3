extends StaticBody2D

signal broken

const WEAPON_PICKUP_SCENE := preload("res://WorldScenesAndScripts/Interactables/WeaponPickup.tscn")
const POWERUP_PICKUP_SCENE := preload("res://WorldScenesAndScripts/PowerUps/DoubleJumpPickup.tscn")

@export var max_hp: int = 20
@export var xp_reward: int = 10
@export var drop_weapon_id: String = ""
@export var drop_powerup_id: String = ""

var hp: int = 20
var _hit_flash: float = 0.0


func _ready() -> void:
	add_to_group("breakable")
	hp = max_hp
	if has_node("Visual"):
		$Visual.color.a = 0.0
	queue_redraw()


func _process(delta: float) -> void:
	if _hit_flash > 0.0:
		_hit_flash = maxf(0.0, _hit_flash - delta * 6.0)
		queue_redraw()


func _draw() -> void:
	var wood := Color(0.62, 0.40, 0.20).lerp(Color.WHITE, _hit_flash * 0.7)
	var dark := Color(0.36, 0.22, 0.10)
	var metal := Color(0.55, 0.60, 0.66)
	draw_rect(Rect2(-16.0, -16.0, 32.0, 32.0), wood)
	draw_rect(Rect2(-16.0, -16.0, 32.0, 32.0), dark, false, 2.0)
	# Planks & diagonal brace
	draw_line(Vector2(-15.0, -5.0), Vector2(15.0, -5.0), dark, 1.5)
	draw_line(Vector2(-15.0, 5.0), Vector2(15.0, 5.0), dark, 1.5)
	draw_line(Vector2(-13.0, -13.0), Vector2(13.0, 13.0), Color(0.48, 0.30, 0.14), 3.0)
	# Metal corners
	for c in [Vector2(-16, -16), Vector2(11, -16), Vector2(-16, 11), Vector2(11, 11)]:
		draw_rect(Rect2(c, Vector2(5.0, 5.0)), metal)
	if hp < max_hp:
		draw_polyline(PackedVector2Array([Vector2(-9, -12), Vector2(-2, -3), Vector2(4, -6), Vector2(9, 8)]), Color(0.16, 0.10, 0.06), 2.0)
		draw_line(Vector2(-2, -3), Vector2(-8, 7), Color(0.16, 0.10, 0.06), 1.5)


func take_hit(dmg: int, _attacker_x: float = 0.0, _knockback: float = 0.0) -> void:
	if hp <= 0:
		return
	hp -= dmg
	_hit_flash = 1.0
	SFXManager.play("hurt")
	queue_redraw()
	if hp <= 0:
		SaveManager.add_xp(xp_reward)
		SaveManager.add_scrap(3 if SaveManager.get_class_id() == "scavenger" else 2)
		if GameManager.current_scene_id == "act_3":
			var qm := get_node_or_null("/root/QuestManager")
			if qm != null and qm.has_method("report_event"):
				qm.call("report_event", "rooftop_crate_broken")
		SFXManager.play("crate_break")
		var parent := get_parent()
		GameManager.spawn_burst(parent, global_position, Color(0.72, 0.48, 0.24), 10)
		GameManager.spawn_floating_text(parent, global_position, "+%d XP" % xp_reward, Color(1.0, 0.88, 0.4))
		_spawn_drops(parent)
		broken.emit()
		queue_free()


func _spawn_drops(parent: Node) -> void:
	if parent == null:
		return
	var has_both := not drop_weapon_id.is_empty() and not drop_powerup_id.is_empty()
	if not drop_weapon_id.is_empty():
		var wp := WEAPON_PICKUP_SCENE.instantiate()
		wp.weapon_id = drop_weapon_id
		wp.global_position = global_position + (Vector2(-14.0, 0.0) if has_both else Vector2.ZERO)
		parent.add_child(wp)
	if not drop_powerup_id.is_empty():
		var pu := POWERUP_PICKUP_SCENE.instantiate()
		pu.powerup_id = drop_powerup_id
		pu.global_position = global_position + (Vector2(14.0, 0.0) if has_both else Vector2.ZERO)
		parent.add_child(pu)
