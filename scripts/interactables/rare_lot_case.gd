class_name RareLotCase
extends BonusSafeInteractable
## Central vitrine of the auction with the black falcon. Same rules as the safe; the hood is glass.
## Origin: floor under the middle of the pedestal.

const HOOD_LIFT: float = 0.62
const HOOD_LIFT_SEC: float = 0.6
const STONE: StandardMaterial3D = preload("res://resources/props/mat_falcon.tres")

@onready var _hood: Node3D = $Hood as Node3D
@onready var _lot: MeshInstance3D = $Lot as MeshInstance3D

var _lot_taken: bool = false


func _init() -> void:
	title = "Лот №13, «Чёрный сокол»"
	action_prompt = "Вскрыть витрину"
	payout_amount = 90000
	victor_crack_duration = 3.6


func _ready() -> void:
	super._ready()
	_lot.mesh = _create_falcon()
	_lot.material_override = STONE


func is_lot_taken() -> bool:
	return _lot_taken


func get_prompt_text(character: PlayerCharacter) -> String:
	if is_cracking():
		return "Вскрытие витрины: %d%%..." % int(_crack_elapsed / maxf(victor_crack_duration, 0.05) * 100.0)
	return super.get_prompt_text(character)


func _play_open_animation() -> void:
	_lot_taken = true
	_lot.visible = false
	if _was_loud:
		_hood.visible = false
		return
	create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT).tween_property(
		_hood, "position:y", HOOD_LIFT, HOOD_LIFT_SEC
	)


## Perched falcon looking along +Z.
static func _create_falcon() -> ArrayMesh:
	var kit: MeshKit = MeshKit.new()
	kit.add_box(Vector3(0.0, 0.03, 0.0), Vector3(0.26, 0.06, 0.26))
	kit.add_frustum(Vector3(0.0, 0.06, 0.0), Vector3(0.0, 0.14, 0.0), 0.07, 0.09, 8, true)
	kit.add_frustum(Vector3(0.0, 0.12, -0.02), Vector3(0.0, 0.3, 0.02), 0.075, 0.115, 10, true)
	kit.add_frustum(Vector3(0.0, 0.3, 0.02), Vector3(0.0, 0.42, 0.03), 0.115, 0.06, 10, false)
	kit.add_frustum(Vector3(0.0, 0.4, 0.03), Vector3(0.0, 0.5, 0.04), 0.06, 0.07, 10, false)
	kit.add_frustum(Vector3(0.0, 0.5, 0.04), Vector3(0.0, 0.55, 0.04), 0.07, 0.025, 10, true)
	kit.add_frustum(Vector3(0.0, 0.47, 0.1), Vector3(0.0, 0.43, 0.17), 0.028, 0.003, 6, false)
	for side: float in [-1.0, 1.0]:
		kit.add_beam(Vector3(side * 0.105, 0.36, 0.0), Vector3(side * 0.05, 0.08, -0.11), 0.05, 0.11)
	kit.add_beam(Vector3(0.0, 0.2, -0.07), Vector3(0.0, 0.04, -0.14), 0.09, 0.04)
	return kit.commit()
