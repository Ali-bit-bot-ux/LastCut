shader_type canvas_item;
// Dark corners and moving grain over the 3D picture, under the interface.

uniform float vignette : hint_range(0.0, 1.0) = 0.34;
uniform float grain : hint_range(0.0, 0.3) = 0.045;

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

void fragment() {
	vec2 centered = (UV - 0.5) * vec2(1.0, 0.86);
	float corner = smoothstep(0.32, 0.78, length(centered)) * vignette;
	float noise = grain <= 0.0 ? 0.0 : hash(floor(FRAGCOORD.xy * 0.75) + floor(TIME * 24.0) * vec2(37.0, 17.0));
	// Grain adds its own light on top of the darkened picture, so corners do not get dirtier than the middle.
	float speck = noise * grain * (1.0 - corner * 0.6);
	float cover = clamp(corner + speck, 0.0001, 1.0);
	COLOR = vec4(vec3(step(0.45, noise) * 0.62 * speck / cover), cover);
}
