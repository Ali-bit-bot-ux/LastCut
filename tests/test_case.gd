class_name TestCase
extends Node

var failures: Array[String] = []


func before_each() -> void:
	pass


func after_each() -> void:
	pass


func reset_failures() -> void:
	failures.clear()


func fail(message: String) -> void:
	failures.append(message)


func assert_true(condition: bool, message: String = "") -> void:
	if not condition:
		failures.append(message if not message.is_empty() else "Expected condition to be true.")


func assert_false(condition: bool, message: String = "") -> void:
	if condition:
		failures.append(message if not message.is_empty() else "Expected condition to be false.")


func assert_eq(actual: Variant, expected: Variant, message: String = "") -> void:
	if actual != expected:
		var detail: String = "Expected %s, got %s." % [str(expected), str(actual)]
		failures.append("%s (%s)" % [message, detail] if not message.is_empty() else detail)


func assert_ne(actual: Variant, unexpected: Variant, message: String = "") -> void:
	if actual == unexpected:
		var detail: String = "Expected value != %s." % [str(unexpected)]
		failures.append("%s (%s)" % [message, detail] if not message.is_empty() else detail)


func assert_approx(actual: float, expected: float, tolerance: float = 0.02, message: String = "") -> void:
	if absf(actual - expected) > tolerance:
		var detail: String = "Expected %.4f +/- %.4f, got %.4f." % [expected, tolerance, actual]
		failures.append("%s (%s)" % [message, detail] if not message.is_empty() else detail)


func assert_gt(actual: float, threshold: float, message: String = "") -> void:
	if not (actual > threshold):
		var detail: String = "Expected %.4f > %.4f." % [actual, threshold]
		failures.append("%s (%s)" % [message, detail] if not message.is_empty() else detail)


func assert_lt(actual: float, threshold: float, message: String = "") -> void:
	if not (actual < threshold):
		var detail: String = "Expected %.4f < %.4f." % [actual, threshold]
		failures.append("%s (%s)" % [message, detail] if not message.is_empty() else detail)


func assert_not_null(value: Variant, message: String = "") -> void:
	if value == null:
		failures.append(message if not message.is_empty() else "Expected non-null value.")


func wait_seconds(duration: float) -> void:
	await get_tree().create_timer(duration).timeout


func wait_physics_frames(count: int) -> void:
	for _i: int in range(count):
		await get_tree().physics_frame


func wait_process_frames(count: int) -> void:
	for _i: int in range(count):
		await get_tree().process_frame

