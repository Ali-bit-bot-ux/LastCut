class_name PlanningMapCanvas
extends Control

signal point_selected(point_id: StringName)

const INNER_MIN_UV: Vector2 = TacticalMapOverlay.INNER_MIN_UV
const INNER_MAX_UV: Vector2 = TacticalMapOverlay.INNER_MAX_UV
const CLICK_RADIUS_PX: float = 28.0

const FRAME_COLOR: Color = Color(0.28, 0.22, 0.17, 0.92)
const FALLBACK_PAPER_COLOR: Color = Color(0.76, 0.70, 0.59, 0.96)
const PIN_COLOR_IDLE: Color = Color(0.20, 0.22, 0.25, 0.94)
const PIN_COLOR_BLUFF: Color = Color(0.58, 0.30, 0.14, 0.96)
const PIN_COLOR_SELECTED: Color = Color(0.95, 0.72, 0.24, 1.0)
const ROUTE_LINE_COLOR: Color = Color(0.18, 0.32, 0.46, 0.88)

@onready var _paper_texture_rect: TextureRect = get_node_or_null("MapPaperTexture") as TextureRect

var _map_data: Dictionary = {}
var _tactical_points: Array[Dictionary] = []
var _selected_point_id: StringName = &""
var _partner_id: StringName = &"dan"
var _show_route: bool = false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_sync_paper_rect()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_sync_paper_rect()


func configure(points: Array[Dictionary], map_data: Dictionary) -> void:
	_tactical_points = points.duplicate(true)
	_map_data = map_data.duplicate(true)
	_sync_paper_rect()
	queue_redraw()


func set_selection_state(partner_id: StringName, selected_point_id: StringName, show_route: bool) -> void:
	_partner_id = partner_id
	_selected_point_id = selected_point_id
	_show_route = show_route
	queue_redraw()


func get_paper_texture_rect() -> TextureRect:
	return _paper_texture_rect


func get_paper_rect() -> Rect2:
	var draw_size: float = maxf(minf(size.x - 10.0, size.y - 10.0), 64.0)
	var pos_x: float = (size.x - draw_size) * 0.5
	var pos_y: float = (size.y - draw_size) * 0.5
	return Rect2(Vector2(pos_x, pos_y), Vector2(draw_size, draw_size))


func get_inner_wall_rect() -> Rect2:
	var pr: Rect2 = get_paper_rect()
	var min_pt: Vector2 = pr.position + pr.size * INNER_MIN_UV
	var max_pt: Vector2 = pr.position + pr.size * INNER_MAX_UV
	return Rect2(min_pt, max_pt - min_pt)


func world_to_map_point(world_pos: Vector3) -> Vector2:
	var min_var: Variant = _map_data.get("bounds_min", Vector2(-22.0, -22.0))
	var max_var: Variant = _map_data.get("bounds_max", Vector2(22.0, 22.0))
	var min_b: Vector2 = min_var as Vector2 if min_var is Vector2 else Vector2(-22.0, -22.0)
	var max_b: Vector2 = max_var as Vector2 if max_var is Vector2 else Vector2(22.0, 22.0)
	var span_x: float = maxf(max_b.x - min_b.x, 1.0)
	var span_y: float = maxf(max_b.y - min_b.y, 1.0)
	var nx: float = clampf((world_pos.x - min_b.x) / span_x, 0.0, 1.0)
	var ny: float = clampf((world_pos.z - min_b.y) / span_y, 0.0, 1.0)
	var ir: Rect2 = get_inner_wall_rect()
	return Vector2(ir.position.x + nx * ir.size.x, ir.position.y + ny * ir.size.y)


func _gui_input(event: InputEvent) -> void:
	var click_pos: Vector2 = Vector2.INF
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			click_pos = mb.position
	elif event is InputEventScreenTouch:
		var touch: InputEventScreenTouch = event as InputEventScreenTouch
		if touch.pressed:
			click_pos = touch.position

	if click_pos == Vector2.INF:
		return

	var best_id: StringName = &""
	var best_dist: float = CLICK_RADIUS_PX
	for pt_info: Dictionary in _tactical_points:
		var pos_var: Variant = pt_info.get("position", Vector3.ZERO)
		if not (pos_var is Vector3):
			continue
		var map_pt: Vector2 = world_to_map_point(pos_var as Vector3)
		var dist: float = click_pos.distance_to(map_pt)
		if dist <= best_dist:
			best_dist = dist
			var id_var: Variant = pt_info.get("id", &"")
			best_id = id_var as StringName if id_var is StringName else StringName(str(id_var))

	if best_id != &"":
		point_selected.emit(best_id)
		accept_event()


func _sync_paper_rect() -> void:
	if _paper_texture_rect == null:
		return
	var pr: Rect2 = get_paper_rect()
	_paper_texture_rect.position = pr.position
	_paper_texture_rect.size = pr.size
	_paper_texture_rect.visible = _has_paper_map()


## Only Pier 4 has a drawn paper map; other locations use MapSchematic.
func _has_paper_map() -> bool:
	var value: Variant = _map_data.get("is_chapter_1", true)
	return value as bool if value is bool else true


func _draw() -> void:
	var pr: Rect2 = get_paper_rect()
	var ir: Rect2 = get_inner_wall_rect()
	if not _has_paper_map() or _paper_texture_rect == null or _paper_texture_rect.texture == null:
		draw_rect(pr, FALLBACK_PAPER_COLOR, true)
		draw_rect(ir, FRAME_COLOR, false, 2.0)
		MapSchematic.draw(self, _map_data, world_to_map_point)
	draw_rect(pr, FRAME_COLOR, false, 2.0)

	var font: Font = ThemeDB.fallback_font

	# Key landmarks
	var ex_var: Variant = _map_data.get("extraction_pos")
	if ex_var is Vector3:
		var ep: Vector2 = world_to_map_point(ex_var as Vector3)
		draw_rect(Rect2(ep - Vector2(10.0, 6.0), Vector2(20.0, 12.0)), TacticalMapOverlay.EXIT_COLOR_LOCKED, false, 2.0)
		if font != null:
			_draw_ink_label(font, ep + Vector2(-17.0, 28.0), "ОТХОД", 9)

	var safe_var: Variant = _map_data.get("safe_pos")
	if safe_var is Vector3:
		var sp: Vector2 = world_to_map_point(safe_var as Vector3)
		draw_rect(Rect2(sp - Vector2(6.0, 6.0), Vector2(12.0, 12.0)), TacticalMapOverlay.SAFE_COLOR, true)
		if font != null:
			_draw_ink_label(font, sp + Vector2(9.0, 3.0), str(_map_data.get("safe_label", "СЕЙФ")), 9)

	var tgt_var: Variant = _map_data.get("target_pos")
	if tgt_var is Vector3:
		var tp: Vector2 = world_to_map_point(tgt_var as Vector3)
		var pts: PackedVector2Array = PackedVector2Array([
			tp + Vector2(0.0, -8.0),
			tp + Vector2(8.0, 0.0),
			tp + Vector2(0.0, 8.0),
			tp + Vector2(-8.0, 0.0),
		])
		draw_colored_polygon(pts, TacticalMapOverlay.TARGET_COLOR)
		if font != null:
			_draw_ink_label(font, tp + Vector2(10.0, 3.0), "ЦЕЛЬ", 9)

	# Planned route line from inactive partner to selected tactical point
	if _show_route and _selected_point_id != &"":
		var partner_key: String = "dan_pos" if _partner_id == &"dan" else "victor_pos"
		var start_var: Variant = _map_data.get(partner_key)
		var goal_pos_3d: Vector3 = _find_point_position(_selected_point_id)
		if start_var is Vector3 and goal_pos_3d != Vector3.INF:
			var from_pt: Vector2 = world_to_map_point(start_var as Vector3)
			var to_pt: Vector2 = world_to_map_point(goal_pos_3d)
			_draw_dashed_line(from_pt, to_pt, ROUTE_LINE_COLOR, 2.2, 8.0, 5.0)

	# Tactical point pins
	var idx: int = 1
	for pt_info: Dictionary in _tactical_points:
		var pos_var: Variant = pt_info.get("position", Vector3.ZERO)
		if not (pos_var is Vector3):
			continue
		var id_var: Variant = pt_info.get("id", &"")
		var pt_id: StringName = id_var as StringName if id_var is StringName else StringName(str(id_var))
		var bluff_var: Variant = pt_info.get("bluff_recommended", false)
		var is_bluff: bool = bluff_var as bool if bluff_var is bool else false
		var is_selected: bool = _show_route and (pt_id == _selected_point_id)

		var mp: Vector2 = world_to_map_point(pos_var as Vector3)
		if is_selected:
			draw_arc(mp, 14.5, 0.0, TAU, 24, TacticalMapOverlay.LABEL_OUTLINE_COLOR, 4.0)
			draw_arc(mp, 14.5, 0.0, TAU, 24, PIN_COLOR_SELECTED, 2.4)
		var pin_col: Color = PIN_COLOR_SELECTED if is_selected else (PIN_COLOR_BLUFF if is_bluff else PIN_COLOR_IDLE)
		draw_circle(mp, 9.5, TacticalMapOverlay.LABEL_OUTLINE_COLOR)
		draw_circle(mp, 8.0, pin_col)
		if font != null:
			var num_col: Color = Color(0.12, 0.1, 0.08, 1.0) if is_selected else Color(0.95, 0.91, 0.82, 1.0)
			draw_string(font, mp + Vector2(-3.5, 4.0), str(idx), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, num_col)
			var lbl: String = str(pt_info.get("label", ""))
			if not lbl.is_empty():
				_draw_ink_label(font, mp + Vector2(12.0, 4.0), lbl, 10)
		idx += 1

	# Operative starting markers
	var v_var: Variant = _map_data.get("victor_pos")
	if v_var is Vector3:
		_draw_operative_marker(world_to_map_point(v_var as Vector3), "V", TacticalMapOverlay.VICTOR_COLOR, _partner_id != &"victor", font)
	var d_var: Variant = _map_data.get("dan_pos")
	if d_var is Vector3:
		_draw_operative_marker(world_to_map_point(d_var as Vector3), "D", TacticalMapOverlay.DAN_COLOR, _partner_id != &"dan", font)


func _find_point_position(point_id: StringName) -> Vector3:
	for pt_info: Dictionary in _tactical_points:
		var id_var: Variant = pt_info.get("id", &"")
		var cur_id: StringName = id_var as StringName if id_var is StringName else StringName(str(id_var))
		if cur_id == point_id:
			var pos_var: Variant = pt_info.get("position", Vector3.INF)
			return pos_var as Vector3 if pos_var is Vector3 else Vector3.INF
	return Vector3.INF


func _draw_dashed_line(from_pt: Vector2, to_pt: Vector2, color: Color, width: float, dash_len: float, gap_len: float) -> void:
	var seg: Vector2 = to_pt - from_pt
	var total: float = seg.length()
	if total < 1.0:
		return
	var dir: Vector2 = seg / total
	var traveled: float = 0.0
	while traveled < total:
		var seg_end: float = minf(traveled + dash_len, total)
		draw_line(from_pt + dir * traveled, from_pt + dir * seg_end, color, width)
		traveled += dash_len + gap_len


func _draw_ink_label(font: Font, pos: Vector2, text: String, font_size: int) -> void:
	draw_string_outline(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, TacticalMapOverlay.LABEL_OUTLINE_SIZE, TacticalMapOverlay.LABEL_OUTLINE_COLOR)
	draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, TacticalMapOverlay.LABEL_TEXT_COLOR)


func _draw_operative_marker(pos: Vector2, glyph: String, color: Color, is_starter: bool, font: Font) -> void:
	if is_starter:
		draw_arc(pos, 12.0, 0.0, TAU, 24, PIN_COLOR_SELECTED, 2.2)
	draw_circle(pos, 7.6, TacticalMapOverlay.LABEL_OUTLINE_COLOR)
	draw_circle(pos, 6.2, color)
	if font != null:
		draw_string(font, pos + Vector2(-3.5, 4.0), glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.95, 0.91, 0.82, 1.0))

