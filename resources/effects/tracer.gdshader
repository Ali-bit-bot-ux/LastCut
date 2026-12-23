shader_type spatial;
// Glowing streak of a bullet, brightest at the far end (UV.x runs along the flight).
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, cull_disabled, fog_disabled;

uniform vec4 tint : source_color = vec4(1.0, 0.85, 0.5, 1.0);
uniform float fade : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	float across = 1.0 - abs(UV.y * 2.0 - 1.0);
	float along = smoothstep(0.0, 0.9, UV.x) * (1.0 - smoothstep(0.985, 1.0, UV.x));
	ALBEDO = tint.rgb * (1.0 + 2.2 * across);
	ALPHA = tint.a * fade * across * along;
}
