class_name Atmosphere
extends Node3D
## Weather and camera look of a location: rain film on the ground, rings of drops, contact shadows,
## dark corners with grain. The expensive half exists only with the high preset.

const WET_GROUND: ShaderMaterial = preload("res://resources/environment/mat_wet_ground.tres")
const SPLASH_SHADER: Shader = preload("res://resources/environment/rain_splash.gdshader")
const SHADE_SHADER: Shader = preload("res://resources/environment/contact_shade.gdshader")
const FILM_SHADER: Shader = preload("res://resources/environment/film_look.gdshader")
## Under the interface, over the 3D picture.
const FILM_LAYER: int = -1
const FILM_GRAIN: float = 0.045
## Rings per square meter each second.
const SPLASH_DENSITY: float = 1.5
const SPLASH_LIFETIME: float = 0.42
const SPLASH_SIZE: float = 0.17
const MAX_SPLASHES: int = 700

## Floors under the open sky. Combined shapes are covered as a whole; their walls stay dry.
@export var wet_surfaces: Array[NodePath] = []
## Rain emitters and the height of the ground under each of them.
@export var rains: Array[NodePath] = []
@export var rain_floors: PackedFloat32Array = PackedFloat32Array()
## Ground under each emitter as (x, z, width, depth): no rings past its edge or behind a wall.
@export var rain_areas: Array[Rect2] = []
## The interface layer of a location outlives its 3D part, so a finale inside of it needs no second film.
@export var has_film: bool = true

var _contact_shade: MeshInstance3D = null
var _film: ShaderMaterial = null
var _is_high: bool = false


func _ready() -> void:
	for i: int in range(rains.size()):
		var rain: GPUParticles3D = get_node_or_null(rains[i]) as GPUParticles3D
		if rain != null and i < rain_floors.size() and i < rain_areas.size():
			_add_splashes(rain, rain_floors[i], rain_areas[i])
	if has_film:
		_add_film()
	_add_contact_shade()
	set_high_quality(GameSettings.get_instance(get_tree()).graphics == GameSettings.Graphics.HIGH)


func set_high_quality(is_high: bool) -> void:
	_is_high = is_high
	if _contact_shade != null:
		_contact_shade.visible = is_high
	if _film != null:
		_film.set_shader_parameter(&"grain", FILM_GRAIN if is_high else 0.0)
	for path: NodePath in wet_surfaces:
		var surface: GeometryInstance3D = get_node_or_null(path) as GeometryInstance3D
		if surface != null:
			surface.material_overlay = WET_GROUND if is_high else null


func is_high_quality() -> bool:
	return _is_high


func get_contact_shade() -> MeshInstance3D:
	return _contact_shade


## Drops drift with the wind, so the rings appear downwind of the emitter.
func _add_splashes(rain: GPUParticles3D, floor_height: float, ground: Rect2) -> void:
	var source: ParticleProcessMaterial = rain.process_material as ParticleProcessMaterial
	if source == null:
		return
	var fall_time: float = (rain.position.y - floor_height) / maxf(source.initial_velocity_max, 1.0)
	var drift: Vector3 = source.direction * source.initial_velocity_max * fall_time
	var half: Vector3 = source.emission_box_extents
	var under_rain: Rect2 = Rect2(rain.position.x + drift.x - half.x, rain.position.z + drift.z - half.z, half.x * 2.0, half.z * 2.0)
	var area: Rect2 = under_rain.intersection(ground)
	if not area.has_area():
		push_warning("Atmosphere: the ground of '%s' is not under it." % rain.name)
		return
	var process: ParticleProcessMaterial = ParticleProcessMaterial.new()
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	process.emission_box_extents = Vector3(area.size.x * 0.5, 0.004, area.size.y * 0.5)
	process.gravity = Vector3.ZERO
	process.direction = Vector3.UP
	process.initial_velocity_min = 0.0
	process.initial_velocity_max = 0.0
	process.scale_min = 0.55
	process.scale_max = 1.25
	var ring: PlaneMesh = PlaneMesh.new()
	ring.size = Vector2.ONE * SPLASH_SIZE
	var look: ShaderMaterial = ShaderMaterial.new()
	look.shader = SPLASH_SHADER
	ring.material = look
	var splashes: GPUParticles3D = GPUParticles3D.new()
	splashes.name = "%sSplashes" % rain.name
	splashes.process_material = process
	splashes.draw_pass_1 = ring
	splashes.lifetime = SPLASH_LIFETIME
	splashes.amount = clampi(int(area.get_area() * SPLASH_DENSITY), 16, MAX_SPLASHES)
	splashes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	splashes.visibility_aabb = AABB(Vector3(-area.size.x * 0.5, -0.2, -area.size.y * 0.5), Vector3(area.size.x, 0.5, area.size.y))
	add_child(splashes)
	splashes.position = Vector3(area.get_center().x, floor_height + 0.035, area.get_center().y)


func _add_film() -> void:
	var layer: CanvasLayer = CanvasLayer.new()
	layer.name = "FilmLayer"
	layer.layer = FILM_LAYER
	add_child(layer)
	_film = ShaderMaterial.new()
	_film.shader = FILM_SHADER
	var rect: ColorRect = ColorRect.new()
	rect.name = "Film"
	rect.material = _film
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(rect)


func _add_contact_shade() -> void:
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2(2.0, 2.0)
	var look: ShaderMaterial = ShaderMaterial.new()
	look.shader = SHADE_SHADER
	# Before glass, puddles and light beams, or it would darken them by what is behind.
	look.render_priority = Material.RENDER_PRIORITY_MIN
	quad.material = look
	_contact_shade = MeshInstance3D.new()
	_contact_shade.name = "ContactShade"
	_contact_shade.mesh = quad
	_contact_shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# The shader puts the quad in front of any camera; without the margin it would be culled.
	_contact_shade.extra_cull_margin = 16384.0
	add_child(_contact_shade)
