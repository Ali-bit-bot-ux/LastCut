class_name TouchLayout
extends RefCounted
## Places the touch buttons around the thumbs. Offsets are distances from the bottom corner of the hand
## that uses the button, so the same table works for every aspect ratio and for left-handed players.

const FIRE: StringName = &"fire"
const JUMP: StringName = &"jump"
const CROUCH: StringName = &"crouch"
const RELOAD: StringName = &"reload"
const MELEE: StringName = &"melee"
const INTERACT: StringName = &"interact"
const ABILITY: StringName = &"ability"
const SWITCH: StringName = &"switch"
const PARTNER: StringName = &"partner"
const LEAN_LEFT: StringName = &"lean_left"
const LEAN_RIGHT: StringName = &"lean_right"
const JOYSTICK: StringName = &"joystick"

## Aiming hand: (distance from the side, distance from the bottom, diameter), in pixels of a 720 px screen.
const AIM_HAND: Dictionary = {
	FIRE: Vector3(190.0, 184.0, 128.0),
	JUMP: Vector3(68.0, 84.0, 88.0),
	CROUCH: Vector3(190.0, 62.0, 84.0),
	RELOAD: Vector3(312.0, 90.0, 82.0),
	MELEE: Vector3(312.0, 200.0, 88.0),
	INTERACT: Vector3(262.0, 312.0, 96.0),
	ABILITY: Vector3(136.0, 312.0, 92.0),
	SWITCH: Vector3(62.0, 212.0, 82.0),
}
const MOVE_HAND: Dictionary = {
	JOYSTICK: Vector3(138.0, 138.0, 184.0),
	LEAN_LEFT: Vector3(58.0, 292.0, 72.0),
	LEAN_RIGHT: Vector3(150.0, 292.0, 72.0),
	PARTNER: Vector3(242.0, 292.0, 76.0),
}


static func compute(view: Vector2, scale: float, is_left_handed: bool, insets: Vector2) -> Dictionary:
	var rects: Dictionary = {}
	for key: StringName in AIM_HAND:
		rects[key] = _place(AIM_HAND[key] as Vector3, view, scale, not is_left_handed, insets)
	for key: StringName in MOVE_HAND:
		rects[key] = _place(MOVE_HAND[key] as Vector3, view, scale, is_left_handed, insets)
	if is_left_handed:
		# Leaning is about the direction on the screen, not about the hand.
		var left: Rect2 = rects[LEAN_LEFT] as Rect2
		rects[LEAN_LEFT] = rects[LEAN_RIGHT]
		rects[LEAN_RIGHT] = left
	return rects


## `insets` are the unsafe margins (notch) on the left and on the right.
static func _place(spec: Vector3, view: Vector2, scale: float, on_right: bool, insets: Vector2) -> Rect2:
	var center: Vector2 = Vector2(0.0, view.y - spec.y * scale)
	center.x = view.x - insets.y - spec.x * scale if on_right else insets.x + spec.x * scale
	var diameter: float = spec.z * scale
	return Rect2(center - Vector2.ONE * diameter * 0.5, Vector2.ONE * diameter)
