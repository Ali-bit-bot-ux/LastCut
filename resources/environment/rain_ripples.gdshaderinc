// Rings of rain drops on water. Returns the slope of the surface in the XZ plane.

float ripple_hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

vec2 ripple_layer(vec2 point, float time) {
	vec2 cell = floor(point);
	float seed = ripple_hash(cell);
	float cycle = time * (0.75 + 0.5 * seed) + seed * 17.0;
	float age = fract(cycle);
	vec2 at = vec2(ripple_hash(cell + floor(cycle) + 3.1), ripple_hash(cell + floor(cycle) + 7.7)) * 0.5 + 0.25;
	vec2 offset = fract(point) - at;
	float dist = length(offset);
	float wave = dist - age * 0.42;
	float ring = sin(wave * 62.0) * (1.0 - smoothstep(0.0, 0.075, abs(wave))) * (1.0 - age) * (1.0 - smoothstep(0.3, 0.5, dist));
	return offset / max(dist, 0.001) * ring;
}

vec2 rain_ripples(vec2 point, float time) {
	return ripple_layer(point * 2.3, time * 1.25) + ripple_layer(point * 3.7 + 5.3, time * 1.55);
}
