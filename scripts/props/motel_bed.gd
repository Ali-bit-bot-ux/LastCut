@tool
class_name MotelBed
extends PropBody
## Cheap double bed with a nightstand, headboard towards -Z.

const WOOD: StandardMaterial3D = preload("res://resources/props/mat_wood.tres")
const BRASS: StandardMaterial3D = preload("res://resources/props/mat_gold.tres")


func _build() -> void:
	var wood: MeshKit = MeshKit.new()
	wood.add_bevel_box(Vector3(0.0, 0.18, 0.0), Vector3(1.64, 0.22, 2.02), 0.025)
	wood.add_bevel_box(Vector3(0.0, 0.62, -1.03), Vector3(1.74, 0.98, 0.07), 0.025)
	wood.add_bevel_box(Vector3(0.0, 1.13, -1.03), Vector3(1.8, 0.07, 0.1), 0.025)
	for x: float in [-0.42, 0.42]:
		wood.add_bevel_box(Vector3(x, 0.78, -0.99), Vector3(0.74, 0.5, 0.03), 0.012)
	for x: float in [-0.76, 0.76]:
		for z: float in [-0.95, 0.95]:
			wood.add_bevel_box(Vector3(x, 0.05, z), Vector3(0.08, 0.1, 0.08), 0.01)
	# Nightstand with two drawers.
	wood.add_bevel_box(Vector3(1.15, 0.27, -0.8), Vector3(0.48, 0.5, 0.4), 0.015)
	wood.add_bevel_box(Vector3(1.15, 0.545, -0.8), Vector3(0.52, 0.03, 0.44), 0.01)
	for y: float in [0.17, 0.39]:
		wood.add_bevel_box(Vector3(1.15, y, -0.595), Vector3(0.42, 0.19, 0.02), 0.008)
	add_mesh_part("FrameMesh", wood.commit(), WOOD)
	var linen: MeshKit = MeshKit.new()
	linen.add_bevel_box(Vector3(0.0, 0.39, 0.0), Vector3(1.55, 0.22, 1.95), 0.07)
	for x: float in [-0.38, 0.38]:
		linen.add_ellipsoid(Vector3(x, 0.555, -0.7), Vector3(0.36, 0.085, 0.24), 16, 8, Basis(Vector3.RIGHT, 0.16))
	add_mesh_part("LinenMesh", linen.commit(), _cloth(Color(0.5, 0.47, 0.42)))
	var blanket: MeshKit = MeshKit.new()
	blanket.add_loft(_build_blanket(), false, 80.0)
	add_mesh_part("BlanketMesh", blanket.commit(), _cloth(Color(0.3, 0.1, 0.09)))
	var brass: MeshKit = MeshKit.new()
	for y: float in [0.17, 0.39]:
		brass.add_ellipsoid(Vector3(1.15, y, -0.575), Vector3(0.018, 0.018, 0.014), 10, 5)
	add_mesh_part("KnobMesh", brass.commit(), BRASS).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_box_collider(Vector3(0.0, 0.27, 0.0), Vector3(1.65, 0.54, 2.1))
	add_box_collider(Vector3(1.15, 0.28, -0.8), Vector3(0.5, 0.56, 0.42))


## Cover hanging over both sides in soft folds.
static func _build_blanket() -> Array[PackedVector3Array]:
	var sections: Array[PackedVector3Array] = []
	for i: int in range(15):
		var z: float = lerpf(-0.34, 1.03, float(i) / 14.0)
		var section: PackedVector3Array = PackedVector3Array()
		for j: int in range(19):
			var across: float = lerpf(-1.0, 1.0, float(j) / 18.0)
			var hang: float = maxf(absf(across) - 0.8, 0.0) / 0.2
			var fold: float = sin(z * 13.0 + signf(across) * 1.3) * 0.022 * hang
			var wrinkle: float = sin(across * 9.0 + z * 5.0) * 0.006 + sin(across * 4.0 - z * 11.0) * 0.005
			var x: float = signf(across) * minf(absf(across) / 0.8, 1.0) * 0.79 + signf(across) * fold
			var foot: float = smoothstep(0.94, 1.03, z)
			section.append(Vector3(x, 0.515 + wrinkle - 0.24 * hang * hang - 0.16 * foot, z))
		sections.append(section)
	return sections


func _cloth(color: Color) -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.95
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat
