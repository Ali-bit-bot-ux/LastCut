class_name TacticalMapOverlay
extends Control

const PAPER_MAP_PATH: String = "res://assets/textures/ui/pier4_map_paper.jpeg"
const INNER_MIN_UV: Vector2 = Vector2(0.09, 0.09)
const INNER_MAX_UV: Vector2 = Vector2(0.91, 0.91)
const LEGEND_HEIGHT: float = 34.0

const FRAME_COLOR: Color = Color(0.28, 0.22, 0.17, 0.9)
const FALLBACK_PAPER_COLOR: Color = Color(0.76, 0.70, 0.59, 0.96)
const LEGEND_BG_COLOR: Color = Color(0.15, 0.13, 0.11, 0.94)
const LEGEND_TEXT_COLOR: Color = Color(0.86, 0.80, 0.69, 0.96)
const INK_TEXT_COLOR: Color = Color(0.11, 0.10, 0.09, 0.98)
const LABEL_TEXT_COLOR: Color = Color("#e6dcc8")
const LABEL_OUTLINE_COLOR: Color = Color("#120e0a")
const LABEL_OUTLINE_SIZE: int = 3
const MARKER_LABEL_FONT_SIZE: int = 10

# Muted noir ink palette readable on light aged paper
const VICTOR_COLOR: Color = Color(0.11, 0.24, 0.38, 1.0)
const DAN_COLOR: Color = Color(0.66, 0.28, 0.14, 1.0)
const TARGET_COLOR: Color = Color(0.58, 0.11, 0.12, 1.0)
const SAFE_COLOR: Color = Color(0.24, 0.36, 0.24, 1.0)
const EXIT_COLOR_LOCKED: Color = Color(0.30, 0.28, 0.26, 0.88)
const EXIT_COLOR_OPEN: Color = Color(0.18, 0.42, 0.24, 1.0)

@onready var _paper_texture_rect: TextureRect = get_node_or_null("MapPaperTexture") as TextureRect

var _map_data: Dictionary = {}


func _ready() -> void:
	_sync_paper_rect()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_sync_paper_rect()


func set_map_data(data: Dictionary) -> void:
	_map_data = data.duplicate(true)
	_sync_paper_rect()
	queue_redraw()


func get_last_map_data() -> Dictionary:
	return _map_data.duplicate(true)


func get_paper_texture_rect() -> TextureRect:
	return _paper_texture_rect


func get_paper_rect() -> Rect2:
	var draw_size: float = maxf(minf(size.x - 8.0, size.y - LEGEND_HEIGHT - 8.0), 64.0)
	var pos_x: float = (size.x - draw_size) * 0.5
	var pos_y: float = maxf((size.y - LEGEND_HEIGHT - draw_size) * 0.5, 0.0)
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
	return _world_to_canvas(world_pos, min_b, max_b, get_inner_wall_rect())


func _get_bool(key: String, default_value: bool) -> bool:
	var val: Variant = _map_data.get(key, default_value)
	return val as bool if val is bool else default_value


func _world_to_canvas(world_pos: Vector3, min_b: Vector2, max_b: Vector2, rect: Rect2) -> Vector2:
	var span_x: float = maxf(max_b.x - min_b.x, 1.0)
	var span_y: float = maxf(max_b.y - min_b.y, 1.0)
	var nx: float = clampf((world_pos.x - min_b.x) / span_x, 0.0, 1.0)
	var ny: float = clampf((world_pos.z - min_b.y) / span_y, 0.0, 1.0)
	return Vector2(rect.position.x + nx * rect.size.x, rect.position.y + ny * rect.size.y)


func _sync_paper_rect() -> void:
	if _paper_texture_rect == null:
		return
	var pr: Rect2 = get_paper_rect()
	_paper_texture_rect.position = pr.position
	_paper_texture_rect.size = pr.size
	_paper_texture_rect.visible = _get_bool("is_chapter_1", true)


func _draw() -> void:
	_sync_paper_rect()

	var paper_rect: Rect2 = get_paper_rect()
	var inner_rect: Rect2 = get_inner_wall_rect()
	var is_ch1: bool = _get_bool("is_chapter_1", true)

	if not is_ch1 or _paper_texture_rect == null or _paper_texture_rect.texture == null:
		draw_rect(paper_rect, FALLBACK_PAPER_COLOR, true)
		draw_rect(inner_rect, FRAME_COLOR, false, 2.0)
		MapSchematic.draw(self, _map_data, world_to_map_point)

	# Subtle dark ink border around the 1:1 sheet
	draw_rect(paper_rect, FRAME_COLOR, false, 2.0)

	var min_var: Variant = _map_data.get("bounds_min", Vector2(-22.0, -22.0))
	var max_var: Variant = _map_data.get("bounds_max", Vector2(22.0, 22.0))
	var min_b: Vector2 = min_var as Vector2 if min_var is Vector2 else Vector2(-22.0, -22.0)
	var max_b: Vector2 = max_var as Vector2 if max_var is Vector2 else Vector2(22.0, 22.0)

	var font: Font = ThemeDB.fallback_font
	var active_id_var: Variant = _map_data.get("active_id", &"")
	var active_id: StringName = active_id_var as StringName if active_id_var is StringName else &""

	# Extraction Zone (getaway car)
	var ex_var: Variant = _map_data.get("extraction_pos")
	if ex_var is Vector3:
		var ep: Vector2 = _world_to_canvas(ex_var as Vector3, min_b, max_b, inner_rect)
		var unlocked: bool = _get_bool("extraction_unlocked", false)
		var e_col: Color = EXIT_COLOR_OPEN if unlocked else EXIT_COLOR_LOCKED
		draw_rect(Rect2(ep - Vector2(12.0, 7.0), Vector2(24.0, 14.0)), e_col * Color(1, 1, 1, 0.25), true)
		draw_rect(Rect2(ep - Vector2(12.0, 7.0), Vector2(24.0, 14.0)), e_col, false, 2.2)
		if font != null:
			_draw_ink_label(font, ep + Vector2(-17.0, 34.0), "ОТХОД", MARKER_LABEL_FONT_SIZE)

	# Bonus Safe
	var safe_var: Variant = _map_data.get("safe_pos")
	if safe_var is Vector3:
		var sp: Vector2 = _world_to_canvas(safe_var as Vector3, min_b, max_b, inner_rect)
		var bonus_done: bool = _get_bool("bonus_secured", false)
		var s_col: Color = SAFE_COLOR * Color(1, 1, 1, 0.55) if bonus_done else SAFE_COLOR
		var s_box: Rect2 = Rect2(sp - Vector2(7.0, 7.0), Vector2(14.0, 14.0))
		if bonus_done:
			draw_rect(s_box, s_col, false, 2.2)
		else:
			draw_rect(s_box, s_col, true)
			draw_rect(s_box, INK_TEXT_COLOR, false, 1.4)
		if font != null:
			var safe_label: String = str(_map_data.get("safe_label", "СЕЙФ"))
			_draw_ink_label(font, sp + Vector2(10.0, 3.0), safe_label if not bonus_done else safe_label + " ✓", MARKER_LABEL_FONT_SIZE, 0.7 if bonus_done else 1.0)

	# Target Case (Primary)
	var tgt_var: Variant = _map_data.get("target_pos")
	if tgt_var is Vector3:
		var tp: Vector2 = _world_to_canvas(tgt_var as Vector3, min_b, max_b, inner_rect)
		var tgt_done: bool = _get_bool("target_secured", false)
		var t_col: Color = TARGET_COLOR * Color(1, 1, 1, 0.55) if tgt_done else TARGET_COLOR
		var pts: PackedVector2Array = PackedVector2Array([
			tp + Vector2(0.0, -9.5),
			tp + Vector2(9.5, 0.0),
			tp + Vector2(0.0, 9.5),
			tp + Vector2(-9.5, 0.0),
		])
		draw_colored_polygon(pts, t_col)
		draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]]), INK_TEXT_COLOR, 1.4)
		if font != null:
			_draw_ink_label(font, tp + Vector2(12.0, 3.0), "ЦЕЛЬ" if not tgt_done else "ЦЕЛЬ ✓", MARKER_LABEL_FONT_SIZE, 0.7 if tgt_done else 1.0)

	# Operatives
	var v_var: Variant = _map_data.get("victor_pos")
	if v_var is Vector3:
		var vp: Vector2 = _world_to_canvas(v_var as Vector3, min_b, max_b, inner_rect)
		_draw_operative_marker(vp, "V", VICTOR_COLOR, active_id == &"victor", font)

	var d_var: Variant = _map_data.get("dan_pos")
	if d_var is Vector3:
		var dp: Vector2 = _world_to_canvas(d_var as Vector3, min_b, max_b, inner_rect)
		_draw_operative_marker(dp, "D", DAN_COLOR, active_id == &"dan", font)

	# Compact noir legend strip at bottom
	var legend_rect: Rect2 = Rect2(Vector2(0.0, size.y - LEGEND_HEIGHT), Vector2(size.x, LEGEND_HEIGHT))
	draw_rect(legend_rect, LEGEND_BG_COLOR, true)
	draw_rect(legend_rect, FRAME_COLOR, false, 1.0)
	if font != null:
		var ly: float = legend_rect.position.y + 21.0
		var lx: float = 14.0
		draw_string(font, Vector2(lx, ly), "V", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.54, 0.72, 0.88, 1.0))
		draw_string(font, Vector2(lx + 14.0, ly), "ВИКТОР", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, LEGEND_TEXT_COLOR)
		draw_string(font, Vector2(lx + 86.0, ly), "D", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.86, 0.56, 0.36, 1.0))
		draw_string(font, Vector2(lx + 100.0, ly), "ДЭН", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, LEGEND_TEXT_COLOR)
		draw_string(font, Vector2(lx + 150.0, ly), "◆", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.82, 0.34, 0.32, 1.0))
		draw_string(font, Vector2(lx + 165.0, ly), "ЦЕЛЬ", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, LEGEND_TEXT_COLOR)
		draw_string(font, Vector2(lx + 224.0, ly), "■", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.52, 0.66, 0.50, 1.0))
		draw_string(font, Vector2(lx + 239.0, ly), str(_map_data.get("safe_label", "СЕЙФ")), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, LEGEND_TEXT_COLOR)
		draw_string(font, Vector2(lx + 300.0, ly), "▭", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.48, 0.70, 0.52, 1.0))
		draw_string(font, Vector2(lx + 316.0, ly), "ОТХОД", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, LEGEND_TEXT_COLOR)


func _draw_ink_label(font: Font, pos: Vector2, text: String, font_size: int = MARKER_LABEL_FONT_SIZE, alpha: float = 1.0) -> void:
	var outline_col: Color = Color(LABEL_OUTLINE_COLOR.r, LABEL_OUTLINE_COLOR.g, LABEL_OUTLINE_COLOR.b, alpha)
	var text_col: Color = Color(LABEL_TEXT_COLOR.r, LABEL_TEXT_COLOR.g, LABEL_TEXT_COLOR.b, alpha)
	draw_string_outline(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, LABEL_OUTLINE_SIZE, outline_col)
	draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, text_col)


func _draw_operative_marker(pos: Vector2, glyph: String, color: Color, is_active: bool, font: Font) -> void:
	if is_active:
		draw_arc(pos, 12.5, 0.0, TAU, 24, INK_TEXT_COLOR, 3.0)
		draw_arc(pos, 12.5, 0.0, TAU, 24, color, 1.6)
	draw_circle(pos, 8.2, INK_TEXT_COLOR)
	draw_circle(pos, 6.8, color)
	if font != null:
		draw_string(font, pos + Vector2(-4.0, 4.0), glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.95, 0.91, 0.82, 1.0))
