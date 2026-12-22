class_name CutsceneActor
extends Node3D
## Puppet for in-engine cutscenes: a character model with a pose, no physics and no AI.
## The real operatives stay where the player left them.

enum Kind {
	VICTOR = 0,
	DAN = 1,
	GUARD = 2,
	BROKER = 3,
}

const MODEL_PATHS: Dictionary = {
	Kind.VICTOR: CharacterModelSetup.VICTOR_MODEL_PATH,
	Kind.DAN: CharacterModelSetup.DAN_MODEL_PATH,
	Kind.GUARD: CharacterModelSetup.GUARD_MODEL_PATH,
	Kind.BROKER: CharacterModelSetup.VICTOR_MODEL_PATH,
}
const MODEL_KINDS: Dictionary = {
	Kind.VICTOR: &"victor",
	Kind.DAN: &"dan",
	Kind.GUARD: &"guard",
	Kind.BROKER: &"broker",
}
const HEIGHTS: Dictionary = {
	Kind.VICTOR: CharacterModelSetup.VICTOR_HEIGHT,
	Kind.DAN: CharacterModelSetup.DAN_HEIGHT,
	Kind.GUARD: CharacterModelSetup.GUARD_HEIGHT,
	Kind.BROKER: 1.86,
}

@export var kind: Kind = Kind.VICTOR
@export var pose: StringName = CharacterAnimator.ANIM_IDLE
@export var weapon_visible: bool = false

var _animator: CharacterAnimator = null
var _walk_tween: Tween = null


static func create(
	actor_kind: Kind, at: Vector3, look_at_point: Vector3,
	start_pose: StringName = CharacterAnimator.ANIM_IDLE, armed: bool = false
) -> CutsceneActor:
	var actor: CutsceneActor = CutsceneActor.new()
	actor.name = "Actor%s" % str(Kind.keys()[actor_kind]).capitalize()
	actor.kind = actor_kind
	actor.pose = start_pose
	actor.weapon_visible = armed
	actor.position = at
	actor.face(look_at_point)
	return actor


func _ready() -> void:
	var visual_root: Node3D = Node3D.new()
	visual_root.name = "VisualRoot"
	add_child(visual_root)
	var model: Node3D = CharacterModelSetup.install_model(
		visual_root, str(MODEL_PATHS[kind]), HEIGHTS[kind] as float, MODEL_KINDS[kind] as StringName, 0
	)
	if model == null:
		return
	_animator = CharacterAnimator.new()
	_animator.name = "CharacterAnimator"
	add_child(_animator)
	_animator.bind_to_model(model, kind == Kind.VICTOR)
	_animator.play_state(pose, 0.0)
	_animator.set_weapon_visible(weapon_visible)


func _exit_tree() -> void:
	_kill_walk()


func get_pose() -> StringName:
	return pose


func set_pose(new_pose: StringName) -> void:
	pose = new_pose
	if _animator != null:
		_animator.play_state(new_pose)


func set_armed(armed: bool) -> void:
	weapon_visible = armed
	if _animator != null:
		_animator.set_weapon_visible(armed)


## Turns around the vertical axis only. `point` is in the parent's space.
func face(point: Vector3) -> void:
	var direction: Vector3 = point - position
	direction.y = 0.0
	if direction.length_squared() > 0.0001:
		basis = MeshKit.basis_along(direction)


func walk_to(target: Vector3, seconds: float, end_pose: StringName = CharacterAnimator.ANIM_IDLE) -> void:
	_kill_walk()
	face(target)
	set_pose(CharacterAnimator.ANIM_WALK)
	_walk_tween = create_tween()
	_walk_tween.tween_property(self, "position", target, maxf(seconds, 0.05))
	_walk_tween.tween_callback(set_pose.bind(end_pose))


func _kill_walk() -> void:
	if _walk_tween != null and _walk_tween.is_valid():
		_walk_tween.kill()
	_walk_tween = null
