extends Node2D

const CELL_SIZE := Vector2(88.0, 96.0)
const SPRITE_SCALE := 0.72
const FEET_ANCHOR_Y := 90.0
const SPRITE_PATHS := {
	"scavenger": "res://Assets/2D/sprites/cheongsan.png",
	"scavenger_mop": "res://Assets/2D/sprites/cheongsan_mop.png",
	"brawler": "res://Assets/2D/sprites/suhyeok.png",
	"medic": "res://Assets/2D/sprites/onjo.png",
	"namra": "res://Assets/2D/sprites/namra.png",
}

var _textures: Dictionary = {}
var _anim_time: float = 0.0
var _attack_anim_timer: float = 0.0
var _prev_slash_timer: float = 0.0
var _hurt_anim_timer: float = 0.0
var _last_hp: int = -1
var _current_frame: Vector2i = Vector2i.ZERO


func _process(delta: float) -> void:
	_anim_time += delta
	var p := _get_player()
	if p != null:
		var slash_t: float = p.slash_timer if "slash_timer" in p else 0.0
		if slash_t > _prev_slash_timer:
			_attack_anim_timer = 0.22
		_prev_slash_timer = slash_t
		_attack_anim_timer = maxf(0.0, _attack_anim_timer - delta)

		var cur_hp: int = p.hp if "hp" in p else -1
		if cur_hp >= 0:
			if _last_hp < 0:
				_last_hp = cur_hp
			elif cur_hp < _last_hp:
				_hurt_anim_timer = 0.25
			_last_hp = cur_hp
		_hurt_anim_timer = maxf(0.0, _hurt_anim_timer - delta)

		var parry_t: float = p.parry_timer if "parry_timer" in p else 0.0
		var dodge_t: float = p.dodge_timer if "dodge_timer" in p else 0.0
		var wall_slide: bool = p.wall_sliding if "wall_sliding" in p else false
		var on_floor: bool = p.is_on_floor() if p.has_method("is_on_floor") else true
		var vx: float = p.velocity.x if "velocity" in p else 0.0
		var vy: float = p.velocity.y if "velocity" in p else 0.0

		if _attack_anim_timer > 0.0:
			var col := clampi(int((1.0 - _attack_anim_timer / 0.22) * 5.0), 0, 4)
			_current_frame = Vector2i(col, 3)
		elif _hurt_anim_timer > 0.0:
			_current_frame = Vector2i(0, 4)
		elif parry_t > 0.0:
			_current_frame = Vector2i(1, 4)
		elif dodge_t > 0.0:
			_current_frame = Vector2i(2, 4)
		elif wall_slide:
			_current_frame = Vector2i(3, 2)
		elif not on_floor:
			var jcol := 0 if vy < -140.0 else (1 if absf(vy) <= 140.0 else 2)
			_current_frame = Vector2i(jcol, 2)
		elif absf(vx) > 10.0:
			_current_frame = Vector2i(int(_anim_time * 12.0) % 6, 1)
		else:
			_current_frame = Vector2i(int(_anim_time * 2.5) % 2, 0)
	queue_redraw()


func _get_player() -> Node2D:
	var visual := get_parent()
	if visual == null:
		return null
	return visual.get_parent() as Node2D


func get_sprite_key(class_id: String, weapon_id: String) -> String:
	if class_id == "scavenger" and weapon_id == "weapon_mop":
		return "scavenger_mop"
	return class_id if SPRITE_PATHS.has(class_id) else "scavenger"


func get_current_frame() -> Vector2i:
	return _current_frame


func _get_texture(key: String) -> Texture2D:
	if _textures.has(key):
		return _textures[key] as Texture2D
	var path: String = SPRITE_PATHS.get(key, SPRITE_PATHS["scavenger"])
	var tex: Texture2D = ResourceLoader.load(path) as Texture2D
	if tex == null:
		# Fallback when PNGs have not yet been imported by the Godot editor.
		var img := Image.load_from_file(ProjectSettings.globalize_path(path))
		if img != null and not img.is_empty():
			tex = ImageTexture.create_from_image(img)
	_textures[key] = tex
	return tex


func _draw() -> void:
	var p := _get_player()
	var f: float = p.facing_dir if p != null and "facing_dir" in p else 1.0
	var dodge_t: float = p.dodge_timer if p != null and "dodge_timer" in p else 0.0
	var wall_slide: bool = p.wall_sliding if p != null and "wall_sliding" in p else false
	var weapon_id: String = p.weapon_id if p != null and "weapon_id" in p else ""
	var slash_t: float = p.slash_timer if p != null and "slash_timer" in p else 0.0
	var parry_t: float = p.parry_timer if p != null and "parry_timer" in p else 0.0
	var adrenaline: bool = p.is_adrenaline_active() if p != null and p.has_method("is_adrenaline_active") else false
	var has_dj: bool = p.has_double_jump if p != null and "has_double_jump" in p else false
	var accent: Color = SaveManager.get_class_config().get("uniform_accent", Color(0.28, 0.62, 0.96, 1.0))

	var t: float = Time.get_ticks_msec() * 0.006
	if has_dj:
		draw_circle(Vector2(0.0, 10.0), 16.0 + sin(t) * 1.8, Color(0.25, 0.88, 1.0, 0.16))
		draw_arc(Vector2(0.0, 12.0), 14.0, 0.0, TAU, 24, Color(0.35, 0.92, 1.0, 0.45), 1.5)

	if adrenaline:
		var pulse := 0.45 + 0.25 * sin(t * 2.5)
		draw_rect(Rect2(-12.0, -21.0, 24.0, 41.0), Color(1.0, 0.18, 0.22, pulse), false, 2.2)

	if dodge_t > 0.0:
		draw_line(Vector2(-f * 14.0, -4.0), Vector2(-f * 24.0, -4.0), Color(accent.r, accent.g, accent.b, 0.55), 3.0)
		draw_line(Vector2(-f * 12.0, 6.0), Vector2(-f * 22.0, 6.0), Color(accent.r, accent.g, accent.b, 0.4), 2.5)

	var class_id: String = SaveManager.get_class_id()
	var key := get_sprite_key(class_id, weapon_id)
	var tex := _get_texture(key)
	if tex != null:
		var src := Rect2(Vector2(_current_frame.x, _current_frame.y) * CELL_SIZE, CELL_SIZE)
		var dst_size := CELL_SIZE * SPRITE_SCALE
		var dst_pos := Vector2(-dst_size.x * 0.5, 20.0 - FEET_ANCHOR_Y * SPRITE_SCALE)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(f, 1.0))
		draw_texture_rect_region(tex, Rect2(dst_pos, dst_size), src)
		draw_set_transform(Vector2.ZERO)

	if weapon_id != "" and key != "scavenger_mop":
		var hand := Vector2(f * 7.0, 0.0) if not wall_slide else Vector2(f * 5.0, -6.0)
		_draw_weapon(hand, f, weapon_id)

	if slash_t > 0.0:
		var a_start: float = -0.85 if f > 0.0 else PI - 0.85
		var a_end: float = 0.85 if f > 0.0 else PI + 0.85
		var slash_col := Color(1.0, 0.94, 0.72, clampf(slash_t / 0.14, 0.0, 1.0))
		draw_arc(Vector2(f * 8.0, -2.0), 26.0, a_start, a_end, 14, slash_col, 4.0)
		draw_arc(Vector2(f * 8.0, -2.0), 20.0, a_start, a_end, 12, Color(1.0, 1.0, 1.0, slash_col.a * 0.7), 2.0)

	if parry_t > 0.0:
		var p_start: float = -1.05 if f > 0.0 else PI - 1.05
		var p_end: float = 1.05 if f > 0.0 else PI + 1.05
		draw_arc(Vector2(f * 4.0, -2.0), 21.0, p_start, p_end, 16, Color(1.0, 0.86, 0.25, 0.9), 3.5)
		draw_arc(Vector2(f * 4.0, -2.0), 17.0, p_start, p_end, 14, Color(1.0, 0.98, 0.75, 0.6), 1.8)


func _draw_weapon(hand: Vector2, f: float, weapon_id: String) -> void:
	match weapon_id:
		"weapon_chair":
			var wood := Color(0.76, 0.54, 0.32)
			draw_line(hand, hand + Vector2(f * 9.0, -7.0), Color(0.45, 0.48, 0.54), 2.0)
			draw_rect(Rect2(hand.x + f * 5.0 - 4.0, hand.y - 10.0, 8.0, 5.0), wood)
			draw_line(hand + Vector2(f * 3.0, -3.0), hand + Vector2(f * 11.0, -3.0), wood, 2.5)
		"weapon_mop":
			draw_line(hand + Vector2(-f * 4.0, 5.0), hand + Vector2(f * 14.0, -9.0), Color(0.75, 0.55, 0.32), 2.2)
			draw_rect(Rect2(hand.x + f * 11.0 - 3.0, hand.y - 12.0, 7.0, 5.0), Color(0.55, 0.85, 0.95))
		"weapon_knife":
			draw_line(hand, hand + Vector2(f * 4.0, -2.0), Color(0.22, 0.16, 0.12), 2.6)
			var tip := hand + Vector2(f * 13.0, -7.0)
			draw_colored_polygon(PackedVector2Array([hand + Vector2(f * 4.0, -3.0), tip, hand + Vector2(f * 5.0, 1.0)]), Color(0.90, 0.94, 0.98))
		_:
			draw_circle(hand, 2.8, Color(0.95, 0.80, 0.68))
