shader_type spatial;
// Star of burning powder: white core, uneven orange rays.
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, cull_disabled, fog_disabled;

uniform vec3 core_color : source_color = vec3(1.0, 0.9, 0.7);
uniform vec3 ray_color : source_color = vec3(1.0, 0.45, 0.12);
uniform float brightness = 3.2;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float angle = atan(p.y, p.x);
	float seed = floor(TIME * 40.0);
	float rays = 0.55 + 0.25 * cos(angle * 5.0 + seed * 1.7) + 0.2 * cos(angle * 9.0 - seed * 2.3);
	float body = pow(clamp(1.0 - r / max(rays, 0.05), 0.0, 1.0), 1.4);
	float core = pow(clamp(1.0 - r * 2.6, 0.0, 1.0), 1.2);
	ALBEDO = (ray_color * body + core_color * core * 1.6) * brightness;
	ALPHA = clamp(body + core, 0.0, 1.0) * COLOR.a;
}
