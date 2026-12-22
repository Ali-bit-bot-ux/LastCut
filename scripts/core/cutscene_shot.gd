class_name CutsceneShot
extends RefCounted
## One camera move of a cutscene.

var from: Transform3D = Transform3D.IDENTITY
var to: Transform3D = Transform3D.IDENTITY
var duration: float = 1.0
var title: String = ""
## Called once when the shot begins (radio lines, sounds).
var on_start: Callable = Callable()


static func create(
	from_xform: Transform3D, to_xform: Transform3D, seconds: float,
	title_text: String = "", start_callback: Callable = Callable()
) -> CutsceneShot:
	var shot: CutsceneShot = CutsceneShot.new()
	shot.from = from_xform
	shot.to = to_xform
	shot.duration = maxf(seconds, 0.05)
	shot.title = title_text
	shot.on_start = start_callback
	return shot


## Camera placement at `position` aimed at `target`.
static func look(position: Vector3, target: Vector3) -> Transform3D:
	return Transform3D(MeshKit.basis_along(target - position), position)


func sample(weight: float) -> Transform3D:
	var eased: float = smoothstep(0.0, 1.0, weight)
	var from_quat: Quaternion = from.basis.get_rotation_quaternion()
	var to_quat: Quaternion = to.basis.get_rotation_quaternion()
	return Transform3D(Basis(from_quat.slerp(to_quat, eased)), from.origin.lerp(to.origin, eased))
