class_name DecoderKey
extends TargetCaseInteractable
## Hardware key in a server cradle: the only thing that opens the stolen flash drive.

const PULSE_SPEED: float = 3.2

@onready var _strip: MeshInstance3D = $Strip as MeshInstance3D

var _pulse_material: StandardMaterial3D = null
var _time: float = 0.0


func _init() -> void:
	title = "Ключ-дешифратор"
	action_prompt = "Извлечь"
	interact_distance = 2.4


func _ready() -> void:
	super._ready()
	_pulse_material = (_strip.material_override as StandardMaterial3D).duplicate() as StandardMaterial3D
	_strip.material_override = _pulse_material


func _process(delta: float) -> void:
	_time += delta
	_pulse_material.emission_energy_multiplier = 2.6 + 1.4 * sin(_time * PULSE_SPEED)


## The cutscene shows the key once more before Victor takes it out.
func set_key_shown(shown: bool) -> void:
	_case_mesh.visible = shown
	_strip.visible = shown


func _on_interact(character: PlayerCharacter) -> void:
	super._on_interact(character)
	_strip.visible = false
	set_process(false)
