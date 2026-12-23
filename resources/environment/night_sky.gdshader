shader_type sky;
// Overcast sky with a moon (or a low sun) behind torn clouds and the glow of the city on the horizon.
// Nothing moves, so the reflections are computed once.
render_mode use_debanding;

uniform vec3 top_color : source_color = vec3(0.018, 0.027, 0.058);
uniform vec3 horizon_color : source_color = vec3(0.12, 0.15, 0.23);
uniform vec3 ground_color : source_color = vec3(0.02, 0.025, 0.04);
uniform vec3 cloud_color : source_color = vec3(0.13, 0.155, 0.22);
uniform vec3 glow_color : source_color = vec3(0.42, 0.24, 0.12);
uniform float glow_yaw_deg = 0.0;
uniform float glow_strength : hint_range(0.0, 2.0) = 0.5;
uniform float cloud_cover : hint_range(0.0, 1.0) = 0.6;
uniform float star_strength : hint_range(0.0, 2.0) = 0.7;
uniform float disc_size_deg = 1.7;
uniform float disc_brightness = 2.4;
uniform sampler2D cloud_noise : repeat_enable, filter_linear_mipmap;

float hash(vec3 p) {
	p = fract(p * vec3(443.897, 441.423, 437.195));
	p += dot(p, p.yzx + 19.19);
	return fract((p.x + p.y) * p.z);
}

float stars(vec3 dir) {
	vec3 cell = floor(dir * 95.0);
	vec3 inside = fract(dir * 95.0) - 0.5;
	float seed = hash(cell + 3.0);
	float spark = (1.0 - smoothstep(0.0, 0.24, length(inside))) * step(0.985, seed);
	return spark * (0.3 + 0.7 * hash(cell + 11.0));
}

void sky() {
	float up = EYEDIR.y;
	vec3 color = mix(horizon_color, top_color, pow(clamp(up, 0.0, 1.0), 0.42));

	float yaw = radians(glow_yaw_deg);
	float toward = max(dot(normalize(vec3(EYEDIR.x, 0.0001, EYEDIR.z)), vec3(sin(yaw), 0.0, -cos(yaw))), 0.0);
	vec3 city = glow_color * glow_strength * (0.25 + 0.75 * toward * toward) * exp(-max(up, 0.0) * 6.5);

	float halo = 0.0;
	float disc = 0.0;
	if (LIGHT0_ENABLED) {
		float angle = degrees(acos(clamp(dot(EYEDIR, LIGHT0_DIRECTION), -1.0, 1.0)));
		disc = (1.0 - smoothstep(disc_size_deg * 0.9, disc_size_deg, angle));
		halo = exp(-angle * 0.085) * 0.5 + exp(-angle * 0.4) * 0.8;
	}

	float cover = 0.0;
	float bulk = 0.0;
	if (up > 0.0) {
		vec2 plane = EYEDIR.xz / (up + 0.16);
		float low = texture(cloud_noise, plane * 0.055).r;
		float mid = texture(cloud_noise, plane * 0.16 + vec2(0.37, 0.11)).r;
		float high = texture(cloud_noise, plane * 0.47 + vec2(0.71, 0.53)).r;
		bulk = low * 0.56 + mid * 0.3 + high * 0.14;
		float edge = 1.0 - cloud_cover;
		cover = smoothstep(edge - 0.12, edge + 0.3, bulk);
	}

	if (!AT_CUBEMAP_PASS && up > 0.0) {
		color += vec3(0.75, 0.84, 1.0) * stars(EYEDIR) * star_strength * (1.0 - cover) * smoothstep(0.02, 0.3, up);
	}
	vec3 light = LIGHT0_ENABLED ? LIGHT0_COLOR : vec3(0.0);
	// Craters: just enough to stop the disc from being a flat circle.
	float craters = 0.78 + 0.34 * texture(cloud_noise, (EYEDIR.xz + EYEDIR.yx) * 3.1).r;
	color += light * disc * disc_brightness * craters * (1.0 - cover * 0.8);
	vec3 lit_cloud = cloud_color * (0.42 + 0.95 * bulk) + light * halo * (0.1 + 0.5 * bulk * (1.0 - cover * 0.55));
	color = mix(color + light * halo * 0.12, lit_cloud, cover * smoothstep(0.0, 0.14, up) * 0.93);
	color += city;
	color = mix(color, ground_color + city * 0.4, (1.0 - smoothstep(-0.09, 0.0, up)));
	COLOR = color;
}
