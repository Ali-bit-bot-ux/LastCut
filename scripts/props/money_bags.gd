@tool
class_name MoneyBags
extends PropDecor
## Open duffel bags with banded notes. Origin: middle of the pile at the bottom.

const BAG: StandardMaterial3D = preload("res://resources/props/mat_canvas_bag.tres")
const MONEY: StandardMaterial3D = preload("res://resources/props/mat_money.tres")


func _build() -> void:
	var bag: MeshKit = MeshKit.new()
	var money: MeshKit = MeshKit.new()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 12
	for side: float in [-1.0, 1.0]:
		var center: Vector3 = Vector3(side * 0.36, 0.0, 0.0)
		for edge: float in [-1.0, 1.0]:
			bag.add_box(center + Vector3(0.0, 0.14, edge * 0.17), Vector3(0.62, 0.28, 0.05))
			bag.add_box(center + Vector3(edge * 0.3, 0.14, 0.0), Vector3(0.05, 0.28, 0.36))
		bag.add_box(center + Vector3(0.0, 0.03, 0.0), Vector3(0.62, 0.06, 0.36))
		for i: int in range(16):
			var at: Vector3 = center + Vector3(rng.randf_range(-0.22, 0.22), rng.randf_range(0.2, 0.33), rng.randf_range(-0.1, 0.1))
			money.add_box(at, Vector3(0.16, 0.035, 0.075), Basis(Vector3.UP, rng.randf_range(-0.9, 0.9)))
	add_part("BagMesh", bag.commit(), BAG)
	add_part("MoneyMesh", money.commit(), MONEY)
