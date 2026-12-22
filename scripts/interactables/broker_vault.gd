class_name BrokerVault
extends BonusSafeInteractable
## The Broker's main vault: a round door in the wall. Touching the lock starts the alarm (see Chapter5Penthouse).
## Origin: floor at the wall, the door faces +Z.

signal lock_touched(character: PlayerCharacter)

const STEEL: StandardMaterial3D = preload("res://resources/props/mat_car_chrome.tres")
const DARK: StandardMaterial3D = preload("res://resources/props/mat_rack.tres")
const CENTER_Y: float = 1.35
const RADIUS: float = 1.05
const OPEN_ANGLE_DEG: float = 112.0
const OPEN_SEC: float = 1.1

@onready var _hinge: Node3D = $Hinge as Node3D
@onready var _money: Node3D = $Money as Node3D

var _is_armed: bool = false
var _was_touched: bool = false


func _init() -> void:
	title = "Главный сейф Брокера"
	action_prompt = "Вскрыть"
	payout_amount = 500000
	victor_crack_duration = 9.0
	interact_distance = 2.8


func _ready() -> void:
	super._ready()
	_build_door()
	_money.visible = false


## The vault matters only after the evidence is in the player's hands.
func arm() -> void:
	_is_armed = true


func is_armed() -> bool:
	return _is_armed


func can_interact(character: PlayerCharacter) -> bool:
	return _is_armed and super.can_interact(character)


func get_denial_reason() -> String:
	return "Сначала папка на столе"


func get_prompt_text(character: PlayerCharacter) -> String:
	if _completed:
		return ""
	if not _is_armed:
		return "%s (%s)" % [title, get_denial_reason()]
	if is_cracking():
		return "Вскрытие сейфа: %d%%..." % int(_crack_elapsed / maxf(victor_crack_duration, 0.05) * 100.0)
	return super.get_prompt_text(character)


func try_interact(character: PlayerCharacter) -> bool:
	if not _completed and not _is_armed and character != null:
		interaction_denied.emit(character, get_denial_reason())
		return false
	if not super.try_interact(character):
		return false
	if not _was_touched:
		_was_touched = true
		lock_touched.emit(character)
	return true


func _play_open_animation() -> void:
	_money.visible = true
	create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT).tween_property(
		_hinge, "rotation:y", deg_to_rad(-OPEN_ANGLE_DEG), OPEN_SEC
	)


func _build_door() -> void:
	var frame: MeshKit = MeshKit.new()
	var center: Vector3 = Vector3(0.0, CENTER_Y, 0.0)
	frame.add_frustum(center, center + Vector3(0.0, 0.0, 0.12), RADIUS * 1.22, RADIUS * 1.16, 28, false)
	for i: int in range(28):
		var a: float = TAU * float(i) / 28.0
		var b: float = TAU * float(i + 1) / 28.0
		var da: Vector3 = Vector3(cos(a), sin(a), 0.0)
		var db: Vector3 = Vector3(cos(b), sin(b), 0.0)
		var lift: Vector3 = center + Vector3(0.0, 0.0, 0.12)
		frame.add_quad(lift + da * RADIUS, lift + db * RADIUS, lift + db * RADIUS * 1.16, lift + da * RADIUS * 1.16, Vector3.BACK)
	_add_mesh(self, frame.commit(), STEEL)
	var niche: MeshKit = MeshKit.new()
	niche.add_frustum(center + Vector3(0.0, 0.0, 0.02), center + Vector3(0.0, 0.0, 0.03), RADIUS, RADIUS, 28, true)
	_add_mesh(self, niche.commit(), DARK)
	# The door hangs on the left edge.
	var door: MeshKit = MeshKit.new()
	var door_center: Vector3 = Vector3(RADIUS, 0.0, 0.0)
	door.add_frustum(door_center + Vector3(0.0, 0.0, 0.05), door_center + Vector3(0.0, 0.0, 0.3), RADIUS * 0.97, RADIUS * 0.97, 28, true)
	door.add_frustum(door_center + Vector3(0.0, 0.0, 0.3), door_center + Vector3(0.0, 0.0, 0.38), RADIUS * 0.55, RADIUS * 0.5, 20, true)
	for i: int in range(8):
		var angle: float = TAU * float(i) / 8.0
		var dir: Vector3 = Vector3(cos(angle), sin(angle), 0.0)
		door.add_beam(door_center + dir * RADIUS * 0.6 + Vector3(0.0, 0.0, 0.32), door_center + dir * RADIUS * 0.9 + Vector3(0.0, 0.0, 0.32), 0.09, 0.07)
	_add_mesh(_hinge, door.commit(), STEEL)
	var wheel: MeshKit = MeshKit.new()
	for i: int in range(3):
		var angle: float = PI * float(i) / 3.0
		var dir: Vector3 = Vector3(cos(angle), sin(angle), 0.0)
		wheel.add_tube(door_center - dir * 0.42 + Vector3(0.0, 0.0, 0.46), door_center + dir * 0.42 + Vector3(0.0, 0.0, 0.46), 0.025, 6)
	_add_mesh(_hinge, wheel.commit(), DARK)


func _add_mesh(parent: Node3D, mesh: ArrayMesh, material: Material) -> void:
	var part: MeshInstance3D = MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = material
	parent.add_child(part)
