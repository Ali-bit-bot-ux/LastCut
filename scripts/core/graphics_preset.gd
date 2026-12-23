class_name GraphicsPreset
extends RefCounted
## Applies the graphics setting to a running location. The authored values are remembered on the nodes,
## so HIGH restores exactly what the scene was built with.

const RAIN_RATIO: float = 0.45
const RENDER_SCALE: float = 0.8
const SHADOW_ATLAS_HIGH: int = 4096
const SHADOW_ATLAS_BALANCED: int = 2048
## Pixels of error before a simpler version of a mesh is drawn. Characters have over 40 000 triangles.
const LOD_THRESHOLD_HIGH: float = 1.0
const LOD_THRESHOLD_BALANCED: float = 4.0
## Decor smaller than this (meters) casts no shadow and disappears in the fog at DECOR_RANGE.
const DECOR_SIZE: float = 2.6
const DECOR_RANGE: float = 30.0
const LIGHT_FADE_BEGIN: float = 24.0
const LIGHT_FADE_LENGTH: float = 6.0
const META_AUTHORED: StringName = &"authored_graphics"


static func apply(root: Node, preset: GameSettings.Graphics) -> void:
	var is_high: bool = preset == GameSettings.Graphics.HIGH
	apply_to_node(root, is_high)
	RenderingServer.directional_shadow_atlas_set_size(SHADOW_ATLAS_HIGH if is_high else SHADOW_ATLAS_BALANCED, true)
	if root.is_inside_tree():
		var view: Viewport = root.get_viewport()
		view.scaling_3d_scale = 1.0 if is_high else RENDER_SCALE
		view.mesh_lod_threshold = LOD_THRESHOLD_HIGH if is_high else LOD_THRESHOLD_BALANCED


## Also for a part of the location that appears later, like reinforcements.
static func apply_to_node(node: Node, is_high: bool) -> void:
	if node is GPUParticles3D:
		var rain: GPUParticles3D = node as GPUParticles3D
		rain.amount_ratio = (_authored(rain, rain.amount_ratio) as float) * (1.0 if is_high else RAIN_RATIO)
	elif node is DirectionalLight3D:
		# The moon keeps its shadow: without it the light would fall through every roof.
		var sun: DirectionalLight3D = node as DirectionalLight3D
		var mode: int = _authored(sun, int(sun.directional_shadow_mode)) as int
		sun.directional_shadow_mode = mode as DirectionalLight3D.ShadowMode if is_high else DirectionalLight3D.SHADOW_ORTHOGONAL
	elif node is Light3D:
		var light: Light3D = node as Light3D
		light.shadow_enabled = (_authored(light, light.shadow_enabled) as bool) and is_high
		light.distance_fade_enabled = not is_high
		light.distance_fade_begin = LIGHT_FADE_BEGIN
		light.distance_fade_length = LIGHT_FADE_LENGTH
	elif node is MeshInstance3D:
		_apply_to_mesh(node as MeshInstance3D, is_high)
	elif node is CharacterAnimator:
		(node as CharacterAnimator).set_sleeps_offscreen(not is_high)
	elif node is WorldEnvironment and (node as WorldEnvironment).environment != null:
		var environment: Environment = (node as WorldEnvironment).environment
		environment.glow_enabled = (_authored(node, environment.glow_enabled) as bool) and is_high
	for child: Node in node.get_children():
		apply_to_node(child, is_high)


## Walls, floors and ceilings always cast: they are what keeps the moon out of the rooms.
static func _apply_to_mesh(mesh: MeshInstance3D, is_high: bool) -> void:
	if mesh.mesh == null:
		return
	var is_character: bool = mesh.skin != null
	var is_decor: bool = not is_character and mesh.get_aabb().get_longest_axis_size() < DECOR_SIZE
	if not is_character and not is_decor:
		return
	var casting: int = _authored(mesh, int(mesh.cast_shadow)) as int
	mesh.cast_shadow = casting as GeometryInstance3D.ShadowCastingSetting if is_high else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if is_decor:
		mesh.visibility_range_end = 0.0 if is_high else DECOR_RANGE


static func _authored(node: Node, value: Variant) -> Variant:
	if not node.has_meta(META_AUTHORED):
		node.set_meta(META_AUTHORED, value)
	return node.get_meta(META_AUTHORED)
