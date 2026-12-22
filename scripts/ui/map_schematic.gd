class_name MapSchematic
extends RefCounted
## Ink floor plan drawn from data, for locations without a paper map texture.
## Map data key "schematic": Array of {"rect": Rect2 in world XZ, "kind": StringName}.

const KEY: String = "schematic"
const BUILDING: StringName = &"building"
const BALCONY: StringName = &"balcony"
const STAIRS: StringName = &"stairs"
const CAR: StringName = &"car"
const INK: Color = Color(0.2, 0.17, 0.14, 0.9)
const FILLS: Dictionary = {
	BUILDING: Color(0.34, 0.28, 0.22, 0.6),
	BALCONY: Color(0.42, 0.36, 0.28, 0.35),
	STAIRS: Color(0.42, 0.36, 0.28, 0.2),
	CAR: Color(0.14, 0.13, 0.13, 0.75),
}
const STAIR_STEPS: int = 8


static func item(kind: StringName, x0: float, z0: float, x1: float, z1: float) -> Dictionary:
	return {"kind": kind, "rect": Rect2(x0, z0, x1 - x0, z1 - z0)}


## `to_map` converts a world Vector3 into canvas coordinates.
static func draw(canvas: CanvasItem, map_data: Dictionary, to_map: Callable) -> void:
	var items: Variant = map_data.get(KEY)
	if not items is Array:
		return
	for entry: Dictionary in items as Array:
		var world: Rect2 = entry["rect"] as Rect2
		var kind: StringName = entry["kind"] as StringName
		var from: Vector2 = to_map.call(Vector3(world.position.x, 0.0, world.position.y)) as Vector2
		var to: Vector2 = to_map.call(Vector3(world.end.x, 0.0, world.end.y)) as Vector2
		var rect: Rect2 = Rect2(from, to - from)
		canvas.draw_rect(rect, FILLS[kind] as Color, true)
		canvas.draw_rect(rect, INK, false, 1.5)
		if kind == STAIRS:
			for i: int in range(1, STAIR_STEPS):
				var y: float = lerpf(rect.position.y, rect.end.y, float(i) / float(STAIR_STEPS))
				canvas.draw_line(Vector2(rect.position.x, y), Vector2(rect.end.x, y), INK, 1.0)
