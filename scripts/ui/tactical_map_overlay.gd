class_name TacticalMapOverlay
extends Control

const BG_COLOR: Color = Color(0.04, 0.08, 0.14, 0.96)
const GRID_COLOR: Color = Color(0.18, 0.34, 0.52, 0.22)
const WALL_COLOR: Color = Color(0.62, 0.82, 0.98, 0.88)
const DECK_COLOR: Color = Color(0.32, 0.58, 0.82, 0.24)
const DECK_OUTLINE: Color = Color(0.55, 0.82, 1.0, 0.65)
const CONTAINER_COLOR: Color = Color(0.24, 0.38, 0.54, 0.62)
const VICTOR_COLOR: Color = Color(0.45, 0.88, 1.0, 1.0)
const DAN_COLOR: Color = Color(1.0, 0.68, 0.32, 1.0)
const TARGET_COLOR: Color = Color(1.0, 0.88, 0.26, 1.0)
const SAFE_COLOR: Color = Color(0.36, 0.92, 0.58, 1.0)
const EXIT_COLOR_LOCKED: Color = Color(0.52, 0.68, 0.72, 0.75)
const EXIT_COLOR_OPEN: Color = Color(0.32, 1.0, 0.48, 1.0)

var _map_data: Dictionary = {}


func set_map_data(data: Dictionary) -> void:
	_map_data = data.duplicate(true)
	queue_redraw()


func get_last_map_data() -> Dictionary:
	return _map_data.duplicate(true)


func _get_bool(key: String, default_value: bool) -> bool:
	var val: Variant = _map_data.get(key, default_value)
	return val as bool if val is bool else default_value


func _world_to_canvas(world_pos: Vector3, min_b: Vector2, max_b: Vector2, rect: Rect2) -> Vector2:
	var span_x: float = maxf(max_b.x - min_b.x, 1.0)
	var span_y: float = maxf(max_b.y - min_b.y, 1.0)
	var nx: float = (world_pos.x - min_b.x) / span_x
	var ny: float = (world_pos.z - min_b.y) / span_y
	return Vector2(rect.position.x + nx * rect.size.x, rect.position.y + ny * rect.size.y)


func _draw() -> void:
	var full_rect: Rect2 = Rect2(Vector2.ZERO, size)
	draw_rect(full_rect, BG_COLOR, true)
	draw_rect(full_rect, WALL_COLOR * Color(1.0, 1.0, 1.0, 0.45), false, 2.0)

	var pad: float = 28.0
	var legend_h: float = 34.0
	var draw_size: float = maxf(minf(size.x - pad * 2.0, size.y - pad * 2.0 - legend_h), 64.0)
	var map_rect: Rect2 = Rect2(
		Vector2((size.x - draw_size) * 0.5, pad * 0.8),
		Vector2(draw_size, draw_size)
	)

	var min_var: Variant = _map_data.get("bounds_min", Vector2(-22.0, -22.0))
	var max_var: Variant = _map_data.get("bounds_max", Vector2(22.0, 22.0))
	var min_b: Vector2 = min_var as Vector2 if min_var is Vector2 else Vector2(-22.0, -22.0)
	var max_b: Vector2 = max_var as Vector2 if max_var is Vector2 else Vector2(22.0, 22.0)

	# Blueprint grid
	for i: int in range(9):
		var t: float = float(i) / 8.0
		var gx: float = map_rect.position.x + map_rect.size.x * t
		var gy: float = map_rect.position.y + map_rect.size.y * t
		draw_line(Vector2(gx, map_rect.position.y), Vector2(gx, map_rect.end.y), GRID_COLOR, 1.0)
		draw_line(Vector2(map_rect.position.x, gy), Vector2(map_rect.end.x, gy), GRID_COLOR, 1.0)

	var is_ch1: bool = _get_bool("is_chapter_1", true)
	if is_ch1:
		_draw_chapter1_blueprint(min_b, max_b, map_rect)
	else:
		draw_rect(map_rect, WALL_COLOR, false, 2.5)

	var font: Font = ThemeDB.fallback_font
	var active_id_var: Variant = _map_data.get("active_id", &"")
	var active_id: StringName = active_id_var as StringName if active_id_var is StringName else &""

	# Extraction Zone (getaway car)
	var ex_var: Variant = _map_data.get("extraction_pos")
	if ex_var is Vector3:
		var ep: Vector2 = _world_to_canvas(ex_var as Vector3, min_b, max_b, map_rect)
		var unlocked: bool = _get_bool("extraction_unlocked", false)
		var e_col: Color = EXIT_COLOR_OPEN if unlocked else EXIT_COLOR_LOCKED
		draw_rect(Rect2(ep - Vector2(12.0, 7.0), Vector2(24.0, 14.0)), e_col * Color(1, 1, 1, 0.3), true)
		draw_rect(Rect2(ep - Vector2(12.0, 7.0), Vector2(24.0, 14.0)), e_col, false, 2.0)
		if font != null:
			draw_string(font, ep + Vector2(-18.0, 21.0), "ОТХОД", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, e_col)

	# Bonus Safe
	var safe_var: Variant = _map_data.get("safe_pos")
	if safe_var is Vector3:
		var sp: Vector2 = _world_to_canvas(safe_var as Vector3, min_b, max_b, map_rect)
		var bonus_done: bool = _get_bool("bonus_secured", false)
		var s_col: Color = SAFE_COLOR * Color(1, 1, 1, 0.45) if bonus_done else SAFE_COLOR
		draw_rect(Rect2(sp - Vector2(7.0, 7.0), Vector2(14.0, 14.0)), s_col, not bonus_done, 2.0)
		if font != null:
			draw_string(font, sp + Vector2(10.0, 4.0), "СЕЙФ" if not bonus_done else "СЕЙФ ✓", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, s_col)

	# Target Case (Primary)
	var tgt_var: Variant = _map_data.get("target_pos")
	if tgt_var is Vector3:
		var tp: Vector2 = _world_to_canvas(tgt_var as Vector3, min_b, max_b, map_rect)
		var tgt_done: bool = _get_bool("target_secured", false)
		var t_col: Color = TARGET_COLOR * Color(1, 1, 1, 0.45) if tgt_done else TARGET_COLOR
		var pts: PackedVector2Array = PackedVector2Array([
			tp + Vector2(0.0, -9.0),
			tp + Vector2(9.0, 0.0),
			tp + Vector2(0.0, 9.0),
			tp + Vector2(-9.0, 0.0),
		])
		draw_colored_polygon(pts, t_col)
		if font != null:
			draw_string(font, tp + Vector2(11.0, 4.0), "ЦЕЛЬ" if not tgt_done else "ЦЕЛЬ ✓", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, t_col)

	# Operatives
	var v_var: Variant = _map_data.get("victor_pos")
	if v_var is Vector3:
		var vp: Vector2 = _world_to_canvas(v_var as Vector3, min_b, max_b, map_rect)
		_draw_operative_marker(vp, "V", VICTOR_COLOR, active_id == &"victor", font)

	var d_var: Variant = _map_data.get("dan_pos")
	if d_var is Vector3:
		var dp: Vector2 = _world_to_canvas(d_var as Vector3, min_b, max_b, map_rect)
		_draw_operative_marker(dp, "D", DAN_COLOR, active_id == &"dan", font)

	# Compact legend strip at bottom
	if font != null:
		var ly: float = size.y - 12.0
		var lx: float = 18.0
		draw_string(font, Vector2(lx, ly), "V ВИКТОР", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, VICTOR_COLOR)
		draw_string(font, Vector2(lx + 86.0, ly), "D ДЭН", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, DAN_COLOR)
		draw_string(font, Vector2(lx + 150.0, ly), "◆ ЦЕЛЬ", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, TARGET_COLOR)
		draw_string(font, Vector2(lx + 224.0, ly), "■ СЕЙФ", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, SAFE_COLOR)
		draw_string(font, Vector2(lx + 300.0, ly), "▭ ОТХОД", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, EXIT_COLOR_OPEN)


func _draw_operative_marker(pos: Vector2, glyph: String, color: Color, is_active: bool, font: Font) -> void:
	if is_active:
		draw_arc(pos, 12.0, 0.0, TAU, 20, color, 2.0)
	draw_circle(pos, 7.5, color)
	if font != null:
		draw_string(font, pos + Vector2(-4.0, 4.0), glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.04, 0.08, 0.14, 1.0))


func _draw_world_box(x1: float, z1: float, x2: float, z2: float, min_b: Vector2, max_b: Vector2, rect: Rect2, fill: Color, stroke: Color, width: float = 1.5) -> void:
	var p1: Vector2 = _world_to_canvas(Vector3(x1, 0.0, z1), min_b, max_b, rect)
	var p2: Vector2 = _world_to_canvas(Vector3(x2, 0.0, z2), min_b, max_b, rect)
	var r: Rect2 = Rect2(p1, p2 - p1)
	if fill.a > 0.0:
		draw_rect(r, fill, true)
	if stroke.a > 0.0:
		draw_rect(r, stroke, false, width)


func _draw_chapter1_blueprint(min_b: Vector2, max_b: Vector2, rect: Rect2) -> void:
	var font: Font = ThemeDB.fallback_font
	# Outer perimeter walls
	draw_rect(rect, WALL_COLOR, false, 2.5)
	# 2nd Floor deck (upper warehouse)
	_draw_world_box(-22.0, -22.0, 10.0, -9.0, min_b, max_b, rect, DECK_COLOR, DECK_OUTLINE, 1.5)
	# Upper office partition
	_draw_world_box(-16.0, -22.0, -2.0, -13.0, min_b, max_b, rect, Color(0.18, 0.32, 0.48, 0.32), WALL_COLOR * Color(1, 1, 1, 0.8), 1.5)
	# Safe room (east back)
	_draw_world_box(10.0, -22.0, 22.0, -10.0, min_b, max_b, rect, Color(0.12, 0.36, 0.25, 0.26), SAFE_COLOR * Color(1, 1, 1, 0.7), 1.5)
	# Warehouse south facade segments (with entrances)
	_draw_world_box(-22.0, 8.65, -16.0, 9.35, min_b, max_b, rect, WALL_COLOR, WALL_COLOR, 1.0)
	_draw_world_box(-12.0, 8.65, 1.0, 9.35, min_b, max_b, rect, WALL_COLOR, WALL_COLOR, 1.0)
	_draw_world_box(6.0, 8.65, 22.0, 9.35, min_b, max_b, rect, WALL_COLOR, WALL_COLOR, 1.0)
	# Hangar containers
	_draw_world_box(-9.1, -0.6, -5.9, 5.6, min_b, max_b, rect, CONTAINER_COLOR, WALL_COLOR * Color(1, 1, 1, 0.45), 1.0)
	_draw_world_box(-4.4, -2.7, 0.4, -0.3, min_b, max_b, rect, CONTAINER_COLOR, WALL_COLOR * Color(1, 1, 1, 0.45), 1.0)
	_draw_world_box(10.5, 0.5, 13.5, 5.9, min_b, max_b, rect, CONTAINER_COLOR, WALL_COLOR * Color(1, 1, 1, 0.45), 1.0)
	# Stair ramps (CSGPolygon3D extrudes along local -Z -> [-16, -13] and [3.5, 6.5])
	_draw_world_box(-16.0, -9.0, -13.0, 0.6, min_b, max_b, rect, Color(0.45, 0.72, 0.95, 0.22), DECK_OUTLINE, 1.0)
	_draw_world_box(3.5, -9.0, 6.5, 0.6, min_b, max_b, rect, Color(0.45, 0.72, 0.95, 0.22), DECK_OUTLINE, 1.0)
	# Zone labels
	if font != null:
		draw_string(font, _world_to_canvas(Vector3(-12.5, 0.0, -18.5), min_b, max_b, rect), "ОФИС (2 ЭТ.)", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, DECK_OUTLINE)
		draw_string(font, _world_to_canvas(Vector3(-3.0, 0.0, 5.0), min_b, max_b, rect), "АНГАР", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, WALL_COLOR * Color(1, 1, 1, 0.55))
		draw_string(font, _world_to_canvas(Vector3(-2.0, 0.0, 16.5), min_b, max_b, rect), "ДВОР / ПРИЧАЛ №4", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, WALL_COLOR * Color(1, 1, 1, 0.55))
		draw_string(font, _world_to_canvas(Vector3(12.2, 0.0, -19.5), min_b, max_b, rect), "ХРАНИЛИЩЕ", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, SAFE_COLOR * Color(1, 1, 1, 0.7))

