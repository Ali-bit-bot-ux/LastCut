class_name GraphicsPreset
extends RefCounted
## Applies the graphics setting to a running location. The authored values are remembered on the nodes,
## so HIGH restores exactly what the scene was built with.

const RAIN_RATIO: float = 0.45
const RENDER_SCALE: float = 0.8
const SHADOW_ATLAS_HIGH: int = 4096
const SHADOW_ATLAS_BALANCED: int = 2048
const META_SHADOW: StringName = &"authored_shadow"
const META_RAIN: StringName = &"authored_rain"
const META_SUN_MODE: StringName = &"authored_sun_mode"


static func apply(root: Node, preset: GameSettings.Graphics) -> void:
	var is_high: bool = preset == GameSettings.Graphics.HIGH
	_apply_recursive(root, is_high)
	RenderingServer.directional_shadow_atlas_set_size(SHADOW_ATLAS_HIGH if is_high else SHADOW_ATLAS_BALANCED, true)
	if root.is_inside_tree():
		root.get_viewport().scaling_3d_scale = 1.0 if is_high else RENDER_SCALE


static func _apply_recursive(node: Node, is_high: bool) -> void:
	if node is GPUParticles3D:
		var rain: GPUParticles3D = node as GPUParticles3D
		rain.amount_ratio = (_remember(rain, META_RAIN, rain.amount_ratio) as float) * (1.0 if is_high else RAIN_RATIO)
	elif node is DirectionalLight3D:
		# The moon keeps its shadow: without it the light would fall through every roof.
		var sun: DirectionalLight3D = node as DirectionalLight3D
		var authored: int = _remember(sun, META_SUN_MODE, int(sun.directional_shadow_mode)) as int
		sun.directional_shadow_mode = authored as DirectionalLight3D.ShadowMode if is_high else DirectionalLight3D.SHADOW_ORTHOGONAL
	elif node is Light3D:
		var light: Light3D = node as Light3D
		light.shadow_enabled = (_remember(light, META_SHADOW, light.shadow_enabled) as bool) and is_high
	for child: Node in node.get_children():
		_apply_recursive(child, is_high)


static func _remember(node: Node, key: StringName, value: Variant) -> Variant:
	if not node.has_meta(key):
		node.set_meta(key, value)
	return node.get_meta(key)
