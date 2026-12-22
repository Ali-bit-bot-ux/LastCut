class_name CutsceneManager
extends Node
## Plays in-engine camera cutscenes: letterbox, title card, radio subtitles, skipping.
## The scene tree keeps running; whoever starts a cutscene freezes the gameplay it cares about.

signal cutscene_started()
signal cutscene_finished(was_skipped: bool)

const OVERLAY_LAYER: int = 30
const LETTERBOX_RATIO: float = 0.11
const FADE_IN_SEC: float = 0.7
## Long lines wrap instead of touching the edges of a narrow screen.
const SUBTITLE_SIDE_MARGIN: float = 0.14
const CAMERA_FOV: float = 60.0

var _camera: Camera3D = null
var _overlay: CanvasLayer = null
var _fade: ColorRect = null
var _title_label: Label = null
var _subtitle_label: Label = null
var _shots: Array[CutsceneShot] = []
var _shot_index: int = -1
var _shot_elapsed: float = 0.0
var _total_elapsed: float = 0.0
var _is_playing: bool = false
var _return_camera: Camera3D = null
var _match_fov: float = CAMERA_FOV


func _ready() -> void:
	_camera = Camera3D.new()
	_camera.name = "CutsceneCamera"
	_camera.near = 0.08
	_camera.far = 200.0
	_camera.cull_mask = 0xFFFFF & ~ColdCalculationAbility.HIGHLIGHT_LAYER_MASK
	add_child(_camera)
	_build_overlay()


func _process(delta: float) -> void:
	if not _is_playing:
		return
	_shot_elapsed += delta
	_total_elapsed += delta
	_fade.color.a = clampf(1.0 - _total_elapsed / FADE_IN_SEC, 0.0, 1.0)
	while _shot_elapsed >= _shots[_shot_index].duration:
		if _shot_index + 1 >= _shots.size():
			_finish(false)
			return
		_shot_elapsed -= _shots[_shot_index].duration
		_start_shot(_shot_index + 1)
	_apply_camera(_shot_elapsed / _shots[_shot_index].duration)


func _input(event: InputEvent) -> void:
	if not _is_playing:
		return
	for action: StringName in [InputActions.JUMP, InputActions.INTERACT, InputActions.RELEASE_MOUSE]:
		if event.is_action_pressed(action):
			get_viewport().set_input_as_handled()
			skip()
			return


## `keep_view` leaves the last frame on screen, for a summary shown over it.
## Otherwise the last shot blends into the field of view of the gameplay camera.
func play(shots: Array[CutsceneShot], keep_view: bool = false) -> void:
	if shots.is_empty() or _is_playing:
		return
	_shots = shots.duplicate()
	_return_camera = null if keep_view else get_viewport().get_camera_3d()
	_match_fov = _return_camera.fov if _return_camera != null else CAMERA_FOV
	_is_playing = true
	_total_elapsed = 0.0
	_shot_elapsed = 0.0
	_fade.color.a = 1.0
	_overlay.visible = true
	_camera.make_current()
	cutscene_started.emit()
	_start_shot(0)
	_apply_camera(0.0)


func skip() -> void:
	if _is_playing:
		_finish(true)


func is_playing() -> bool:
	return _is_playing


func get_camera() -> Camera3D:
	return _camera


## Sky and fog of a finale stage; null returns to the environment of the location.
func set_environment(environment: Environment) -> void:
	_camera.environment = environment


func get_title_text() -> String:
	return _title_label.text


func get_subtitle_text() -> String:
	return _subtitle_label.text


func bind_radio(radio: RadioDialogueManager) -> void:
	radio.line_started.connect(_on_radio_line_started)
	radio.queue_completed.connect(func() -> void: _subtitle_label.text = "")


func _start_shot(index: int) -> void:
	_shot_index = index
	var shot: CutsceneShot = _shots[index]
	_title_label.text = shot.title
	if shot.on_start.is_valid():
		shot.on_start.call()


func _apply_camera(weight: float) -> void:
	_camera.global_transform = _shots[_shot_index].sample(clampf(weight, 0.0, 1.0))
	var is_last: bool = _shot_index == _shots.size() - 1
	_camera.fov = lerpf(CAMERA_FOV, _match_fov, smoothstep(0.0, 1.0, weight)) if is_last else CAMERA_FOV


func _finish(was_skipped: bool) -> void:
	_shot_index = _shots.size() - 1
	_apply_camera(1.0)
	_is_playing = false
	_overlay.visible = false
	_title_label.text = ""
	_subtitle_label.text = ""
	if _return_camera != null and is_instance_valid(_return_camera):
		_return_camera.make_current()
	cutscene_finished.emit(was_skipped)


func _on_radio_line_started(_speaker_id: StringName, speaker_name: String, text: String, accent_color: Color) -> void:
	if not _is_playing:
		return
	_subtitle_label.text = "%s: %s" % [speaker_name, text]
	_subtitle_label.add_theme_color_override("font_color", accent_color.lerp(Color.WHITE, 0.45))


func _build_overlay() -> void:
	_overlay = CanvasLayer.new()
	_overlay.name = "CutsceneOverlay"
	_overlay.layer = OVERLAY_LAYER
	_overlay.visible = false
	add_child(_overlay)
	_fade = _add_bar(0.0, 1.0)
	_add_bar(0.0, LETTERBOX_RATIO)
	_add_bar(1.0 - LETTERBOX_RATIO, 1.0)
	_title_label = _add_label(0.4, 0.6, 46, Color(0.95, 0.9, 0.8))
	_subtitle_label = _add_label(0.76, 0.885, 21, Color.WHITE)
	_subtitle_label.anchor_left = SUBTITLE_SIDE_MARGIN
	_subtitle_label.anchor_right = 1.0 - SUBTITLE_SIDE_MARGIN

	var skip_button: Button = Button.new()
	skip_button.text = "Пропустить ▸" if OS.has_feature("mobile") else "[SPACE] Пропустить"
	skip_button.focus_mode = Control.FOCUS_NONE
	skip_button.flat = true
	skip_button.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	skip_button.offset_left = -230.0
	skip_button.offset_top = -64.0
	skip_button.offset_right = -24.0
	skip_button.offset_bottom = -14.0
	skip_button.pressed.connect(skip)
	_overlay.add_child(skip_button)


func _add_bar(top: float, bottom: float) -> ColorRect:
	var bar: ColorRect = ColorRect.new()
	bar.color = Color.BLACK
	_place(bar, top, bottom)
	return bar


func _add_label(top: float, bottom: float, font_size: int, color: Color) -> Label:
	var label: Label = Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.9))
	label.add_theme_constant_override("outline_size", 6)
	_place(label, top, bottom)
	return label


func _place(control: Control, top: float, bottom: float) -> void:
	control.anchor_right = 1.0
	control.anchor_top = top
	control.anchor_bottom = bottom
	control.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.add_child(control)
