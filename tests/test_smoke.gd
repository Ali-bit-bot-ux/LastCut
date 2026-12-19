extends TestCase


func test_mobile_renderer_is_configured() -> void:
	var renderer: String = str(ProjectSettings.get_setting("rendering/renderer/rendering_method", ""))
	assert_eq(renderer, "mobile", "Project must use Mobile renderer.")


func test_async_frame_await_works() -> void:
	var before_frame: int = Engine.get_process_frames()
	await wait_process_frames(2)
	var after_frame: int = Engine.get_process_frames()
	assert_gt(float(after_frame - before_frame), 0.0, "Process frame counter should advance.")


func test_numeric_helpers() -> void:
	assert_approx(1.005, 1.0, 0.01, "Values within tolerance should match.")
	assert_lt(4.0, 8.0, "4 should be less than 8.")
	assert_ne("a", "b", "Strings should differ.")

