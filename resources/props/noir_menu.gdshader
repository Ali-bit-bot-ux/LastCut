shader_type canvas_item;
// Night skyline with a few lit windows behind slanted rain. Cheap enough for a phone menu.

uniform vec3 sky_top : source_color = vec3(0.018, 0.024, 0.045);
uniform vec3 sky_low : source_color = vec3(0.075, 0.085, 0.13);
uniform vec3 tower : source_color = vec3(0.012, 0.015, 0.026);
uniform vec3 window_color : source_color = vec3(0.92, 0.62, 0.26);
uniform float aspect = 1.78;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(41.7, 289.3))) * 43758.5453);
}

void fragment() {
	vec2 uv = vec2(UV.x * aspect, UV.y);
	vec3 color = mix(sky_top, sky_low, smoothstep(0.1, 0.95, UV.y));
	for (int layer = 0; layer < 2; layer++) {
		float scale = 9.0 + float(layer) * 5.0;
		float column = floor(uv.x * scale + float(layer) * 3.7);
		float height = 0.34 + 0.34 * hash(vec2(column, float(layer) + 1.0)) - float(layer) * 0.12;
		if (UV.y > 1.0 - height) {
			vec2 cell = vec2(fract(uv.x * scale + float(layer) * 3.7) * 6.0, UV.y * 46.0);
			vec2 id = floor(cell) + vec2(column * 7.0, float(layer) * 53.0);
			vec2 inside = fract(cell);
			float lit = step(0.94, hash(id)) * step(0.25, inside.x) * step(0.3, inside.y);
			color = tower * (1.0 + float(1 - layer) * 0.9) + window_color * lit * (0.28 + 0.2 * float(layer));
		}
	}
	vec2 rain = vec2(uv.x * 58.0 + UV.y * 7.0, UV.y * 2.6 - TIME * 2.4);
	float drop = hash(vec2(floor(rain.x), 3.0));
	float streak = smoothstep(0.93, 1.0, fract(rain.y + drop * 9.0)) * step(0.55, drop) * smoothstep(0.35, 0.5, fract(rain.x)) * smoothstep(0.65, 0.5, fract(rain.x));
	color += vec3(0.42, 0.52, 0.66) * streak * 0.32;
	color *= 1.0 - 0.45 * pow(abs(UV.x - 0.5) * 2.0, 2.4);
	COLOR = vec4(color, 1.0);
}
