@tool
class_name FloorRug
extends PropDecor
## Worn patterned carpet. Origin: middle, on the floor.

const CLOTH: ShaderMaterial = preload("res://resources/props/mat_rug.tres")

@export var size: Vector2 = Vector2(2.6, 1.7):
	set(value):
		size = value
		rebuild()


func _build() -> void:
	var kit: MeshKit = MeshKit.new()
	var half: Vector2 = size * 0.5
	kit.add_quad(Vector3(-half.x, 0.012, -half.y), Vector3(half.x, 0.012, -half.y), Vector3(half.x, 0.012, half.y), Vector3(-half.x, 0.012, half.y), Vector3.UP)
	add_part("Cloth", kit.commit(), CLOTH)
