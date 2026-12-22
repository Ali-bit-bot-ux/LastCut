shader_type spatial;
// Procedural chain-link net. fwidth() blends it into a haze at distance instead of shimmering.
render_mode cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 wire_color : source_color = vec4(0.32, 0.35, 0.38, 1.0);
uniform float cells_per_meter = 9.0;
uniform float wire_width = 0.13;

float wire(float coord) {
	float d = abs(fract(coord) - 0.5) * 2.0;
	float aa = fwidth(coord) * 2.0;
	float line = smoothstep(1.0 - wire_width - aa, 1.0 - wire_width + aa, d);
	return mix(line, wire_width, clamp(aa - 0.5, 0.0, 1.0));
}

void fragment() {
	vec2 p = UV * cells_per_meter;
	float w = max(wire(p.x + p.y), wire(p.x - p.y));
	ALBEDO = wire_color.rgb;
	METALLIC = 0.5;
	ROUGHNESS = 0.6;
	ALPHA = w * wire_color.a;
}
