shader_type canvas_item;
// Night harbour behind the menu: moon in torn clouds, three rows of towers in haze, their lights on the
// water and slanted rain. One pass without screen reads, cheap enough for a phone.

uniform vec3 sky_top : source_color = vec3(0.012, 0.018, 0.038);
uniform vec3 sky_low : source_color = vec3(0.1, 0.105, 0.155);
uniform vec3 city_glow : source_color = vec3(0.42, 0.2, 0.09);
uniform vec3 tower : source_color = vec3(0.01, 0.013, 0.022);
uniform vec3 window_color : source_color = vec3(0.98, 0.66, 0.28);
uniform vec3 moon_color : source_color = vec3(0.72, 0.8, 0.95);
uniform float aspect = 1.78;
uniform float horizon : hint_range(0.0, 1.0) = 0.76;

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(cell), hash(cell + vec2(1.0, 0.0)), f.x), mix(hash(cell + vec2(0.0, 1.0)), hash(cell + vec2(1.0, 1.0)), f.x), f.y);
}

float clouds(vec2 p) {
	return noise(p) * 0.52 + noise(p * 2.1 + 7.3) * 0.28 + noise(p * 4.3 + 1.9) * 0.2;
}

vec3 night(vec2 uv) {
	float up = clamp(uv.y / horizon, 0.0, 1.0);
	vec3 color = mix(sky_top, sky_low, smoothstep(0.1, 1.0, up)) + city_glow * pow(up, 5.0) * 0.75;
	vec2 to_moon = uv - vec2(aspect * 0.815, 0.17);
	float dist = length(to_moon);
	float cover = smoothstep(0.42, 0.78, clouds(vec2(uv.x * 2.1 + TIME * 0.012, uv.y * 5.2)));
	float disc = (1.0 - smoothstep(0.05, 0.052, dist)) * (0.72 + 0.35 * noise(to_moon * 46.0));
	color += moon_color * (disc * (1.0 - cover * 0.85) + exp(-dist * 7.0) * 0.2 + exp(-dist * 24.0) * 0.25);
	color = mix(color, vec3(0.05, 0.058, 0.085) + moon_color * exp(-dist * 6.0) * 0.22 + city_glow * pow(up, 4.0) * 0.4, cover * 0.75);
	for (int layer = 0; layer < 3; layer++) {
		float near = float(layer) * 0.5;
		float scale = mix(15.0, 6.5, near);
		float shifted = uv.x * scale + float(layer) * 3.7;
		float column = floor(shifted);
		float seed = hash(vec2(column, float(layer) + 1.0));
		float height = mix(0.13, 0.33, seed) * mix(1.25, 0.85, near);
		float inside_x = fract(shifted);
		// Narrow gaps, stepped tops and a few antennas.
		float width = 0.94 - 0.2 * hash(vec2(column, 8.0));
		float top = horizon - height + (abs(inside_x - 0.5) > width * 0.3 ? 0.022 * step(0.45, seed) : 0.0);
		float mast = step(abs(inside_x - 0.5), 0.012) * step(0.72, hash(vec2(column, 21.0))) * step(top - 0.05, uv.y);
		if ((abs(inside_x - 0.5) < width * 0.5 && uv.y > top) || mast > 0.5) {
			vec3 haze = sky_low * 0.62 + city_glow * 0.34;
			color = mix(haze, tower, 0.35 + 0.65 * near);
			color = mix(color, haze, smoothstep(horizon - 0.12, horizon, uv.y) * 0.45 * (1.0 - near * 0.6));
			vec2 cell = vec2(inside_x * mix(7.0, 9.0, near), uv.y * mix(105.0, 62.0, near));
			vec2 pane = fract(cell);
			vec2 id = floor(cell) + vec2(column * 17.0, float(layer) * 53.0);
			float lit = step(0.86, hash(id)) * step(0.28, pane.x) * step(pane.x, 0.8) * step(0.35, pane.y) * step(pane.y, 0.8) * (1.0 - mast) * step(top + 0.012, uv.y);
			vec3 tone = mix(window_color, vec3(0.55, 0.74, 1.0), step(0.8, hash(id + 5.0)));
			color += tone * lit * (0.16 + 0.5 * hash(id + 9.0)) * (0.55 + 0.45 * near);
		}
	}
	return color;
}

void fragment() {
	vec2 uv = vec2(UV.x * aspect, UV.y);
	vec3 color;
	if (UV.y < horizon) {
		color = night(uv);
	} else {
		float depth = (UV.y - horizon) / (1.0 - horizon);
		float wave = noise(vec2(uv.x * 16.0, depth * 34.0 - TIME * 0.8)) - 0.5 + (noise(vec2(uv.x * 46.0, depth * 90.0 + TIME * 1.3)) - 0.5) * 0.5;
		vec2 mirrored = vec2(uv.x + wave * 0.035 * (0.2 + depth), horizon - (UV.y - horizon) * 1.35 - abs(wave) * 0.045);
		color = night(mirrored) * mix(0.62, 0.24, depth) + vec3(0.006, 0.009, 0.016);
		color += moon_color * (1.0 - smoothstep(0.0, 0.16, abs(uv.x - aspect * 0.815))) * smoothstep(0.16, 0.42, wave) * 0.1;
	}
	for (int sheet = 0; sheet < 2; sheet++) {
		float size = 1.0 + float(sheet) * 0.8;
		vec2 rain = vec2(uv.x * 58.0 * size + UV.y * 8.0, UV.y * 2.4 * size - TIME * (2.3 + float(sheet) * 0.5));
		float drop = hash(vec2(floor(rain.x), 3.0 + float(sheet)));
		float line = smoothstep(0.32, 0.5, fract(rain.x)) * (1.0 - smoothstep(0.5, 0.68, fract(rain.x)));
		color += vec3(0.42, 0.52, 0.66) * smoothstep(0.9, 1.0, fract(rain.y + drop * 9.0)) * step(0.55, drop) * line * (0.26 - 0.1 * float(sheet));
	}
	// Quiet middle for the buttons, dark corners.
	float middle = (1.0 - smoothstep(0.1, 0.62, abs(UV.x - 0.5) * 2.0));
	color *= mix(1.0, 0.42, middle * smoothstep(0.05, 0.35, UV.y));
	color *= 1.0 - 0.5 * pow(length((UV - 0.5) * vec2(1.0, 0.85)) * 1.4, 2.6);
	color += (hash(FRAGCOORD.xy + floor(TIME * 24.0) * 13.0) - 0.5) * 0.016;
	COLOR = vec4(color, 1.0);
}
