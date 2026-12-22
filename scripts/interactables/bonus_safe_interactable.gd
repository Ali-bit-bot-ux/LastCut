class_name BonusSafeInteractable
extends Interactable

signal cracking_started(character: PlayerCharacter, duration: float)
signal cracking_progress(ratio: float)
signal cracking_cancelled()
signal bonus_loot_secured(character: PlayerCharacter, amount: int, was_loud: bool)

@export var victor_crack_duration: float = 3.0
@export var payout_amount: int = 25000
@export var loud_noise_radius: float = 20.0

@onready var _door_mesh: MeshInstance3D = get_node_or_null("DoorMesh") as MeshInstance3D

var _cracking: bool = false
var _crack_elapsed: float = 0.0
var _crack_character: PlayerCharacter = null
var _was_loud: bool = false


func _init() -> void:
	title = "Сейф (бонус)"
	action_prompt = "Взломать"
	required_character_id = &""
	interact_distance = 2.6
	one_shot = true


func _ready() -> void:
	super._ready()
	if not is_in_group(&"clue"):
		add_to_group(&"clue")


func _process(delta: float) -> void:
	if not _cracking or _completed:
		return
	var invalid_char: bool = (
		_crack_character == null
		or not is_instance_valid(_crack_character)
		or _crack_character.is_downed()
		or _crack_character.is_dead()
		or not _crack_character.is_active()
		or _crack_character.global_position.distance_to(global_position) > interact_distance + 0.8
	)
	if invalid_char:
		_cracking = false
		_crack_elapsed = 0.0
		_crack_character = null
		cracking_cancelled.emit()
		return

	_crack_elapsed += delta
	var duration: float = maxf(victor_crack_duration, 0.05)
	var ratio: float = clampf(_crack_elapsed / duration, 0.0, 1.0)
	cracking_progress.emit(ratio)

	if _crack_elapsed >= duration:
		var ch: PlayerCharacter = _crack_character
		_cracking = false
		_crack_character = null
		_finish_loot(ch, false)


func is_cracking() -> bool:
	return _cracking


func was_opened_loudly() -> bool:
	return _was_loud


func get_prompt_text(character: PlayerCharacter) -> String:
	if _completed:
		return ""
	if _cracking:
		var pct: int = clampi(int(roundf((_crack_elapsed / maxf(victor_crack_duration, 0.05)) * 100.0)), 0, 100)
		return "Взлом сейфа: %d%%..." % pct
	if character != null and character.get_character_id() == &"victor":
		return "[E] Тихо взломать: %s (%.1f с, +$%d)" % [title, victor_crack_duration, payout_amount]
	return "[E] Шумно выломать: %s (тревога!, +$%d)" % [title, payout_amount]


func try_interact(character: PlayerCharacter) -> bool:
	if _completed or character == null or character.is_downed() or character.is_dead():
		return false
	if character.get_character_id() == &"victor":
		if _cracking:
			return false
		_cracking = true
		_crack_elapsed = 0.0
		_crack_character = character
		cracking_started.emit(character, maxf(victor_crack_duration, 0.05))
		return true

	# Dan (or non-Victor) smashes open immediately & loudly
	_cracking = false
	_crack_character = null
	_finish_loot(character, true)
	return true


func _play_open_animation() -> void:
	if _door_mesh != null:
		_door_mesh.rotation.y = deg_to_rad(-105.0)


func _finish_loot(character: PlayerCharacter, loud: bool) -> void:
	if _completed:
		return
	_completed = true
	_was_loud = loud
	_play_open_animation()
	if loud:
		NoiseSystem.emit_noise(get_tree(), global_position, loud_noise_radius, character)
	bonus_loot_secured.emit(character, payout_amount, loud)
	interacted.emit(character)
	state_changed.emit(true)

