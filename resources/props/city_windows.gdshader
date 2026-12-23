shader_type spatial;
// Far city blocks: haze-tinted walls with random lit windows. Unshaded, so distant towers cost nothing.
render_mode unshaded, fog_disabled, shadows_disabled;

uniform vec3 wall_color : source_color = vec3(0.016, 0.02, 0.034);
uniform vec3 haze_color : source_color = vec3(0.07, 0.085, 0.13);
uniform vec3 warm : source_color = vec3(1.0, 0.68, 0.32);
uniform vec3 cold : source_color = vec3(0.55, 0.78, 1.0);
uniform float lit_share = 0.2;
uniform float haze_distance = 170.0;
uniform float brightness = 0.85;

varying vec3 world_pos;
varying vec3 world_normal;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	float side = abs(world_normal.x) > 0.5 ? world_pos.z : world_pos.x;
	vec2 grid = vec2(side / 1.9, world_pos.y / 2.7);
	vec2 cell = floor(grid);
	vec2 inside = fract(grid);
	float seed = hash(cell + floor(world_pos.xz * 0.02));
	float pane = step(0.22, inside.x) * step(inside.x, 0.78) * step(0.3, inside.y) * step(inside.y, 0.76);
	float lit = step(1.0 - lit_share, seed) * pane * step(abs(world_normal.y), 0.5);
	vec3 glow = mix(warm, cold, step(0.72, hash(cell * 1.7 + 4.0))) * (0.35 + 0.65 * hash(cell + 9.0));
	float haze = clamp(length(world_pos - CAMERA_POSITION_WORLD) / haze_distance, 0.0, 1.0);
	// The city drowns in fog towards the ground.
	haze = clamp(haze + (1.0 - smoothstep(-75.0, -20.0, world_pos.y)) * 0.8, 0.0, 1.0);
	ALBEDO = mix(wall_color, haze_color, haze) + glow * lit * brightness * (1.0 - haze * 0.72);
}
