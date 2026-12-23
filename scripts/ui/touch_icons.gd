class_name TouchIcons
extends RefCounted
## Line icons of the touch buttons, drawn with primitives: sharp on any screen and no image files.

const FIRE: StringName = &"fire"
const RELOAD: StringName = &"reload"
const MELEE: StringName = &"melee"
const INTERACT: StringName = &"interact"
const EYE: StringName = &"eye"
const TALK: StringName = &"talk"
const SWITCH: StringName = &"switch"
const JUMP: StringName = &"jump"
const CROUCH: StringName = &"crouch"
const FOLLOW: StringName = &"follow"
const HOLD: StringName = &"hold"
const LEAN_LEFT: StringName = &"lean_left"
const LEAN_RIGHT: StringName = &"lean_right"


## `r` is half of the icon size.
static func draw(canvas: CanvasItem, kind: StringName, c: Vector2, r: float, color: Color) -> void:
	var w: float = maxf(r * 0.15, 2.0)
	match kind:
		FIRE:
			canvas.draw_arc(c, r * 0.7, 0.0, TAU, 32, color, w, true)
			for angle: float in [0.0, PI * 0.5, PI, PI * 1.5]:
				var dir: Vector2 = Vector2.from_angle(angle)
				canvas.draw_line(c + dir * r * 0.45, c + dir * r * 1.05, color, w, true)
			canvas.draw_circle(c, w * 0.8, color)
		RELOAD:
			canvas.draw_arc(c, r * 0.75, -PI * 0.35, PI * 1.2, 28, color, w, true)
			_arrow_head(canvas, c + Vector2.from_angle(-PI * 0.35) * r * 0.75, Vector2(-0.75, -0.65), r * 0.45, color)
		MELEE:
			canvas.draw_line(c + Vector2(-0.8, 0.8) * r, c + Vector2(-0.15, 0.15) * r, color, w * 1.8, true)
			canvas.draw_line(c + Vector2(-0.45, -0.1) * r, c + Vector2(0.1, 0.45) * r, color, w, true)
			canvas.draw_colored_polygon(PackedVector2Array([
				c + Vector2(-0.22, -0.02) * r, c + Vector2(0.02, 0.22) * r, c + Vector2(0.95, -0.6) * r, c + Vector2(0.95, -0.95) * r, c + Vector2(0.6, -0.95) * r,
			]), color)
		INTERACT:
			canvas.draw_arc(c + Vector2(0.0, -0.3) * r, r * 0.5, PI * 0.85, PI * 2.15, 20, color, w * 0.8, true)
			canvas.draw_line(c + Vector2(0.0, -0.35) * r, c + Vector2(0.0, 0.35) * r, color, w * 1.6, true)
			canvas.draw_line(c + Vector2(0.0, 0.3) * r, c + Vector2(0.55, 0.45) * r, color, w * 1.4, true)
			canvas.draw_line(c + Vector2(0.55, 0.45) * r, c + Vector2(0.45, 0.95) * r, color, w * 1.4, true)
			canvas.draw_line(c + Vector2(0.45, 0.95) * r, c + Vector2(-0.15, 0.95) * r, color, w * 1.4, true)
			canvas.draw_line(c + Vector2(-0.15, 0.95) * r, c + Vector2(-0.5, 0.4) * r, color, w * 1.4, true)
		EYE:
			for side: float in [-1.0, 1.0]:
				var lid: PackedVector2Array = PackedVector2Array()
				for i: int in range(13):
					var t: float = float(i) / 12.0
					lid.append(c + Vector2(lerpf(-1.0, 1.0, t), side * sin(t * PI) * 0.6) * r)
				canvas.draw_polyline(lid, color, w * 0.9, true)
			canvas.draw_circle(c, r * 0.28, color)
		TALK:
			canvas.draw_arc(c + Vector2(0.0, -0.1) * r, r * 0.75, PI * 0.72, PI * 2.55, 28, color, w, true)
			canvas.draw_line(c + Vector2(-0.6, 0.35) * r, c + Vector2(-0.75, 0.95) * r, color, w, true)
			canvas.draw_line(c + Vector2(-0.75, 0.95) * r, c + Vector2(-0.12, 0.62) * r, color, w, true)
			for x: float in [-0.35, 0.0, 0.35]:
				canvas.draw_circle(c + Vector2(x, -0.1) * r, w * 0.7, color)
		SWITCH:
			for side: float in [-1.0, 1.0]:
				var y: float = side * 0.38
				canvas.draw_line(c + Vector2(-0.85, y) * r, c + Vector2(0.85, y) * r, color, w, true)
				_arrow_head(canvas, c + Vector2(-side * 0.9, y) * r, Vector2(-side, 0.0), r * 0.42, color)
		JUMP:
			_chevrons(canvas, c, r, -1.0, w, color)
		CROUCH:
			_chevrons(canvas, c, r, 1.0, w, color)
		FOLLOW:
			_person(canvas, c + Vector2(-0.4, 0.0) * r, r * 0.8, w, color)
			_arrow_head(canvas, c + Vector2(0.95, 0.1) * r, Vector2.RIGHT, r * 0.5, color)
			canvas.draw_line(c + Vector2(0.2, 0.1) * r, c + Vector2(0.75, 0.1) * r, color, w, true)
		HOLD:
			_person(canvas, c + Vector2(-0.4, 0.0) * r, r * 0.8, w, color)
			for x: float in [0.4, 0.8]:
				canvas.draw_line(c + Vector2(x, -0.4) * r, c + Vector2(x, 0.55) * r, color, w * 1.5, true)
		LEAN_LEFT, LEAN_RIGHT:
			var side: float = -1.0 if kind == LEAN_LEFT else 1.0
			canvas.draw_line(c + Vector2(-side * 0.25, 0.95) * r, c + Vector2(side * 0.1, -0.25) * r, color, w * 1.6, true)
			canvas.draw_circle(c + Vector2(side * 0.24, -0.66) * r, r * 0.26, color)
			_arrow_head(canvas, c + Vector2(side * 1.05, 0.2) * r, Vector2(side, 0.0), r * 0.45, color)


static func _arrow_head(canvas: CanvasItem, tip: Vector2, direction: Vector2, length: float, color: Color) -> void:
	var dir: Vector2 = direction.normalized()
	var side: Vector2 = dir.orthogonal() * length * 0.6
	canvas.draw_colored_polygon(PackedVector2Array([tip, tip - dir * length + side, tip - dir * length - side]), color)


static func _chevrons(canvas: CanvasItem, c: Vector2, r: float, direction: float, w: float, color: Color) -> void:
	for shift: float in [-0.42, 0.28]:
		var tip: Vector2 = c + Vector2(0.0, direction * (shift + 0.35)) * r
		canvas.draw_polyline(PackedVector2Array([
			tip + Vector2(-0.7, -direction * 0.55) * r, tip, tip + Vector2(0.7, -direction * 0.55) * r,
		]), color, w * 1.2, true)


static func _person(canvas: CanvasItem, c: Vector2, r: float, w: float, color: Color) -> void:
	canvas.draw_circle(c + Vector2(0.0, -0.62) * r, r * 0.28, color)
	canvas.draw_line(c + Vector2(0.0, -0.25) * r, c + Vector2(0.0, 0.4) * r, color, w * 1.8, true)
	canvas.draw_line(c + Vector2(0.0, 0.35) * r, c + Vector2(-0.35, 1.0) * r, color, w * 1.2, true)
	canvas.draw_line(c + Vector2(0.0, 0.35) * r, c + Vector2(0.35, 1.0) * r, color, w * 1.2, true)
