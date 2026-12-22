@tool
class_name ChairRow
extends PropBody
## Row of gilded velvet chairs along X, facing -Z. Low cover.

const FRAME: StandardMaterial3D = preload("res://resources/props/mat_gold.tres")
const VELVET: StandardMaterial3D = preload("res://resources/props/mat_velvet.tres")
const PITCH: float = 0.62

@export_range(1, 8, 1) var count: int = 4:
	set(value):
		count = value
		rebuild()


func _build() -> void:
	var key: String = "chairs_%d" % count
	var frame: ArrayMesh = MeshKit.get_cached(key + "_frame")
	var cloth: ArrayMesh = MeshKit.get_cached(key + "_cloth")
	if frame == null or cloth == null:
		var frame_kit: MeshKit = MeshKit.new()
		var cloth_kit: MeshKit = MeshKit.new()
		for i: int in range(count):
			var x: float = (float(i) - float(count - 1) * 0.5) * PITCH
			for side: float in [-0.2, 0.2]:
				frame_kit.add_box(Vector3(x + side, 0.22, -0.2), Vector3(0.035, 0.44, 0.035))
				frame_kit.add_box(Vector3(x + side, 0.48, 0.2), Vector3(0.035, 0.96, 0.035))
			frame_kit.add_box(Vector3(x, 0.95, 0.2), Vector3(0.44, 0.04, 0.04))
			cloth_kit.add_box(Vector3(x, 0.47, -0.01), Vector3(0.44, 0.09, 0.44))
			cloth_kit.add_box(Vector3(x, 0.74, 0.2), Vector3(0.36, 0.34, 0.05))
		frame = frame_kit.commit()
		cloth = cloth_kit.commit()
		MeshKit.store_cached(key + "_frame", frame)
		MeshKit.store_cached(key + "_cloth", cloth)
	add_mesh_part("FrameMesh", frame, FRAME)
	add_mesh_part("ClothMesh", cloth, VELVET)
	add_box_collider(Vector3(0.0, 0.48, 0.0), Vector3(float(count) * PITCH, 0.96, 0.48))
