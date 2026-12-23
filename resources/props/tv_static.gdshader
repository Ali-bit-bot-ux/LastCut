shader_type spatial;
// Television without a signal: snow with a rolling band. Lights nothing, only glows.
render_mode unshaded, shadows_disabled;

uniform vec3 tint : source_color = vec3(0.55, 0.68, 0.9);
uniform float brightness = 0.85;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	float tick = floor(TIME * 18.0);
	float snow = hash(floor(UV * vec2(150.0, 110.0)) + tick * vec2(3.7, 1.3));
	float line = 0.78 + 0.22 * sin(UV.y * 330.0);
	float band = (1.0 - smoothstep(0.0, 0.12, abs(fract(UV.y + TIME * 0.17) - 0.5))) * 0.35;
	vec2 edge = smoothstep(vec2(0.0), vec2(0.08), UV) * (1.0 - smoothstep(vec2(0.92), vec2(1.0), UV));
	ALBEDO = tint * (0.12 + 0.75 * snow * snow + band) * line * edge.x * edge.y * brightness;
}
