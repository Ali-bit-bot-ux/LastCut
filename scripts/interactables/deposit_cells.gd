class_name DepositCells
extends BonusSafeInteractable
## Secret bank cells. The master codes work only for a short time after the decryption.
## Origin: floor at the wall, the cells face +Z.

const STEEL: StandardMaterial3D = preload("res://resources/props/mat_car_chrome.tres")
const GOLD: StandardMaterial3D = preload("res://resources/props/mat_gold.tres")
const COLUMNS: int = 9
const ROWS: int = 6
const CELL: Vector2 = Vector2(0.4, 0.32)
const OPEN_CELLS: Array[int] = [11, 13, 20, 22, 23, 31, 32, 40]

var _codes_active: bool = false
var _expired: bool = false


func _init() -> void:
	title = "Секретные ячейки"
	action_prompt = "Вскрыть"
	payout_amount = 75000
	victor_crack_duration = 5.0
	interact_distance = 2.8


func _ready() -> void:
	super._ready()
	_build_mesh([])


func activate_codes() -> void:
	_codes_active = not _expired


## The countdown is over: nobody opens the cells any more.
func expire() -> void:
	_expired = true
	_codes_active = false
	if is_cracking():
		_cracking = false
		_crack_character = null
		cracking_cancelled.emit()


func are_codes_active() -> bool:
	return _codes_active


func is_available() -> bool:
	return not _completed


func can_interact(character: PlayerCharacter) -> bool:
	return _codes_active and super.can_interact(character)


func get_denial_reason() -> String:
	return "Мастер-коды больше не действуют" if _expired else "Нужны мастер-коды из расшифрованных файлов"


func get_prompt_text(character: PlayerCharacter) -> String:
	if _completed:
		return ""
	if not _codes_active:
		return "%s (%s)" % [title, get_denial_reason()]
	if is_cracking():
		return "Вскрытие ячеек: %d%%..." % int(_crack_elapsed / maxf(victor_crack_duration, 0.05) * 100.0)
	return super.get_prompt_text(character)


func try_interact(character: PlayerCharacter) -> bool:
	if not _completed and not _codes_active and character != null:
		interaction_denied.emit(character, get_denial_reason())
		return false
	return super.try_interact(character)


func _play_open_animation() -> void:
	_build_mesh(OPEN_CELLS)


func _build_mesh(open_cells: Array[int]) -> void:
	for part: Node in [get_node_or_null("SteelMesh"), get_node_or_null("LockMesh")]:
		if part != null:
			remove_child(part)
			part.queue_free()
	var steel: MeshKit = MeshKit.new()
	var locks: MeshKit = MeshKit.new()
	var width: float = float(COLUMNS) * CELL.x
	var height: float = float(ROWS) * CELL.y
	steel.add_box(Vector3(0.0, height * 0.5 + 0.1, 0.1), Vector3(width + 0.16, height + 0.2, 0.2))
	for row: int in range(ROWS):
		for column: int in range(COLUMNS):
			var center: Vector3 = Vector3((float(column) + 0.5) * CELL.x - width * 0.5, (float(row) + 0.5) * CELL.y + 0.1, 0.22)
			var size: Vector3 = Vector3(CELL.x - 0.03, CELL.y - 0.03, 0.03)
			if open_cells.has(row * COLUMNS + column):
				# The little door hangs on its left hinge, swung out into the room.
				steel.add_box(center + Vector3(-size.x * 0.5, 0.0, size.x * 0.45), Vector3(0.03, size.y, size.x * 0.9))
				continue
			steel.add_box(center, size)
			locks.add_box(center + Vector3(size.x * 0.32, 0.0, 0.02), Vector3(0.035, 0.055, 0.02))
	_add_part("SteelMesh", steel.commit(), STEEL)
	_add_part("LockMesh", locks.commit(), GOLD)


func _add_part(part_name: String, mesh: ArrayMesh, material: Material) -> void:
	var part: MeshInstance3D = MeshInstance3D.new()
	part.name = part_name
	part.mesh = mesh
	part.material_override = material
	add_child(part)
