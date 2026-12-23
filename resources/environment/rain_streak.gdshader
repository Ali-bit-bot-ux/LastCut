shader_type spatial;
// One rain drop drawn as a soft streak. Drops next to the camera fade out instead of flying by as sticks,
// distant ones get wider and fainter so they do not flicker.
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled, cull_back;

uniform vec4 drop_color : source_color = vec4(0.7, 0.8, 0.95, 0.34);
uniform float half_length = 0.39;
uniform float near_fade = 1.2;
uniform float far_fade = 26.0;

varying float along;
varying float visibility;

void vertex() {
	along = VERTEX.y / half_length;
	float dist = length((MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz);
	float spread = clamp(dist / 9.0, 0.45, 1.9);
	VERTEX.xz *= spread;
	visibility = smoothstep(near_fade, near_fade + 3.2, dist) * (1.0 - smoothstep(far_fade * 0.6, far_fade, dist)) / max(spread, 0.8);
}

void fragment() {
	ALBEDO = drop_color.rgb;
	// Bright head, thin tail.
	ALPHA = drop_color.a * visibility * (1.0 - smoothstep(0.1, 1.0, abs(along))) * mix(1.0, 0.45, along * 0.5 + 0.5);
}
