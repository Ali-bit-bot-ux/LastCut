class_name HeistPlanningOverlay
extends CanvasLayer

signal plan_confirmed(plan: HeistPlanData)

const SELECTED_TINT: Color = Color(1.0, 0.84, 0.42, 1.0)
const DEFAULT_TINT: Color = Color(0.86, 0.84, 0.80, 1.0)

@onready var _map_canvas: PlanningMapCanvas = get_node_or_null("Root/Panel/Margin/HBox/PlanningMapCanvas") as PlanningMapCanvas
@onready var _title_label: Label = get_node_or_null("Root/Panel/Margin/HBox/RightColumn/TitleLabel") as Label
@onready var _partner_header_label: Label = get_node_or_null("Root/Panel/Margin/HBox/RightColumn/PartnerHeaderLabel") as Label
@onready var _victor_button: Button = get_node_or_null("Root/Panel/Margin/HBox/RightColumn/StarterRow/VictorButton") as Button
@onready var _dan_button: Button = get_node_or_null("Root/Panel/Margin/HBox/RightColumn/StarterRow/DanButton") as Button
@onready var _follow_button: Button = get_node_or_null("Root/Panel/Margin/HBox/RightColumn/InstructionRow/FollowButton") as Button
@onready var _move_to_point_button: Button = get_node_or_null("Root/Panel/Margin/HBox/RightColumn/InstructionRow/MoveToPointButton") as Button
@onready var _auto_bluff_button: Button = get_node_or_null("Root/Panel/Margin/HBox/RightColumn/InstructionRow/AutoBluffButton") as Button
@onready var _points_container: GridContainer = get_node_or_null("Root/Panel/Margin/HBox/RightColumn/PointsGrid") as GridContainer
@onready var _silent_button: Button = get_node_or_null("Root/Panel/Margin/HBox/RightColumn/ApproachRow/SilentButton") as Button
@onready var _loud_button: Button = get_node_or_null("Root/Panel/Margin/HBox/RightColumn/ApproachRow/LoudButton") as Button
@onready var _approach_hint_label: Label = get_node_or_null("Root/Panel/Margin/HBox/RightColumn/ApproachHintLabel") as Label
@onready var _start_button: Button = get_node_or_null("Root/Panel/Margin/HBox/RightColumn/StartHeistButton") as Button

var _plan: HeistPlanData = HeistPlanData.new()
var _tactical_points: Array[Dictionary] = []
var _point_buttons: Dictionary = {}


func _ready() -> void:
	if _victor_button != null:
		_victor_button.pressed.connect(func() -> void: select_starting_character(&"victor"))
	if _dan_button != null:
		_dan_button.pressed.connect(func() -> void: select_starting_character(&"dan"))
	if _follow_button != null:
		_follow_button.pressed.connect(func() -> void: select_instruction(HeistPlanData.PartnerInstruction.FOLLOW))
	if _move_to_point_button != null:
		_move_to_point_button.pressed.connect(func() -> void: select_instruction(HeistPlanData.PartnerInstruction.MOVE_TO_POINT))
	if _auto_bluff_button != null:
		_auto_bluff_button.pressed.connect(func() -> void: select_instruction(HeistPlanData.PartnerInstruction.AUTO_BLUFF))
	if _silent_button != null:
		_silent_button.pressed.connect(func() -> void: select_approach(HeistPlanData.Approach.SILENT))
	if _loud_button != null:
		_loud_button.pressed.connect(func() -> void: select_approach(HeistPlanData.Approach.LOUD))
	if _start_button != null:
		_start_button.pressed.connect(_on_start_pressed)
	if _map_canvas != null:
		_map_canvas.point_selected.connect(select_point)
	_refresh_ui()


func set_location_title(location: String) -> void:
	if _title_label != null:
		_title_label.text = "ПЛАНИРОВАНИЕ — %s" % location.to_upper()


func get_title_text() -> String:
	return _title_label.text if _title_label != null else ""


func configure_points(points: Array[Dictionary], map_data: Dictionary) -> void:
	_tactical_points = points.duplicate(true)
	if _map_canvas != null:
		_map_canvas.configure(_tactical_points, map_data)
	_rebuild_point_buttons()
	if not _tactical_points.is_empty():
		var found_existing: bool = false
		for pt_info: Dictionary in _tactical_points:
			var id_var: Variant = pt_info.get("id", &"")
			var cur_id: StringName = id_var as StringName if id_var is StringName else StringName(str(id_var))
			if cur_id == _plan.target_point_id:
				found_existing = true
				break
		if not found_existing:
			var first_id_var: Variant = _tactical_points[0].get("id", &"")
			var first_id: StringName = first_id_var as StringName if first_id_var is StringName else StringName(str(first_id_var))
			_apply_selected_point(first_id)
	_refresh_ui()


func open() -> void:
	visible = true
	_refresh_ui()


func close() -> void:
	visible = false


func select_starting_character(char_id: StringName) -> void:
	_plan.starting_character_id = char_id
	_plan.sanitize()
	_refresh_ui()


func select_instruction(instr: HeistPlanData.PartnerInstruction) -> void:
	_plan.partner_instruction = instr
	_plan.sanitize()
	if _plan.partner_instruction == HeistPlanData.PartnerInstruction.AUTO_BLUFF:
		var bluff_id: StringName = _find_recommended_bluff_point_id()
		if bluff_id != &"":
			_apply_selected_point(bluff_id)
	elif _plan.partner_instruction == HeistPlanData.PartnerInstruction.MOVE_TO_POINT and _plan.target_point_id == &"" and not _tactical_points.is_empty():
		var first_id_var: Variant = _tactical_points[0].get("id", &"")
		_apply_selected_point(first_id_var as StringName if first_id_var is StringName else StringName(str(first_id_var)))
	_refresh_ui()


func select_point(point_id: StringName) -> void:
	_apply_selected_point(point_id)
	if _plan.partner_instruction == HeistPlanData.PartnerInstruction.FOLLOW:
		_plan.partner_instruction = HeistPlanData.PartnerInstruction.MOVE_TO_POINT
	_refresh_ui()


func select_approach(approach: HeistPlanData.Approach) -> void:
	_plan.approach = approach
	_refresh_ui()


func build_plan() -> HeistPlanData:
	_plan.sanitize()
	return _plan.duplicate() as HeistPlanData


func get_start_button() -> Button:
	return _start_button


func get_auto_bluff_button() -> Button:
	return _auto_bluff_button


func get_paper_texture_rect() -> TextureRect:
	return _map_canvas.get_paper_texture_rect() if _map_canvas != null else null


func get_map_canvas() -> PlanningMapCanvas:
	return _map_canvas


func _apply_selected_point(point_id: StringName) -> void:
	for pt_info: Dictionary in _tactical_points:
		var id_var: Variant = pt_info.get("id", &"")
		var cur_id: StringName = id_var as StringName if id_var is StringName else StringName(str(id_var))
		if cur_id == point_id:
			_plan.target_point_id = cur_id
			_plan.target_point_label = str(pt_info.get("label", ""))
			var pos_var: Variant = pt_info.get("position", Vector3.ZERO)
			_plan.target_point_position = pos_var as Vector3 if pos_var is Vector3 else Vector3.ZERO
			return


func _find_recommended_bluff_point_id() -> StringName:
	for pt_info: Dictionary in _tactical_points:
		var bluff_var: Variant = pt_info.get("bluff_recommended", false)
		if bluff_var is bool and (bluff_var as bool):
			var id_var: Variant = pt_info.get("id", &"")
			return id_var as StringName if id_var is StringName else StringName(str(id_var))
	return &""


func _rebuild_point_buttons() -> void:
	if _points_container == null:
		return
	for child: Node in _points_container.get_children():
		child.queue_free()
	_point_buttons.clear()
	var idx: int = 1
	for pt_info: Dictionary in _tactical_points:
		var id_var: Variant = pt_info.get("id", &"")
		var pt_id: StringName = id_var as StringName if id_var is StringName else StringName(str(id_var))
		var label: String = str(pt_info.get("label", "Точка"))
		var btn: Button = Button.new()
		btn.text = "%d. %s" % [idx, label]
		btn.focus_mode = Control.FOCUS_NONE
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0, 38)
		btn.pressed.connect(func() -> void: select_point(pt_id))
		_points_container.add_child(btn)
		_point_buttons[pt_id] = btn
		idx += 1


func _refresh_ui() -> void:
	var partner_id: StringName = _plan.get_partner_character_id()
	var bluff_allowed: bool = _plan.is_auto_bluff_allowed()
	var uses_point: bool = (_plan.partner_instruction != HeistPlanData.PartnerInstruction.FOLLOW)

	if _partner_header_label != null:
		var partner_name: String = "Дэн" if partner_id == &"dan" else "Виктор"
		_partner_header_label.text = "Инструкция напарнику (%s)" % partner_name

	if _victor_button != null:
		_victor_button.modulate = SELECTED_TINT if _plan.starting_character_id == &"victor" else DEFAULT_TINT
	if _dan_button != null:
		_dan_button.modulate = SELECTED_TINT if _plan.starting_character_id == &"dan" else DEFAULT_TINT

	if _follow_button != null:
		_follow_button.modulate = SELECTED_TINT if _plan.partner_instruction == HeistPlanData.PartnerInstruction.FOLLOW else DEFAULT_TINT
	if _move_to_point_button != null:
		_move_to_point_button.modulate = SELECTED_TINT if _plan.partner_instruction == HeistPlanData.PartnerInstruction.MOVE_TO_POINT else DEFAULT_TINT
	if _auto_bluff_button != null:
		_auto_bluff_button.disabled = not bluff_allowed
		_auto_bluff_button.modulate = SELECTED_TINT if _plan.partner_instruction == HeistPlanData.PartnerInstruction.AUTO_BLUFF else DEFAULT_TINT

	for key_var: Variant in _point_buttons.keys():
		var pt_id: StringName = key_var as StringName
		var btn: Button = _point_buttons.get(key_var) as Button
		if btn != null:
			btn.disabled = not uses_point
			btn.modulate = SELECTED_TINT if (uses_point and pt_id == _plan.target_point_id) else DEFAULT_TINT

	if _silent_button != null:
		_silent_button.modulate = SELECTED_TINT if _plan.approach == HeistPlanData.Approach.SILENT else DEFAULT_TINT
	if _loud_button != null:
		_loud_button.modulate = SELECTED_TINT if _plan.approach == HeistPlanData.Approach.LOUD else DEFAULT_TINT

	if _approach_hint_label != null:
		if _plan.approach == HeistPlanData.Approach.SILENT:
			_approach_hint_label.text = "Тихий: у Виктора глушитель (шум 4.5 м), -30% запасных патронов."
		else:
			_approach_hint_label.text = "Силовой: +30% запасных патронов, +25 HP Дэну, стандартный громкий шум."

	if _map_canvas != null:
		_map_canvas.set_selection_state(partner_id, _plan.target_point_id, uses_point)


func _on_start_pressed() -> void:
	plan_confirmed.emit(build_plan())

