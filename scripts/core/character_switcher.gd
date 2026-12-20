class_name CharacterSwitcher
extends Node3D

enum TransitionMode {
	NONE = 0,
	DIRECT_SHORT = 1,
	OVERHEAD_GTA = 2,
}

signal switch_started(from_character: PlayerCharacter, to_character: PlayerCharacter, mode: TransitionMode)
signal switch_completed(active_character: PlayerCharacter, active_index: int)

@export var distance_threshold: float = 8.0
@export var short_duration: float = 0.4
@export var long_duration: float = 0.85
@export var overhead_height: float = 9.0
@export var overhead_pitch_deg: float = 80.0

var _characters: Array[PlayerCharacter] = []
var _active_index: int = -1
var _is_transitioning: bool = false
var _last_transition_mode: TransitionMode = TransitionMode.NONE
var _camera: Camera3D = null
var _active_tween: Tween = null


func _ready() -> void:
	_ensure_camera()


func _exit_tree() -> void:
	_disconnect_character_signals()
	_kill_tween()


func setup(characters: Array[PlayerCharacter], initial_index: int = 0) -> void:
	_disconnect_character_signals()
	_kill_tween()
	_ensure_camera()
	_characters = characters.duplicate()
	_is_transitioning = false
	_last_transition_mode = TransitionMode.NONE

	if _characters.is_empty():
		_active_index = -1
		return

	for ch: PlayerCharacter in _characters:
		if is_instance_valid(ch) and not ch.downed_entered.is_connected(_on_character_downed):
			ch.downed_entered.connect(_on_character_downed)

	var clamped_index: int = clampi(initial_index, 0, _characters.size() - 1)
	_active_index = clamped_index

	for i: int in range(_characters.size()):
		var ch: PlayerCharacter = _characters[i]
		if is_instance_valid(ch):
			ch.set_active(i == _active_index)

	var active_char: PlayerCharacter = _characters[_active_index]
	if is_instance_valid(active_char):
		_attach_camera_to_character(active_char)
		switch_completed.emit(active_char, _active_index)


func switch_to_next() -> bool:
	if _characters.size() < 2:
		return false
	var next_index: int = (_active_index + 1) % _characters.size()
	return switch_to_index(next_index)


func switch_to_index(target_index: int) -> bool:
	if _is_transitioning:
		return false
	if target_index < 0 or target_index >= _characters.size():
		return false
	if target_index == _active_index:
		return false

	var from_char: PlayerCharacter = _characters[_active_index] if (_active_index >= 0 and _active_index < _characters.size()) else null
	var to_char: PlayerCharacter = _characters[target_index]
	if from_char == null or not is_instance_valid(from_char) or not is_instance_valid(to_char):
		return false
	if to_char.is_downed() or to_char.is_dead():
		return false

	_ensure_camera()
	var start_xform: Transform3D = _camera.global_transform
	var target_xform: Transform3D = to_char.get_camera_global_transform()
	var distance: float = from_char.global_position.distance_to(to_char.global_position)
	var mode: TransitionMode = TransitionMode.DIRECT_SHORT if distance < distance_threshold else TransitionMode.OVERHEAD_GTA

	_is_transitioning = true
	_last_transition_mode = mode

	# Auto-disable outgoing ability and lock input on both operatives during flight
	from_char.deactivate_ability(false)
	from_char.set_active(false)
	to_char.set_active(false)

	_detach_camera_for_flight(start_xform)
	var audio: AudioManager = AudioManager.get_instance(get_tree())
	if audio != null:
		audio.play_sfx(AudioManager.SFX_CAMERA_SWITCH, -8.0)
	switch_started.emit(from_char, to_char, mode)

	_kill_tween()
	_active_tween = create_tween()

	if mode == TransitionMode.DIRECT_SHORT:
		_active_tween.set_trans(Tween.TRANS_CUBIC)
		_active_tween.set_ease(Tween.EASE_IN_OUT)
		_active_tween.tween_method(
			func(weight: float) -> void:
				_apply_interpolated_transform(start_xform, target_xform, weight),
			0.0,
			1.0,
			short_duration
		)
	else:
		var apex_y: float = maxf(start_xform.origin.y, target_xform.origin.y) + overhead_height
		var overhead_pitch_rad: float = -deg_to_rad(overhead_pitch_deg)
		var from_yaw: float = from_char.global_rotation.y
		var to_yaw: float = to_char.global_rotation.y

		var high_from_xform: Transform3D = Transform3D(
			Basis.from_euler(Vector3(overhead_pitch_rad, from_yaw, 0.0)),
			Vector3(start_xform.origin.x, apex_y, start_xform.origin.z)
		)
		var high_to_xform: Transform3D = Transform3D(
			Basis.from_euler(Vector3(overhead_pitch_rad, to_yaw, 0.0)),
			Vector3(target_xform.origin.x, apex_y, target_xform.origin.z)
		)

		var phase_up: float = long_duration * 0.33
		var phase_glide: float = long_duration * 0.34
		var phase_down: float = long_duration * 0.33

		_active_tween.tween_method(
			func(weight: float) -> void:
				_apply_interpolated_transform(start_xform, high_from_xform, weight),
			0.0,
			1.0,
			phase_up
		).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

		_active_tween.tween_method(
			func(weight: float) -> void:
				_apply_interpolated_transform(high_from_xform, high_to_xform, weight),
			0.0,
			1.0,
			phase_glide
		).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

		_active_tween.tween_method(
			func(weight: float) -> void:
				_apply_interpolated_transform(high_to_xform, target_xform, weight),
			0.0,
			1.0,
			phase_down
		).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)

	_active_tween.finished.connect(
		func() -> void:
			_finish_transition(target_index)
	)
	return true


func switch_to_standing_ally() -> bool:
	for i: int in range(_characters.size()):
		if i == _active_index:
			continue
		var ch: PlayerCharacter = _characters[i]
		if ch != null and is_instance_valid(ch) and not ch.is_downed() and not ch.is_dead():
			if _is_transitioning:
				_kill_tween()
				_is_transitioning = false
			return switch_to_index(i)
	return false


func is_transitioning() -> bool:
	return _is_transitioning


func get_active_index() -> int:
	return _active_index


func get_active_character() -> PlayerCharacter:
	if _active_index < 0 or _active_index >= _characters.size():
		return null
	return _characters[_active_index]


func get_camera() -> Camera3D:
	return _camera


func get_last_transition_mode() -> TransitionMode:
	return _last_transition_mode


func _ensure_camera() -> void:
	if _camera != null and is_instance_valid(_camera):
		return
	var existing: Camera3D = get_node_or_null("SharedCamera") as Camera3D
	if existing != null:
		_camera = existing
	else:
		_camera = Camera3D.new()
		_camera.name = "SharedCamera"
		_camera.fov = 72.0
		_camera.near = 0.08
		_camera.far = 200.0
		_camera.cull_mask = 0xFFFFF & ~ColdCalculationAbility.HIGHLIGHT_LAYER_MASK
		add_child(_camera)
	_camera.cull_mask = _camera.cull_mask & ~ColdCalculationAbility.HIGHLIGHT_LAYER_MASK
	_camera.current = true


func _attach_camera_to_character(character: PlayerCharacter) -> void:
	var mount: Marker3D = character.get_camera_mount()
	if mount == null:
		return
	if _camera.get_parent() != mount:
		if _camera.get_parent() != null:
			_camera.reparent(mount, false)
		else:
			mount.add_child(_camera)
	_camera.transform = Transform3D.IDENTITY
	_camera.current = true


func _detach_camera_for_flight(start_xform: Transform3D) -> void:
	if _camera.get_parent() != self:
		if _camera.get_parent() != null:
			_camera.reparent(self, true)
		else:
			add_child(_camera)
	_camera.global_transform = start_xform
	_camera.current = true


func _apply_interpolated_transform(from_xform: Transform3D, to_xform: Transform3D, weight: float) -> void:
	if _camera == null or not is_instance_valid(_camera):
		return
	var from_quat: Quaternion = Quaternion(from_xform.basis.orthonormalized())
	var to_quat: Quaternion = Quaternion(to_xform.basis.orthonormalized())
	var interp_basis: Basis = Basis(from_quat.slerp(to_quat, weight))
	var interp_origin: Vector3 = from_xform.origin.lerp(to_xform.origin, weight)
	_camera.global_transform = Transform3D(interp_basis, interp_origin)


func _finish_transition(target_index: int) -> void:
	_active_tween = null
	_is_transitioning = false
	_active_index = target_index

	if target_index < 0 or target_index >= _characters.size():
		return

	var target_char: PlayerCharacter = _characters[target_index]
	if not is_instance_valid(target_char):
		return
	if target_char.is_downed() or target_char.is_dead():
		if not switch_to_standing_ally():
			_active_index = target_index
			switch_completed.emit(target_char, _active_index)
		return

	_attach_camera_to_character(target_char)
	target_char.set_active(true)
	switch_completed.emit(target_char, _active_index)


func _kill_tween() -> void:
	if _active_tween != null and _active_tween.is_valid():
		_active_tween.kill()
	_active_tween = null


func _disconnect_character_signals() -> void:
	for ch: PlayerCharacter in _characters:
		if is_instance_valid(ch) and ch.downed_entered.is_connected(_on_character_downed):
			ch.downed_entered.disconnect(_on_character_downed)


func _on_character_downed(character: PlayerCharacter) -> void:
	var active_char: PlayerCharacter = get_active_character()
	if character == active_char:
		switch_to_standing_ally()

