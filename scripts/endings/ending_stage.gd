class_name EndingStage
extends Node3D
## Base of a finale: a small 3D set far away from the location, with its own light, sky and actors.
## All positions are in the local space of the stage.

const STAGE_OFFSET: Vector3 = Vector3(0.0, 0.0, 600.0)

@export var environment: Environment

var _survivor: CutsceneActor.Kind = CutsceneActor.Kind.VICTOR


## `survivor` matters only for the finale where one of the two stays behind.
func setup(survivor: CutsceneActor.Kind) -> void:
	_survivor = survivor


func get_lines() -> Array[Dictionary]:
	return []


## `start_lines` has to be called when the talk begins.
func build_shots(_start_lines: Callable) -> Array[CutsceneShot]:
	return []


## The scene is over or skipped: nothing may be heard behind the epilogue.
func finish() -> void:
	pass


func add_actor(
	kind: CutsceneActor.Kind, at: Vector3, look_at_point: Vector3,
	pose: StringName = CharacterAnimator.ANIM_IDLE, armed: bool = false
) -> CutsceneActor:
	var actor: CutsceneActor = CutsceneActor.create(kind, at, look_at_point, pose, armed)
	add_child(actor)
	return actor


func shot(
	from: Vector3, from_target: Vector3, to: Vector3, to_target: Vector3, seconds: float,
	title: String = "", on_start: Callable = Callable()
) -> CutsceneShot:
	return CutsceneShot.create(
		CutsceneShot.look(to_global(from), to_global(from_target)),
		CutsceneShot.look(to_global(to), to_global(to_target)), seconds, title, on_start
	)


static func _line(speaker: StringName, text: String, duration: float) -> Dictionary:
	return {"speaker": speaker, "text": text, "duration": duration}


static func _sum(lines: Array[Dictionary], from: int, to: int) -> float:
	var total: float = 0.0
	for i: int in range(from, to):
		total += lines[i]["duration"] as float
	return total
