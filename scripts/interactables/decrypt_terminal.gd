class_name DecryptTerminal
extends TargetCaseInteractable
## Archive terminal: Victor starts the decryption, it runs for a while, then the result can be taken.
## Origin: floor under the middle of the desk, the screen faces +Z.

signal decryption_started(character: PlayerCharacter)
signal decryption_progress(ratio: float)
signal decryption_finished()

enum Stage {
	IDLE = 0,
	RUNNING = 1,
	READY = 2,
	TAKEN = 3,
}

const IDLE_TEXT: String = "ЗАЩИЩЁННЫЙ ТЕРМИНАЛ\nВСТАВЬТЕ КЛЮЧ-ДЕШИФРАТОР"
const CONTRACT_TEXT: String = "ДОГОВОР\nОБЪЕКТ: ПРИЧАЛ №4\nИСПОЛНИТЕЛЬ: ДЭН\nЗАДАЧА: ПРИВЕСТИ ИНЖЕНЕРА\nОПЛАТА: СПИСАНИЕ ДОЛГА\nПОДПИСЬ: МАРК"
const RUNNING_COLOR: Color = Color(0.4, 0.9, 1.0)
const READY_COLOR: Color = Color(1.0, 0.72, 0.34)

@export_range(1.0, 180.0, 1.0) var decrypt_duration: float = 60.0

@onready var _screen: Label3D = $Screen as Label3D

var _stage: Stage = Stage.IDLE
var _elapsed: float = 0.0
var _blocker: String = ""


func _init() -> void:
	title = "Терминал дешифровки"
	action_prompt = "Запустить дешифровку"
	required_character_id = &"victor"
	required_character_hint = "Требуется Виктор"
	interact_distance = 2.6


func _ready() -> void:
	super._ready()
	_show_text(IDLE_TEXT, RUNNING_COLOR)


func _process(delta: float) -> void:
	if _stage != Stage.RUNNING:
		return
	_elapsed += delta
	var ratio: float = get_ratio()
	var filled: int = int(ratio * 16.0)
	_show_text("ДЕШИФРОВКА  %d%%\n%s%s" % [int(ratio * 100.0), "█".repeat(filled), "░".repeat(16 - filled)], RUNNING_COLOR)
	decryption_progress.emit(ratio)
	if _elapsed >= decrypt_duration:
		_finish()


func get_stage() -> Stage:
	return _stage


func get_ratio() -> float:
	return clampf(_elapsed / decrypt_duration, 0.0, 1.0)


func get_seconds_left() -> float:
	return maxf(decrypt_duration - _elapsed, 0.0)


func get_screen_text() -> String:
	return _screen.text


## A non-empty reason forbids both steps (they need two heroes on their feet).
func set_blocker(reason: String) -> void:
	_blocker = reason


func can_interact(character: PlayerCharacter) -> bool:
	return _blocker.is_empty() and super.can_interact(character)


func get_denial_reason() -> String:
	return _blocker if not _blocker.is_empty() else super.get_denial_reason()


func is_available() -> bool:
	return _stage == Stage.IDLE or _stage == Stage.READY


func get_prompt_text(character: PlayerCharacter) -> String:
	if _stage == Stage.RUNNING:
		return "Идёт дешифровка: %d%%" % int(get_ratio() * 100.0)
	return super.get_prompt_text(character)


func try_interact(character: PlayerCharacter) -> bool:
	if _stage != Stage.IDLE:
		return super.try_interact(character)
	if character == null or not can_interact(character):
		if character != null:
			interaction_denied.emit(character, get_denial_reason())
		return false
	_stage = Stage.RUNNING
	_elapsed = 0.0
	decryption_started.emit(character)
	return true


func _finish() -> void:
	_stage = Stage.READY
	action_prompt = "Прочитать файлы"
	required_character_id = &""
	_show_text("ДЕШИФРОВКА ЗАВЕРШЕНА\nФАЙЛОВ: 1", READY_COLOR)
	decryption_finished.emit()


## The desk stays where it is, so its collision must survive (unlike a case that is picked up).
func _on_interact(character: PlayerCharacter) -> void:
	_stage = Stage.TAKEN
	_secured = true
	_show_text(CONTRACT_TEXT, READY_COLOR)
	objective_secured.emit(character)


func _show_text(text: String, color: Color) -> void:
	_screen.text = text
	_screen.modulate = color
