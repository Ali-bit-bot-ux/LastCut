class_name ElectricPanelInteractable
extends TimedInteractable
## Instant by default; a location may set `hack_duration`.

@export var linked_nodes: Array[NodePath] = []

@onready var _status_lamp: MeshInstance3D = get_node_or_null("StatusLampMesh") as MeshInstance3D

var _power_cut: bool = false
var _runtime_linked_nodes: Array[Node] = []


func _init() -> void:
	title = "Электрический щиток"
	action_prompt = "Обесточить"
	progress_label = "Взлом щитка"
	required_character_id = &"victor"
	required_character_hint = "Требуется Виктор"
	interact_distance = 2.6
	one_shot = true


func _ready() -> void:
	super._ready()
	var trim: InteractableTrim = InteractableTrim.new()
	trim.name = "Trim"
	trim.kind = InteractableTrim.Kind.PANEL
	add_child(trim)


func register_linked_node(node: Node) -> void:
	if node != null and not _runtime_linked_nodes.has(node):
		_runtime_linked_nodes.append(node)


func is_power_cut() -> bool:
	return _power_cut


func _on_interact(_character: PlayerCharacter) -> void:
	_power_cut = true
	for path: NodePath in linked_nodes:
		var node: Node = get_node_or_null(path)
		if node != null:
			_disable_target(node)
	for runtime_node: Node in _runtime_linked_nodes:
		if is_instance_valid(runtime_node):
			_disable_target(runtime_node)
	_update_lamp_color()


func _disable_target(node: Node) -> void:
	if node is SecurityCameraProp:
		(node as SecurityCameraProp).set_powered(false)
	elif node is IndustrialLamp:
		(node as IndustrialLamp).set_powered(false)
	elif node is Light3D:
		(node as Light3D).visible = false
	elif node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		if mi.material_override is StandardMaterial3D:
			var dup: StandardMaterial3D = (mi.material_override as StandardMaterial3D).duplicate() as StandardMaterial3D
			dup.emission_enabled = false
			dup.albedo_color = Color(0.18, 0.14, 0.14, 1.0)
			mi.material_override = dup
		else:
			mi.visible = false
	elif node is Node3D:
		(node as Node3D).visible = false


func _update_lamp_color() -> void:
	if _status_lamp == null:
		return
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.2, 0.95, 0.45, 1.0)
	mat.emission_enabled = true
	mat.emission = Color(0.15, 0.85, 0.35, 1.0)
	_status_lamp.material_override = mat

