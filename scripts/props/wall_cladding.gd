@tool
class_name WallCladding
extends PropDecor
## Wallpaper over a wooden panel for a bare wall. Origin: middle of the wall at the floor, facing +Z.

const PAPER: ShaderMaterial = preload("res://resources/props/mat_wallpaper_motel.tres")
const WOOD: StandardMaterial3D = preload("res://resources/props/mat_panel_motel.tres")
const PANEL_HEIGHT: float = 0.95
const BOARD: float = 0.42

@export var length: float = 4.0:
	set(value):
		length = value
		rebuild()
@export var height: float = 2.95:
	set(value):
		height = value
		rebuild()
## Off for the wall over a door or a window. A wall lower than the panel is all wood.
@export var has_panel: bool = true:
	set(value):
		has_panel = value
		rebuild()


func _build() -> void:
	var panel: float = minf(PANEL_HEIGHT, height) if has_panel else 0.0
	if height - panel > 0.01:
		var paper: MeshKit = MeshKit.new()
		paper.add_box(Vector3(0.0, (height + panel) * 0.5, 0.006), Vector3(length, height - panel, 0.012))
		add_part("Paper", paper.commit(), PAPER)
	var wood: MeshKit = MeshKit.new()
	if height > PANEL_HEIGHT or not has_panel:
		wood.add_bevel_box(Vector3(0.0, height - 0.05, 0.026), Vector3(length, 0.1, 0.05), 0.02)
	if has_panel:
		wood.add_box(Vector3(0.0, panel * 0.5, 0.008), Vector3(length, panel, 0.016))
		wood.add_bevel_box(Vector3(0.0, 0.07, 0.022), Vector3(length, 0.14, 0.03), 0.01)
		wood.add_bevel_box(Vector3(0.0, panel - 0.03, 0.026), Vector3(length, 0.06, 0.05), 0.014)
		var boards: int = maxi(int(length / BOARD), 1)
		for i: int in range(boards):
			var x: float = ((float(i) + 0.5) / float(boards) - 0.5) * length
			wood.add_bevel_box(Vector3(x, panel * 0.54, 0.02), Vector3(length / float(boards) - 0.09, panel - 0.28, 0.018), 0.008)
	add_part("Wood", wood.commit(), WOOD)
