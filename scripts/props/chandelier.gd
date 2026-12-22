@tool
class_name Chandelier
extends PropDecor
## Brass chandelier hanging from its origin. The light itself belongs to the location.

const BRASS: StandardMaterial3D = preload("res://resources/props/mat_gold.tres")
const CANDLE: StandardMaterial3D = preload("res://resources/props/mat_candle.tres")

@export var drop: float = 1.6:
	set(value):
		drop = value
		rebuild()
@export var radius: float = 1.1:
	set(value):
		radius = value
		rebuild()


func _build() -> void:
	var brass: MeshKit = MeshKit.new()
	var candles: MeshKit = MeshKit.new()
	var hub: Vector3 = Vector3(0.0, -drop, 0.0)
	brass.add_tube(Vector3.ZERO, hub, 0.025, 6)
	brass.add_frustum(hub + Vector3(0.0, -0.3, 0.0), hub + Vector3(0.0, 0.25, 0.0), 0.05, 0.16, 10, true)
	for tier: int in range(2):
		var tier_radius: float = radius * (1.0 - 0.45 * float(tier))
		var arms: int = 10 - tier * 4
		var y: float = 0.42 * float(tier)
		for i: int in range(arms):
			var angle: float = TAU * float(i) / float(arms)
			var next_angle: float = TAU * float(i + 1) / float(arms)
			var tip: Vector3 = hub + Vector3(cos(angle) * tier_radius, y, sin(angle) * tier_radius)
			var next_tip: Vector3 = hub + Vector3(cos(next_angle) * tier_radius, y, sin(next_angle) * tier_radius)
			brass.add_beam(tip, next_tip, 0.03, 0.05)
			brass.add_beam(hub + Vector3(0.0, y - 0.12, 0.0), tip, 0.025, 0.025)
			candles.add_frustum(tip + Vector3(0.0, 0.03, 0.0), tip + Vector3(0.0, 0.19, 0.0), 0.035, 0.014, 6, true)
	add_part("BrassMesh", brass.commit(), BRASS)
	add_part("CandleMesh", candles.commit(), CANDLE)
