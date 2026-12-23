shader_type spatial;
// Dark crater with a chipped pale rim, multiplied over the wall it lies on.
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled, cull_back;

uniform float fade : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float angle = atan(p.y, p.x);
	float rough = 0.09 * sin(angle * 5.0 + 1.0) + 0.06 * sin(angle * 11.0) + 0.05 * sin(angle * 17.0 + 2.0);
	float r = length(p) + rough;
	float hole = (1.0 - smoothstep(0.22, 0.34, r));
	float rim = (1.0 - smoothstep(0.35, 0.85, r)) * (1.0 - hole);
	ALBEDO = mix(vec3(0.17, 0.16, 0.15), vec3(0.008), hole);
	ALPHA = (hole * 0.95 + rim * 0.42) * fade;
}
