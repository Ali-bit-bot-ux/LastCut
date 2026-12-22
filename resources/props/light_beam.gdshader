shader_type spatial;
// Fake volumetric beam: additive, unshaded, fades to the silhouette edge and along its length.
render_mode unshaded, blend_add, cull_back, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 beam_color : source_color = vec4(1.0, 0.75, 0.4, 0.15);
uniform float edge_power = 1.8;
uniform float length_power = 1.4;
// How much of UV.y the beam spans (cylinder sides use the upper half of the UV range).
uniform float uv_span = 0.5;

void fragment() {
	float along = clamp(UV.y / uv_span, 0.0, 1.0);
	float facing = pow(abs(dot(normalize(NORMAL), normalize(VIEW))), edge_power);
	ALBEDO = beam_color.rgb;
	ALPHA = beam_color.a * facing * pow(1.0 - along, length_power);
}
