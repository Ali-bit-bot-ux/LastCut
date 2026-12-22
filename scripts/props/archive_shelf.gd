@tool
class_name ArchiveShelf
extends PropBody
## Steel archive rack along X, packed with folders and boxes on both sides. Full-height cover.

const STEEL: StandardMaterial3D = preload("res://resources/materials/mat_metal.tres")
const PAPER: StandardMaterial3D = preload("res://resources/props/mat_folders.tres")
const DEPTH: float = 0.72
const LEVEL_HEIGHT: float = 0.46

@export var length: float = 6.0:
	set(value):
		length = value
		rebuild()
@export_range(1, 6, 1) var levels: int = 5:
	set(value):
		levels = value
		rebuild()
@export_range(0, 3, 1) var fill_seed: int = 0:
	set(value):
		fill_seed = value
		rebuild()


func _build() -> void:
	var height: float = float(levels) * LEVEL_HEIGHT + 0.14
	var key: String = "shelf_%.2f_%d" % [length, levels]
	var frame: ArrayMesh = MeshKit.get_cached(key)
	if frame == null:
		frame = _create_frame(height)
		MeshKit.store_cached(key, frame)
	add_mesh_part("FrameMesh", frame, STEEL)
	var fill_key: String = "%s_fill_%d" % [key, fill_seed]
	var folders: ArrayMesh = MeshKit.get_cached(fill_key)
	if folders == null:
		folders = _create_folders()
		MeshKit.store_cached(fill_key, folders)
	add_mesh_part("FolderMesh", folders, PAPER)
	add_box_collider(Vector3(0.0, height * 0.5, 0.0), Vector3(length, height, DEPTH))


func _create_frame(height: float) -> ArrayMesh:
	var kit: MeshKit = MeshKit.new()
	var bays: int = maxi(int(roundf(length / 1.5)), 1)
	for i: int in range(bays + 1):
		var x: float = lerpf(-length * 0.5 + 0.03, length * 0.5 - 0.03, float(i) / float(bays))
		kit.add_box(Vector3(x, height * 0.5, 0.0), Vector3(0.05, height, DEPTH))
	for level: int in range(levels + 1):
		kit.add_box(Vector3(0.0, 0.1 + float(level) * LEVEL_HEIGHT, 0.0), Vector3(length, 0.04, DEPTH))
	# A thin back panel: nobody sees or shoots through the rack.
	kit.add_box(Vector3(0.0, height * 0.5, 0.0), Vector3(length, height - 0.1, 0.02))
	return kit.commit()


## One box per binder would be thousands of triangles; blocks of binders look the same in the dark.
func _create_folders() -> ArrayMesh:
	var kit: MeshKit = MeshKit.new()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 900 + fill_seed
	for level: int in range(levels):
		var base_y: float = 0.12 + float(level) * LEVEL_HEIGHT
		for side: float in [-1.0, 1.0]:
			var x: float = -length * 0.5 + 0.08
			while x < length * 0.5 - 0.2:
				var width: float = rng.randf_range(0.14, 0.5)
				if x + width > length * 0.5 - 0.06:
					break
				if rng.randf() < 0.84:
					var tall: float = rng.randf_range(0.24, 0.37)
					var deep: float = rng.randf_range(0.25, 0.31)
					kit.add_box(Vector3(x + width * 0.5, base_y + tall * 0.5, side * (0.02 + deep * 0.5)), Vector3(width - 0.015, tall, deep))
				x += width
	return kit.commit()
